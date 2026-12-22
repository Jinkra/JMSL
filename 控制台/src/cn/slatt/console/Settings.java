package cn.slatt.console;

import com.google.gson.Gson;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.AccessDeniedException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.security.MessageDigest;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Collectors;
import java.util.stream.Stream;

/** 服务器配置。只认下面列出的项目，其他项目（端口、密码、密钥等）既不返回也不能改。 */
final class Settings {
    private static final int KEEP_BACKUPS = 40;
    private static final String BACKUP = "(?:([\\w\\p{L}-]+)\\.)?(server\\.properties|velocity\\.toml)\\.\\d{8}-\\d{6}-\\d{3}";

    record Field(String key, String group, String label, String help, String type, List<String> options, long min, long max) {
        /** 代理的两项执行 velocity reload 就生效，子服的都要重启。 */
        boolean proxy() {
            return key.startsWith("velocity:");
        }
    }

    private static final List<Field> FIELDS = List.of(
        text("motd", "基本", "服务器介绍", "只有直接 ping 子服时才看得到，玩家列表里显示的是代理的介绍", 200),
        number("max-players", "基本", "子服人数上限", "满了以后代理也送不进来", 1, 1000),
        choice("gamemode", "基本", "默认游戏模式", "新玩家第一次进来时的模式", "survival=生存", "creative=创造", "adventure=冒险", "spectator=旁观"),
        toggle("force-gamemode", "基本", "每次进服重置模式", "打开后玩家进来都会变回默认模式"),
        choice("difficulty", "基本", "难度", "", "peaceful=和平", "easy=简单", "normal=普通", "hard=困难"),
        toggle("hardcore", "基本", "极限模式", "死亡后变成旁观者"),
        toggle("enforce-whitelist", "准入", "立即踢出名单外的玩家", "配合白名单使用：移出名单时立即踢出。白名单的开关和名单在“白名单”页面"),
        number("player-idle-timeout", "准入", "挂机多久踢出（分钟）", "0 表示不踢", 0, 1440),
        number("spawn-protection", "准入", "出生点保护半径", "半径内只有 OP 能改方块，0 为关闭", 0, 1000),
        toggle("allow-flight", "准入", "允许飞行", "关闭后，被判定飞行的非创造玩家会被踢出"),
        toggle("hide-online-players", "准入", "隐藏在线玩家名单", ""),
        number("view-distance", "性能", "视距（区块）", "越大越吃 CPU、内存和带宽", 2, 32),
        number("simulation-distance", "性能", "模拟距离（区块）", "生物和红石的运算范围", 2, 32),
        number("entity-broadcast-range-percentage", "性能", "实体可见距离（%）", "影响能从多远看到生物、烟花等", 10, 1000),
        toggle("sync-chunk-writes", "性能", "同步写入区块", "关闭更流畅，断电时可能丢最近的改动"),
        number("max-tick-time", "性能", "卡死判定时间（毫秒）", "单个刻超过这个时间就强制关服，-1 为关闭", -1, 600_000),
        toggle("generate-structures", "世界", "生成结构", "只影响以后新生成的区块"),
        number("max-world-size", "世界", "世界边界上限（方块）", "", 1, 29_999_984),
        text("resource-pack", "资源包", "资源包地址", "http 或 https 开头，留空为不使用", 500),
        text("resource-pack-sha1", "资源包", "资源包 SHA-1", "40 位十六进制，留空为不校验", 40),
        toggle("require-resource-pack", "资源包", "必须使用资源包", "拒绝的玩家会被断开"),
        text("velocity:motd", "代理", "代理介绍", "玩家列表里显示的介绍，MiniMessage 格式", 300),
        number("velocity:show-max-players", "代理", "显示的人数上限", "只是显示，不限制人数", 1, 100_000));

    private final Path home, waiting;
    private final Layout layout;
    private final Status status;

    Settings(Config config, Layout layout, Status status) {
        this.layout = layout;
        this.status = status;
        home = config.home();
        waiting = home.resolve("data").resolve("pending.json");
    }

