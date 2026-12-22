package cn.slatt.console;

import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Stream;

/** OP、gamerule 和控制台命令，都通过 RCON 执行。 */
final class Game {
    /** 开头的点是基岩版玩家（Floodgate）的名字前缀。 */
    private static final Pattern PLAYER = Pattern.compile("\\.?[A-Za-z0-9_]{1,16}");
    private static final Pattern RULE = Pattern.compile("[a-z0-9_.-]+(:[a-z0-9_./-]+)?"), WORLD = Pattern.compile("[a-z0-9_.-]+:[a-z0-9_./-]+");
    /** 误发后果严重的命令要二次确认。只防手滑，不是安全边界：能用控制台的人本来就有全部权限。 */
    private static final Pattern RISKY = Pattern.compile("(?i)(stop|restart|end|reload|rl|op|deop|ban|ban-ip|banlist|save-off|whitelist\\s+(on|off)|kick\\s+@.*|(kill|clear)\\s+@[aer].*"
        + "|fill\\s.*|mv\\s+(delete|remove|regen).*|(lp|luckperms|perm|perms|permission|permissions)\\s.*(delete|clear|import|editor).*|plugman\\s.*|execute\\s.*\\srun\\s+(stop|op|deop|kill|fill).*)(\\s.*)?");
    private static final Pattern RISKY_PROXY = Pattern.compile("(?i)(shutdown|stop|end|velocity\\s+reload|send\\s+all|geyser\\s+reload|(lpv|luckpermsvelocity)\\s.*(delete|clear|import|editor).*)(\\s.*)?");
    /** 这些命令后面可能跟着玩家密码，只记命令名。 */
    private static final Pattern SECRET = Pattern.compile("(?i)(authme|login|l|log|register|reg|unregister|unreg|changepassword|changepass|cp|email|totp|2fa)");
    private final Path dir;
    private final Rcon rcon;
    private volatile List<String> rules;

    Game(Path dir, Rcon rcon) {
        this.dir = dir;
        this.rcon = rcon;
    }

    List<Map<String, Object>> ops() throws IOException {
        return names("ops.json");
    }

    /** 读服务端的名单文件（ops.json、whitelist.json 等），格式相同，OP 多一个等级，封禁多时间和理由。 */
    private List<Map<String, Object>> names(String fileName) throws IOException {
        Path file = dir.resolve(fileName);
        if (!Files.exists(file)) return List.of();
        for (int i = 0; ; i++) try {
            List<Map<String, Object>> list = new ArrayList<>();
            JsonParser.parseString(Files.readString(file)).getAsJsonArray().forEach(e -> {
                JsonObject o = e.getAsJsonObject();
                Map<String, Object> m = new HashMap<>(Map.of("name", o.get("name").getAsString(), "uuid", o.get("uuid").getAsString()));
                if (o.has("level")) m.put("level", o.get("level").getAsInt());
                for (String k : List.of("created", "source", "reason")) if (o.has(k)) m.put(k, o.get(k).getAsString());
                list.add(m);
            });
            return list;
        } catch (RuntimeException | java.nio.file.AccessDeniedException e) {
            // 服务端保存时会先清空再写，正好读到就稍等重试
            if (i == 10) throw new Fail(503, "名单正在保存，请重试");
            pause(50);
        }
    }

    // ---------- 白名单 ----------

    Map<String, Object> whitelist() throws IOException {
        Map<String, String> p = PropsFile.values(dir.resolve("server.properties"));
        List<Map<String, Object>> list = new ArrayList<>(names("whitelist.json"));
        list.sort(Comparator.comparing(m -> ((String) m.get("name")).toLowerCase()));
        Path easy = dir.resolve("plugins/EasyWhitelist/config.yml");
        return Map.of("on", "true".equals(p.get("white-list")), "kick", "true".equals(p.get("enforce-whitelist")), "players", list,
            "easy", Files.exists(easy) && Pattern.compile("(?m)^whitelist:\\s*true").matcher(Files.readString(easy)).find());
    }

