package jinkra.console;

import com.google.gson.Gson;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpsConfigurator;
import com.sun.net.httpserver.HttpsServer;
import java.io.IOException;
import java.io.InputStream;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Executors;
import javax.net.ssl.SSLContext;

/** 网页和接口。除登录流程和静态页面外，所有接口都要登录；所有修改都要校验来源、CSRF 令牌，并写操作记录。 */
final class Web implements AutoCloseable {
    private static final String SESSION = "__Host-jmsl-session";
    private static final int MAX_BODY = 64 << 10;
    private static final Map<String, String> TYPES = Map.of("html", "text/html; charset=utf-8", "js", "text/javascript; charset=utf-8",
        "css", "text/css; charset=utf-8", "png", "image/png");
    private static final List<String> FILES = List.of("index.html", "app.js", "brand.js", "style.css", "logo.png");
    private final Config config;
    private final Login login;
    private final Sessions sessions;
    private final Audit audit;
    private final Layout layout;
    private final Status status;
    private final Settings settings;
    private final LuckPerms luckPerms;
    private final LogTail log;
    private final Consoles consoles;
    private final Power power;
    private final Schedule schedule;
    private final LoginGuard guard;
    private final Plugins plugins = new Plugins();
    private final Map<java.nio.file.Path, Game> games = new ConcurrentHashMap<>();
    private final HttpsServer http;
    private final Map<String, byte[]> files = new HashMap<>();
    private final Map<String, long[]> rates = new ConcurrentHashMap<>();

    private interface Action {
        /** 返回写进操作记录的说明；null 表示沿用请求描述。 */
        String run() throws Exception;
    }

    private record Job(String name, String request, Action action) {}

    Web(Config config, SSLContext tls, Sessions.Limits limits) throws IOException {
        this.config = config;
        login = Brand.login(config);
        sessions = new Sessions(login, limits);
        audit = new Audit(config.home());
        layout = new Layout(config.root(), config.server());
        consoles = new Consoles(layout);
        status = new Status(config, layout, consoles);
        settings = new Settings(config, layout, status);
        luckPerms = new LuckPerms(config, layout, consoles);
        log = new LogTail(config, layout);
        power = new Power(config, layout, status, consoles);
        schedule = new Schedule(config.root(), layout);
        guard = new LoginGuard(layout);
        for (String f : FILES) try (InputStream in = Web.class.getResourceAsStream("/web/" + f)) {
            if (in == null) throw new IOException("程序包里缺少 " + f);
            files.put(f, in.readAllBytes());
        }
        http = HttpsServer.create();
        http.setHttpsConfigurator(new HttpsConfigurator(tls));
        http.setExecutor(Executors.newVirtualThreadPerTaskExecutor());
        http.createContext("/", this::handle);
        http.bind(new InetSocketAddress(config.bind(), config.port()), 0);
        http.start();
    }

    void started(java.security.KeyStore keys) throws java.security.GeneralSecurityException {
        login.started(status, keys);
    }

    int port() {
        return http.getAddress().getPort();
    }

    @Override
    public void close() {
        http.stop(0);
        consoles.close();
    }

    private void handle(HttpExchange x) {
        try (x) {
            x.getResponseHeaders().set("X-Content-Type-Options", "nosniff");
            x.getResponseHeaders().set("X-Frame-Options", "DENY");
            x.getResponseHeaders().set("Referrer-Policy", "same-origin");
            x.getResponseHeaders().set("Cache-Control", "no-store");
            x.getResponseHeaders().set("Content-Security-Policy", "default-src 'none'; script-src 'self'; style-src 'self'; connect-src 'self'; "
                + "img-src 'self' data:; base-uri 'none'; form-action 'none'; frame-ancestors 'none'");
            String ip = x.getRemoteAddress().getAddress().getHostAddress(), path = x.getRequestURI().getPath();
            try {
                String origin = origin(x);
                limit("all " + ip, 900);
                boolean get = x.getRequestMethod().equals("GET");
                if (!get && !x.getRequestMethod().equals("POST")) throw new Fail(405, "不支持的请求");
                if (get && login.page(this, x, path, origin, ip)) return;
                if (get && !path.startsWith("/api/")) file(x, path.equals("/") ? "index.html" : path.substring(1));
                else if (get) json(x, 200, read(x, path));
                else json(x, 200, write(x, path, origin, ip));
            } catch (Fail e) {
                json(x, e.status, Map.of("error", e.getMessage(), "confirm", e.confirm));
            } catch (java.nio.file.FileSystemException e) {
                Main.log("读写文件失败：" + e);
                json(x, 503, Map.of("error", "读写服务器文件失败，可能正被占用，请稍后再试"));
            } catch (IOException e) {
                throw e;
            } catch (Exception e) {
                Main.log("请求 " + path + " 出错：" + e);
                json(x, 500, Map.of("error", "面板内部出错，详情见面板窗口"));
            }
        } catch (IOException e) {
            // 浏览器提前断开很常见，不用记
        } catch (RuntimeException e) {
            Main.log("请求出错：" + e);
        }
    }

