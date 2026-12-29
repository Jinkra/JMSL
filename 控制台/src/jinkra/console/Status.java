package jinkra.console;

import com.sun.management.OperatingSystemMXBean;
import java.io.IOException;
import java.lang.management.ManagementFactory;
import java.nio.charset.StandardCharsets;
import java.nio.file.FileStore;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Deque;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** 运行状态。只在有人打开面板时每 5 秒采集一次，平时不占用服务器。 */
final class Status {
    private static final long EVERY = 5000, WATCHED = 30_000, KEEP = 15 * 60_000;
    private static final Pattern PLAYER = Pattern.compile("(\\S+) \\(([0-9a-f-]{36})\\)");
    private final Config config;
    private final Layout layout;
    private final Consoles consoles;
    private final Entrance entrance;
    private final OperatingSystemMXBean os = (OperatingSystemMXBean) ManagementFactory.getOperatingSystemMXBean();
    private final Map<Long, long[]> cpu = new HashMap<>();
    private final Deque<Map<String, Object>> history = new ArrayDeque<>();
    private static final Pattern LOAD = Pattern.compile("memory=([\\d.]+)/([\\d.]+) cpu=([\\d.]+) upload=([\\d.]+) tps=([\\d.]+) mspt=([\\d.]+)");
    private static final Pattern CLOSED = Pattern.compile("Stopping (the )?server|Shutting down the proxy");
    private final Object loadLock = new Object();
    private Map<String, Object> load;
    private long loadAt;
    private volatile long asked;
    private volatile Map<String, Object> last;

    record Player(String name, String uuid) {}

    Status(Config config, Layout layout, Consoles consoles) {
        this.config = config;
        this.layout = layout;
        this.consoles = consoles;
        entrance = new Entrance(config.root(), layout);
        Thread.ofPlatform().daemon().name("status").start(this::loop);
    }

    private void loop() {
        while (true) {
            try {
                if (System.currentTimeMillis() - asked < WATCHED) collect();
                Thread.sleep(EVERY);
            } catch (InterruptedException e) {
                return;
            } catch (Exception e) {
                Main.log("采集状态出错：" + e);
                try {
                    Thread.sleep(EVERY);
                } catch (InterruptedException x) {
                    return;
                }
            }
        }
    }

    Map<String, Object> get() throws IOException {
        long now = System.currentTimeMillis();
        boolean cold = now - asked > WATCHED;
        asked = now;
        if (last == null || cold) collect();
        return last;
    }

    /** 发给网站的资源状态，向大厅问一次。5 秒内重复取用同一份，取不到也一样。 */
    Map<String, Object> load() throws IOException {
        synchronized (loadLock) {
            long now = System.currentTimeMillis();
            if (now - loadAt >= EVERY) {
                loadAt = now;
                load = null;
                for (Layout.Server s : layout.servers()) {
                    if (s.blocked()) continue;
                    try {
                        Matcher m = LOAD.matcher(consoles.rcon(s).run("papi parse --null %jinkra_stats%"));
                        if (!m.find()) continue;
                        load = new LinkedHashMap<>();
                        load.put("at", now);
                        String[] names = {"memoryUsedGb", "memoryTotalGb", "cpu", "uploadMbps", "tps", "mspt"};
                        for (int i = 0; i < names.length; i++) load.put(names[i], Double.parseDouble(m.group(i + 1)));
                        break;
                    } catch (Fail e) {
                        // 这个子服没有运行，看下一个
                    }
                }
            }
            if (load == null) throw new Fail(503, "暂时读取不到资源状态");
            return load;
        }
    }

    /** 开关服之后立刻更新，不等下一次采集。 */
    void refresh() {
        try {
            collect();
        } catch (IOException | RuntimeException e) {
            Main.log("采集状态出错：" + e);
        }
    }

    boolean up(Layout.Server s) throws IOException {
        return !s.blocked() && listening().containsKey(s.port());
    }

    /** 子服进程的启动时间，没在运行时为 null。 */
    Long started(Layout.Server s) throws IOException {
        return s.blocked() ? null : started(s.port());
    }

    Long proxyStarted() throws IOException {
        return started(layout.proxyPort());
    }