    /** 返回 false 表示服务端本来就是这个状态，只是配置文件没跟上，要由调用者改文件。 */
    boolean whitelist(boolean on, boolean confirmed) throws IOException {
        Map<String, Object> now = whitelist();
        if (on == (boolean) now.get("on")) throw Fail.bad("白名单已经是" + (on ? "打开" : "关闭") + "的");
        if (!confirmed) throw Fail.confirm(on ? "打开后只有名单里的 " + ((List<?>) now.get("players")).size() + " 人和 OP 能进服。确定打开吗？" : "关闭后任何人都能进服。确定关闭吗？");
        rcon.run("minecraft:whitelist " + (on ? "on" : "off"));
        for (int i = 0; i < 10; i++) {
            if (on == (boolean) whitelist().get("on")) return true;
            pause(100);
        }
        return false;
    }

    /** 批量添加或移除，返回结果说明。离线模式下玩家编号由名字算出，区分大小写，所以见过的玩家一律用他进服时的写法。 */
    String whitelist(List<String> wanted, boolean add) throws IOException {
        Map<String, String> names = new LinkedHashMap<>();
        for (String n : wanted) if (!n.isBlank()) names.putIfAbsent(n.strip().toLowerCase(), n.strip());
        if (names.isEmpty() || names.size() > 500) throw Fail.bad("一次要填 1 到 500 个玩家名");
        List<String> bad = names.values().stream().filter(n -> !PLAYER.matcher(n).matches()).toList();
        if (!bad.isEmpty()) throw Fail.bad("这些不是有效的玩家名：" + String.join("、", bad.subList(0, Math.min(10, bad.size()))));
        Map<String, String> seen = new HashMap<>();
        for (Map<String, Object> m : names("usercache.json")) seen.put(((String) m.get("name")).toLowerCase(), (String) m.get("name"));
        Set<String> before = listed();
        List<String> todo = new ArrayList<>(), unknown = new ArrayList<>();
        names.forEach((key, name) -> {
            if (before.contains(key) == add) return;
            // 基岩版玩家的编号来自 Xbox，没进过服就算不出来
            if (add && name.startsWith(".") && !seen.containsKey(key)) unknown.add(name);
            else todo.add(seen.getOrDefault(key, name));
        });
        for (String n : todo) rcon.run("minecraft:whitelist " + (add ? "add " : "remove ") + n);
        List<String> failed = todo;
        for (int i = 0; i < 20 && !failed.isEmpty(); i++) {
            if (i > 0) pause(100);
            Set<String> after = listed();
            failed = failed.stream().filter(n -> after.contains(n.toLowerCase()) != add).toList();
        }
        List<String> left = failed, done = todo.stream().filter(n -> !left.contains(n)).toList();
        int skipped = names.size() - todo.size() - unknown.size();
        String text = (add ? "已添加 " : "已移除 ") + done.size() + " 人" + (done.isEmpty() ? "" : "：" + String.join("、", done))
            + (skipped > 0 ? "；" + skipped + (add ? " 人本来就在名单里" : " 人本来就不在名单里") : "")
            + (unknown.isEmpty() ? "" : "；基岩版玩家要先进过一次服才能添加：" + String.join("、", unknown)) + (failed.isEmpty() ? "" : "；没有成功：" + String.join("、", failed));
        if (done.isEmpty() && skipped == 0) throw new Fail(502, text);
        return text;
    }

    private Set<String> listed() throws IOException {
        Set<String> set = new HashSet<>();
        for (Map<String, Object> m : names("whitelist.json")) set.add(((String) m.get("name")).toLowerCase());
        return set;
    }

    // ---------- 在线玩家、封禁和公告 ----------

    /** 踢出和封禁的理由，会原样显示给玩家。 */
    private static String reason(String text) {
        String r = text.strip();
        if (r.length() > 100 || r.chars().anyMatch(Character::isISOControl)) throw Fail.bad("理由最多 100 个字，不能换行");
        return r.isEmpty() ? "" : " " + r;
    }

    static String checkKick(String name, String why) {
        if (!PLAYER.matcher(name).matches()) throw Fail.bad("玩家名不对");
        return reason(why);
    }

    void kick(String name, String why) {
        String r = checkKick(name, why), reply = rcon.run("minecraft:kick " + name + r);
        if (!reply.contains("Kicked")) throw Fail.bad("没有踢出：" + (reply.contains("No player") ? name + " 已经不在线" : plain(reply)));
    }