    private static Field text(String key, String group, String label, String help, int max) {
        return new Field(key, group, label, help, "text", List.of(), 0, max);
    }

    private static Field number(String key, String group, String label, String help, long min, long max) {
        return new Field(key, group, label, help, "number", List.of(), min, max);
    }

    private static Field toggle(String key, String group, String label, String help) {
        return new Field(key, group, label, help, "toggle", List.of(), 0, 0);
    }

    private static Field choice(String key, String group, String label, String help, String... options) {
        return new Field(key, group, label, help, "choice", List.of(options), 0, 0);
    }

    private static Path props(Layout.Server s) {
        return s.dir().resolve("server.properties");
    }

    /** 没有代理时为 null。 */
    private Path velocity() throws IOException {
        Path proxy = layout.proxy();
        return proxy == null ? null : proxy.resolve("velocity.toml");
    }

    private byte[] toml() throws IOException {
        Path velocity = velocity();
        return velocity == null ? new byte[0] : Files.readAllBytes(velocity);
    }

    /** 等待生效的记录按“子服/配置项”存，代理的只用配置项的名字。 */
    private static String mark(Layout.Server s, Field f) {
        return f.proxy() ? f.key : s.id() + "/" + f.key;
    }

    synchronized Map<String, Object> read(Layout.Server s) throws IOException {
        Path server = props(s), velocity = velocity();
        byte[] a = Files.readAllBytes(server), b = toml();
        Map<String, String> values = PropsFile.values(server);
        String toml = new String(b, StandardCharsets.UTF_8);
        List<Map<String, Object>> fields = new ArrayList<>();
        Map<String, String> managed = managed();
        List<String> waitServer = pending(s, status.started(s)), waitProxy = pending(null, status.proxyStarted());
        for (Field f : FIELDS) {
            if (f.proxy() && velocity == null) continue;
            String v = managed.containsKey(f.key) ? managed.get(f.key) : f.key.startsWith("velocity:") ? tomlValue(toml, f.key.substring(9)) : values.get(f.key);
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("key", f.key);
            m.put("group", f.group);
            m.put("label", f.label);
            m.put("help", f.help);
            m.put("type", f.type);
            m.put("options", f.options);
            m.put("min", f.min);
            m.put("max", f.max);
            m.put("managed", managed.containsKey(f.key));
            m.put("applies", f.proxy() ? "proxy" : "server");
            m.put("pending", (f.proxy() ? waitProxy : waitServer).contains(f.label));
            m.put("value", v == null ? "" : v);
            fields.add(m);
        }
        return Map.of("fields", fields, "rev", rev(a, b), "pending", !waitServer.isEmpty());
    }

    // ---------- 等待生效的改动 ----------

    private JsonObject waiting() throws IOException {
        try {
            return Files.exists(waiting) ? JsonParser.parseString(Files.readString(waiting)).getAsJsonObject() : new JsonObject();
        } catch (RuntimeException e) {
            return new JsonObject(); // 断电留下的半个文件，不影响配置本身
        }
    }

    /** 保存时间晚于启动时间才算还没生效；没在运行的话，下次启动自然就用新配置。 */
    private static boolean active(JsonObject item, Long started) {
        return started != null && item.get("time").getAsLong() > started;
    }

    /** 还没生效的配置项名称。s 为 null 时查代理的。 */
    synchronized List<String> pending(Layout.Server s, Long started) throws IOException {
        List<String> list = new ArrayList<>();
        JsonObject all = waiting();
        for (Field f : FIELDS) if (f.proxy() == (s == null) && all.has(mark(s, f)) && active(all.getAsJsonObject(mark(s, f)), started)) list.add(f.label);
        return list;
    }

    /** 执行过 velocity reload，代理的改动都生效了。 */
    synchronized void reloaded() throws IOException {
        JsonObject all = waiting();
        for (Field f : FIELDS) if (f.proxy()) all.remove(f.key);
        keep(all);
    }

    private void keep(JsonObject all) throws IOException {
        Files.createDirectories(waiting.getParent());
        Files.writeString(waiting, new Gson().toJson(all));
    }

