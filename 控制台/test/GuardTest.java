package jinkra.console;

import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.stream.Stream;

/** 登录防护的设置和通道，插件用假的，不用开服：test.ps1 -Part guard。 */
public final class GuardTest {
    private static int passed, failed;
    /** 假插件：ok 正常，refuse 不接受新设置，notready 机器人没连上，off 不回应。 */
    private static volatile String mode = "ok";
    private static volatile int reloads;

    private GuardTest() {}

    public static void main(String[] args) throws Exception {
        Path root = Files.createTempDirectory("jmsl-guard"), dir = Files.createDirectories(root.resolve("plugins/slattguard")), file = dir.resolve("config.properties");
        Files.writeString(root.resolve("velocity.toml"), "[servers]\n");
        LoginGuard g = new LoginGuard(new Layout(root, ""));
        check("没装插件时会说明", g.read().get("installed").equals(false));
        Files.writeString(root.resolve("plugins/SlattGuard-Velocity-1.0.0.jar"), "");
        check("还没重启过代理时会说明", g.read().get("configured").equals(false) && g.read().get("offline").toString().contains("重启"));
        String start = "# 说明\nenabled=false\ndb.password=dbpass\nqq.app-id=\nqq.group-number=\nqq.group-openid=\nqq.app-secret=\n";
        Files.writeString(file, start);
        Path in = Files.createDirectories(dir.resolve("panel/in")), out = Files.createDirectories(dir.resolve("panel/out"));
        Thread.ofVirtual().start(() -> plugin(in, out));

        String secret = "Abcdefgh12345678Abcdefgh";
        check("密钥格式不对会拒绝", fails(() -> g.secret("a b"), 400));
        g.secret(secret);
        check("密钥只写进单独的文件", Files.readString(dir.resolve("qq-secret.txt")).equals(secret) && !Files.readString(file).contains(secret));
        String shown = new com.google.gson.Gson().toJson(g.read());
        check("网页拿不到密钥和数据库密码", !shown.contains(secret) && !shown.contains("dbpass") && shown.contains("\"secret\":true"));
        check("没填好不能打开", fails(() -> g.power(true, true), 400));
        check("不能改没开放的设置", fails(() -> save(g, "db.password", "x", true), 400) && fails(() -> save(g, "enabled", "true", true), 400) && fails(() -> save(g, "qq.api-base", "x", true), 400));
        check("内容会校验", fails(() -> save(g, "qq.group-number", "12\n3", true), 400) && fails(() -> save(g, "code.seconds", "5", true), 400) && fails(() -> save(g, "bind.grace-until", "2027-13-01", true), 400) && fails(() -> save(g, "env.mode", "x", true), 400));
        save(g, "qq.app-id", "1", true);
        save(g, "qq.group-number", "2", true);
        save(g, "qq.group-openid", "G", true);
        check("保存后其他内容不变，并让插件重新读取", Files.readString(file).startsWith("# 说明\nenabled=false\ndb.password=dbpass\nqq.app-id=1\n") && reloads == 4);
        check("旧页面不能覆盖别人的改动", fails(() -> g.save("old", one("qq.app-id", "9"), true), 409));
        mode = "notready";
        check("机器人没连好不能打开", fails(() -> g.power(true, true), 400));
        mode = "ok";
        check("打开前要确认", fails(() -> g.power(true, false), 409) && g.read().get("on").equals(false));
        g.power(true, true);
        check("打开后换验证群要确认，留空会拒绝", g.read().get("on").equals(true) && fails(() -> save(g, "qq.group-openid", "H", false), 409) && fails(() -> save(g, "qq.group-openid", "", true), 400));
        byte[] before = Files.readAllBytes(file);
        mode = "refuse";
        check("插件不接受时退回原来的设置", fails(() -> save(g, "code.seconds", "200", true), 400) && java.util.Arrays.equals(before, Files.readAllBytes(file)));
        check("插件不接受时密钥也退回", fails(() -> g.secret("Zzzzzzzz12345678Zzzzzzzz"), 400) && Files.readString(dir.resolve("qq-secret.txt")).equals(secret));
        mode = "ok";
        check("放行、冻结要确认，名字会校验", fails(() -> g.act("pass", "Neo", "a", false), 409) && fails(() -> g.act("pass", "../x", "a", true), 400) && fails(() -> g.act("reload", "Neo", "a", true), 400) && g.act("freeze", "Neo", "站务", true).equals("freeze Neo 站务"));
        mode = "off";
        check("代理没回应时撤回请求，不会以后再执行", fails(() -> g.act("unfreeze", "Neo", "a", true), 503) && Files.list(in).findAny().isEmpty());
        save(g, "code.seconds", "240", true);
        check("代理没运行也能改，下次启动生效", Files.readString(file).contains("code.seconds=240"));
        System.out.println("\n通过 " + passed + "，失败 " + failed);
        try (Stream<Path> all = Files.walk(root)) {
            for (Path p : all.sorted(java.util.Comparator.reverseOrder()).toList()) Files.delete(p);
        }
        System.exit(failed == 0 ? 0 : 1);
    }

    private static void plugin(Path in, Path out) {
        while (true) try {
            Thread.sleep(20);
            if (mode.equals("off")) continue;
            List<Path> list;
            try (Stream<Path> s = Files.list(in)) {
                list = s.filter(p -> p.toString().endsWith(".req")).toList();
            }
            for (Path p : list) {
                JsonObject q = JsonParser.parseString(Files.readString(p)).getAsJsonObject();
                if (!Files.deleteIfExists(p)) continue;
                String op = q.get("op").getAsString(), text = switch (op) {
                    case "overview" -> "{\"enabled\":true,\"bot\":\"连接中\",\"ready\":" + !mode.equals("notready") + "}";
                    case "reload" -> mode.equals("refuse") ? "{\"error\":\"数据库连不上\"}" : "{}";
                    default -> "{\"reply\":\"" + op + " " + q.get("name").getAsString() + " " + q.get("by").getAsString() + "\"}";
                };
                if (op.equals("reload") && mode.equals("ok")) reloads++;
                Path tmp = out.resolve("t.tmp");
                Files.writeString(tmp, text);
                Files.move(tmp, out.resolve(p.getFileName().toString().replace(".req", ".json")));
            }
        } catch (Exception e) {
            e.printStackTrace();
            return;
        }
    }

    private static JsonObject one(String key, String value) {
        JsonObject o = new JsonObject();
        o.addProperty(key, value);
        return o;
    }

    private static void save(LoginGuard g, String key, String value, boolean confirmed) throws Exception {
        g.save((String) g.read().get("rev"), one(key, value), confirmed);
    }

    private interface Try {
        void run() throws Exception;
    }

    private static boolean fails(Try t, int status) throws Exception {
        try {
            t.run();
            return false;
        } catch (Fail e) {
            return e.status == status;
        }
    }

    private static void check(String name, boolean ok) {
        System.out.println((ok ? "通过  " : "失败  ") + name);
        if (ok) passed++;
        else failed++;
    }
}