    boolean proxyUp() throws IOException {
        return listening().containsKey(layout.proxyPort());
    }

    private static Long started(int port) throws IOException {
        Long pid = listening().get(port);
        return pid == null ? null : ProcessHandle.of(pid).flatMap(p -> p.info().startInstant()).map(Instant::toEpochMilli).orElse(null);
    }

    List<Player> players(Layout.Server s) {
        List<Player> list = new ArrayList<>();
        Matcher m = PLAYER.matcher(consoles.rcon(s).run("minecraft:list uuids"));
        while (m.find()) list.add(new Player(m.group(1), m.group(2)));
        return list;
    }

    private synchronized void collect() throws IOException {
        long now = System.currentTimeMillis();
        if (last != null && now - (long) last.get("time") < 1000) return;
        Map<Integer, Long> ports = listening();
        Map<Long, Long> memory = memory();
        List<Layout.Server> servers = layout.servers();
        List<Map<String, Object>> list = new ArrayList<>();
        for (Layout.Server s : servers) {
            Map<String, Object> m = process(s.blocked() ? null : ports.get(s.port()), memory);
            m.put("id", s.id());
            m.put("name", s.name());
            m.put("port", s.port());
            m.put("joined", s.joined());
            m.put("problem", s.problem());
            m.put("players", List.of());
            if (!(boolean) m.get("up") && !s.blocked()) m.put("state", halted(s.dir()));
            list.add(m);
        }
        // 一个子服卡住不拖慢其他的
        java.util.stream.IntStream.range(0, list.size()).parallel().forEach(i -> game(servers.get(i), list.get(i)));
        int online = 0;
        Map<String, Object> each = new LinkedHashMap<>(), point = new LinkedHashMap<>(), all = new LinkedHashMap<>();
        for (Map<String, Object> m : list) {
            int n = ((List<?>) m.get("players")).size();
            online += n;
            Map<String, Object> p = new LinkedHashMap<>();
            for (String k : List.of("tps", "mspt")) if (m.containsKey(k)) p.put(k, m.get(k));
            p.put("players", n);
            each.put((String) m.get("id"), p);
        }
        double load = Math.max(0, os.getCpuLoad());
        long total = os.getTotalMemorySize(), used = total - os.getFreeMemorySize();
        FileStore disk = Files.getFileStore(config.root());
        point.put("time", now);
        point.put("cpu", load);
        point.put("memory", used);
        point.put("players", online);
        point.put("servers", each);
        history.add(point);
        while ((long) history.peek().get("time") < now - KEEP) history.poll();
        all.put("time", now);
        if (layout.proxy() != null) {
            Map<String, Object> m = process(ports.get(layout.proxyPort()), memory);
            if (!(boolean) m.get("up")) m.put("state", halted(layout.proxy()));
            all.put("proxy", m);
        }
        all.put("servers", list);
        if (layout.proxy() != null) all.put("entrance", entrance.get(ports.containsKey(layout.proxyPort())));
        Layout.Database db = layout.database();
        if (db != null && db.type().equals("postgresql")) all.put("database", Map.of("up", db.host().matches("localhost|127\\..*") ? ports.containsKey(db.port()) : reachable(db.host(), db.port())));
        all.put("missing", layout.missing());
        all.put("cpu", load);
        all.put("memory", Map.of("used", used, "total", total));
        all.put("disk", Map.of("used", disk.getTotalSpace() - disk.getUsableSpace(), "total", disk.getTotalSpace()));
        all.put("history", List.copyOf(history));
        last = all;
    }

    /** 端口没开的服务是什么情况：stopped 正常关着，starting 正在启动，crashed 意外停止。只看日志末尾。 */
    static String halted(Path dir) {
        Path file = dir.resolve("logs/latest.log");
        try (var in = Files.newByteChannel(file)) {
            in.position(Math.max(0, in.size() - 32768));
            String tail = new String(java.nio.channels.Channels.newInputStream(in).readAllBytes(), StandardCharsets.UTF_8);
            if (tail.isBlank() || CLOSED.matcher(tail).find()) return "stopped";
            // 启动时插件可能几十秒不写日志，多等一会儿再算出问题
            return System.currentTimeMillis() - Files.getLastModifiedTime(file).toMillis() < 90_000 ? "starting" : "crashed";
        } catch (IOException e) {
            return "stopped";
        }
    }

