package cn.slatt.console;

import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import java.io.IOException;
import java.nio.file.Files;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.Callable;
import java.util.function.BiConsumer;
import java.util.function.Predicate;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * 权限组。读取直接查数据库；修改一律通过 lp 命令，由 LuckPerms 自己写库并同步到代理。
 * LuckPerms 的命令是异步的，RCON 拿不到结果，所以改完再查库确认。
 */
final class LuckPerms {
    static final Pattern GROUP = Pattern.compile("[a-z0-9_.-]{1,36}"), UUID = Pattern.compile("[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}");
    private static final Pattern CONTEXT = Pattern.compile("[A-Za-z0-9_:./-]{1,64}");
    static final int MAX = 1000;
    private static final int CHUNK = 20;
    private final Config config;
    private final Layout layout;
    private final Consoles consoles;
    private volatile String prefix = "luckperms_";
    /** 批量修改的进度，同一时间只有一个。 */
    private volatile Map<String, Object> batch = Map.of("running", false);

    record Node(String group, boolean value, String server, String world, long expiry, String contexts) {}

    LuckPerms(Config config, Layout layout, Consoles consoles) {
        this.config = config;
        this.layout = layout;
        this.consoles = consoles;
    }

    private Layout.Server host() {
        try {
            Layout.Server s = layout.permissions();
            if (s != null) return s;
        } catch (IOException e) {
            throw new java.io.UncheckedIOException(e);
        }
        throw new Fail(503, "子服都没有装 LuckPerms，这个页面用不了");
    }

    private String setting(String key, String fallback) {
        try {
            String v = Layout.yaml(Files.readString(host().dir().resolve("plugins/LuckPerms/config.yml")), key);
            return v.isEmpty() ? fallback : v;
        } catch (IOException e) {
            return fallback;
        }
    }

    private void lp(String command) {
        consoles.rcon(host()).run(command);
    }

    private interface Query<T> {
        T run(Connection c) throws SQLException;
    }

    private <T> T query(Query<T> q) {
        String url = config.dbUrl(), user = config.dbUser(), password = "", table = setting("table-prefix", "luckperms_");
        if (!table.matches("\\w*")) throw new Fail(503, "LuckPerms 的 table-prefix 不对");
        prefix = table;
        if (url.isEmpty()) try {
            host();
            Layout.Database d = layout.database();
            if (!d.type().equals("postgresql")) throw new Fail(503, "LuckPerms 现在用的是 " + d.type() + "，网页只能读 PostgreSQL。可以在控制台页面用 lp 命令管理");
            url = "jdbc:postgresql://" + d.host() + ":" + d.port() + "/" + d.name() + "?connectTimeout=5&socketTimeout=10";
            user = d.user();
            password = d.password();
        } catch (IOException e) {
            throw new Fail(503, "读不了 LuckPerms 的配置");
        }
        try (Connection c = DriverManager.getConnection(url, user, password)) {
            return q.run(c);
        } catch (SQLException e) {
            // 异常文字里可能带连接信息，只记类型
            Main.log("读取权限数据库失败：" + "SQLState " + e.getSQLState());
            throw new Fail(503, "读不到权限数据库，它可能没有运行");
        }
    }