    /** 只接受设置里列出的访问地址，防止 DNS 重绑定；带 Origin 的请求必须同源。 */
    private String origin(HttpExchange x) {
        String host = x.getRequestHeaders().getFirst("Host"), from = x.getRequestHeaders().getFirst("Origin");
        String origin = "https://" + (host == null ? "" : host.toLowerCase());
        if (!config.origins().contains(origin)) throw new Fail(421, "不允许从这个地址访问，请检查 config.properties 里的 origins");
        if (from != null && !from.equals(origin)) throw new Fail(403, "请求来源不对");
        return origin;
    }

    void limit(String key, int perMinute) {
        long now = System.currentTimeMillis();
        if (rates.size() > 5000) rates.values().removeIf(r -> now - r[0] > 60_000);
        long[] r = rates.compute(key, (k, old) -> old == null || now - old[0] > 60_000 ? new long[] {now, 1} : new long[] {old[0], old[1] + 1});
        if (r[1] > perMinute) throw new Fail(429, "操作太频繁，请稍等一分钟");
    }

    // ---------- 登录 ----------

    /** 登录成功：换一个新会话，不沿用旧的。 */
    void open(HttpExchange x, Login.Identity who, String ip) throws IOException {
        sessions.close(cookie(x, SESSION));
        cookie(x, SESSION, sessions.open(who), "Strict", -1);
        audit(who.name(), who.id(), ip, "登录", "", true);
    }

    void audit(String name, String id, String ip, String action, String detail, boolean ok) throws IOException {
        audit.add(name, id, ip, action, detail, ok);
    }

    // ---------- 查看 ----------

    private Object read(HttpExchange x, String path) throws Exception {
        if (path.equals("/api/login")) return login.info();
        Sessions.Session s = sessions.require(cookie(x, SESSION), false);
        limit("read " + s.who.id(), 400);
        Map<String, String> q = query(x);
        String at = q.getOrDefault("server", "");
        return switch (path) {
            case "/api/me" -> Map.of("name", s.who.name(), "csrf", s.csrf);
            case "/api/status" -> {
                Map<String, Object> m = new HashMap<>(status.get());
                m.put("step", power.step());
                m.put("target", power.target());
                m.put("schedule", schedule.list());
                m.put("launcher", schedule.working());
                Map<String, List<String>> waiting = new HashMap<>();
                for (Layout.Server each : layout.servers()) waiting.put(each.id(), settings.pending(each, started(m, each.id())));
                m.put("pending", Map.of("servers", waiting, "proxy", settings.pending(null, m.get("proxy") instanceof Map<?, ?> p ? (Long) p.get("started") : null)));
                yield m;
            }
            case "/api/ops" -> Map.of("ops", game(at).ops());
            case "/api/whitelist" -> game(at).whitelist();
            case "/api/groups" -> luckPerms.groups();
            case "/api/users" -> luckPerms.users(q.getOrDefault("q", "").strip(), q.getOrDefault("group", ""), number(q, "page", 0), number(q, "size", 50));
            case "/api/users/resolve" -> luckPerms.resolve(List.of(q.getOrDefault("names", "").split(",")));
            case "/api/groups/batch" -> luckPerms.batch();
            case "/api/settings" -> settings.read(layout.server(at));
            case "/api/backups" -> q.containsKey("name") ? settings.compare(q.get("name")) : Map.of("backups", settings.backups(layout.server(at)));
            case "/api/bans" -> Map.of("bans", game(at).bans());
            case "/api/plugins" -> {
                Long started = at.equals(Layout.PROXY) ? status.proxyStarted() : status.started(layout.server(at));
                yield Map.of("plugins", plugins.list(consoles.dir(at), started));
            }
            case "/api/worlds" -> Map.of("worlds", game(at).worlds());
            case "/api/gamerules" -> Map.of("rules", game(at).gamerules(q.getOrDefault("world", "")));
            case "/api/log" -> {
                String from = q.getOrDefault("from", "-1");
                if (!from.matches("-1|\\d{1,18}")) throw Fail.bad("位置不对");
                yield log.read(consoles.dir(at), Long.parseLong(from), q.getOrDefault("id", ""));
            }
            case "/api/consoles" -> Map.of("consoles", consoles.list());
            case "/api/guard" -> guard.read();
            case "/api/guard/players" -> guard.players(q.getOrDefault("q", "").strip());
            case "/api/guard/events" -> guard.events();
            case "/api/audit" -> Map.of("records", audit.recent(500));
            default -> throw new Fail(404, "没有这个接口");
        };
    }