    // ---------- 备份 ----------

    /** 备份文件名里的子服名，去掉不能当文件名的字符。 */
    private static String prefix(Layout.Server s) {
        return s.id().replaceAll("[^\\w\\p{L}-]", "_");
    }

    /** 备份属于哪个子服；代理的、或子服已经不在了时为 null。早期的备份没写子服名，都是默认子服的。 */
    private Layout.Server owner(String name) throws IOException {
        Matcher m = Pattern.compile(BACKUP).matcher(name);
        if (!m.matches() || m.group(2).startsWith("velocity")) return null;
        if (m.group(1) == null) return layout.main();
        return layout.servers().stream().filter(s -> prefix(s).equals(m.group(1))).findFirst().orElse(null);
    }

    List<Map<String, Object>> backups(Layout.Server of) throws IOException {
        Path dir = home.resolve("backups");
        List<Map<String, Object>> list = new ArrayList<>();
        if (!Files.isDirectory(dir)) return list;
        try (Stream<Path> s = Files.list(dir)) {
            for (Path p : s.filter(p -> p.getFileName().toString().matches(BACKUP)).toList()) {
                String name = p.getFileName().toString();
                boolean proxy = name.startsWith("velocity");
                Layout.Server owner = owner(name);
                if (proxy || owner != null && owner.id().equals(of.id())) list.add(Map.of("name", name, "time", Files.getLastModifiedTime(p).toMillis(), "proxy", proxy));
            }
        }
        list.sort(java.util.Comparator.comparing(m -> -(long) m.get("time")));
        return list;
    }

    /** 备份和现在的差别。只比较面板管理的项目；还原就是把这些值当作普通修改再保存一次，端口和密码永远不动。 */
    Map<String, Object> compare(String name) throws IOException {
        if (!name.matches(BACKUP)) throw Fail.bad("没有这个备份");
        Path file = home.resolve("backups").resolve(name), velocity = velocity();
        if (!Files.exists(file)) throw new Fail(404, "这个备份已经被清理了，请刷新");
        boolean proxy = name.startsWith("velocity");
        Layout.Server s = proxy ? layout.main() : owner(name);
        if (s == null || proxy && velocity == null) throw Fail.bad("这个备份对应的服务器已经不在了");
        Map<String, String> old = proxy ? Map.of() : PropsFile.values(file), now = PropsFile.values(props(s));
        String oldToml = proxy ? Files.readString(file) : "", toml = new String(toml(), StandardCharsets.UTF_8);
        Map<String, String> managed = managed();
        List<Map<String, String>> list = new ArrayList<>();
        for (Field f : FIELDS) {
            if (f.proxy() != proxy || managed.containsKey(f.key)) continue;
            String was = proxy ? tomlValue(oldToml, f.key.substring(9)) : old.get(f.key), is = proxy ? tomlValue(toml, f.key.substring(9)) : now.get(f.key);
            if (was != null && !was.equals(is)) list.add(Map.of("key", f.key, "label", f.label, "was", was, "now", is == null ? "" : is));
        }
        return Map.of("changes", list, "rev", rev(Files.readAllBytes(props(s)), toml()));
    }

    /** 被代理上的 MiniMOTD 接管的配置项，值是插件里实际显示的内容。玩家看不到子服自己的介绍，也算在内。 */
    private Map<String, String> managed() throws IOException {
        Path velocity = velocity();
        if (velocity == null) return Map.of();
        Path plugins = velocity.resolveSibling("plugins"), conf = plugins.resolve("minimotd-velocity/main.conf");
        if (!Files.exists(conf)) return Map.of();
        try (Stream<Path> jars = Files.list(plugins)) {
            if (jars.noneMatch(p -> p.getFileName().toString().toLowerCase().matches("minimotd.*\\.jar"))) return Map.of();
        }
        String text = Files.readString(conf).replaceAll("(?m)^\\s*(#|//).*$", "");
        Map<String, String> m = new HashMap<>();
        if (text.matches("(?s).*\\bmotd-enabled\\s*[=:]\\s*true.*")) {
            String lines = Pattern.compile("\\bline[12]\\s*[=:]\\s*\"((?:[^\"\\\\]|\\\\.)*)\"").matcher(text).results().limit(2)
                .map(r -> r.group(1).replaceAll("<[^<>]*>", "").strip()).collect(Collectors.joining(" / "));
            m.put("motd", lines);
            m.put("velocity:motd", lines);
        }
        Matcher max = Pattern.compile("\\bmax-players\\s*[=:]\\s*(\\d+)").matcher(text);
        if (text.matches("(?s).*\\bmax-players-enabled\\s*[=:]\\s*true.*") && max.find()) m.put("velocity:show-max-players", max.group(1));
        return m;
    }

