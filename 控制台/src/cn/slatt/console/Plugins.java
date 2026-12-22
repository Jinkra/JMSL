package cn.slatt.console;

import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Stream;
import java.util.zip.ZipEntry;
import java.util.zip.ZipFile;

/** 插件目录里的 jar。只读：名称和版本取自 jar 里的说明文件，不改动任何文件。 */
final class Plugins {
    private static final int MAX_META = 256 << 10;

    private record Info(long modified, String name, String version, String description) {}

    private final Map<Path, Info> cache = new ConcurrentHashMap<>();

    /** started 是服务的启动时间；在它之后才放进来的 jar 要重启才会加载。 */
    List<Map<String, Object>> list(Path dir, Long started) throws IOException {
        Path plugins = dir.resolve("plugins");
        List<Map<String, Object>> list = new ArrayList<>();
        if (!Files.isDirectory(plugins)) return list;
        List<Path> jars;
        try (Stream<Path> s = Files.list(plugins)) {
            jars = s.filter(p -> p.getFileName().toString().toLowerCase().endsWith(".jar")).toList();
        }
        for (Path jar : jars) {
            long modified = Files.getLastModifiedTime(jar).toMillis();
            Info i = cache.get(jar);
            if (i == null || i.modified != modified) cache.put(jar, i = read(jar, modified));
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("file", jar.getFileName().toString());
            m.put("name", i.name);
            m.put("version", i.version);
            m.put("description", i.description);
            m.put("size", Files.size(jar));
            m.put("modified", modified);
            m.put("pending", started != null && modified > started);
            m.put("broken", i.name.isEmpty());
            list.add(m);
        }
        list.sort(Comparator.comparing(m -> (m.get("name").equals("") ? m.get("file") : m.get("name")).toString().toLowerCase()));
        return list;
    }

    private static Info read(Path jar, long modified) {
        try (ZipFile z = new ZipFile(jar.toFile())) {
            ZipEntry e = z.getEntry("velocity-plugin.json");
            if (e != null && Files.notExists(jar.resolveSibling("../server.properties"))) {
                JsonObject o = JsonParser.parseString(text(z, e)).getAsJsonObject();
                return new Info(modified, string(o, "name", string(o, "id", "")), string(o, "version", ""), string(o, "description", ""));
            }
            for (String f : List.of("paper-plugin.yml", "plugin.yml")) if ((e = z.getEntry(f)) != null) {
                String y = text(z, e);
                return new Info(modified, yaml(y, "name"), yaml(y, "version"), yaml(y, "description"));
            }
        } catch (IOException | RuntimeException e) {
            // 复制到一半或损坏的 jar，当作认不出来
        }
        return new Info(modified, "", "", "");
    }

    private static String text(ZipFile z, ZipEntry e) throws IOException {
        try (var in = z.getInputStream(e)) {
            return new String(in.readNBytes(MAX_META), StandardCharsets.UTF_8);
        }
    }

    private static String string(JsonObject o, String key, String fallback) {
        return o.has(key) && o.get(key).isJsonPrimitive() ? o.get(key).getAsString() : fallback;
    }

    /** 只取顶层的单行值，够用来显示名称和版本。 */
    private static String yaml(String text, String key) {
        Matcher m = Pattern.compile("(?m)^" + key + ":[ \\t]*(.*?)[ \\t]*$").matcher(text);
        if (!m.find()) return "";
        String v = m.group(1).replaceFirst("\\s+#.*$", "");
        if (v.length() >= 2 && (v.startsWith("\"") && v.endsWith("\"") || v.startsWith("'") && v.endsWith("'"))) v = v.substring(1, v.length() - 1);
        return v.matches("[|>][-+]?") ? "" : v.length() > 160 ? v.substring(0, 160) + "…" : v;
    }
}