    Map<String, Object> groups() {
        return query(c -> {
            Map<String, Map<String, Object>> groups = new LinkedHashMap<>();
            try (PreparedStatement p = c.prepareStatement("select name from " + prefix + "groups order by name"); ResultSet r = p.executeQuery()) {
                while (r.next()) {
                    Map<String, Object> g = new LinkedHashMap<>();
                    g.put("name", r.getString(1));
                    g.put("label", r.getString(1));
                    g.put("weight", 0);
                    g.put("members", 0);
                    g.put("admin", false);
                    g.put("colors", List.of());
                    groups.put(r.getString(1), g);
                }
            }
            try (PreparedStatement p = c.prepareStatement("select name, permission from " + prefix + "group_permissions where value = ? and (expiry = 0 or expiry > ?)")) {
                p.setBoolean(1, true);
                p.setLong(2, now());
                Map<String, Integer> top = new HashMap<>();
                try (ResultSet r = p.executeQuery()) {
                    while (r.next()) {
                        Map<String, Object> g = groups.get(r.getString(1));
                        String node = r.getString(2);
                        if (g == null) continue;
                        if (node.startsWith("displayname.")) g.put("label", node.substring(12).replaceAll("\\\\(.)", "$1").replaceAll("[&§][0-9A-Fa-fK-Ok-oRr]", ""));
                        else if (node.matches("weight\\.-?\\d{1,9}")) g.put("weight", Math.max((int) g.get("weight"), Integer.parseInt(node.substring(7))));
                        else if (node.matches("(?s)prefix\\.-?\\d{1,9}\\..*")) {
                            int dot = node.indexOf('.', 7), at = Integer.parseInt(node.substring(7, dot));
                            if (at >= top.getOrDefault(r.getString(1), Integer.MIN_VALUE)) {
                                top.put(r.getString(1), at);
                                g.put("colors", colors(node.substring(dot + 1)));
                            }
                        }
                        else if (full(node)) g.put("admin", true);
                    }
                }
            }
            try (PreparedStatement p = c.prepareStatement("select permission, count(distinct uuid) from " + prefix
                + "user_permissions where permission like 'group.%' and value = ? and (expiry = 0 or expiry > ?) group by permission")) {
                p.setBoolean(1, true);
                p.setLong(2, now());
                try (ResultSet r = p.executeQuery()) {
                    while (r.next()) {
                        Map<String, Object> g = groups.get(r.getString(1).substring(6));
                        if (g != null) g.put("members", r.getInt(2));
                    }
                }
            }
            int total = count(c, "", "");
            if (groups.containsKey("default")) groups.get("default").put("members", count(c, "", "default"));
            List<Map<String, Object>> list = new ArrayList<>(groups.values());
            list.sort((a, b) -> Integer.compare((int) b.get("weight"), (int) a.get("weight")));
            return Map.of("groups", list, "total", total, "primaryStored", setting("primary-group-calculation", "parents-by-weight").equals("stored"));
        });
    }

    // 称号里文字用到的颜色，按出现顺序；分隔符号的颜色不算
    static List<String> colors(String prefix) {
        List<String> list = new ArrayList<>();
        String now = null;
        for (int i = 0; i < prefix.length(); i++) {
            char c = prefix.charAt(i);
            if ((c == '&' || c == '§') && i + 1 < prefix.length()) {
                if (prefix.startsWith("#", i + 1) && i + 8 <= prefix.length() && prefix.substring(i + 2, i + 8).matches("[0-9A-Fa-f]{6}")) {
                    now = prefix.substring(i + 1, i + 8).toLowerCase(Locale.ROOT);
                    i += 7;
                    continue;
                }
                int k = "0123456789abcdef".indexOf(Character.toLowerCase(prefix.charAt(i + 1)));
                if (k >= 0) now = LEGACY[k];
                if (k >= 0 || "klmnorKLMNOR".indexOf(prefix.charAt(i + 1)) >= 0) {
                    i++;
                    continue;
                }
            }
            if (now != null && Character.isLetterOrDigit(c) && !list.contains(now)) list.add(now);
        }
        return list;
    }

    private static final String[] LEGACY = {"#000000", "#0000aa", "#00aa00", "#00aaaa", "#aa0000", "#aa00aa", "#ffaa00", "#aaaaaa",
        "#555555", "#5555ff", "#55ff55", "#55ffff", "#ff5555", "#ff55ff", "#ffff55", "#ffffff"};

    private static boolean full(String node) {
        return node.equals("*") || node.equals("'*'") || node.equals("luckperms.*") || node.equals("minecraft.command.op");
    }

    /** 名单筛选条件。group 为 default 时指没有其他权限组的玩家。 */
    private PreparedStatement filter(Connection c, String select, String search, String group, String tail) throws SQLException {
        String active = "select 1 from " + prefix + "user_permissions n where n.uuid = p.uuid and n.value = ? and (n.expiry = 0 or n.expiry > ?) and n.permission ";
        String sql = "select " + select + " from " + prefix + "players p where (lower(username) like ? escape '!' or uuid = ?)"
            + (group.isEmpty() ? "" : group.equals("default") ? " and not exists (" + active + "like 'group.%' and n.permission <> ?)" : " and exists (" + active + "= ?)") + tail;
        PreparedStatement p = c.prepareStatement(sql);
        p.setString(1, "%" + search.toLowerCase().replace("!", "!!").replace("%", "!%").replace("_", "!_") + "%");
        p.setString(2, search.toLowerCase());
        if (!group.isEmpty()) {
            p.setBoolean(3, true);
            p.setLong(4, now());
            p.setString(5, "group." + group);
        }
        return p;
    }