    private static Long started(Map<String, Object> status, String id) {
        for (Object s : (List<?>) status.get("servers")) if (((Map<?, ?>) s).get("id").equals(id)) return (Long) ((Map<?, ?>) s).get("started");
        return null;
    }

    private Game game(Layout.Server s) {
        return games.computeIfAbsent(s.dir(), dir -> new Game(dir, consoles.rcon(s)));
    }

    private Game game(String id) throws IOException {
        return game(layout.server(id));
    }

    private interface Each {
        void run(Game game) throws Exception;
    }

    /** 在一个或全部子服上做同一件事，返回哪些没做成；一个都没成功就抛出第一个原因。 */
    private String each(List<Layout.Server> servers, Each each) throws Exception {
        if (servers.size() == 1) {
            each.run(game(servers.getFirst()));
            return "";
        }
        List<String> bad = new ArrayList<>();
        Fail first = null;
        for (Layout.Server s : servers) try {
            each.run(game(s));
        } catch (Fail e) {
            if (e.confirm) throw e;
            if (first == null) first = e;
            bad.add(s.name() + "：" + e.getMessage());
        }
        if (bad.size() == servers.size()) throw first;
        return bad.isEmpty() ? "" : "这些子服没有处理：" + String.join("；", bad);
    }

    // ---------- 修改 ----------

