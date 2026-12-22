package cn.slatt.console;

import java.io.IOException;
import java.io.RandomAccessFile;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

/** 增量读取子服或代理的日志。日志里万一出现密码，返回前替换掉。 */
final class LogTail {
    private static final int FIRST = 64 << 10, CHUNK = 256 << 10;
    private final Config config;
    private final Layout layout;

    LogTail(Config config, Layout layout) {
        this.config = config;
        this.layout = layout;
    }

    /** from 是上次读到的位置，第一次传 -1。日志换新文件后 reset 为 true。 */
    Map<String, Object> read(Path dir, long from, String id) throws IOException {
        Path file = dir.resolve("logs/latest.log");
        if (!Files.exists(file)) return Map.of("text", "", "pos", 0, "id", "", "reset", true);
        try (RandomAccessFile f = new RandomAccessFile(file.toFile(), "r")) {
            long size = f.length();
            byte[] head = new byte[(int) Math.min(80, size)];
            f.readFully(head);
            // 每次开服日志第一行的时间不同，用它区分新旧文件；还没写满 80 字节时先不算数
            String now = head.length < 80 ? "" : Integer.toHexString(java.util.Arrays.hashCode(head));
            boolean reset = from < 0 || from > size || !now.equals(id);
            long start = reset ? Math.max(0, size - FIRST) : from;
            f.seek(start);
            byte[] b = new byte[(int) Math.min(CHUNK, size - start)];
            f.readFully(b);
            int begin = 0, end = b.length;
            if (reset && start > 0) while (begin < b.length && b[begin++] != '\n') ;
            while (end > begin && b[end - 1] != '\n') end--;
            return Map.of("text", clean(dir, new String(b, begin, end - begin, StandardCharsets.UTF_8)), "pos", start + end, "id", now, "reset", reset);
        }
    }

    private String clean(Path dir, String text) throws IOException {
        if (text.isEmpty()) return text;
        List<String> secrets = new ArrayList<>(List.of(secret(config.root().resolve("deploy/.db-password")), secret(config.root().resolve("deploy/.pg-superpassword"))));
        for (Layout.Server s : layout.servers()) secrets.add(PropsFile.values(s.dir().resolve("server.properties")).getOrDefault("rcon.password", ""));
        if (layout.proxy() != null) secrets.add(secret(layout.proxy().resolve("forwarding.secret")));
        for (String s : secrets) if (s.length() >= 6) text = text.replace(s, "******");
        return text;
    }

    private static String secret(Path file) throws IOException {
        return Files.exists(file) ? Files.readString(file).strip() : "";
    }
}
