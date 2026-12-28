package cn.slatt.console;

import com.google.gson.JsonArray;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import com.sun.net.httpserver.HttpServer;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.cert.X509Certificate;
import java.sql.Connection;
import java.sql.DriverManager;
import java.util.List;
import java.util.concurrent.atomic.AtomicInteger;
import javax.net.ssl.SSLContext;
import javax.net.ssl.SSLEngine;
import javax.net.ssl.TrustManager;
import javax.net.ssl.X509ExtendedTrustManager;

/** 面板测试。网站用假的，子服用 testserver 里真实运行的 Leaf。用法见 test.ps1。 */
public final class SelfTest {
    private static final String STEVE = "11111111-1111-3111-8111-111111111111", GHOST = "99999999-9999-3999-8999-999999999999";
    private static final AtomicInteger passed = new AtomicInteger(), failed = new AtomicInteger();
    /** 假网站的状态：staff、revoked、down、not_staff、lying（返回 200 但不是站务）。 */
    private static volatile String site = "staff";
    private static volatile String challenge = "", redirect = "", code = "";
    private static String ORIGIN;
    private static HttpClient http;

    private record Reply(int status, String text, HttpResponse<String> raw) {
        JsonObject json() {
            return JsonParser.parseString(text).getAsJsonObject();
        }

        String error() {
            return json().has("error") ? json().get("error").getAsString() : "";
        }
    }

    /** 假网站最近收到的资源状态。 */
    private static volatile JsonObject report;

    private static final class User {
        String session, csrf;
    }

    public static void main(String[] args) throws Exception {
        System.setProperty("sun.net.httpserver.maxReqTime", "30");
        Thread.setDefaultUncaughtExceptionHandler((t, e) -> {
            e.printStackTrace();
            System.exit(1);
        });
        Path root = Path.of(args[0]), home = Files.createDirectories(root.resolve("console-" + args[1]));
        // 两部分互不依赖，可以同时跑
        boolean features = args[1].equals("features");
        boolean restart = args[1].equals("restart");
        int port = features ? 18768 : restart ? 18767 : 18769;
        ORIGIN = "https://localhost:" + port;
        HttpServer fake = fakeSite();
        String db = "jdbc:sqlite:" + root.resolve("servers/lobby/plugins/LuckPerms/luckperms-sqlite.db") + "?busy_timeout=4000";
        if (features) seed(db);
        Config config = new Config(home, "127.0.0.1", port, List.of(ORIGIN), "http://127.0.0.1:" + fake.getAddress().getPort(), "", db, "", features);
        SSLContext trust = SSLContext.getInstance("TLS");
        trust.init(null, new TrustManager[] {new TrustAll()}, null);
        http = HttpClient.newBuilder().sslContext(trust).build();
        Path props = root.resolve("servers/lobby/server.properties"), toml = root.resolve("velocity.toml");
        byte[] savedProps = Files.readAllBytes(props), savedToml = Files.readAllBytes(toml);
        try {
            if (features) try (Web w = new Web(config, Main.tls(home.resolve("data"), config.origins()), Sessions.Limits.NORMAL)) {
                w.report(Main.keys(home.resolve("data")));
                User u = signIn();
                operations(u, root, props);
                logout(u);
            }
            else if (restart) try (Web w = new Web(config, Main.tls(home.resolve("data"), config.origins()), Sessions.Limits.NORMAL)) {
                // 写操作每分钟限 90 次，所以封禁、公告和插件也放在这一部分
                User u = signIn();
                players(u, root);
                plugins(u, root);
                restarts(u);
            }
            else {
                layouts();
                schedules();
                entrances();
                try (Web w = new Web(config, Main.tls(home.resolve("data"), config.origins()), Sessions.Limits.NORMAL)) {
                    login();
                    gate(signIn());
                }
                try (Web w = new Web(config, Main.tls(home.resolve("data"), config.origins()), new Sessions.Limits(4000, 9000, 600, 2500))) {
                    expiry();
                }
            }
        } finally {
            if (features || restart) {
                Files.write(props, savedProps);
                Files.write(toml, savedToml);
            }
        }
        System.out.println("\n通过 " + passed + "，失败 " + failed);
        System.exit(failed.get() == 0 ? 0 : 1);
    }

    // ---------- 自动识别目录 ----------

    private static void layouts() throws Exception {
        Path root = Files.createTempDirectory("slatt-layout");
        try {
            Layout l = new Layout(root, "");
            check("空目录：没有子服也没有代理", l.servers().isEmpty() && l.proxy() == null && l.missing().isEmpty() && l.database() == null);
            game(root, "server-port=25570");
            check("单个服：开服目录本身就是子服", l.main().id().equals("server") && l.main().name().equals("服务器") && l.main().port() == 25570 && l.main().problem().isEmpty());
            Files.delete(root.resolve("server.properties"));
            game(root.resolve("zeta"), "server-port=25571");
            game(root.resolve("servers/生存 2"), "");
            check("没有代理的多个服都能找到，没写端口按 25565", ids(l).equals(List.of("生存 2", "zeta")) && l.main().port() == 25565);

            Path proxy = Files.createDirectories(root.resolve("velocity"));
            Files.writeString(proxy.resolve("velocity.toml"), "bind = \"0.0.0.0:25577\"\n[forced-hosts]\n\"a.example\" = [\"zeta\"]\n[servers] # 说明\r\n# old = \"127.0.0.1:1\"\r\n  survival = \"127.0.0.1:25580\"\r\n\"zeta\" = \"localhost:25571\"\r\nfar = \"10.0.0.8:25565\"\r\ngone = \"127.0.0.1:25999\"\r\nnear = '127.0.0.1:25582'\r\ntry = [\r\n  \"zeta\",\r\n  \"survival\"\r\n]\r\n[advanced]\r\nx = \"127.0.0.1:3\"\r\n");
            game(root.resolve("servers/abc"), "server-port=25580");
            game(root.resolve("servers/near"), "server-port=25583");
            game(root.resolve("servers/copy"), "server-port=25580");
            check("代理在下一级目录，端口读得到", proxy.equals(l.proxy()) && l.proxyPort() == 25577);
            check("默认子服取 try 的第一个，其余按代理里的顺序，没登记的排最后：" + ids(l), ids(l).equals(List.of("zeta", "survival", "near", "copy", "生存 2")));
            check("文件夹不同名时按端口找到", l.server("survival").dir().endsWith("abc") && l.server("survival").name().equals("生存服") && l.server("survival").joined());
            check("端口和代理里写的不一样会说明", l.server("near").problem().contains("25582") && !l.server("near").blocked());
            check("端口重复会说明，并且不当作在运行", l.server("copy").blocked() && l.server("copy").problem().contains("生存服"));
            check("没登记到代理的会说明", l.server("生存 2").problem().contains("velocity.toml") && !l.server("生存 2").joined());
            check("别的机器上的、找不到文件夹的单独列出：" + l.missing(), l.missing().equals(List.of("far", "gone")));
            game(root.resolve("servers/Lobby"), "server-port=25590");
            check("名叫 lobby 的总是大厅，不管 try 怎么写：" + ids(l), l.main().id().equals("Lobby") && l.main().name().equals("大厅"));
            Files.delete(root.resolve("servers/Lobby/server.properties"));
            check("可以在设置里指定默认子服", new Layout(root, "survival").main().id().equals("survival"));
            for (String bad : List.of("..", "../..", "abc/..", "nope")) try {
                l.server(bad);
                check("没有的子服被拒：" + bad, false);
            } catch (Fail e) {
                check("没有的子服被拒：" + bad, e.status == 400);
            }
            Path lp = Files.createDirectories(l.server("survival").dir().resolve("plugins/LuckPerms")).resolve("config.yml");
            Files.writeString(lp, "server: global\nstorage-method: PostgreSQL\ndata:\n  address: 'db.example:5433'\n  database: mc\n  username: \"u\"\n  password: 'a b#c'\n  pool-settings: 1\nredis:\n  password: other\n");
            Layout.Database d = l.database();
            check("数据库从 LuckPerms 的配置里认出来", d.type().equals("postgresql") && d.host().equals("db.example") && d.port() == 5433 && d.name().equals("mc") && d.user().equals("u") && d.password().equals("a b#c"));
            Files.writeString(lp, "storage-method: h2\ndata:\n  address: localhost\n");
            check("不是 PostgreSQL 也认得类型", l.database().type().equals("h2") && l.database().port() == 5432);
        } finally {
            try (var all = Files.walk(root)) {
                for (Path p : all.sorted(java.util.Comparator.reverseOrder()).toList()) Files.delete(p);
            }
        }
    }