    List<Map<String, Object>> bans() throws IOException {
        List<Map<String, Object>> list = new ArrayList<>(names("banned-players.json"));
        list.sort(Comparator.comparing(m -> ((String) m.get("name")).toLowerCase()));
        return list;
    }

    void ban(String name, String why, boolean add) throws IOException {
        if (!PLAYER.matcher(name).matches()) throw Fail.bad("玩家名只能是字母、数字、下划线，最多 16 位");
        String r = reason(why);
        if (banned(name) == add) throw Fail.bad(name + (add ? " 已经被封禁" : " 没有被封禁"));
        // 离线模式下编号由名字算出，区分大小写，见过的玩家用他进服时的写法
        String exact = names(add ? "usercache.json" : "banned-players.json").stream().map(m -> (String) m.get("name")).filter(name::equalsIgnoreCase).findFirst().orElse(name);
        String reply = rcon.run(add ? "minecraft:ban " + exact + r : "minecraft:pardon " + exact);
        for (int i = 0; i < 10; i++) {
            if (banned(name) == add) return;
            pause(100);
        }
        throw new Fail(502, "没有成功：" + plain(reply));
    }

    private boolean banned(String name) throws IOException {
        return names("banned-players.json").stream().anyMatch(m -> name.equalsIgnoreCase((String) m.get("name")));
    }

    /** 给所有在线玩家发公告。style：chat 聊天栏，title 屏幕中央，actionbar 快捷栏上方。 */
    void announce(String text, String style) {
        String t = text.strip();
        if (t.isEmpty() || t.length() > 200 || t.chars().anyMatch(Character::isISOControl)) throw Fail.bad("公告要填 1 到 200 个字，不能换行");
        JsonObject body = new JsonObject();
        body.addProperty("text", t);
        String json = new com.google.gson.GsonBuilder().disableHtmlEscaping().create().toJson(body), reply = rcon.run(switch (style) {
            case "chat" -> "minecraft:tellraw @a [{\"text\":\"[公告] \",\"color\":\"gold\",\"bold\":true}," + json.replaceFirst("}$", ",\"color\":\"yellow\",\"bold\":false}") + "]";
            case "title" -> "minecraft:title @a title " + json.replaceFirst("}$", ",\"color\":\"gold\"}");
            case "actionbar" -> "minecraft:title @a actionbar " + json.replaceFirst("}$", ",\"color\":\"yellow\"}");
            default -> throw Fail.bad("没有这种公告");
        });
        if (reply.contains("No player")) throw Fail.bad("现在没有人在线，公告没有发出");
        if (reply.contains("<--[HERE]")) throw new Fail(502, "服务端没有接受：" + plain(reply));
    }

    void op(String name, boolean add, boolean confirmed) throws IOException {
        if (!PLAYER.matcher(name).matches()) throw Fail.bad("玩家名只能是字母、数字、下划线，最多 16 位");
        boolean is = isOp(name);
        if (add == is) throw Fail.bad(name + (add ? " 已经是 OP" : " 不是 OP"));
        if (!confirmed) throw Fail.confirm(add ? "OP 拥有服务器的全部命令权限。确定给 " + name + " OP 吗？请确认名字没有写错。" : "确定移除 " + name + " 的 OP 吗？");
        String reply = rcon.run((add ? "minecraft:op " : "minecraft:deop ") + name);
        for (int i = 0; i < 10; i++) {
            if (isOp(name) == add) return;
            pause(100);
        }
        throw new Fail(502, "没有成功：" + plain(reply));
    }

    private boolean isOp(String name) throws IOException {
        return ops().stream().anyMatch(o -> name.equalsIgnoreCase((String) o.get("name")));
    }

    /** 规则名从服务端的帮助里取，不写死，换版本也不会错。 */
    private List<String> rules() {
        List<String> now = rules;
        if (now != null) return now;
        Set<String> set = new LinkedHashSet<>();
        Matcher m = Pattern.compile("/gamerule (\\S+) \\[").matcher(rcon.run("minecraft:help gamerule"));
        while (m.find()) {
            String name = m.group(1).replaceFirst("^minecraft:", "");
            if (RULE.matcher(name).matches()) set.add(name);
        }
        if (set.isEmpty()) throw new Fail(502, "没有从服务端取到 gamerule 列表");
        return rules = set.stream().sorted().toList();
    }

