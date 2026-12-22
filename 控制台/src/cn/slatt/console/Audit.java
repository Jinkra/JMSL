package cn.slatt.console;

import com.google.gson.Gson;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import java.io.IOException;
import java.io.RandomAccessFile;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.nio.file.StandardOpenOption;
import java.util.ArrayList;
import java.util.List;

/** 操作记录，一行一条 JSON，只追加不修改。面板里没有删除记录的功能。 */
final class Audit {
    private static final long MAX_FILE = 10L << 20;
    private static final int READ_TAIL = 512 << 10;
    private final Path file;

    Audit(Path home) throws IOException {
        file = Files.createDirectories(home.resolve("data")).resolve("audit.log");
    }

    synchronized void add(String user, String uid, String ip, String action, String detail, boolean ok) {
        JsonObject o = new JsonObject();
        o.addProperty("time", System.currentTimeMillis());
        o.addProperty("user", user);
        o.addProperty("uid", uid);
        o.addProperty("ip", ip);
        o.addProperty("action", action);
        o.addProperty("detail", detail);
        o.addProperty("ok", ok);
        try {
            if (Files.exists(file) && Files.size(file) > MAX_FILE)
                Files.move(file, file.resolveSibling("audit-" + System.currentTimeMillis() + ".log"), StandardCopyOption.ATOMIC_MOVE);
            Files.writeString(file, new Gson().toJson(o) + "\n", StandardOpenOption.CREATE, StandardOpenOption.APPEND);
        } catch (IOException e) {
            Main.log("操作记录写入失败：" + e);
        }
    }

    /** 最近的记录，新的在前。 */
    synchronized List<JsonElement> recent(int limit) throws IOException {
        List<JsonElement> out = new ArrayList<>();
        if (!Files.exists(file)) return out;
        byte[] b;
        long skip;
        try (RandomAccessFile f = new RandomAccessFile(file.toFile(), "r")) {
            skip = Math.max(0, f.length() - READ_TAIL);
            f.seek(skip);
            b = new byte[(int) (f.length() - skip)];
            f.readFully(b);
        }
        String[] lines = new String(b, StandardCharsets.UTF_8).split("\n");
        for (int i = lines.length - 1; i >= (skip > 0 ? 1 : 0) && out.size() < limit; i--) {
            try {
                out.add(JsonParser.parseString(lines[i]).getAsJsonObject());
            } catch (RuntimeException ignored) {
                // 断电可能留下半行
            }
        }
        return out;
    }
}