    private static List<String> ids(Layout l) throws Exception {
        return l.servers().stream().map(Layout.Server::id).toList();
    }

    // ---------- 定时开放 ----------

    private static void schedules() throws Exception {
        Path root = Files.createTempDirectory("slatt-schedule"), file = root.resolve("deploy/schedule.json");
        try {
            game(root.resolve("servers/lobby"), "server-port=25570");
            game(root.resolve("servers/creative"), "server-port=25571");
            Files.createDirectories(file.getParent());
            Layout l = new Layout(root, "");
            Schedule s = new Schedule(root, l);
            Layout.Server creative = l.server("creative");
            java.time.LocalDateTime now = java.time.LocalDateTime.now(java.time.ZoneOffset.ofHours(8));
            java.util.function.LongFunction<String> at = m -> now.plusMinutes(m).format(java.time.format.DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm"));
            check("没有设置文件时是空的，部署器没开", s.list().isEmpty() && !s.working());
            // 部署器写的样子，另一个子服的设置不能丢
            Files.writeString(file, "{\r\n    \"bingo\":  {\"On\":  true, \"Last\":  \"open\", \"From\":  \"2026-01-01 08:00\", \"To\":  \"2026-01-02 08:00\"}\r\n}");
            check("大厅不能定时", refused(() -> s.save(l.main(), true, at.apply(10), at.apply(20))));
            check("结束早于开始被拒", refused(() -> s.save(creative, true, at.apply(20), at.apply(10))));
            check("已经过去的时间被拒", refused(() -> s.save(creative, true, at.apply(-20), at.apply(-10))));
            for (String bad : List.of("", "2026-02-30 08:00", "2026-1-1 8:00", "2026-01-01 25:00", "2026-01-01T08:00", "\"}")) check("时间写错被拒：" + bad, refused(() -> s.save(creative, true, bad, at.apply(10))));
            s.save(creative, true, at.apply(30), at.apply(90));
            JsonObject all = JsonParser.parseString(Files.readString(file)).getAsJsonObject(), e = all.getAsJsonObject("creative");
            check("还没到时间：记成已关过，不会去关正开着的", e.get("On").getAsBoolean() && e.get("Last").getAsString().equals("closed"));
            check("别的子服原样保留", all.getAsJsonObject("bingo").get("Last").getAsString().equals("open") && all.getAsJsonObject("bingo").get("To").getAsString().equals("2026-01-02 08:00"));
            check("没在开放时不能延长", refused(() -> s.extend(creative, 30)));
            s.save(creative, true, at.apply(-5), at.apply(60));
            check("正在开放时间里：部署器会马上启动", JsonParser.parseString(Files.readString(file)).getAsJsonObject().getAsJsonObject("creative").get("Last").getAsString().isEmpty());
            check("延长 30 分钟", s.extend(creative, 30).equals(at.apply(90)) && ((java.util.Map<?, ?>) s.list().get("creative")).get("to").equals(at.apply(90)));
            s.save(creative, false, at.apply(-5), at.apply(60));
            check("关闭定时", ((java.util.Map<?, ?>) s.list().get("creative")).get("on").equals(false));
            Files.writeString(root.resolve("deploy/.launcher-alive"), "");
            check("认得出部署器开着", s.working());
            Files.writeString(file, "{ 坏的");
            check("文件坏了不会覆盖它", refused(() -> s.save(creative, true, at.apply(30), at.apply(90))) && Files.readString(file).equals("{ 坏的"));
        } finally {
            try (var all = Files.walk(root)) {
                for (Path p : all.sorted(java.util.Comparator.reverseOrder()).toList()) Files.delete(p);
            }
        }
    }

    // ---------- 玩家能不能连上 ----------

    private static void entrances() throws Exception {
        String json = "{\"players\":{}}";
        try (java.net.ServerSocket game = new java.net.ServerSocket(0); java.net.ServerSocket mute = new java.net.ServerSocket(0); java.net.ServerSocket http = new java.net.ServerSocket(0); java.net.DatagramSocket raknet = new java.net.DatagramSocket(0)) {
            // 假的 Java 版：收到状态请求就回一段；mute 只接受连接不回话，像映射通了但后面没有服务器
            Thread.ofVirtual().start(() -> { while (true) try (Socket s = game.accept()) { s.getInputStream().read(new byte[64]); s.getOutputStream().write(new byte[] {(byte) (json.length() + 2), 0, (byte) json.length()}); s.getOutputStream().write(json.getBytes()); Thread.sleep(50); } catch (Exception e) { if (game.isClosed()) return; } });
            Thread.ofVirtual().start(() -> { while (true) try (Socket s = http.accept()) { s.getInputStream().read(new byte[64]); s.getOutputStream().write("HTTP/1.1 404 Not Found\r\n\r\n".getBytes()); Thread.sleep(50); } catch (Exception e) { if (http.isClosed()) return; } });
            Thread.ofVirtual().start(() -> { while (true) try { var p = new java.net.DatagramPacket(new byte[64], 64); raknet.receive(p); raknet.send(new java.net.DatagramPacket(new byte[] {0x1c, 1, 2}, 3, p.getSocketAddress())); } catch (Exception e) { return; } });
            int up = game.getLocalPort(), pe = http.getLocalPort(), old = raknet.getLocalPort(), closed;
            try (java.net.ServerSocket s = new java.net.ServerSocket(0)) { closed = s.getLocalPort(); }
            check("能从外网地址连上，新版基岩版", door("localhost:" + up, up, pe).equals("up,up"));
            check("旧版基岩版（UDP）也认得", door("localhost:" + up, up, old).equals("up,up"));
            check("没写外网地址只查本机", door("", up, pe).equals("local,local"));
            check("外网不通、本机在运行", door("localhost:" + closed, up, pe).equals("blocked,up"));
            check("端口通但没有服务器回应，不算能连上", door("localhost:" + mute.getLocalPort(), up, pe).equals("blocked,up"));
            check("都没有运行", door("localhost:" + closed, closed, closed).equals("down,down"));
            check("没装基岩版就不显示", Entrance.check("", up, 0).keySet().equals(java.util.Set.of("java")));
        }
        Path root = Files.createTempDirectory("slatt-door"), geyser = root.resolve("plugins/Geyser-Velocity");
        try {
            Files.createDirectories(root.resolve("deploy"));
            Files.writeString(root.resolve("velocity.toml"), "bind = \"0.0.0.0:25565\"");
            Entrance e = new Entrance(root, new Layout(root, ""));
            check("没装 Geyser、没写地址", e.bedrockPort() == 0 && e.address().isEmpty());
            Files.createDirectories(geyser);
            Files.writeString(geyser.resolve("config.yml"), "bedrock:\n  address: 0.0.0.0\n  port: 19140\n  webrtc-port: 0\njava:\n  port: 1\n");
            Files.writeString(root.resolve("deploy/address.txt"), "\uFEFFplay.example.com\r\n");
            check("读出 Geyser 端口和外网地址", e.bedrockPort() == 19140 && e.address().equals("play.example.com"));
            Files.writeString(root.resolve("deploy/address.txt"), "http://a b/");
            check("地址写得不对就当没写", e.address().isEmpty());
            check("代理没开时直接说没有运行", ((java.util.Map<?, ?>) e.get(false).get("java")).get("state").equals("down"));
        } finally {
            try (var all = Files.walk(root)) {
                for (Path p : all.sorted(java.util.Comparator.reverseOrder()).toList()) Files.delete(p);
            }
        }
    }

    private static String door(String address, int java, int bedrock) {
        var m = Entrance.check(address, java, bedrock);
        return ((java.util.Map<?, ?>) m.get("java")).get("state") + "," + ((java.util.Map<?, ?>) m.get("bedrock")).get("state");
    }

    private static boolean refused(java.util.concurrent.Callable<?> job) throws Exception {
        try {
            job.call();
            return false;
        } catch (Fail e) {
            return true;
        }
    }

    private static void game(Path dir, String text) throws Exception {
        Files.writeString(Files.createDirectories(dir).resolve("server.properties"), text + "\n");
    }

    // ---------- 登录 ----------

    private static void login() throws Exception {
        for (String p : List.of("/api/me", "/api/status", "/api/ops", "/api/groups", "/api/users", "/api/settings", "/api/worlds", "/api/gamerules?world=minecraft:overworld", "/api/log", "/api/consoles", "/api/log?server=proxy", "/api/users/resolve?names=a", "/api/whitelist", "/api/groups/batch", "/api/audit", "/api/bans", "/api/backups", "/api/plugins"))
            check("未登录不能读 " + p, get(p, null).status == 401);
        for (String p : List.of("/api/ops/add", "/api/schedule", "/api/schedule/extend", "/api/groups/add", "/api/groups/batch", "/api/whitelist/power", "/api/whitelist/add", "/api/whitelist/remove", "/api/settings", "/api/gamerules", "/api/command", "/api/power", "/api/logout", "/api/players/kick", "/api/bans/add", "/api/bans/remove", "/api/announce", "/api/proxy/reload"))
            check("未登录不能写 " + p, post(p, "{}", null).status == 401);
        check("资源状态默认不发给网站", report == null);
        check("静态页面可打开", get("/", null).status == 200);
        check("不能取程序包里的其他文件", get("/../cn/slatt/console/Main.class", null).status == 404 && get("/%2e%2e/config.properties", null).status == 404);
        check("安全响应头齐全", get("/", null).raw.headers().firstValue("content-security-policy").orElse("").contains("frame-ancestors 'none'"));

        String[] a = begin();
        check("state 不对时拒绝", callback(a[0], "x".repeat(43)).raw.headers().firstValue("location").orElse("").equals("/?error=login_failed"));
        check("登录请求只能用一次", !signedIn(callback(a[0], a[1])));
        a = begin();
        check("没有登录 cookie 时拒绝（登录 CSRF）", !signedIn(callback("", a[1])));
        for (String s : List.of("not_staff", "lying", "down", "garbage")) {
            site = s;
            a = begin();
            check("网站返回 " + s + " 时不放行", !signedIn(callback(a[0], a[1])));
        }
        site = "staff";
        String cookie = begin(true).firstValue("set-cookie").orElse("");
        check("登录 cookie 属性", cookie.contains("HttpOnly") && cookie.contains("Secure") && cookie.contains("SameSite=Lax"));
    }

    private static String[] begin() throws Exception {
        var h = begin(true);
        String cookie = h.firstValue("set-cookie").orElseThrow().split(";")[0], to = h.firstValue("location").orElseThrow();
        challenge = param(to, "code_challenge");
        redirect = java.net.URLDecoder.decode(param(to, "redirect_uri"), StandardCharsets.UTF_8);
        code = Sessions.random();
        return new String[] {cookie, param(to, "state")};
    }

    private static java.net.http.HttpHeaders begin(boolean ignored) throws Exception {
        return get("/login", null).raw.headers();
    }

    private static Reply callback(String cookie, String state) throws Exception {
        return send(HttpRequest.newBuilder(URI.create(ORIGIN + "/callback?code=" + code + "&state=" + state)).header("Cookie", cookie.isEmpty() ? "x=1" : cookie));
    }

    private static boolean signedIn(Reply r) {
        return r.raw.headers().allValues("set-cookie").stream().anyMatch(c -> c.startsWith("__Host-slatt-session=") && !c.startsWith("__Host-slatt-session=;"));
    }

    private static User signIn() throws Exception {
        String[] a = begin();
        Reply r = callback(a[0], a[1]);
        String cookie = r.raw.headers().allValues("set-cookie").stream().filter(c -> c.startsWith("__Host-slatt-session=")).findFirst().orElse("");
        check("站务可以登录，会话 cookie 属性正确", cookie.contains("HttpOnly") && cookie.contains("Secure") && cookie.contains("SameSite=Strict"));
        User u = new User();
        u.session = cookie.split(";")[0];
        Reply me = get("/api/me", u);
        check("登录后显示身份", me.status == 200 && me.json().get("name").getAsString().equals("测试站务"));
        u.csrf = me.json().get("csrf").getAsString();
        return u;
    }

    // ---------- 来源与注入 ----------

    private static void gate(User u) throws Exception {
        String body = "{\"command\":\"minecraft:list\"}";
        check("伪造 Origin 被拒", send(write("/api/command", body, u).setHeader("Origin", "https://evil.example")).status == 403);
        check("没有 Origin 被拒", send(write("/api/command", body, u), "Origin").status == 403);
        check("CSRF 令牌不对被拒", send(write("/api/command", body, u).setHeader("X-CSRF", "wrong")).status == 403);
        check("表单格式被拒", send(write("/api/command", body, u).setHeader("Content-Type", "text/plain")).status == 415);
        check("伪造 Host 被拒（DNS 重绑定）", send(HttpRequest.newBuilder(URI.create(ORIGIN + "/api/me")).header("Host", "evil.example").header("Cookie", u.session)).status == 421);
        check("内容过大被拒", post("/api/command", "{\"command\":\"" + "a".repeat(70_000) + "\"}", u).status == 413);
        check("其他方法被拒", send(HttpRequest.newBuilder(URI.create(ORIGIN + "/api/ops")).DELETE()).status == 405);
        for (String bad : List.of("say a\\nstop", "say a\\rstop", "say a\\u0000", "")) check("命令里的控制字符被拒", post("/api/command", "{\"command\":\"" + bad + "\"}", u).status == 400);
        for (String bad : List.of("@a", "a b", "a\\nop b", "../x", "x\\\"y", "", "ThisNameIsTooLong1"))
            check("非法玩家名被拒：" + bad, post("/api/ops/add", "{\"name\":\"" + bad + "\",\"confirm\":true}", u).status == 400);
        for (String bad : List.of("vip parent add admin", "vip\\nstop", "VIP", "../vip"))
            check("非法组名被拒：" + bad, post("/api/groups/add", "{\"uuid\":\"" + STEVE + "\",\"group\":\"" + bad + "\",\"seconds\":0}", u).status == 400);
        check("非法 UUID 被拒", post("/api/groups/add", "{\"uuid\":\"Steve permission set *\",\"group\":\"vip\",\"seconds\":0}", u).status == 400);
        check("不存在的玩家被拒", post("/api/groups/add", "{\"uuid\":\"" + GHOST + "\",\"group\":\"vip\",\"seconds\":0}", u).status == 404);
        for (String bad : List.of("minecraft:overworld run stop #", "minecraft:nope", "../world"))
            check("非法世界被拒", post("/api/gamerules", "{\"world\":\"" + bad + "\",\"rule\":\"pvp\",\"value\":\"true\"}", u).status == 400);
        check("非法规则名被拒", post("/api/gamerules", "{\"world\":\"minecraft:overworld\",\"rule\":\"pvp true\",\"value\":\"true\"}", u).status == 400);
        check("搜索里的 SQL 不起作用", get("/api/users?q=%27%20or%201%3D1%20--", u).json().getAsJsonArray("users").isEmpty());
        check("搜索里的通配符按原字匹配", get("/api/users?q=%25", u).json().getAsJsonArray("users").isEmpty());
    }

    // ---------- 功能 ----------

    private static void operations(User u, Path root, Path props) throws Exception {
        for (int i = 0; i < 80 && report == null; i++) Thread.sleep(100);
        JsonObject sent = JsonParser.parseString(report.get("data").getAsString()).getAsJsonObject();
        check("资源状态会发给网站，只有七个数字", sent.keySet().equals(java.util.Set.of("at", "cpu", "memoryUsedGb", "memoryTotalGb", "uploadMbps", "tps", "mspt")));
        java.security.cert.Certificate cert = java.security.cert.CertificateFactory.getInstance("X.509").generateCertificate(
            new java.io.ByteArrayInputStream(java.util.Base64.getDecoder().decode(report.get("certificate").getAsString())));
        java.security.Signature sign = java.security.Signature.getInstance("SHA256withECDSA");
        sign.initVerify(cert);
        sign.update((Reporter.PREFIX + report.get("data").getAsString()).getBytes(StandardCharsets.UTF_8));
        check("资源状态的签名能用面板证书验证", sign.verify(java.util.Base64.getDecoder().decode(report.get("signature").getAsString())));
        get("/api/status", u);
        Thread.sleep(6000);
        Reply st = get("/api/status", u);
        JsonObject server = st.json().getAsJsonArray("servers").get(0).getAsJsonObject();
        check("状态：子服运行中，TPS、MSPT、CPU、内存、启动时间都有", server.get("up").getAsBoolean() && server.has("tps") && server.has("mspt") && server.has("cpu")
            && server.get("memory").getAsLong() > 100_000_000L && server.has("started"));
        check("状态：代理运行中，磁盘和内存有值", st.json().getAsJsonObject("proxy").get("up").getAsBoolean() && st.json().getAsJsonObject("disk").get("total").getAsLong() > 0);
        System.out.println("    " + server);

        check("加 OP 先要求确认", post("/api/ops/add", "{\"name\":\"Test_1\"}", u).json().get("confirm").getAsBoolean());
        check("确认前没有生效", !get("/api/ops", u).text.contains("Test_1"));
        check("加 OP", post("/api/ops/add", "{\"name\":\"Test_1\",\"confirm\":true}", u).status == 200 && get("/api/ops", u).text.contains("Test_1"));
        check("重复加 OP 有提示", post("/api/ops/add", "{\"name\":\"test_1\",\"confirm\":true}", u).status == 400);
        check("移除 OP", post("/api/ops/remove", "{\"name\":\"Test_1\",\"confirm\":true}", u).status == 200 && !get("/api/ops", u).text.contains("Test_1"));

        for (String c : List.of("lp creategroup vip", "lp creategroup admin", "lp group admin permission set * true", "lp group vip setweight 10", "lp group vip setdisplayname 贵宾", "lp group vip meta setprefix 5 \\\"&c旧\\\"", "lp group vip meta setprefix 10 \\\"&#FFE48A贵&#ff9d1e宾 &8┃\\\""))
            post("/api/command", "{\"command\":\"" + c + "\"}", u);
        Reply lp = post("/api/command", "{\"command\":\"lp listgroups\"}", u);
        check("LuckPerms 命令给出说明", lp.json().get("reply").getAsString().contains("LuckPerms"));
        Rcon direct = new Rcon(props.getParent());
        try {
            boolean clean = true;
            for (int i = 0; i < 200; i++) clean &= direct.run("lp group vip info").isBlank() && direct.run("minecraft:list uuids").startsWith("There are") && !direct.run("mspt").contains("[LP]");
            check("LuckPerms 的回复不会混进别的命令", clean);
        } finally {
            direct.close();
        }
        String groups = get("/api/groups", u).text;
        check("权限组列表", groups.contains("\"name\":\"vip\",\"label\":\"贵宾\",\"weight\":10") && groups.contains("\"admin\":true"));
        check("权限组颜色取自称号", groups.contains("\"colors\":[\"#ffe48a\",\"#ff9d1e\"]"));
        post("/api/groups/remove", node("vip", false), u);
        post("/api/groups/remove", node("vip", true), u);
        post("/api/groups/remove", node("admin", false), u);
        check("加入组", post("/api/groups/add", add("vip", 0, false), u).status == 200);
        check("重复加入有提示", post("/api/groups/add", add("vip", 0, false), u).status == 400);
        check("限时加入，时长自己定（90 分钟）", post("/api/groups/add", add("vip", 5400, false), u).status == 200 && get("/api/audit", u).text.contains("限时 90 分钟")); // 每分钟最多 90 次操作，这组测试已接近上限，别再多加请求
        check("设置主组", post("/api/groups/primary", "{\"uuid\":\"" + STEVE + "\",\"group\":\"vip\"}", u).status == 200);
        JsonArray users = get("/api/users?q=steve&group=vip", u).json().getAsJsonArray("users");
        check("玩家列表显示组、主组和期限", users.size() == 1 && users.get(0).getAsJsonObject().get("primary").getAsString().equals("vip") && users.get(0).getAsJsonObject().getAsJsonArray("groups").asList().stream().filter(g -> g.getAsJsonObject().get("group").getAsString().equals("vip")).count() == 2);
        check("管理组要确认", post("/api/groups/add", add("admin", 0, false), u).status == 409);
        check("确认后加入管理组", post("/api/groups/add", add("admin", 0, true), u).status == 200);
        check("移出主组和限时组", post("/api/groups/remove", node("vip", false), u).status == 200 && post("/api/groups/remove", node("vip", true), u).status == 200 && post("/api/groups/remove", node("admin", false), u).status == 200);

        JsonObject s = get("/api/settings", u).json();
        String rev = s.get("rev").getAsString();
        check("配置里没有敏感项", !s.toString().contains("rcon") && !s.toString().contains("secret") && !s.toString().contains("server-port") && !s.toString().contains("local-test-only"));
        for (String bad : List.of("\"rcon.password\":\"x\"", "\"server-ip\":\"0.0.0.0\"", "\"max-players\":\"0\"", "\"max-players\":\"abc\"", "\"difficulty\":\"easy\\nrcon.password=x\"",
            "\"motd\":\"a\\nrcon.password=x\"", "\"resource-pack\":\"file:///c:/x\"", "\"hardcore\":\"yes\"", "\"velocity:forwarding-secret-file\":\"x\"", "\"velocity:motd\":\"a\\nb\""))
            check("非法配置被拒：" + bad, post("/api/settings", "{\"rev\":\"" + rev + "\",\"changes\":{" + bad + "}}", u).status == 400);
        byte[] before = Files.readAllBytes(props);
        Reply saved = post("/api/settings", "{\"rev\":\"" + rev + "\",\"changes\":{\"max-players\":\"77\",\"motd\":\"跨年 \\\\ = 测试\",\"velocity:motd\":\"<red>\\\"新\\\" \\\\ $1\"}}", u);
        JsonObject after = get("/api/settings", u).json();
        check("保存配置并能读回中文和特殊字符", saved.status == 200 && after.toString().contains("跨年 \\\\ \\u003d 测试") | after.toString().contains("跨年 \\\\ = 测试") && value(after, "max-players").equals("77") && value(after, "velocity:motd").equals("<red>\"新\" \\ $1"));
        check("密码行原样保留", PropsFile.values(props).get("rcon.password").equals("local-test-only"));
        check("提示需要重启", after.get("pending").getAsBoolean());
        String now = get("/api/settings", u).json().get("rev").getAsString(), change = "{\"rev\":\"" + now + "\",\"changes\":{\"max-players\":\"79\"}}";
        // 被完全锁住的情况用 velocity.toml 测：子服可能一直开着 server.properties，锁不住
        Path toml = root.resolve("velocity.toml");
        try (var open = java.nio.channels.FileChannel.open(toml, java.nio.file.StandardOpenOption.READ, com.sun.nio.file.ExtendedOpenOption.NOSHARE_WRITE, com.sun.nio.file.ExtendedOpenOption.NOSHARE_DELETE)) {
            Reply r = post("/api/settings", "{\"rev\":\"" + now + "\",\"changes\":{\"velocity:motd\":\"锁住\"}}", u);
            check("文件被锁住时有提示，不留临时文件", r.status == 503 && r.error().contains("占用") && !Files.exists(root.resolve("velocity.toml.console-tmp")));
        }
        try (var open = new java.io.FileInputStream(props.toFile())) {
            check("服务端开着文件时仍能保存", post("/api/settings", change, u).status == 200 && value(get("/api/settings", u).json(), "max-players").equals("79"));
        }
        check("旧版本号保存被拒", post("/api/settings", "{\"rev\":\"" + rev + "\",\"changes\":{\"max-players\":\"78\"}}", u).status == 409);
        try (var list = Files.list(root.resolve("console-features/backups"))) {
            check("保存前有备份", list.filter(p -> p.getFileName().toString().startsWith("lobby.server.properties")).anyMatch(p -> {
                try {
                    return java.util.Arrays.equals(Files.readAllBytes(p), before);
                } catch (java.io.IOException e) {
                    return false;
                }
            }));
        }

        backups(u);
        batches(u);
        consoles(u);
        whitelist(u, root);
        managed(u, root);

        List<String> worlds = get("/api/worlds", u).json().getAsJsonArray("worlds").asList().stream().map(e -> e.getAsString()).toList();
        check("列出三个世界", worlds.equals(List.of("minecraft:overworld", "minecraft:the_nether", "minecraft:the_end")));
        long t = System.nanoTime();
        JsonObject rules = get("/api/gamerules?world=minecraft:the_nether", u).json().getAsJsonObject("rules");
        System.out.printf("    读取 %d 条规则用时 %d 毫秒%n", rules.size(), (System.nanoTime() - t) / 1_000_000);
        check("规则取自服务端", rules.size() > 40 && rules.has("advance_time") && !rules.has("doDaylightCycle"));
        check("只改一个世界", post("/api/gamerules", "{\"world\":\"minecraft:the_nether\",\"rule\":\"random_tick_speed\",\"value\":\"7\"}", u).status == 200
            && rule(u, "minecraft:the_nether", "random_tick_speed").equals("7") && rule(u, "minecraft:overworld", "random_tick_speed").equals("3"));
        check("超出范围时返回服务端的原因", post("/api/gamerules", "{\"world\":\"minecraft:the_nether\",\"rule\":\"random_tick_speed\",\"value\":\"-5\"}", u).error().contains("-5"));
        check("类型不对被拒", post("/api/gamerules", "{\"world\":\"minecraft:the_nether\",\"rule\":\"pvp\",\"value\":\"3\"}", u).status == 400);
        post("/api/gamerules", "{\"world\":\"minecraft:the_nether\",\"rule\":\"random_tick_speed\",\"value\":\"3\"}", u);

        JsonObject log = get("/api/log", u).json();
        String more = "&id=" + log.get("id").getAsString();
        check("中文命令", post("/api/command", "{\"command\":\"/say <img src=x onerror=alert(1)> 你好\"}", u).status == 200);
        post("/api/command", "{\"command\":\"say local-test-only\"}", u);
        Thread.sleep(500);
        JsonObject next = get("/api/log?from=" + log.get("pos").getAsLong() + more, u).json();
        check("日志增量读取，内容按 JSON 原样返回", next.get("text").getAsString().contains("<img src=x onerror=alert(1)> 你好") && !next.get("reset").getAsBoolean());
        check("日志里的密码被隐藏", next.get("text").getAsString().contains("******") && !next.get("text").getAsString().contains("local-test-only"));
        for (String c : List.of("stop", "minecraft:stop", "op Steve", "kick @a", "reload confirm", "execute as @a run op Steve"))
            check("高影响命令要确认：" + c, post("/api/command", "{\"command\":\"" + c + "\"}", u).status == 409);
        post("/api/command", "{\"command\":\"authme register Bob hunter2\"}", u);
        check("重启要确认", post("/api/power", "{\"action\":\"restart\"}", u).status == 409);
        check("未知操作被拒", post("/api/power", "{\"action\":\"format\",\"confirm\":true}", u).status == 400);

        String audit = get("/api/audit", u).text;
        check("操作记录有人、有内容、有失败项", audit.contains("测试站务") && audit.contains("random_tick_speed：3 → 7") && audit.contains("\"ok\":false"));
        check("操作记录不含命令里的密码", audit.contains("authme register ***") && !audit.contains("hunter2"));
        int busy = 0;
        for (int i = 0; i < 60; i++) if (post("/api/command", "{\"command\":\"minecraft:list\"}", u).status == 429) busy++;
        check("命令限速", busy > 0);
    }

    private static void backups(User u) throws Exception {
        JsonArray list = get("/api/backups", u).json().getAsJsonArray("backups");
        String first = list.asList().stream().map(e -> e.getAsJsonObject()).filter(b -> !b.get("proxy").getAsBoolean()).findFirst().orElseThrow().get("name").getAsString();
        // 最近一份大厅备份是 77 改成 79 之前存的
        JsonObject diff = get("/api/backups?name=" + first, u).json();
        check("备份列出和现在的差别", diff.toString().contains("\"was\":\"77\"") && diff.toString().contains("\"now\":\"79\"") && !diff.toString().contains("rcon"));
        check("还原备份", post("/api/settings", "{\"rev\":\"" + diff.get("rev").getAsString() + "\",\"changes\":{\"max-players\":\"77\"}}", u).status == 200 && get("/api/backups?name=" + first, u).json().getAsJsonArray("changes").isEmpty());
        for (String bad : List.of("../config.properties", "server.properties", "..%2Fdata%2Fpending.json", "")) check("备份名不对被拒：" + bad, get("/api/backups?name=" + bad, u).status == 400);
    }

    private static void players(User u, Path root) throws Exception {
        post("/api/bans/remove", "{\"name\":\"Griefer_1\"}", u);
        check("封禁并记下理由", post("/api/bans/add", "{\"name\":\"Griefer_1\",\"reason\":\"放岩浆 <b>\"}", u).status == 200 && get("/api/bans", u).text.contains("放岩浆"));
        check("重复封禁有提示", post("/api/bans/add", "{\"name\":\"griefer_1\",\"reason\":\"\"}", u).status == 400);
        check("解除封禁，大小写不同也认得", post("/api/bans/remove", "{\"name\":\"GRIEFER_1\"}", u).status == 200 && !get("/api/bans", u).text.contains("Griefer_1"));
        check("没被封禁的不能解除", post("/api/bans/remove", "{\"name\":\"Griefer_1\"}", u).status == 400);
        for (String bad : List.of("@a", "a b", "a\\nstop", "")) check("封禁和踢出不接受这个名字：" + bad, post("/api/bans/add", "{\"name\":\"" + bad + "\",\"reason\":\"\"}", u).status == 400 && post("/api/players/kick", "{\"name\":\"" + bad + "\",\"reason\":\"\"}", u).status == 400);
        check("理由不能换行", post("/api/bans/add", "{\"name\":\"Griefer_1\",\"reason\":\"a\\nstop\"}", u).status == 400);
        check("踢出不在线的人有提示", post("/api/players/kick", "{\"name\":\"Griefer_1\",\"reason\":\"\"}", u).error().contains("不在线"));
        // 没有玩家在线时服务端先检查格式再找人，所以能确认三种公告的格式都对
        for (String style : List.of("chat", "title", "actionbar")) check("公告格式正确：" + style, post("/api/announce", "{\"text\":\"十分钟后 \\\"烟花\\\" } $1 \\\\\",\"style\":\"" + style + "\"}", u).error().contains("没有人在线"));
        String to = "{\"text\":\"烟花\",\"style\":\"chat\",\"servers\":";
        check("公告可以勾选服务器", post("/api/announce", to + "[\"lobby\"]}", u).error().contains("没有人在线") && post("/api/announce", to + "[\"lobby\",\"lobby\"]}", u).error().contains("没有人在线"));
        check("公告一个服务器都没勾、或勾了不存在的被拒", post("/api/announce", to + "[]}", u).error().contains("至少选一个") && post("/api/announce", to + "[\"nope\"]}", u).status == 400 && post("/api/announce", to + "[\"proxy\"]}", u).status == 400);
        check("状态里带定时开放和部署器状态", get("/api/status", u).json().has("schedule") && get("/api/status", u).json().has("launcher"));
        check("大厅不能设定时", post("/api/schedule", "{\"server\":\"lobby\",\"on\":\"true\",\"from\":\"2099-01-01 08:00\",\"to\":\"2099-01-01 09:00\"}", u).error().contains("不能定时"));
        // 临时放一个没有启动的第二个子服，看多个子服时的勾选和定时
        Path second = root.resolve("servers/selftest"), plan = root.resolve("deploy/schedule.json");
        try {
            game(second, "server-port=25999");
            check("勾两个时，没启动的不影响另一个", post("/api/announce", to + "[\"lobby\",\"selftest\"]}", u).error().contains("没有人在线"));
            check("只勾没启动的有提示", post("/api/announce", to + "[\"selftest\"]}", u).status >= 400);
            String log = get("/api/audit", u).text;
            check("操作记录写明发给了哪几个", log.contains("全部子服：烟花") && log.contains("selftest：烟花"));
            String time = java.time.LocalDateTime.now(java.time.ZoneOffset.ofHours(8)).plusMinutes(90).format(java.time.format.DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm"));
            check("保存定时", post("/api/schedule", "{\"server\":\"selftest\",\"on\":\"true\",\"from\":\"2026-01-01 08:00\",\"to\":\"" + time + "\"}", u).status == 200
                && get("/api/status", u).json().getAsJsonObject("schedule").getAsJsonObject("selftest").get("to").getAsString().equals(time) && Files.exists(plan));
            check("延长开放，子服没启动也能改", post("/api/schedule/extend", "{\"server\":\"selftest\",\"minutes\":30}", u).status == 200
                && !get("/api/status", u).json().getAsJsonObject("schedule").getAsJsonObject("selftest").get("to").getAsString().equals(time));
            check("操作记录里有定时", get("/api/audit", u).text.contains("延长开放") && get("/api/audit", u).text.contains("定时开放"));
        } finally {
            Files.deleteIfExists(plan);
            try (var all = Files.walk(second)) {
                for (Path p : all.sorted(java.util.Comparator.reverseOrder()).toList()) Files.delete(p);
            }
        }
        check("不在开放时间不能延长", post("/api/schedule/extend", "{\"server\":\"lobby\",\"minutes\":30}", u).status == 400);
        check("公告不能换行、不能为空、位置要对", post("/api/announce", "{\"text\":\"a\\nb\",\"style\":\"chat\"}", u).status == 400 && post("/api/announce", "{\"text\":\" \",\"style\":\"chat\"}", u).status == 400 && post("/api/announce", "{\"text\":\"a\",\"style\":\"x\"}", u).error().contains("没有这种公告"));
    }

    private static void plugins(User u, Path root) throws Exception {
        Path late = root.resolve("servers/lobby/plugins/zz-late.jar");
        try {
            Files.writeString(late, "不是压缩包");
            List<JsonObject> list = get("/api/plugins?server=lobby", u).json().getAsJsonArray("plugins").asList().stream().map(e -> e.getAsJsonObject()).toList();
            JsonObject lp = list.stream().filter(p -> p.get("name").getAsString().equals("LuckPerms")).findFirst().orElseThrow(), bad = list.stream().filter(p -> p.get("file").getAsString().equals("zz-late.jar")).findFirst().orElseThrow();
            check("插件显示版本，已加载的不标重启", lp.get("version").getAsString().startsWith("5.") && !lp.get("pending").getAsBoolean());
            check("启动后放入的标明要重启，认不出的有说明", bad.get("pending").getAsBoolean() && bad.get("broken").getAsBoolean());
        } finally {
            Files.deleteIfExists(late);
        }
        check("代理插件", get("/api/plugins?server=proxy", u).text.contains("JinkraConsole.jar"));
        check("没有的服务器不能看插件", get("/api/plugins?server=..", u).status == 400);
    }

    /** 真的重启大厅和代理，确认“等待生效”会出现也会消失。单独一部分，不能和其他部分同时跑。 */
    private static void restarts(User u) throws Exception {
        String was = value(get("/api/settings", u).json(), "max-players"), shown = value(get("/api/settings", u).json(), "velocity:show-max-players");
        check("一开始没有等待生效的改动", waiting(u, "server") == 0 && waiting(u, "proxy") == 0);
        set(u, "max-players", "91");
        check("大厅配置改动后等待重启", waiting(u, "server") == 1 && field(u, "max-players").get("pending").getAsBoolean() && field(u, "max-players").get("applies").getAsString().equals("server"));
        set(u, "max-players", was);
        check("改回原值就不用重启", waiting(u, "server") == 0);
        set(u, "max-players", "92");
        set(u, "velocity:show-max-players", "93");
        check("代理配置改动后等待重载", waiting(u, "proxy") == 1 && field(u, "velocity:show-max-players").get("applies").getAsString().equals("proxy"));
        check("重载代理后生效，大厅的不受影响", post("/api/proxy/reload", "{}", u).status == 200 && waiting(u, "proxy") == 0 && waiting(u, "server") == 1);
        set(u, "velocity:show-max-players", shown);
        check("重启代理要确认", post("/api/power", "{\"action\":\"restart-proxy\"}", u).status == 409);
        power(u, "restart-proxy", "重启代理：完成");
        check("重启代理后生效", waiting(u, "proxy") == 0 && get("/api/status", u).json().getAsJsonObject("proxy").get("up").getAsBoolean());
        power(u, "restart", "重启大厅：完成");
        JsonObject s = get("/api/status", u).json();
        // 刚重启完的一两秒还问不到人数，等它就绪
        for (int i = 0; i < 20 && !s.getAsJsonArray("servers").get(0).getAsJsonObject().has("maxPlayers"); i++) {
            Thread.sleep(500);
            s = get("/api/status", u).json();
        }
        check("重启大厅后生效", waiting(u, "server") == 0 && s.getAsJsonArray("servers").get(0).getAsJsonObject().get("maxPlayers").getAsInt() == 92);
    }

    private static void set(User u, String key, String value) throws Exception {
        String rev = get("/api/settings", u).json().get("rev").getAsString();
        if (post("/api/settings", "{\"rev\":\"" + rev + "\",\"changes\":{\"" + key + "\":\"" + value + "\"}}", u).status != 200) throw new IllegalStateException("保存失败");
    }

    private static int waiting(User u, String part) throws Exception {
        JsonObject p = get("/api/status", u).json().getAsJsonObject("pending");
        return (part.equals("proxy") ? p.getAsJsonArray("proxy") : p.getAsJsonObject("servers").getAsJsonArray("lobby")).size();
    }

    private static void power(User u, String action, String done) throws Exception {
        long t = System.nanoTime();
        check("开始" + action, post("/api/power", "{\"action\":\"" + action + "\",\"confirm\":true}", u).status == 200);
        String last = "";
        while (System.nanoTime() - t < 100_000_000_000L) {
            var step = get("/api/status", u).json().get("step");
            if (step == null || step.isJsonNull()) break;
            if (!step.getAsString().equals(last)) System.out.println("    " + (last = step.getAsString()));
            Thread.sleep(500);
        }
        System.out.printf("    用时 %d 秒%n", (System.nanoTime() - t) / 1_000_000_000);
        check(done, get("/api/audit", u).text.contains(done));
        Thread.sleep(1500);
    }

    private static void logout(User u) throws Exception {
        User other = signIn();
        check("退出后会话失效", post("/api/logout", "{}", other).status == 200 && get("/api/me", other).status == 401);
        check("别人的会话不受影响", get("/api/me", u).status == 200);
    }

    // ---------- 撤销与过期（时限缩短：空闲 4 秒、总长 9 秒、复查 0.6 秒、断网宽限 2.5 秒） ----------

    private static void expiry() throws Exception {
        User u = signIn();
        site = "revoked";
        Thread.sleep(1200);
        check("撤销站务后会话失效", get("/api/me", u).status == 401);
        site = "staff";
        u = signIn();
        site = "down";
        Thread.sleep(1200);
        check("网站连不上：还能看", get("/api/me", u).status == 200);
        check("网站连不上：不能改", post("/api/command", "{\"command\":\"minecraft:list\"}", u).status == 503);
        Thread.sleep(2000);
        check("网站一直连不上：退出登录", get("/api/me", u).status == 401);
        String[] a = begin();
        check("网站连不上：不能新登录", !signedIn(callback(a[0], a[1])));
        site = "staff";
        u = signIn();
        Thread.sleep(3000);
        check("一直在操作不会过期", post("/api/alive", "{}", u).status == 200);
        Thread.sleep(2500);
        check("操作后重新计时", get("/api/me", u).status == 200);
        Thread.sleep(2000);
        check("只是挂着不算操作，会过期", get("/api/me", u).status == 401);
        u = signIn();
        for (int i = 0; i < 5; i++) {
            Thread.sleep(1900);
            post("/api/alive", "{}", u);
        }
        check("超过总时长必须重新登录", get("/api/me", u).status == 401);
    }

    // ---------- 工具 ----------

    private static HttpServer fakeSite() throws Exception {
        HttpServer s = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        s.createContext("/", x -> {
            try (x) {
                JsonObject in = JsonParser.parseString(new String(x.getRequestBody().readAllBytes(), StandardCharsets.UTF_8)).getAsJsonObject();
                if (x.getRequestURI().getPath().endsWith("/report")) {
                    report = in;
                    byte[] ok = "{\"watching\":false}".getBytes(StandardCharsets.UTF_8);
                    x.sendResponseHeaders(200, ok.length);
                    x.getResponseBody().write(ok);
                    return;
                }
                boolean token = x.getRequestURI().getPath().endsWith("/token");
                int status = 200;
                String user = "{\"id\":\"u1\",\"username\":\"测试站务\",\"is_site_staff\":" + !site.equals("lying") + "}", body;
                boolean proof = !token || in.get("code").getAsString().equals(code) && in.get("redirect_uri").getAsString().equals(redirect)
                    && Sso.challenge(in.get("code_verifier").getAsString()).equals(challenge);
                if (site.equals("down")) {
                    status = 502;
                    body = "<html>bad gateway</html>";
                } else if (site.equals("garbage")) body = "[]";
                else if (!proof) {
                    status = 400;
                    body = "{\"success\":false}";
                } else if (site.equals("not_staff")) {
                    status = 403;
                    body = "{\"success\":false,\"reason\":\"not_staff\"}";
                } else body = token ? "{\"success\":true,\"grant\":\"g\",\"user\":" + user + "}"
                    : site.equals("revoked") ? "{\"success\":true,\"valid\":false,\"reason\":\"not_staff\"}" : "{\"success\":true,\"valid\":true,\"user\":" + user + "}";
                byte[] b = body.getBytes(StandardCharsets.UTF_8);
                x.sendResponseHeaders(status, b.length);
                x.getResponseBody().write(b);
            }
        });
        s.start();
        return s;
    }

    private static void seed(String db) throws Exception {
        try (Connection c = DriverManager.getConnection(db); var s = c.createStatement()) {
            s.executeUpdate("insert or replace into luckperms_players (uuid, username, primary_group) values ('" + STEVE + "', 'steve', 'default')");
            s.executeUpdate("delete from luckperms_user_permissions where uuid like '22222222-%'");
            for (int i = 0; i < 120; i++) s.executeUpdate("insert or replace into luckperms_players (uuid, username, primary_group) values ('" + bot(i) + "', 'bot_" + String.format("%03d", i) + "', 'default')");
        }
    }

    private static String bot(int i) {
        return "22222222-2222-3222-8222-" + String.format("%012d", i);
    }

    private static String bots(String action, String group, long seconds, int from, int to, boolean confirm) {
        return "{\"action\":\"" + action + "\",\"group\":\"" + group + "\",\"seconds\":" + seconds + ",\"confirm\":" + confirm + ",\"uuids\":["
            + java.util.stream.IntStream.range(from, to).mapToObj(i -> "\"" + bot(i) + "\"").collect(java.util.stream.Collectors.joining(",")) + "]}";
    }

    /** 等批量修改做完，返回结果。 */
    private static JsonObject batch(User u) throws Exception {
        for (int i = 0; i < 300; i++) {
            JsonObject b = get("/api/groups/batch", u).json();
            if (!b.get("running").getAsBoolean()) return b;
            Thread.sleep(200);
        }
        throw new IllegalStateException("批量修改超过一分钟");
    }

    private static int total(User u, String query) throws Exception {
        return get("/api/users?" + query, u).json().get("total").getAsInt();
    }

    private static void batches(User u) throws Exception {
        JsonObject one = get("/api/users?q=bot_&page=0", u).json(), three = get("/api/users?q=bot_&page=2", u).json();
        check("名单分页", one.getAsJsonArray("users").size() == 50 && three.getAsJsonArray("users").size() == 20 && one.get("total").getAsInt() == 120);
        check("页码不对被拒", get("/api/users?page=x", u).status == 400 && get("/api/users?size=0", u).status == 400 && get("/api/users?size=9999", u).status == 400);
        check("默认组筛选", total(u, "q=bot_&group=default") == 120 && total(u, "q=bot_&group=vip") == 0);
        JsonObject found = get("/api/users/resolve?names=BOT_001,bot_002,nobody_x,%27or%201%3D1", u).json();
        check("按名单找人，区分没找到的", found.getAsJsonArray("users").size() == 2 && found.getAsJsonArray("missing").size() == 2);
        String path = "/api/groups/batch";
        check("批量：非法请求被拒", post(path, "{\"action\":\"add\",\"group\":\"vip\",\"seconds\":0,\"uuids\":[]}", u).status == 400
            && post(path, "{\"action\":\"add\",\"group\":\"vip\",\"seconds\":0,\"uuids\":[\"x permission set *\"]}", u).status == 400
            && post(path, bots("clear", "vip", 0, 0, 2, true), u).status == 400 && post(path, bots("add", "default", 0, 0, 2, true), u).status == 400
            && post(path, bots("remove", "nope", 0, 0, 2, true), u).status == 404 && post(path, bots("add", "vip", 0, 0, 1001, true), u).status == 400);
        check("批量加入管理组要确认", post(path, bots("add", "admin", 0, 0, 3, false), u).status == 409 && total(u, "q=bot_&group=admin") == 0);
        long t = System.nanoTime();
        check("批量加入开始", post(path, bots("add", "vip", 0, 0, 110, false), u).status == 200);
        check("没做完时不能再开一个", post(path, bots("add", "vip", 0, 0, 2, false), u).status == 409);
        JsonObject b = batch(u);
        System.out.printf("    批量加入 110 人用时 %d 毫秒 %s%n", (System.nanoTime() - t) / 1_000_000, b);
        check("批量加入 110 人", b.get("changed").getAsInt() == 110 && b.getAsJsonArray("failed").isEmpty() && total(u, "q=bot_&group=vip") == 110 && total(u, "q=bot_&group=default") == 10);
        post(path, bots("add", "vip", 0, 100, 121, false), u);
        b = batch(u);
        check("重复的跳过，没有记录的算失败", b.get("skipped").getAsInt() == 10 && b.get("changed").getAsInt() == 10 && b.getAsJsonArray("failed").size() == 1);
        post(path, bots("add", "vip", 3600, 0, 5, false), u);
        check("批量限时加入", batch(u).get("changed").getAsInt() == 5);
        check("主组是要移出的组", post("/api/groups/primary", "{\"uuid\":\"" + bot(0) + "\",\"group\":\"vip\"}", u).status == 200);
        post(path, bots("remove", "vip", 0, 0, 120, false), u);
        b = batch(u);
        check("批量移出，含主组和限时", b.get("changed").getAsInt() == 120 && b.getAsJsonArray("failed").isEmpty() && total(u, "q=bot_&group=vip") == 0);
        post(path, bots("remove", "vip", 0, 0, 5, false), u);
        check("本来就不在组里的跳过", batch(u).get("skipped").getAsInt() == 5);
        String audit = get("/api/audit", u).text;
        check("批量结果写进操作记录", audit.contains("成功 110 人") && audit.contains("bot_000") && audit.contains("失败 1 人"));
    }

    private static void whitelist(User u, Path root) throws Exception {
        String w = "/api/whitelist";
        post(w + "/remove", "{\"names\":[\"Steve_A\",\"Alex_B\",\"Carl\"]}", u);
        post(w + "/power", "{\"on\":\"false\",\"confirm\":true}", u);
        check("白名单打开前要确认", post(w + "/power", "{\"on\":\"true\"}", u).status == 409 && !get(w, u).json().get("on").getAsBoolean());
        check("打开白名单", post(w + "/power", "{\"on\":\"true\",\"confirm\":true}", u).status == 200 && get(w, u).json().get("on").getAsBoolean());
        check("重复打开有提示", post(w + "/power", "{\"on\":\"true\",\"confirm\":true}", u).status == 400);
        Path props = root.resolve("servers/lobby/server.properties");
        Files.write(props, PropsFile.replace(Files.readAllBytes(props), java.util.Map.of("white-list", "false")));
        Reply fix = post(w + "/power", "{\"on\":\"true\",\"confirm\":true}", u);
        check("文件和运行状态不一致时也能改对", fix.status == 200 && get(w, u).json().get("on").getAsBoolean());
        check("批量添加白名单", post(w + "/add", "{\"names\":[\"Steve_A\",\"Alex_B\",\"steve_a\"]}", u).text.contains("已添加 2 人"));
        String offline = java.util.UUID.nameUUIDFromBytes("OfflinePlayer:Steve_A".getBytes(StandardCharsets.UTF_8)).toString();
        check("玩家编号和离线进服时一致", get(w, u).text.contains(offline));
        Reply more = post(w + "/add", "{\"names\":[\"Alex_B\",\"Carl\",\".Bedrock1\"]}", u);
        check("重复的跳过，没进过服的基岩版玩家有说明", more.text.contains("已添加 1 人") && more.text.contains("本来就在") && more.text.contains(".Bedrock1"));
        for (String bad : List.of("a b", "x\\nstop", "名字", "aaaaaaaaaaaaaaaaaaaaaa", "@a"))
            check("非法名字被拒：" + bad, post(w + "/add", "{\"names\":[\"" + bad + "\"]}", u).status == 400);
        check("空名单被拒", post(w + "/add", "{\"names\":[]}", u).status == 400);
        check("移除白名单，大小写不同也认得", post(w + "/remove", "{\"names\":[\"STEVE_A\",\"Alex_B\",\"Carl\"]}", u).text.contains("已移除 3 人") && get(w, u).json().getAsJsonArray("players").isEmpty());
        Reply off = post(w + "/power", "{\"on\":\"false\",\"confirm\":true}", u);
        check("关闭白名单", off.status == 200 && !get(w, u).json().get("on").getAsBoolean());
    }

    private static void managed(User u, Path root) throws Exception {
        check("没装 MiniMOTD 时可以改介绍", !field(u, "velocity:motd").get("managed").getAsBoolean());
        Path jar = root.resolve("plugins/minimotd-velocity-0.jar"), conf = Files.createDirectories(root.resolve("plugins/minimotd-velocity")).resolve("main.conf");
        try {
            Files.writeString(jar, "");
            Files.writeString(conf, "# motd-enabled=false\nmotds=[\n{\nline1=\"<rainbow>第一行\"\nline2=\"<red>1.10 | 欢迎\"\n}\n]\nmotd-enabled=true\nplayer-count-settings {\nmax-players-enabled=true\nmax-players=77\n}\n");
            JsonObject f = field(u, "velocity:motd");
            check("介绍标明由 MiniMOTD 接管，显示实际内容", f.get("managed").getAsBoolean() && f.get("value").getAsString().equals("第一行 / 1.10 | 欢迎") && field(u, "motd").get("managed").getAsBoolean());
            check("显示人数同样标明", field(u, "velocity:show-max-players").get("value").getAsString().equals("77") && !field(u, "max-players").get("managed").getAsBoolean());
            String rev = get("/api/settings", u).json().get("rev").getAsString();
            check("接管的项不能保存", post("/api/settings", "{\"rev\":\"" + rev + "\",\"changes\":{\"velocity:motd\":\"x\"}}", u).status == 400);
        } finally {
            Files.deleteIfExists(jar);
            Files.deleteIfExists(conf);
            Files.deleteIfExists(conf.getParent());
        }
    }

    private static JsonObject field(User u, String key) throws Exception {
        return get("/api/settings", u).json().getAsJsonArray("fields").asList().stream().map(e -> e.getAsJsonObject()).filter(f -> f.get("key").getAsString().equals(key)).findFirst().orElseThrow();
    }

    private static void consoles(User u) throws Exception {
        check("列出大厅和代理", get("/api/consoles", u).text.contains("\"proxy\"") && get("/api/consoles", u).text.contains("\"lobby\""));
        for (String bad : List.of("..", "../servers/lobby", "nope", "lobby%2F..", "*"))
            check("没有的服务器被拒：" + bad, get("/api/log?server=" + bad, u).status == 400);
        JsonObject log = get("/api/log?server=proxy", u).json();
        check("读取代理日志", log.get("text").getAsString().contains("elocity"));
        check("代理的高影响命令要确认", post("/api/command", "{\"server\":\"proxy\",\"command\":\"shutdown\"}", u).status == 409);
        Reply r = post("/api/command", "{\"server\":\"proxy\",\"command\":\"velocity info\"}", u);
        Thread.sleep(700);
        String next = get("/api/log?server=proxy&from=" + log.get("pos").getAsLong() + "&id=" + log.get("id").getAsString(), u).json().get("text").getAsString();
        check("在代理上执行命令，回复进日志 " + r.text, r.status == 200 && next.contains("Velocity"));
        post("/api/command", "{\"server\":\"proxy\",\"command\":\"nosuchcommand\"}", u);
        Thread.sleep(500);
        check("代理没有的命令有提示", get("/api/log?server=proxy", u).text.contains("代理没有这个命令"));
        check("代理命令不能换行", post("/api/command", "{\"server\":\"proxy\",\"command\":\"a\\nb\"}", u).status == 400);
    }

    private static String add(String group, long seconds, boolean confirm) {
        return "{\"uuid\":\"" + STEVE + "\",\"group\":\"" + group + "\",\"seconds\":" + seconds + ",\"confirm\":" + confirm + "}";
    }

    private static String node(String group, boolean temporary) {
        return "{\"uuid\":\"" + STEVE + "\",\"group\":\"" + group + "\",\"temporary\":" + temporary + ",\"server\":\"global\",\"world\":\"global\",\"contexts\":\"{}\"}";
    }

    private static String value(JsonObject settings, String key) {
        return settings.getAsJsonArray("fields").asList().stream().map(e -> e.getAsJsonObject()).filter(f -> f.get("key").getAsString().equals(key)).findFirst().orElseThrow().get("value").getAsString();
    }

    private static String rule(User u, String world, String rule) throws Exception {
        return get("/api/gamerules?world=" + world, u).json().getAsJsonObject("rules").get(rule).getAsString();
    }

    private static String param(String url, String name) {
        for (String p : URI.create(url).getRawQuery().split("&")) if (p.startsWith(name + "=")) return p.substring(name.length() + 1);
        return "";
    }

    private static Reply get(String path, User u) throws Exception {
        HttpRequest.Builder b = HttpRequest.newBuilder(URI.create(ORIGIN + path));
        if (u != null) b.header("Cookie", u.session);
        return send(b);
    }

    private static Reply post(String path, String body, User u) throws Exception {
        return send(write(path, body, u));
    }

    private static HttpRequest.Builder write(String path, String body, User u) {
        HttpRequest.Builder b = HttpRequest.newBuilder(URI.create(ORIGIN + path)).POST(HttpRequest.BodyPublishers.ofString(body))
            .header("Content-Type", "application/json").header("Origin", ORIGIN);
        if (u != null) b.header("Cookie", u.session).header("X-CSRF", u.csrf);
        return b;
    }

    private static Reply send(HttpRequest.Builder b, String... without) throws Exception {
        HttpRequest r = b.build();
        if (without.length > 0) r = HttpRequest.newBuilder(r, (k, v) -> !k.equalsIgnoreCase(without[0])).build();
        HttpResponse<String> x = http.send(r, HttpResponse.BodyHandlers.ofString());
        return new Reply(x.statusCode(), x.body(), x);
    }

    private static void check(String name, boolean ok) {
        (ok ? passed : failed).incrementAndGet();
        System.out.println((ok ? "  通过  " : "  失败  ") + name);
    }

    private static final class TrustAll extends X509ExtendedTrustManager {
        public void checkClientTrusted(X509Certificate[] c, String a, Socket s) {}

        public void checkServerTrusted(X509Certificate[] c, String a, Socket s) {}

        public void checkClientTrusted(X509Certificate[] c, String a, SSLEngine e) {}

        public void checkServerTrusted(X509Certificate[] c, String a, SSLEngine e) {}

        public void checkClientTrusted(X509Certificate[] c, String a) {}

        public void checkServerTrusted(X509Certificate[] c, String a) {}

        public X509Certificate[] getAcceptedIssuers() {
            return new X509Certificate[0];
        }
    }
}