    /** 返回每一项的“旧值 → 新值”，写进操作记录。 */
    synchronized List<String> save(Layout.Server s, String rev, JsonObject changes) throws IOException {
        Path server = props(s), velocity = velocity();
        byte[] a = Files.readAllBytes(server), b = toml();
        if (!rev(a, b).equals(rev)) throw new Fail(409, "配置文件刚被别人改过，请刷新后重新修改");
        Map<String, String> before = PropsFile.values(server), props = new LinkedHashMap<>();
        String toml = new String(b, StandardCharsets.UTF_8), newToml = toml;
        List<String> log = new ArrayList<>();
        JsonObject marks = waiting();
        Long serverStarted = status.started(s), proxyStarted = status.proxyStarted();
        for (String key : changes.keySet()) {
            Field f = FIELDS.stream().filter(x -> x.key.equals(key)).findFirst().orElseThrow(() -> Fail.bad("这一项不能在面板里修改：" + key));
            if (managed().containsKey(key)) throw Fail.bad(f.label + "由 MiniMOTD 插件接管，在这里改不起作用");
            if (!changes.get(key).isJsonPrimitive()) throw Fail.bad(f.label + "：取值不对");
            String value = check(f, changes.get(key).getAsString());
            boolean proxy = f.proxy();
            if (proxy && velocity == null) throw Fail.bad("这里没有代理");
            String mark = mark(s, f), name = proxy ? key.substring(9) : key, old = proxy ? tomlValue(toml, name) : before.get(name);
            if (value.equals(old)) continue;
            if (proxy) newToml = tomlReplace(newToml, name, f.type.equals("number") ? value : '"' + value.replace("\\", "\\\\").replace("\"", "\\\"") + '"');
            else props.put(name, value);
            log.add(f.label + "：" + (old == null ? "（未设置）" : old) + " → " + value);
            // 记住运行中的实际值，改回去就不用重启了
            String running = marks.has(mark) && active(marks.getAsJsonObject(mark), proxy ? proxyStarted : serverStarted) ? marks.getAsJsonObject(mark).get("old").getAsString() : old == null ? "" : old;
            if (running.equals(value)) marks.remove(mark);
            else {
                JsonObject item = new JsonObject();
                item.addProperty("old", running);
                item.addProperty("time", System.currentTimeMillis());
                marks.add(mark, item);
            }
        }
        if (log.isEmpty()) throw Fail.bad("没有需要保存的改动");
        if (!props.isEmpty()) write(server, prefix(s) + ".server.properties", a, PropsFile.replace(a, props));
        if (!newToml.equals(toml)) write(velocity, "velocity.toml", b, newToml.getBytes(StandardCharsets.UTF_8));
        keep(marks);
        return log;
    }