    private int count(Connection c, String search, String group) throws SQLException {
        try (PreparedStatement p = filter(c, "count(*)", search, group, ""); ResultSet r = p.executeQuery()) {
            r.next();
            return r.getInt(1);
        }
    }

    Map<String, Object> users(String search, String group, int page, int size) {
        if (search.length() > 40 || search.chars().anyMatch(Character::isISOControl)) throw Fail.bad("搜索内容不对");
        if (!group.isEmpty() && !GROUP.matcher(group).matches()) throw Fail.bad("组名不对");
        if (size < 1 || size > MAX || page < 0 || page > 1_000_000) throw Fail.bad("页码不对");
        return query(c -> {
            try (PreparedStatement p = filter(c, "uuid, username, primary_group", search, group, " order by username, uuid limit " + size + " offset " + (long) page * size)) {
                return Map.of("users", List.copyOf(users(c, p).values()), "total", count(c, search, group));
            }
        });
    }

    /** 按名字找玩家，返回找到的和没找到的。 */
    Map<String, Object> resolve(List<String> wanted) {
        List<String> names = wanted.stream().map(n -> n.strip().toLowerCase()).filter(n -> !n.isEmpty()).distinct().toList();
        if (names.isEmpty() || names.size() > MAX || names.stream().anyMatch(n -> n.length() > 40)) throw Fail.bad("名单为空、超过 " + MAX + " 人，或名字太长");
        return query(c -> {
            List<Map<String, Object>> found = List.copyOf(select(c, "lower(username)", names).values());
            Set<Object> known = new HashSet<>();
            for (Map<String, Object> u : found) known.add(u.get("key"));
            return Map.of("users", found, "missing", names.stream().filter(n -> !known.contains(n)).toList());
        });
    }

    private Map<String, Map<String, Object>> load(List<String> uuids) {
        return query(c -> select(c, "uuid", uuids));
    }

    private Map<String, Map<String, Object>> select(Connection c, String column, List<String> values) throws SQLException {
        try (PreparedStatement p = c.prepareStatement("select uuid, username, primary_group from " + prefix + "players where " + column + " in (" + marks(values) + ") order by username")) {
            for (int i = 0; i < values.size(); i++) p.setString(i + 1, values.get(i));
            return users(c, p);
        }
    }

    private static String marks(List<String> values) {
        return String.join(",", Collections.nCopies(values.size(), "?"));
    }

    private Map<String, Map<String, Object>> users(Connection c, PreparedStatement players) throws SQLException {
        Map<String, Map<String, Object>> all = new LinkedHashMap<>();
        Map<String, String> names = names();
        try (ResultSet r = players.executeQuery()) {
            while (r.next()) {
                Map<String, Object> m = new LinkedHashMap<>();
                m.put("uuid", r.getString(1));
                m.put("key", r.getString(2) == null ? "" : r.getString(2).toLowerCase());
                m.put("name", names.getOrDefault(r.getString(1), r.getString(2)));
                m.put("primary", r.getString(3));
                m.put("groups", new ArrayList<Node>());
                all.put(r.getString(1), m);
            }
        }
        if (all.isEmpty()) return all;
        List<String> uuids = List.copyOf(all.keySet());
        try (PreparedStatement p = c.prepareStatement("select uuid, permission, value, server, world, expiry, contexts from " + prefix
            + "user_permissions where permission like 'group.%' and (expiry = 0 or expiry > ?) and uuid in (" + marks(uuids) + ") order by permission")) {
            p.setLong(1, now());
            for (int i = 0; i < uuids.size(); i++) p.setString(i + 2, uuids.get(i));
            try (ResultSet r = p.executeQuery()) {
                while (r.next()) nodes(all.get(r.getString(1))).add(new Node(r.getString(2).substring(6), r.getBoolean(3), r.getString(4), r.getString(5), r.getLong(6), r.getString(7)));
            }
        }
        return all;
    }