    private Object write(HttpExchange x, String path, String origin, String ip) throws Exception {
        // 浏览器发出的 POST 一定带 Origin
        if (!origin.equals(x.getRequestHeaders().getFirst("Origin"))) throw new Fail(403, "请求来源不对");
        String type = x.getRequestHeaders().getFirst("Content-Type");
        if (type == null || !type.startsWith("application/json")) throw new Fail(415, "请求格式不对");
        if (path.startsWith("/api/login/")) {
            limit("login " + ip, 30);
            login.submit(this, x, path, body(x), ip);
            return Map.of("ok", true);
        }
        String id = cookie(x, SESSION);
        boolean logout = path.equals("/api/logout");
        Sessions.Session s = sessions.require(id, !logout);
        if (!same(s.csrf, x.getRequestHeaders().getFirst("X-CSRF"))) throw new Fail(403, "页面已过期，请刷新后重试");
        if (logout) {
            sessions.close(id);
            cookie(x, SESSION, "", "Strict", 0);
            audit.add(s.who.name(), s.who.id(), ip, "退出", "", true);
            return Map.of("ok", true);
        }
        if (path.equals("/api/alive")) return Map.of("ok", true);
        limit("write " + s.who.id(), 90);

        JsonObject in = body(x);
        boolean confirmed = in.has("confirm") && in.get("confirm").isJsonPrimitive() && in.get("confirm").getAsBoolean();
        String[] reply = {null};
        // 不写 server 就是默认子服；写 * 是全部子服，只有封禁、OP 和公告支持
        // 权限组接口里的 server 是 LuckPerms 自己的附加条件，不是这个意思
        String at = in.has("server") && !path.startsWith("/api/groups/") ? text(in, "server") : "";
        boolean many = layout.servers().size() > 1, everywhere = at.equals("*") && path.matches("/api/(bans|ops)/(add|remove)|/api/announce"), proxied = at.equals(Layout.PROXY) && path.equals("/api/command");
        // 公告可以勾选发给哪几个子服
        List<Layout.Server> chosen = new ArrayList<>();
        if (path.equals("/api/announce") && in.has("servers")) {
            for (String each : new java.util.LinkedHashSet<>(list(in, "servers"))) chosen.add(layout.server(each));
            if (chosen.isEmpty()) throw Fail.bad("至少选一个服务器");
            everywhere = chosen.size() == layout.servers().size();
        }
        List<Layout.Server> servers = !chosen.isEmpty() ? List.copyOf(chosen) : everywhere ? layout.servers() : proxied ? List.of() : List.of(layout.server(at));
        Layout.Server server = servers.isEmpty() ? null : servers.getFirst();
        // 只有一个子服时，操作记录里不用写是哪个
        String where = !many ? "" : everywhere ? "全部子服：" : proxied ? "" : servers.stream().map(Layout.Server::name).collect(java.util.stream.Collectors.joining("、")) + "：";
        Job job = switch (path) {
            case "/api/ops/add" -> {
                String name = text(in, "name");
                yield new Job("添加 OP", where + name, () -> {
                    reply[0] = each(servers, g -> g.op(name, true, confirmed));
                    return null;
                });
            }
            case "/api/ops/remove" -> {
                String name = text(in, "name");
                yield new Job("移除 OP", where + name, () -> {
                    reply[0] = each(servers, g -> g.op(name, false, confirmed));
                    return null;
                });
            }
            case "/api/players/kick" -> {
                String name = text(in, "name"), why = text(in, "reason");
                yield new Job("踢出玩家", where + name + (why.isBlank() ? "" : "：" + why), () -> {
                    // 在子服里踢人，代理会把他送回大厅；要彻底断开得由代理来踢
                    String kick = consoles.kick();
                    if (many && !kick.isEmpty() && status.proxyUp()) {
                        Game.checkKick(name, why);
                        if (status.players(server).stream().noneMatch(p -> p.name().equals(name))) throw Fail.bad("没有踢出：" + name + " 已经不在线");
                        consoles.proxy(List.of(kick + " " + name + " " + why.strip()));
                    } else {
                        game(server).kick(name, why);
                        if (!server.id().equals(layout.main().id()) && layout.proxy() != null) reply[0] = "已经踢出" + server.name() + "，他会回到" + layout.main().name() + "。更新代理插件 JinkraConsole 后可以直接断开";
                    }
                    return null;
                });
            }
            case "/api/bans/add", "/api/bans/remove" -> {
                boolean add = path.endsWith("add");
                String name = text(in, "name"), why = add ? text(in, "reason") : "";
                yield new Job(add ? "封禁玩家" : "解除封禁", where + name + (why.isBlank() ? "" : "：" + why), () -> {
                    reply[0] = each(servers, g -> g.ban(name, why, add));
                    return null;
                });
            }
            case "/api/announce" -> {
                String text = text(in, "text"), style = text(in, "style");
                yield new Job("发公告", where + text, () -> {
                    each(servers, g -> g.announce(text, style)); // 没人在线的子服不用提
                    return null;
                });
            }
            case "/api/schedule" -> {
                boolean on = text(in, "on").equals("true");
                String from = text(in, "from"), to = text(in, "to");
                yield new Job("定时开放", server.name(), () -> schedule.save(server, on, from, to));
            }
            case "/api/schedule/extend" -> {
                long minutes = number(in, "minutes");
                yield new Job("延长开放", server.name(), () -> {
                    String until = schedule.extend(server, minutes);
                    try {
                        consoles.rcon(server).run("say §e[公告] §f开放时间延长到 §a" + until.substring(5));
                    } catch (Fail e) {
                        // 没开着也没关系，设置已经改好
                    }
                    return server.name() + "：延长到 " + until;
                });
            }
            case "/api/proxy/reload" -> new Job("重载代理配置", "velocity reload", () -> {
                consoles.run(Layout.PROXY, "velocity reload");
                settings.reloaded();
                return null;
            });
            case "/api/whitelist/power" -> {
                boolean on = text(in, "on").equals("true");
                yield new Job("白名单", where + (on ? "打开" : "关闭"), () -> {
                    if (!game(server).whitelist(on, confirmed)) settings.whitelist(server, on);
                    return null;
                });
            }
            case "/api/whitelist/add", "/api/whitelist/remove" -> {
                boolean add = path.endsWith("add");
                List<String> names = list(in, "names");
                yield new Job("白名单", where + (add ? "添加 " : "移除 ") + String.join("、", names), () -> reply[0] = game(server).whitelist(names, add));
            }
            case "/api/groups/add" -> {
                String uuid = text(in, "uuid"), group = text(in, "group");
                long seconds = number(in, "seconds");
                yield new Job("加入权限组", uuid + " → " + group, () -> luckPerms.add(uuid, group, seconds, confirmed));
            }
            case "/api/groups/remove" -> {
                String uuid = text(in, "uuid"), group = text(in, "group"), context = text(in, "server"), world = text(in, "world"), contexts = text(in, "contexts");
                boolean temporary = text(in, "temporary").equals("true");
                yield new Job("移出权限组", uuid + " ← " + group, () -> luckPerms.remove(uuid, group, temporary, context, world, contexts));
            }
            case "/api/groups/batch" -> {
                String action = text(in, "action"), group = text(in, "group");
                long seconds = number(in, "seconds");
                if (!action.matches("add|remove")) throw Fail.bad("没有这个操作");
                List<String> uuids = list(in, "uuids");
                yield new Job("批量修改权限组", action + " " + group + "，" + uuids.size() + " 人", () -> luckPerms.batch(action.equals("add"), group, seconds, uuids, confirmed,
                    (result, ok) -> audit.add(s.who.name(), s.who.id(), ip, "批量修改结果", result, ok)));
            }
            case "/api/groups/primary" -> {
                String uuid = text(in, "uuid"), group = text(in, "group");
                yield new Job("设置主组", uuid + " → " + group, () -> luckPerms.primary(uuid, group));
            }
            case "/api/settings" -> {
                String rev = text(in, "rev");
                if (!in.has("changes") || !in.get("changes").isJsonObject()) throw Fail.bad("缺少 changes");
                JsonObject changes = in.getAsJsonObject("changes");
                yield new Job("修改配置", where + String.join("、", changes.keySet()), () -> {
                    List<String> done = settings.save(server, rev, changes);
                    return (changes.keySet().stream().allMatch(k -> k.startsWith("velocity:")) ? "" : where) + String.join("；", done);
                });
            }
            case "/api/gamerules" -> {
                String world = text(in, "world"), rule = text(in, "rule"), value = text(in, "value");
                yield new Job("修改 gamerule", where + world + " " + rule + " → " + value, () -> where + world + " " + rule + "：" + game(server).gamerule(world, rule, value) + " → " + value);
            }
            case "/api/command" -> {
                limit("command " + s.who.id(), 40);
                String command = text(in, "command");
                yield new Job("控制台命令", (proxied ? "代理" : server.name()) + "：" + Game.forAudit(command), () -> {
                    reply[0] = Game.command(consoles, proxied ? Layout.PROXY : server.id(), command, confirmed);
                    return null;
                });
            }
            case "/api/power" -> {
                String action = text(in, "action");
                yield new Job("开关服", Map.of("stop", "关闭" + server.name(), "restart", "重启" + server.name(), "start", "启动" + server.name(), "restart-proxy", "重启代理").getOrDefault(action, "未知操作"), () -> {
                    power.run(action, server, confirmed, (result, ok) -> audit.add(s.who.name(), s.who.id(), ip, "开关服结果", result, ok));
                    return null;
                });
            }
            case "/api/guard/power" -> {
                boolean on = text(in, "on").equals("true");
                yield new Job("登录防护", on ? "打开" : "关闭", () -> guard.power(on, confirmed));
            }
            case "/api/guard/settings" -> {
                String rev = text(in, "rev");
                if (!in.has("changes") || !in.get("changes").isJsonObject()) throw Fail.bad("缺少 changes");
                JsonObject changes = in.getAsJsonObject("changes");
                yield new Job("修改登录防护", String.join("、", changes.keySet()), () -> guard.save(rev, changes, confirmed));
            }
            case "/api/guard/secret" -> {
                String fresh = text(in, "secret").strip();
                yield new Job("更换机器人密钥", "", () -> {
                    guard.secret(fresh);
                    return null;
                });
            }
            case "/api/guard/act" -> {
                String op = text(in, "op"), name = text(in, "name").strip();
                yield new Job("登录防护", op + " " + name, () -> reply[0] = guard.act(op, name, s.who.name(), confirmed));
            }
            case "/api/password" -> {
                limit("password " + s.who.id(), 10);
                String old = text(in, "old"), fresh = text(in, "password");
                yield new Job("修改密码", "", () -> {
                    login.password(old, fresh);
                    sessions.closeAll();
                    return null;
                });
            }
            default -> throw new Fail(404, "没有这个接口");
        };
        try {
            String detail = job.action.run();
            audit.add(s.who.name(), s.who.id(), ip, job.name, detail == null ? job.request : detail, true);
        } catch (Exception e) {
            if (!(e instanceof Fail f && f.confirm))
                audit.add(s.who.name(), s.who.id(), ip, job.name, clip(job.request) + "（失败：" + (e instanceof Fail ? e.getMessage() : "内部错误") + "）", false);
            throw e;
        }
        return Map.of("ok", true, "reply", reply[0] == null ? "" : reply[0]);
    }

