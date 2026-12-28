package cn.slatt.console;

import com.google.gson.GsonBuilder;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.time.format.DateTimeParseException;
import java.time.format.ResolverStyle;
import java.util.LinkedHashMap;
import java.util.Map;

/**
 * 子服的定时开放。设置和部署器共用 deploy\schedule.json（格式见部署器的 schedule.ps1），这里只改设置；
 * 部署器每两秒读一次，到点启动、提醒、关闭都由它做，所以它的窗口要开着。
 */
final class Schedule {
    private static final DateTimeFormatter TIME = DateTimeFormatter.ofPattern("uuuu-MM-dd HH:mm").withResolverStyle(ResolverStyle.STRICT);
    private final Path file, alive;
    private final Layout layout;

    Schedule(Path root, Layout layout) {
        file = root.resolve("deploy/schedule.json");
        alive = root.resolve("deploy/.launcher-alive");
        this.layout = layout;
    }

    /** 每个设过的子服：on、from、to（北京时间）。 */
    Map<String, Object> list() throws IOException {
        Map<String, Object> m = new LinkedHashMap<>();
        JsonObject all = read();
        for (String id : all.keySet()) if (all.get(id).isJsonObject() && all.getAsJsonObject(id).has("From") && all.getAsJsonObject(id).has("To")) {
            JsonObject e = all.getAsJsonObject(id);
            m.put(id, Map.of("on", e.has("On") && e.get("On").getAsBoolean(), "from", e.get("From").getAsString(), "to", e.get("To").getAsString()));
        }
        return m;
    }

    /** 部署器窗口是不是开着，没开的话到点不会动作。 */
    boolean working() throws IOException {
        return Files.exists(alive) && System.currentTimeMillis() - Files.getLastModifiedTime(alive).toMillis() < 30_000;
    }

    /** 规则和部署器的 Set-Schedule 一样。返回写进操作记录的说明。 */
    synchronized String save(Layout.Server s, boolean on, String from, String to) throws IOException {
        if (s.id().equals(layout.main().id())) throw Fail.bad(s.name() + "不能定时关，玩家要先进" + s.name());
        LocalDateTime a = time(from), b = time(to), now = now();
        if (!b.isAfter(a)) throw Fail.bad("结束时间要晚于开始时间");
        if (on && !b.isAfter(now)) throw Fail.bad("结束时间已经过了");
        JsonObject e = new JsonObject();
        e.addProperty("On", on);
        e.addProperty("From", from);
        e.addProperty("To", to);
        // 保存时不在开放时间里，就当作已经关过：正开着的不去关它，下一次到点再管
        e.addProperty("Last", on && !a.isAfter(now) ? "" : "closed");
        write(s.id(), e);
        return s.name() + "：" + (on ? from + " 到 " + to : "不再定时");
    }

    /** 正在开放时往后延长，返回新的结束时间。 */
    synchronized String extend(Layout.Server s, long minutes) throws IOException {
        if (minutes < 1 || minutes > 1440) throw Fail.bad("一次最多延长一天");
        JsonObject all = read(), e = all.has(s.id()) ? all.getAsJsonObject(s.id()) : null;
        LocalDateTime now = now();
        if (e == null || !e.get("On").getAsBoolean() || time(e.get("From").getAsString()).isAfter(now) || !time(e.get("To").getAsString()).isAfter(now)) throw Fail.bad(s.name() + "现在不在开放时间里");
        String to = time(e.get("To").getAsString()).plusMinutes(minutes).format(TIME);
        e.addProperty("To", to);
        write(s.id(), e);
        return to;
    }

    private static LocalDateTime now() {
        return LocalDateTime.now(ZoneOffset.ofHours(8));
    }

    private static LocalDateTime time(String s) {
        try {
            return LocalDateTime.parse(s, TIME);
        } catch (DateTimeParseException e) {
            throw Fail.bad("日期或时间不对，请检查年月日和时分");
        }
    }

    private JsonObject read() throws IOException {
        if (!Files.exists(file)) return new JsonObject();
        for (int i = 0; ; i++) try {
            return JsonParser.parseString(Files.readString(file).replace("\uFEFF", "")).getAsJsonObject();
        } catch (IOException | RuntimeException e) {
            // 可能正好碰上部署器在写
            if (i == 5) throw new Fail(503, "读不懂定时开放的设置 deploy\\schedule.json，请在部署器里检查");
            pause();
        }
    }

    /** 只换这一个子服的，其余原样保留。部署器也会写这个文件，写完再看一眼，被盖掉就重写。 */
    private void write(String id, JsonObject entry) throws IOException {
        Path temp = file.resolveSibling("schedule.json.console-tmp");
        for (int i = 0; i < 10; i++) {
            JsonObject all = read();
            if (i > 0 && same(all, id, entry)) return;
            all.add(id, entry);
            Files.write(temp, new GsonBuilder().setPrettyPrinting().create().toJson(all).getBytes(StandardCharsets.UTF_8));
            try {
                Files.move(temp, file, StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE);
            } catch (java.nio.file.AccessDeniedException e) {
                // 部署器正在读，稍后再来
            }
            pause();
        }
        if (!same(read(), id, entry)) throw new Fail(503, "定时开放的设置正被占用，没有保存，请再试一次");
    }

    /** Last 会被部署器更新，不比较。 */
    private static boolean same(JsonObject all, String id, JsonObject entry) {
        if (!all.has(id)) return false;
        JsonObject e = all.getAsJsonObject(id);
        for (String k : new String[] {"On", "From", "To"}) if (!entry.get(k).equals(e.get(k))) return false;
        return true;
    }

    private static void pause() {
        try {
            Thread.sleep(150);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        }
    }
}