    /** 数据库里的名字是小写，用服务器的缓存补回大小写。 */
    private Map<String, String> names() {
        Map<String, String> m = new HashMap<>();
        try {
            JsonParser.parseString(Files.readString(host().dir().resolve("usercache.json"))).getAsJsonArray().forEach(e -> {
                JsonObject o = e.getAsJsonObject();
                m.put(o.get("uuid").getAsString(), o.get("name").getAsString());
            });
        } catch (IOException | RuntimeException ignored) {
        }
        return m;
    }

    private Map<String, Object> user(String uuid) {
        if (!UUID.matcher(uuid).matches()) throw Fail.bad("玩家编号不对");
        Map<String, Object> u = load(List.of(uuid)).get(uuid);
        if (u == null) throw new Fail(404, "没有这个玩家的记录，要先进过一次服务器");
        return u;
    }

    private Map<String, Object> group(String name) {
        if (!GROUP.matcher(name).matches()) throw Fail.bad("组名不对");
        @SuppressWarnings("unchecked") List<Map<String, Object>> all = (List<Map<String, Object>>) groups().get("groups");
        return all.stream().filter(g -> g.get("name").equals(name)).findFirst().orElseThrow(() -> new Fail(404, "没有这个权限组：" + name));
    }

    @SuppressWarnings("unchecked")
    private static List<Node> nodes(Map<String, Object> user) {
        return (List<Node>) user.get("groups");
    }

    /** seconds 为 0 表示永久。返回写进操作记录的说明。 */
    String add(String uuid, String group, long seconds, boolean confirmed) {
        Map<String, Object> user = user(uuid), g = group(group);
        if (seconds != 0 && (seconds < 60 || seconds > 3650L * 86400)) throw Fail.bad("期限要在 1 分钟到 10 年之间");
        if (nodes(user).stream().anyMatch(n -> plain(n, group) && (n.expiry > 0) == (seconds > 0)))
            throw Fail.bad(user.get("name") + " 已经在这个组里" + (seconds > 0 ? "（限时），想改期限请先移除" : ""));
        String label = user.get("name") + " → " + g.get("label") + (seconds > 0 ? "（限时 " + duration(seconds) + "）" : "");
        if ((boolean) g.get("admin") && !confirmed) throw Fail.confirm("“" + g.get("label") + "”拥有管理权限。确定把 " + user.get("name") + " 加进去吗？");
        apply(addCommand(uuid, group, seconds),
            () -> nodes(user(uuid)).stream().anyMatch(n -> plain(n, group) && (n.expiry > 0) == (seconds > 0)));
        return label;
    }

    private static String addCommand(String uuid, String group, long seconds) {
        return "lp user " + uuid + " parent " + (seconds > 0 ? "addtemp " + group + " " + seconds + "s" : "add " + group);
    }

    String remove(String uuid, String group, boolean temporary, String server, String world, String contexts) {
        Map<String, Object> user = user(uuid);
        if (!GROUP.matcher(group).matches()) throw Fail.bad("组名不对");
        Predicate<Node> same = n -> n.group.equals(group) && (n.expiry > 0) == temporary
            && n.server.equals(server) && n.world.equals(world) && n.contexts.equals(contexts);
        // 上下文只取数据库里真实存在的，再检查一遍字符，不直接使用请求里的文字
        Node node = nodes(user).stream().filter(same).findFirst().orElseThrow(() -> new Fail(404, "玩家已经不在这个组里，请刷新"));
        // LuckPerms 不允许移出主组，要先把主组切回默认组
        boolean primary = !temporary && group.equals(user.get("primary"));
        if (primary && group.equals("default")) throw Fail.bad("default 是默认组，不能移出。先把别的组设为主组");
        String where = where(node);
        if (primary) apply("lp user " + uuid + " parent switchprimarygroup default", () -> "default".equals(user(uuid).get("primary")));
        apply(removeCommand(uuid, node), () -> nodes(user(uuid)).stream().noneMatch(same));
        return user.get("name") + " 移出 " + group + (temporary ? "（限时）" : "") + where + (primary ? "，主组改回 default" : "");
    }