    private static JsonObject body(HttpExchange x) throws IOException {
        byte[] raw = x.getRequestBody().readNBytes(MAX_BODY + 1);
        if (raw.length > MAX_BODY) throw new Fail(413, "内容太大");
        try {
            return JsonParser.parseString(new String(raw, StandardCharsets.UTF_8)).getAsJsonObject();
        } catch (RuntimeException e) {
            throw Fail.bad("请求格式不对");
        }
    }

    private static String clip(String s) {
        return s.length() > 300 ? s.substring(0, 300) + "…" : s;
    }

    static String text(JsonObject in, String key) {
        if (!in.has(key) || !in.get(key).isJsonPrimitive()) throw Fail.bad("缺少 " + key);
        return in.get(key).getAsString();
    }

    private static List<String> list(JsonObject in, String key) {
        if (!in.has(key) || !in.get(key).isJsonArray()) throw Fail.bad("缺少 " + key);
        List<String> list = new ArrayList<>();
        for (JsonElement e : in.getAsJsonArray(key)) list.add(e.isJsonPrimitive() ? e.getAsString() : "");
        return list;
    }

    private static int number(Map<String, String> q, String key, int fallback) {
        String s = q.getOrDefault(key, "");
        if (!s.matches("\\d{0,8}")) throw Fail.bad(key + " 要填整数");
        return s.isEmpty() ? fallback : Integer.parseInt(s);
    }

