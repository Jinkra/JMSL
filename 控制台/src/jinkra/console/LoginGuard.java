package jinkra.console;

import com.google.gson.Gson;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.stream.Stream;

/**
 * 登录防护（代理插件 SlattGuard）的开关、设置和管理。设置写进它的 config.properties，再让它重新读取，不用重启。
 * 和插件之间用本机文件传递：写 panel/in/*.req，等 panel/out/*.json。机器人密钥只写不读，页面和操作记录里都不会出现。
 */
final class LoginGuard {
    /** type：text、number、date、choice。 */
    record Field(String key, String group, String label, String help, String type, String fallback, int min, int max, List<String> options) {}

    private static final String ON = "enabled", GROUP = "qq.group-openid", SECRET = "qq.app-secret", SECRET_FILE = "qq-secret.txt";
    private static final List<Field> FIELDS = List.of(
        text("qq.app-id", "QQ 机器人", "AppID", "QQ 开放平台里机器人的 AppID", 20),
        text("qq.group-name", "QQ 机器人", "群名称", "玩家被拦时看到“请在……发送”。任何人都能看到，不要写群号", 30),
        text(GROUP, "QQ 机器人", "验证群", "机器人用的群编号，和群号不同。在群里发“验证”后，可以在“概况”里直接选", 64),
        choice("env.mode", "规则", "陌生环境登录", "换了省份或运营商时。刚上线建议先只记录，看几天再改", "observe", "observe=只记录，不拦", "enforce=要求 QQ 验证"),
        new Field("bind.grace-until", "规则", "老账号绑定截止日", "这天之前，没绑定 QQ 的老账号可以直接进。留空表示立即要求绑定", "date", "", 0, 10, List.of()),
        text("admins", "规则", "游戏里能用 /yz 的玩家", "用英文逗号隔开", 400),
        number("code.seconds", "规则", "验证码有效时间（秒）", "", 180, 60, 900),
        number("pass.minutes", "规则", "验证后多久内要进服（分钟）", "管理员放行也用这个时间", 10, 1, 60),
        number("limit.fails-per-ip", "限制", "同一 IP 输错几次密码后限制", "只限制这个 IP，不会锁账号", 10, 3, 100),
        number("limit.fails-minutes", "限制", "限制多久（分钟）", "", 30, 1, 1440),
        number("limit.fail-names-per-ip", "限制", "同一 IP 试错几个账号后限制", "", 3, 2, 50),
        number("limit.register-per-ip", "限制", "同一 IP 每天最多注册几个", "", 3, 1, 100),
        text("limit.ip-whitelist", "限制", "不受次数限制的 IP", "例如网吧、学校，用英文逗号隔开", 400));

    private static Field text(String key, String group, String label, String help, int max) {
        return new Field(key, group, label, help, "text", "", 0, max, List.of());
    }

    private static Field number(String key, String group, String label, String help, int fallback, int min, int max) {
        return new Field(key, group, label, help, "number", String.valueOf(fallback), min, max, List.of());
    }

    private static Field choice(String key, String group, String label, String help, String fallback, String... options) {
        return new Field(key, group, label, help, "choice", fallback, 0, 0, List.of(options));
    }

    private final Layout layout;

    LoginGuard(Layout layout) {
        this.layout = layout;
    }

    // ---------- 查看 ----------

    Map<String, Object> read() throws IOException {
        Path dir = dir();
        if (dir == null) return Map.of("installed", false);
        Map<String, Object> m = new HashMap<>();
        Path file = dir.resolve("config.properties");
        m.put("installed", true);
        m.put("configured", Files.exists(file));
        if (Files.exists(file)) {
            byte[] raw = Files.readAllBytes(file);
            Map<String, String> now = PropsFile.values(file);
            m.put("rev", rev(raw));
            m.put("on", on(now));
            m.put("secret", secret(dir, now));
            m.put("fields", FIELDS.stream().map(f -> {
                Map<String, Object> o = new LinkedHashMap<>();
                o.put("key", f.key);
                o.put("group", f.group);
                o.put("label", f.label);
                o.put("help", f.help);
                o.put("type", f.type);
                o.put("min", f.min);
                o.put("max", f.max);
                o.put("options", f.options);
                o.put("value", value(now, f));
                return o;
            }).toList());
        }
        try {
            m.put("live", ask("overview", "", "", 4));
        } catch (Fail e) {
            m.put("offline", e.getMessage());
        }
        return m;
    }

