package cn.slatt.console;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Stream;

/**
 * 自动识别开服目录里有哪些服务，不用写配置。每次都重新读，增删子服后不用重启面板。
 * 代理：开服目录或它的下一级里有 velocity.toml 的文件夹。
 * 子服：代理 [servers] 里登记的本机地址，按同名文件夹、再按端口找到目录；加上 servers 里有 server.properties 但还没登记的文件夹。
 * 没有代理时，开服目录本身或下一级里有 server.properties 的都算。部署器的 core.ps1 用同样的规则。
 */
final class Layout {
    static final String PROXY = "proxy";
    private static final Map<String, String> NAMES = Map.ofEntries(Map.entry("lobby", "大厅"), Map.entry("hub", "大厅"), Map.entry("survival", "生存服"), Map.entry("creative", "创造服"),
        Map.entry("build", "建筑服"), Map.entry("resource", "资源服"), Map.entry("skyblock", "空岛服"), Map.entry("minigames", "小游戏服"), Map.entry("games", "小游戏服"), Map.entry("pvp", "PVP 服"), Map.entry("test", "测试服"));
    private static final Pattern ENTRY = Pattern.compile("(?m)^[ \\t]*(?:\"([^\"\\r\\n]+)\"|'([^'\\r\\n]+)'|([\\w-]+))[ \\t]*=[ \\t]*[\"']([^\"'\\r\\n]*):(\\d+)[\"']");

    /** joined 表示代理里登记过。problem 是配置上的毛病，没有时为空；blocked 表示端口被前面的子服占了，不能认作在运行。 */
    record Server(String id, String name, Path dir, int port, boolean joined, String problem, boolean blocked) {}

    private final Path root;
    private final String preferred;

    Layout(Path root, String preferred) {
        this.root = root;
        this.preferred = preferred;
    }

    /** 代理的目录，没有代理时为 null。 */
    Path proxy() throws IOException {
        if (Files.exists(root.resolve("velocity.toml"))) return root;
        return folders(root).stream().filter(p -> Files.exists(p.resolve("velocity.toml"))).findFirst().orElse(null);
    }

    /** 默认子服（大厅）排第一：名叫 lobby 或 hub 的，没有就是代理 try 里的第一个，再不然是第一个。 */
    List<Server> servers() throws IOException {
        Path proxy = proxy();
        String toml = proxy == null ? "" : Files.readString(proxy.resolve("velocity.toml"));
        List<Path> inside = new ArrayList<>(games(root.resolve("servers"))), found = new ArrayList<>(inside);
        if (Files.exists(root.resolve("server.properties"))) found.add(root);
        for (Path p : games(root)) if (!p.equals(proxy)) found.add(p);
        Map<String, Path> dirs = new LinkedHashMap<>();
        Map<String, Integer> entries = entries(toml);
        entries.forEach((name, port) -> match(found, dirs, name, port));
        Set<String> joined = new HashSet<>(dirs.keySet());
        for (Path p : proxy == null ? found : inside) if (!dirs.containsValue(p)) dirs.putIfAbsent(p.equals(root) ? "server" : p.getFileName().toString(), p);
        dirs.remove(PROXY); // 这个名字留给代理

        String main = Stream.concat(Stream.of(preferred, "lobby", "hub"), first(toml)).flatMap(n -> dirs.keySet().stream().filter(n::equalsIgnoreCase)).findFirst().orElse(null);
        List<String> ids = new ArrayList<>(dirs.keySet());
        if (main != null) ids.addFirst(ids.remove(ids.indexOf(main)));
        List<Server> list = new ArrayList<>();
        Map<Integer, String> ports = new HashMap<>();
        Set<String> names = new HashSet<>();
        for (String id : ids) {
            int port = port(dirs.get(id));
            // 文件夹用中文名时，代理里登记的是英文编号，显示还是用文件夹名
            String folder = dirs.get(id).getFileName().toString(), name = id.equals("server") && dirs.get(id).equals(root) ? "服务器" : NAMES.getOrDefault(id.toLowerCase(), folder.matches("\\p{ASCII}+") ? id : folder), used = ports.putIfAbsent(port, name);
            if (!names.add(name)) name += "（" + id + "）";
            Integer wanted = entries.get(id);
            list.add(new Server(id, name, dirs.get(id), port, joined.contains(id), used != null ? "端口 " + port + " 和" + used + "重复，要改成别的"
                : wanted != null && wanted != port ? "代理里写的端口是 " + wanted + "，和它自己的 " + port + " 不一样，玩家进不去"
                : proxy != null && !joined.contains(id) ? "还没写进代理的 velocity.toml，玩家进不去" : "", used != null));
        }
        return list;
    }

    /** 代理里登记了、但本机找不到文件夹的子服。可能在别的机器上，面板管不到。 */
    List<String> missing() throws IOException {
        Path proxy = proxy();
        if (proxy == null) return List.of();
        Set<String> have = new HashSet<>();
        for (Server s : servers()) have.add(s.id);
        Set<String> all = new HashSet<>();
        String toml = Files.readString(proxy.resolve("velocity.toml"));
        ENTRY.matcher(section(toml)).results().forEach(r -> all.add(name(r)));
        all.removeAll(have);
        all.remove(PROXY);
        return all.stream().sorted().toList();
    }