    /** 向一个子服问在线玩家、TPS 和每刻耗时。 */
    private void game(Layout.Server s, Map<String, Object> m) {
        if (!(boolean) m.get("up")) return;
        Rcon rcon = consoles.rcon(s);
        try {
            m.put("players", players(s));
            m.put("maxPlayers", Integer.parseInt(PropsFile.values(s.dir().resolve("server.properties")).getOrDefault("max-players", "20")));
            double[] tps = numbers(rcon.run("tps")), mspt = numbers(rcon.run("mspt"));
            // tps：5 秒、1、5、15 分钟；mspt：每段依次是平均、最小、最大。取最后几个数，跳过标题里的 5s、1m
            if (tps.length >= 3) m.put("tps", Math.min(20, tps[Math.max(0, tps.length - 4)]));
            if (mspt.length >= 9) {
                m.put("mspt", mspt[mspt.length - 9]);
                m.put("msptMax", mspt[mspt.length - 7]);
            }
        } catch (Fail | NumberFormatException e) {
            m.put("note", e.getMessage());
        }
    }

    private static boolean reachable(String host, int port) {
        try (java.net.Socket s = new java.net.Socket()) {
            s.connect(new java.net.InetSocketAddress(host, port), 800);
            return true;
        } catch (IOException e) {
            return false;
        }
    }

    private static double[] numbers(String text) {
        return Pattern.compile("(?<![\\w.])\\d+(\\.\\d+)?(?![\\w.])").matcher(text.replaceAll("§.", " ")).results()
            .mapToDouble(r -> Double.parseDouble(r.group())).toArray();
    }

    private Map<String, Object> process(Long pid, Map<Long, Long> memory) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("up", pid != null);
        if (pid == null) return m;
        m.put("memory", memory.get(pid));
        ProcessHandle.of(pid).ifPresent(p -> {
            p.info().startInstant().ifPresent(t -> m.put("started", t.toEpochMilli()));
            p.info().totalCpuDuration().ifPresent(d -> {
                long[] now = {System.nanoTime(), d.toNanos()}, old = cpu.put(pid, now);
                if (old != null && now[0] > old[0]) m.put("cpu", (double) (now[1] - old[1]) / (now[0] - old[0]) / os.getAvailableProcessors());
            });
        });
        return m;
    }

    /** 正在监听的端口和对应进程号。 */
    static Map<Integer, Long> listening() throws IOException {
        Map<Integer, Long> m = new HashMap<>();
        for (String line : output("netstat.exe", "-ano", "-p", "TCP")) {
            String[] c = line.strip().split("\\s+");
            // 对端端口为 0 的就是监听，不依赖系统语言
            if (c.length >= 5 && c[2].endsWith(":0")) m.put(Integer.parseInt(c[1].substring(c[1].lastIndexOf(':') + 1)), Long.parseLong(c[4]));
        }
        return m;
    }

    private static Map<Long, Long> memory() throws IOException {
        Map<Long, Long> m = new HashMap<>();
        for (String line : output("tasklist.exe", "/FI", "IMAGENAME eq java.exe", "/FO", "CSV", "/NH")) {
            String[] c = line.split("\",\"");
            if (c.length >= 5) m.put(Long.parseLong(c[1]), Long.parseLong(c[4].replaceAll("\\D", "")) * 1024);
        }
        return m;
    }

    /** 只运行写死的系统查询命令，不接受任何外部输入。 */
    private static List<String> output(String program, String... args) throws IOException {
        List<String> command = new ArrayList<>(List.of(Path.of(System.getenv().getOrDefault("SystemRoot", "C:\\Windows"), "System32", program).toString()));
        command.addAll(List.of(args));
        Process p = new ProcessBuilder(command).redirectError(ProcessBuilder.Redirect.DISCARD).start();
        p.getOutputStream().close();
        return new String(p.getInputStream().readAllBytes(), StandardCharsets.ISO_8859_1).lines().toList();
    }
}