    JsonObject players(String query) throws IOException {
        if (query.length() > 32) throw Fail.bad("名字太长");
        return ask("players", query, "", 8);
    }

    JsonObject events() throws IOException {
        return ask("events", "", "", 8);
    }

    // ---------- 修改 ----------

    /** 对某个玩家或 IP 做一件事，返回结果说明。 */
    String act(String op, String name, String by, boolean confirmed) throws IOException {
        if (!name.matches("[.\\w:]{2,45}")) throw Fail.bad("名字或 IP 不对");
        String warn = switch (op) {
            case "pass" -> "放行后，" + name + " 不用 QQ 验证就能进服一次，仍要输入密码。请先确认是他本人。";
            case "freeze" -> "冻结后 " + name + " 不能进服，在线的会立即断开。";
            case "unbind" -> "解绑后 " + name + " 的常用环境也会清空，下次进服要重新绑定 QQ。只有确认是他本人要换 QQ 时才这样做。";
            case "exempt" -> name + " 以后在任何地方登录都只要密码，不再要求 QQ 验证。";
            case "unfreeze", "unexempt", "clear", "unlimit" -> null;
            default -> throw Fail.bad("没有这个操作");
        };
        if (warn != null && !confirmed) throw Fail.confirm(warn);
        JsonObject r = ask(op, name, by, 8);
        return r.has("reply") ? r.get("reply").getAsString() : "";
    }

    /** 保存设置并让插件立即换上。插件不接受时退回原来的文件。返回改了什么。 */
    synchronized String save(String rev, JsonObject changes, boolean confirmed) throws IOException {
        Path file = file();
        byte[] old = Files.readAllBytes(file);
        if (!rev(old).equals(rev)) throw new Fail(409, "设置刚被别人改过，请刷新后重试");
        Map<String, String> now = PropsFile.values(file), next = new LinkedHashMap<>();
        List<String> done = new ArrayList<>();
        for (Map.Entry<String, JsonElement> e : changes.entrySet()) {
            Field f = FIELDS.stream().filter(x -> x.key.equals(e.getKey())).findFirst().orElseThrow(() -> Fail.bad("不能修改 " + e.getKey()));
            if (!e.getValue().isJsonPrimitive()) throw Fail.bad(f.label + " 的内容不对");
            String was = value(now, f), v = check(f, e.getValue().getAsString().strip());
            if (was.equals(v)) continue;
            next.put(f.key, v);
            done.add(f.label + "：" + show(f, was) + " → " + show(f, v));
        }
        if (next.isEmpty()) throw Fail.bad("没有改动");
        if (on(now)) {
            for (String key : List.of("qq.app-id", GROUP)) if (next.getOrDefault(key, "x").isEmpty()) throw Fail.bad("登录防护开着时，" + label(key) + "不能留空");
            if (next.containsKey(GROUP) && !confirmed) throw Fail.confirm("换验证群后，已经绑定的玩家在新群里验证会被当成别人，要逐个解绑重新绑定。确定更换吗？");
            if (next.containsKey("bind.grace-until") && over(next.get("bind.grace-until")) && !confirmed) throw Fail.confirm("保存后，还没绑定 QQ 的老账号要先验证才能进服。确定吗？");
        }
        store(file, old, next);
        return String.join("；", done);
    }