    Server main() throws IOException {
        return servers().stream().findFirst().orElseThrow(() -> new Fail(503, "没有找到子服。子服要放在开服目录的 servers 文件夹里，里面要有 server.properties"));
    }

    /** 按编号找子服，空的当作默认子服。只接受识别到的名字，不会拼出别的路径。 */
    Server server(String id) throws IOException {
        if (id == null || id.isEmpty()) return main();
        return servers().stream().filter(s -> s.id.equals(id)).findFirst().orElseThrow(() -> Fail.bad("没有这个服务器"));
    }

    int proxyPort() throws IOException {
        Path proxy = proxy();
        if (proxy == null) return -1;
        Matcher m = Pattern.compile("(?m)^bind\\s*=\\s*\"[^\"]*:(\\d+)\"").matcher(Files.readString(proxy.resolve("velocity.toml")));
        return m.find() ? Integer.parseInt(m.group(1)) : 25565;
    }

    /** LuckPerms 用的数据库。type 是它的 storage-method，只有 postgresql 能在网页上读。 */
    record Database(String type, String host, int port, String name, String user, String password) {}

    /** 第一个装了 LuckPerms 的子服，权限命令由它执行；都没装时为 null。 */
    Server permissions() throws IOException {
        return servers().stream().filter(s -> Files.exists(s.dir.resolve("plugins/LuckPerms/config.yml"))).findFirst().orElse(null);
    }

    Database database() throws IOException {
        Server s = permissions();
        if (s == null) return null;
        String text = Files.readString(s.dir.resolve("plugins/LuckPerms/config.yml")), address = yaml(text, "address"), file = "";
        Path secret = root.resolve("deploy/.db-password");
        if (Files.exists(secret)) file = Files.readString(secret).strip();
        Matcher m = Pattern.compile("(.*?)(?::(\\d+))?").matcher(address);
        m.matches();
        return new Database(yaml(text, "storage-method").toLowerCase(), m.group(1), m.group(2) == null ? 5432 : Integer.parseInt(m.group(2)), yaml(text, "database"), yaml(text, "username"),
            file.isEmpty() ? yaml(text, "password") : file);
    }

    /** 取第一个同名的值，数据库那几项在文件里排在最前面。 */
    static String yaml(String text, String key) {
        Matcher m = Pattern.compile("(?m)^[ \\t]*" + key + ":[ \\t]*(?:'([^'\\r\\n]*)'|\"([^\"\\r\\n]*)\"|([^\\s#]*))").matcher(text);
        return !m.find() ? "" : m.group(1) != null ? m.group(1) : m.group(2) != null ? m.group(2) : m.group(3);
    }

    private static int port(Path dir) {
        String s = PropsFile.values(dir.resolve("server.properties")).getOrDefault("server-port", "").strip();
        return s.matches("\\d{1,5}") ? Integer.parseInt(s) : 25565;
    }

    private static void match(List<Path> found, Map<String, Path> dirs, String name, int port) {
        Stream.concat(found.stream().filter(p -> p.getFileName().toString().equalsIgnoreCase(name)), found.stream().filter(p -> port(p) == port))
            .filter(p -> !dirs.containsValue(p)).findFirst().ifPresent(p -> dirs.put(name, p));
    }

    private static String section(String toml) {
        Matcher m = Pattern.compile("(?ms)^[ \\t]*\\[servers][ \\t]*(?:#[^\\r\\n]*)?$(.*?)(?=^[ \\t]*\\[|\\z)").matcher(toml);
        return m.find() ? m.group(1) : "";
    }

    private static String name(java.util.regex.MatchResult r) {
        return r.group(1) != null ? r.group(1) : r.group(2) != null ? r.group(2) : r.group(3);
    }

    /** 登记的本机子服和端口，按文件里的顺序。 */
    private static Map<String, Integer> entries(String toml) {
        Map<String, Integer> m = new LinkedHashMap<>();
        ENTRY.matcher(section(toml)).results().filter(r -> r.group(4).matches("(?i)127\\..*|localhost|0\\.0\\.0\\.0|\\[?::1]?")).forEach(r -> m.put(name(r), Integer.parseInt(r.group(5))));
        return m;
    }

    private static Stream<String> first(String toml) {
        Matcher m = Pattern.compile("(?ms)^[ \\t]*try[ \\t]*=[ \\t]*\\[(.*?)]").matcher(section(toml));
        return m.find() ? Pattern.compile("[\"']([^\"']+)[\"']").matcher(m.group(1)).results().map(r -> r.group(1)) : Stream.empty();
    }

    private static List<Path> folders(Path dir) throws IOException {
        if (!Files.isDirectory(dir)) return List.of();
        try (Stream<Path> list = Files.list(dir)) {
            return list.filter(Files::isDirectory).sorted().toList();
        }
    }

    private static List<Path> games(Path dir) throws IOException {
        return folders(dir).stream().filter(p -> Files.exists(p.resolve("server.properties"))).toList();
    }
}