    private static String removeCommand(String uuid, Node n) {
        return "lp user " + uuid + " parent " + (n.expiry > 0 ? "removetemp " : "remove ") + n.group + where(n);
    }

    private static String where(Node node) {
        StringBuilder where = new StringBuilder();
        if (!node.server.equals("global")) where.append(context("server", node.server));
        if (!node.world.equals("global")) where.append(context("world", node.world));
        if (!node.contexts.equals("{}")) JsonParser.parseString(node.contexts).getAsJsonObject().asMap().forEach((k, v) -> {
            if (v.isJsonArray()) v.getAsJsonArray().forEach(x -> where.append(context(k, x.getAsString())));
            else where.append(context(k, v.getAsString()));
        });
        return where.toString();
    }

    private static String context(String key, String value) {
        if (!CONTEXT.matcher(key).matches() || !CONTEXT.matcher(value).matches()) throw Fail.bad("这一条带有特殊的生效条件，请在控制台用 lp 命令处理");
        return " " + key + "=" + value;
    }

    String primary(String uuid, String group) {
        Map<String, Object> user = user(uuid);
        group(group);
        if (!group.equals("default") && nodes(user).stream().noneMatch(n -> n.group.equals(group) && n.value)) throw Fail.bad("要先把玩家加进这个组");
        if (group.equals(user.get("primary"))) throw Fail.bad("已经是主组了");
        apply("lp user " + uuid + " parent switchprimarygroup " + group, () -> group.equals(user(uuid).get("primary")));
        return user.get("name") + " 主组：" + user.get("primary") + " → " + group;
    }

    // ---------- 批量 ----------

    Map<String, Object> batch() {
        return batch;
    }

    /** 批量加入或移出，在后台分批执行。done 收到写进操作记录的结果。 */
    synchronized String batch(boolean add, String group, long seconds, List<String> uuids, boolean confirmed, BiConsumer<String, Boolean> done) {
        if ((boolean) batch.get("running")) throw new Fail(409, "上一次批量修改还没做完，请稍等");
        List<String> all = uuids.stream().distinct().toList();
        if (all.isEmpty() || all.size() > MAX) throw Fail.bad("一次要选 1 到 " + MAX + " 位玩家");
        if (!all.stream().allMatch(u -> UUID.matcher(u).matches())) throw Fail.bad("玩家编号不对");
        if (group.equals("default")) throw Fail.bad("default 是默认组，不用加入也不能移出");
        if (seconds != 0 && (!add || seconds < 60 || seconds > 3650L * 86400)) throw Fail.bad("期限要在 1 分钟到 10 年之间");
        Map<String, Object> g = group(group);
        if (add && (boolean) g.get("admin") && !confirmed) throw Fail.confirm("“" + g.get("label") + "”拥有管理权限。确定把 " + all.size() + " 位玩家都加进去吗？");
        String title = (add ? "加入" : "移出") + "“" + g.get("label") + "”" + (seconds > 0 ? "（限时 " + duration(seconds) + "）" : "");
        batch = progress(title, true, all.size(), 0, 0, 0, List.of(), "");
        Thread.ofPlatform().daemon().name("batch").start(() -> batch(title, add, group, seconds, all, done));
        return title + "，" + all.size() + " 人，开始";
    }

    private static Map<String, Object> progress(String title, boolean running, int total, int done, int changed, int skipped, List<String> failed, String error) {
        return Map.of("title", title, "running", running, "total", total, "done", done, "changed", changed, "skipped", skipped, "failed", List.copyOf(failed), "error", error);
    }