    synchronized String power(boolean on, boolean confirmed) throws IOException {
        Path file = file();
        byte[] old = Files.readAllBytes(file);
        Map<String, String> now = PropsFile.values(file);
        if (on(now) == on) throw Fail.bad(on ? "已经是打开的" : "已经是关闭的");
        if (on) {
            for (String key : List.of("qq.app-id", GROUP)) if (now.getOrDefault(key, "").isBlank()) throw Fail.bad("先填好" + label(key) + "再打开");
            JsonObject live = ask("overview", "", "", 4);
            // 机器人没通就打开，没绑定的人全都进不来
            if (!live.get("ready").getAsBoolean()) throw Fail.bad("机器人还没有连好（" + live.get("bot").getAsString() + "），现在打开会让需要验证的玩家都进不来");
            if (!confirmed) throw Fail.confirm("打开后立即生效：新玩家要先在 QQ 群验证才能进服。" + (over(now.getOrDefault("bind.grace-until", "").strip()) ? "老账号绑定截止日没有填或已经过了，没绑定的老玩家也要先验证。" : "没绑定的老账号在 " + now.get("bind.grace-until").strip() + " 之前可以照常进。") + "在线的玩家不受影响。确定打开吗？");
        } else if (!confirmed) throw Fail.confirm("关闭后立即生效：进服不再需要 QQ 验证，也不再限制猜密码的 IP。绑定和记录都会保留。确定关闭吗？");
        store(file, old, Map.of(ON, String.valueOf(on)));
        return on ? "打开" : "关闭";
    }

    /** 换机器人密钥。只写进单独的文件，不返回、不记录内容。 */
    synchronized void secret(String fresh) throws IOException {
        if (!fresh.matches("[\\x21-\\x7e]{16,128}")) throw Fail.bad("密钥格式不对，请从 QQ 开放平台完整复制");
        Path file = file(), keep = file.resolveSibling(SECRET_FILE);
        byte[] old = Files.readAllBytes(file), before = Files.exists(keep) ? Files.readAllBytes(keep) : new byte[0];
        write(keep, fresh.getBytes(StandardCharsets.UTF_8));
        try {
            store(file, old, Map.of(SECRET, "", SECRET + "-file", SECRET_FILE));
        } catch (Fail | IOException e) {
            write(keep, before);
            throw e;
        }
    }

    // ---------- 设置文件 ----------

    private void store(Path file, byte[] old, Map<String, String> changes) throws IOException {
        // 备份放在插件自己的文件夹里，权限和原文件一样
        write(file.resolveSibling("config.properties.bak"), old);
        write(file, PropsFile.replace(old, changes));
        if (!running()) return; // 代理没运行，下次启动时读取
        try {
            ask("reload", "", "", 20);
        } catch (Fail e) {
            write(file, old);
            if (e.status == 504) throw new Fail(504, "插件没有及时回应，设置已退回。请看代理的控制台，必要时重启代理");
            throw new Fail(400, "插件没有接受新设置，已退回原来的：" + e.getMessage());
        }
    }

    private static void write(Path file, byte[] content) throws IOException {
        Path temp = file.resolveSibling(file.getFileName() + ".console-tmp");
        Files.write(temp, content);
        Files.move(temp, file, StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE);
    }

    private static String check(Field f, String v) {
        if (v.length() > (f.max == 0 || f.type.equals("number") ? 100 : f.max) || v.chars().anyMatch(Character::isISOControl)) throw Fail.bad(f.label + " 太长或含有特殊字符");
        switch (f.type) {
            case "number" -> {
                if (!v.matches("\\d{1,6}") || Integer.parseInt(v) < f.min || Integer.parseInt(v) > f.max) throw Fail.bad(f.label + " 要填 " + f.min + " 到 " + f.max + " 的整数");
                return String.valueOf(Integer.parseInt(v));
            }
            case "choice" -> {
                if (f.options.stream().noneMatch(o -> o.startsWith(v + "="))) throw Fail.bad(f.label + " 的选项不对");
            }
            case "date" -> {
                if (!v.isEmpty()) try {
                    LocalDate.parse(v);
                } catch (java.time.DateTimeException e) {
                    throw Fail.bad(f.label + " 的日期不对");
                }
            }
            default -> {
                String rule = switch (f.key) {
                    case "qq.app-id" -> "\\d*";
                    case "qq.group-name" -> "[^§\\\\]*";
                    case GROUP -> "[A-Za-z0-9_-]*";
                    case "admins" -> "[.\\w, ]*";
                    default -> "[0-9A-Fa-f:., ]*";
                };
                if (!v.matches(rule)) throw Fail.bad(f.label + " 里有不能用的字符");
            }
        }
        return v;
    }

    private static boolean over(String date) {
        try {
            return date.isEmpty() || !LocalDate.now(ZoneId.of("Asia/Shanghai")).isBefore(LocalDate.parse(date));
        } catch (java.time.DateTimeException e) {
            return true;
        }
    }