    /** 已加载的世界。候选来自目录和 Multiverse，再逐个问服务端是否存在。 */
    List<String> worlds() throws IOException {
        Set<String> set = new LinkedHashSet<>(List.of("minecraft:overworld", "minecraft:the_nether", "minecraft:the_end"));
        String main = PropsFile.values(dir.resolve("server.properties")).getOrDefault("level-name", "world");
        try (Stream<Path> list = Files.list(dir)) {
            list.filter(p -> Files.exists(p.resolve("level.dat"))).map(p -> p.getFileName().toString().toLowerCase())
                .filter(n -> !n.equals(main) && !n.equals(main + "_nether") && !n.equals(main + "_the_end")).forEach(n -> set.add("minecraft:" + n));
        }
        Path mv = dir.resolve("plugins/Multiverse-Core/worlds.yml");
        if (Files.exists(mv)) Pattern.compile("(?m)^([a-z0-9_.-]+:[a-z0-9_./-]+):\\s*$").matcher(Files.readString(mv)).results().forEach(r -> set.add(r.group(1)));
        String probe = rules().getFirst();
        return set.stream().filter(w -> WORLD.matcher(w).matches() && value(w, probe) != null).toList();
    }

    private String value(String world, String rule) {
        Matcher m = Pattern.compile("is currently set to: (\\S+)").matcher(rcon.run("execute in " + world + " run gamerule " + rule));
        return m.find() ? m.group(1) : null;
    }

    Map<String, String> gamerules(String world) throws IOException {
        checkWorld(world);
        Map<String, String> m = new LinkedHashMap<>();
        for (String rule : rules()) {
            String v = value(world, rule);
            if (v != null) m.put(rule, v);
        }
        return m;
    }

    private void checkWorld(String world) throws IOException {
        if (!WORLD.matcher(world).matches() || !worlds().contains(world)) throw Fail.bad("没有这个世界");
    }

    /** 返回旧值。 */
    String gamerule(String world, String rule, String value) throws IOException {
        checkWorld(world);
        if (!rules().contains(rule)) throw Fail.bad("没有这条规则");
        if (!value.matches("true|false|-?\\d{1,10}")) throw Fail.bad("取值只能是开关或整数");
        String old = value(world, rule);
        String reply = rcon.run("execute in " + world + " run gamerule " + rule + " " + value);
        if (!value.equals(value(world, rule))) throw Fail.bad("服务端没有接受这个值：" + plain(reply));
        return old;
    }

    static String command(Consoles consoles, String id, String text, boolean confirmed) throws IOException {
        String c = normalize(text);
        if ((id.equals(Layout.PROXY) ? RISKY_PROXY : RISKY).matcher(c.replaceFirst("^(?i)(minecraft|bukkit|paper|spigot):", "")).matches() && !confirmed) throw Fail.confirm("这条命令影响较大，确定执行吗？\n" + c);
        String reply = consoles.run(id, c);
        return !id.equals(Layout.PROXY) && reply.isBlank() && c.matches("(?i)(luckperms:)?(lp|luckperms|perm|perms|permission|permissions)(\\s.*)?")
            ? "§7已交给 LuckPerms 处理。它的回复不会显示在这里，结果请到“权限组”页面查看。" : reply;
    }

    /** 写进操作记录的命令文字，去掉可能的密码。 */
    static String forAudit(String text) {
        String[] w = normalize(text).split("\\s+", 3);
        String first = w[0].substring(w[0].indexOf(':') + 1);
        if (!SECRET.matcher(first).matches()) return normalize(text);
        return first.equalsIgnoreCase("authme") && w.length > 1 ? w[0] + " " + w[1] + " ***" : w[0] + " ***";
    }

    private static String normalize(String text) {
        return text.strip().replaceFirst("^/+", "").strip();
    }

    private static String plain(String s) {
        String t = s.replaceAll("§.", "").strip();
        return t.isEmpty() ? "服务端没有给出原因" : t.lines().findFirst().orElse("");
    }

    private static void pause(long ms) {
        try {
            Thread.sleep(ms);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        }
    }
}