    private void batch(String title, boolean add, String group, long seconds, List<String> all, BiConsumer<String, Boolean> finish) {
        int done = 0, skipped = 0;
        List<String> changed = new ArrayList<>(), failed = new ArrayList<>();
        String error = "";
        try {
            for (; done < all.size(); done = Math.min(all.size(), done + CHUNK)) {
                List<String> part = all.subList(done, Math.min(all.size(), done + CHUNK));
                Map<String, Map<String, Object>> users = load(part), todo = new LinkedHashMap<>();
                for (String id : part) {
                    Map<String, Object> u = users.get(id);
                    if (u == null) failed.add(id);
                    else if (in(u, group, add, seconds) == add) skipped++;
                    else todo.put(id, u);
                }
                Set<String> left = new HashSet<>();
                if (add) {
                    for (String id : todo.keySet()) lp(addCommand(id, group, seconds));
                    left.addAll(unfinished(todo.keySet(), u -> in(u, group, true, seconds)));
                } else {
                    // LuckPerms 不允许移出主组，要先切回默认组；它的命令是异步的，等切完再移出
                    List<String> primary = todo.keySet().stream().filter(id -> group.equals(todo.get(id).get("primary"))).toList();
                    for (String id : primary) lp("lp user " + id + " parent switchprimarygroup default");
                    unfinished(primary, u -> "default".equals(u.get("primary")));
                    for (String id : todo.keySet()) for (Node n : nodes(todo.get(id))) if (n.group.equals(group) && n.value) try {
                        lp(removeCommand(id, n));
                    } catch (Fail e) {
                        if (e.status == 503) throw e;
                        left.add(id); // 附加条件里有特殊字符，留给人工处理
                    }
                    left.addAll(unfinished(todo.keySet().stream().filter(id -> !left.contains(id)).toList(), u -> !in(u, group, false, 0)));
                }
                todo.forEach((id, u) -> (left.contains(id) ? failed : changed).add((String) u.get("name")));
                batch = progress(title, true, all.size(), done + part.size(), changed.size(), skipped, failed, "");
            }
        } catch (Fail e) {
            error = e.getMessage();
        } catch (RuntimeException | InterruptedException e) {
            Main.log("批量修改权限组出错：" + e);
            error = "内部错误，请看面板窗口";
        }
        done = Math.min(all.size(), done);
        try {
            finish.accept(title + "：成功 " + changed.size() + " 人" + (skipped > 0 ? "，无需修改 " + skipped + " 人" : "") + (failed.isEmpty() ? "" : "，失败 " + failed.size() + " 人（" + some(failed) + "）")
                + (error.isEmpty() ? "" : "，处理到 " + done + "/" + all.size() + " 时中断：" + error) + (changed.isEmpty() ? "" : "。名单：" + some(changed)), failed.isEmpty() && error.isEmpty());
        } finally {
            batch = progress(title, false, all.size(), done, changed.size(), skipped, failed, error);
        }
    }

    private static String some(List<String> names) {
        return String.join("、", names.subList(0, Math.min(60, names.size()))) + (names.size() > 60 ? " 等 " + names.size() + " 人" : "");
    }

    /** exact 时要求正好是这一种（永久或限时）的全局归属，否则只要有任何一条就算在组里。 */
    private static boolean in(Map<String, Object> user, String group, boolean exact, long seconds) {
        return nodes(user).stream().anyMatch(n -> exact ? plain(n, group) && (n.expiry > 0) == (seconds > 0) : n.group.equals(group) && n.value);
    }

    /** 等这些玩家都满足条件，最多 10 秒，返回仍不满足的。 */
    private Set<String> unfinished(Collection<String> uuids, Predicate<Map<String, Object>> ok) throws InterruptedException {
        Set<String> left = new LinkedHashSet<>(uuids);
        for (int i = 0; i < 50 && !left.isEmpty(); i++) {
            Thread.sleep(i == 0 ? 50 : 200);
            load(List.copyOf(left)).forEach((id, u) -> {
                if (ok.test(u)) left.remove(id);
            });
        }
        return left;
    }

    private void apply(String command, Callable<Boolean> done) {
        lp(command);
        try {
            for (int i = 0; i < 25; i++) {
                Thread.sleep(200);
                if (done.call()) return;
            }
        } catch (Fail e) {
            throw e;
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
        throw new Fail(502, "命令已发送，但 5 秒内没有看到变化，请看控制台日志确认");
    }

    private static boolean plain(Node n, String group) {
        return n.group.equals(group) && n.value && n.server.equals("global") && n.world.equals("global") && n.contexts.equals("{}");
    }

    private static long now() {
        return System.currentTimeMillis() / 1000;
    }

    private static String duration(long seconds) {
        if (seconds % 86400 == 0) return seconds / 86400 + " 天";
        if (seconds % 3600 == 0) return seconds / 3600 + " 小时";
        return seconds / 60 + " 分钟";
    }
}