    private static long number(JsonObject in, String key) {
        String s = text(in, key);
        if (!s.matches("\\d{1,12}")) throw Fail.bad(key + " 要填整数");
        return Long.parseLong(s);
    }

    // ---------- HTTP 工具 ----------

    static boolean same(String a, String b) {
        return b != null && MessageDigest.isEqual(a.getBytes(StandardCharsets.UTF_8), b.getBytes(StandardCharsets.UTF_8));
    }

    static Map<String, String> query(HttpExchange x) {
        Map<String, String> m = new HashMap<>();
        String q = x.getRequestURI().getRawQuery();
        if (q != null) for (String part : q.split("&")) {
            int i = part.indexOf('=');
            try {
                if (i > 0) m.putIfAbsent(java.net.URLDecoder.decode(part.substring(0, i), StandardCharsets.UTF_8),
                    java.net.URLDecoder.decode(part.substring(i + 1), StandardCharsets.UTF_8));
            } catch (IllegalArgumentException e) {
                throw Fail.bad("网址格式不对");
            }
        }
        return m;
    }

    static String cookie(HttpExchange x, String name) {
        for (String header : x.getRequestHeaders().getOrDefault("Cookie", List.of()))
            for (String part : header.split(";\\s*")) if (part.startsWith(name + "=")) return part.substring(name.length() + 1);
        return null;
    }

    static void cookie(HttpExchange x, String name, String value, String sameSite, int seconds) {
        x.getResponseHeaders().add("Set-Cookie", name + "=" + value + "; Path=/; Secure; HttpOnly; SameSite=" + sameSite + (seconds < 0 ? "" : "; Max-Age=" + seconds));
    }

    private void file(HttpExchange x, String name) throws IOException {
        byte[] b = files.get(name);
        if (b == null) throw new Fail(404, "没有这个页面");
        send(x, 200, TYPES.get(name.substring(name.lastIndexOf('.') + 1)), b);
    }

    static void redirect(HttpExchange x, String to) throws IOException {
        x.getResponseHeaders().set("Location", to);
        x.sendResponseHeaders(302, -1);
    }

    private static void json(HttpExchange x, int status, Object body) throws IOException {
        send(x, status, "application/json; charset=utf-8", new Gson().toJson(body).getBytes(StandardCharsets.UTF_8));
    }

    private static void send(HttpExchange x, int status, String type, byte[] body) throws IOException {
        x.getResponseHeaders().set("Content-Type", type);
        x.sendResponseHeaders(status, body.length);
        x.getResponseBody().write(body);
    }
}