    private static String check(Field f, String raw) {
        String v = raw.strip();
        switch (f.type) {
            case "toggle" -> {
                if (!v.equals("true") && !v.equals("false")) throw Fail.bad(f.label + "：只能是开或关");
            }
            case "choice" -> {
                if (f.options.stream().noneMatch(o -> o.startsWith(v + "="))) throw Fail.bad(f.label + "：没有这个选项");
            }
            case "number" -> {
                if (!v.matches("-?\\d{1,10}") || Long.parseLong(v) < f.min || Long.parseLong(v) > f.max)
                    throw Fail.bad("%s：要填 %d 到 %d 之间的整数".formatted(f.label, f.min, f.max));
                return String.valueOf(Long.parseLong(v));
            }
            default -> {
                if (v.length() > f.max) throw Fail.bad(f.label + "：最多 " + f.max + " 个字");
                if (v.chars().anyMatch(Character::isISOControl)) throw Fail.bad(f.label + "：不能有换行");
                if (f.key.equals("resource-pack") && !v.isEmpty() && !v.matches("https?://[^\\s\"<>]+")) throw Fail.bad("资源包地址要以 http:// 或 https:// 开头");
                if (f.key.equals("resource-pack-sha1") && !v.matches("([0-9a-fA-F]{40})?")) throw Fail.bad("资源包 SHA-1 要填 40 位十六进制");
            }
        }
        return v;
    }

    /** 只在第一个 [分节] 之前找，这两项都在文件顶层。 */
    private static Matcher tomlLine(String toml, String key) {
        Matcher section = Pattern.compile("(?m)^\\s*\\[").matcher(toml);
        Matcher m = Pattern.compile("(?m)^" + Pattern.quote(key) + "[ \\t]*=[ \\t]*(\"(?:[^\"\\\\\\r\\n]|\\\\.)*\"|\\d+)[ \\t]*(?=\\r?$|#)").matcher(toml);
        return m.region(0, section.find() ? section.start() : toml.length());
    }

    private static String tomlValue(String toml, String key) {
        Matcher m = tomlLine(toml, key);
        if (!m.find()) return null;
        String v = m.group(1);
        return v.startsWith("\"") ? v.substring(1, v.length() - 1).replaceAll("\\\\(.)", "$1") : v;
    }

    private static String tomlReplace(String toml, String key, String value) {
        Matcher m = tomlLine(toml, key);
        if (!m.find()) throw Fail.bad("velocity.toml 里没有 " + key + "，请手动检查");
        return toml.substring(0, m.start(1)) + value + toml.substring(m.end(1));
    }

    private static void overwrite(Path file, byte[] content) {
        for (int i = 0; i < 10; i++) try {
            Files.write(file, content);
            return;
        } catch (IOException e) {
            try {
                Thread.sleep(100);
            } catch (InterruptedException x) {
                Thread.currentThread().interrupt();
            }
        }
        throw new Fail(503, file.getFileName() + " 正被其他程序占用，没有保存，请稍后再试");
    }

    synchronized void whitelist(Layout.Server s, boolean on) throws IOException {
        byte[] old = Files.readAllBytes(props(s));
        write(props(s), prefix(s) + ".server.properties", old, PropsFile.replace(old, Map.of("white-list", String.valueOf(on))));
    }

    private void write(Path file, String backup, byte[] old, byte[] content) throws IOException {
        Path dir = Files.createDirectories(home.resolve("backups"));
        Files.write(dir.resolve(backup + "." + LocalDateTime.now().format(DateTimeFormatter.ofPattern("yyyyMMdd-HHmmss-SSS"))), old);
        Path temp = file.resolveSibling(file.getFileName() + ".console-tmp");
        Files.write(temp, content);
        try {
            Files.move(temp, file, StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE);
        } catch (AccessDeniedException e) {
            // 服务端执行过 whitelist on/off 后会一直开着 server.properties，不能替换，但可以直接写；上面已经备份
            Files.delete(temp);
            overwrite(file, content);
        }
        try (Stream<Path> list = Files.list(dir)) {
            List<Path> mine = list.filter(p -> p.getFileName().toString().startsWith(backup + ".")).sorted().toList();
            for (int i = 0; i < mine.size() - KEEP_BACKUPS; i++) Files.delete(mine.get(i));
        }
    }

    private static String rev(byte[]... parts) {
        try {
            MessageDigest d = MessageDigest.getInstance("SHA-256");
            for (byte[] p : parts) {
                d.update(p);
                d.update((byte) 0);
            }
            return HexFormat.of().formatHex(d.digest(), 0, 12);
        } catch (java.security.NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