    private static String value(Map<String, String> now, Field f) {
        return now.getOrDefault(f.key, f.fallback).strip();
    }

    private static String show(Field f, String v) {
        return v.isEmpty() ? "（空）" : f.options.stream().filter(o -> o.startsWith(v + "=")).map(o -> o.substring(v.length() + 1)).findFirst().orElse(v);
    }

    private static String label(String key) {
        return FIELDS.stream().filter(f -> f.key.equals(key)).findFirst().orElseThrow().label;
    }

    private static boolean on(Map<String, String> now) {
        return Boolean.parseBoolean(now.getOrDefault(ON, "false").strip());
    }

    /** 有没有填过密钥，不返回内容。 */
    private static boolean secret(Path dir, Map<String, String> now) throws IOException {
        if (!now.getOrDefault(SECRET, "").isBlank()) return true;
        String name = now.getOrDefault(SECRET + "-file", "").strip();
        return !name.isEmpty() && Files.exists(dir.resolve(name)) && Files.size(dir.resolve(name)) > 0;
    }

    private static String rev(byte[] raw) {
        java.util.zip.CRC32 c = new java.util.zip.CRC32();
        c.update(raw);
        return Long.toHexString(c.getValue()) + raw.length;
    }

    /** 插件的数据文件夹。没装插件时为 null；装了但代理还没重启过时，文件夹可能还没有内容。 */
    private Path dir() throws IOException {
        Path proxy = layout.proxy();
        if (proxy == null) return null;
        Path plugins = proxy.resolve("plugins"), dir = plugins.resolve("slattguard");
        if (!Files.isDirectory(plugins)) return null;
        try (Stream<Path> s = Files.list(plugins)) {
            return s.anyMatch(p -> p.getFileName().toString().matches("(?i)SlattGuard-Velocity.*\\.jar")) ? dir : null;
        }
    }

    private Path file() throws IOException {
        Path dir = dir();
        if (dir == null) throw new Fail(503, "代理没有安装登录防护插件");
        Path file = dir.resolve("config.properties");
        if (!Files.exists(file)) throw new Fail(503, "插件还没有生成设置文件，重启一次代理后再来");
        return file;
    }

    // ---------- 和插件通信 ----------

    private boolean running() throws IOException {
        try {
            ask("overview", "", "", 4);
            return true;
        } catch (Fail e) {
            // 有回应但说出错，也算在运行，要让它重新读取设置
            return e.status == 502;
        }
    }

    private JsonObject ask(String op, String name, String by, int seconds) throws IOException {
        Path dir = dir();
        if (dir == null) throw new Fail(503, "代理没有安装登录防护插件");
        Path in = dir.resolve("panel/in"), out = dir.resolve("panel/out");
        if (!Files.isDirectory(in)) throw new Fail(503, "插件已经放好，重启一次代理后才会运行");
        JsonObject q = new JsonObject();
        q.addProperty("op", op);
        q.addProperty("name", name);
        q.addProperty("by", by);
        // 先写临时文件再改名，插件不会读到写了一半的请求
        Path tmp = Files.createTempFile(in, System.currentTimeMillis() + "-", ".tmp");
        String id = tmp.getFileName().toString().replaceFirst("\\.tmp$", "");
        Path request = in.resolve(id + ".req"), reply = out.resolve(id + ".json");
        Files.writeString(tmp, new Gson().toJson(q));
        Files.move(tmp, request, StandardCopyOption.ATOMIC_MOVE);
        try {
            for (int i = 0; i < seconds * 20; i++) {
                Thread.sleep(50);
                if (Files.exists(reply)) {
                    JsonObject o = JsonParser.parseString(Files.readString(reply)).getAsJsonObject();
                    Files.deleteIfExists(reply);
                    if (o.has("error")) throw new Fail(502, o.get("error").getAsString());
                    return o;
                }
                // 两秒都没人取走，说明代理没在运行
                if (i == 40 && Files.deleteIfExists(request)) throw new Fail(503, "登录防护没有回应，代理可能没有运行，或装上插件后还没重启");
            }
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        }
        throw new Fail(504, "登录防护处理超时，请稍后刷新看结果");
    }
}
