package cn.slatt.console;

import java.io.DataInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.DatagramPacket;
import java.net.DatagramSocket;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Hashtable;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * 玩家能不能连上：Java 版和基岩版各查一次，走玩家真正走的路。
 * 外网地址写在 deploy\address.txt（一行，例如 play.example.com），和部署器共用；没写就只查本机。
 * 基岩版只能查到“找得到服务器”这一步，后面的 UDP 连接要真的进服才知道。
 */
final class Entrance {
    static final long EVERY = 20_000;
    private static final int WAIT = 3000;
    private static final Pattern PORT = Pattern.compile("(?ms)^bedrock:.*?^\\s+port:\\s*(\\d+)");
    private static final byte[] MAGIC = {0, -1, -1, 0, -2, -2, -2, -2, -3, -3, -3, -3, 0x12, 0x34, 0x56, 0x78};
    private final Path root;
    private final Layout layout;
    private volatile Map<String, Object> last;
    private long at;
    private boolean busy;

    Entrance(Path root, Layout layout) {
        this.root = root;
        this.layout = layout;
    }

    /** 上次的结果，过期了就在后台重查，不让页面等。还没查过时为 checking。 */
    synchronized Map<String, Object> get(boolean up) throws IOException {
        int port = layout.proxyPort(), bedrock = bedrockPort();
        String address = address();
        if (!up) {
            at = 0; // 起来以后马上重查
            last = null;
            return result(address, bedrock, "down", "down");
        }
        if (!busy && System.currentTimeMillis() - at >= EVERY) {
            busy = true;
            Thread.ofVirtual().start(() -> {
                Map<String, Object> now = null;
                try {
                    now = check(address, port, bedrock);
                } finally {
                    synchronized (this) {
                        busy = false;
                        at = System.currentTimeMillis();
                        if (now != null) last = now;
                    }
                }
            });
        }
        return last != null ? last : result(address, bedrock, "checking", "checking");
    }

    static Map<String, Object> check(String address, int port, int bedrock) {
        String host = address.replaceFirst(":\\d+$", "");
        String java = state(address, () -> java(target(address)), () -> java(new InetSocketAddress("127.0.0.1", port)));
        return result(address, bedrock, java, bedrock == 0 ? "" : state(address, () -> bedrock(host, bedrock), () -> bedrock("127.0.0.1", bedrock)));
    }

    private static Map<String, Object> result(String address, int bedrock, String java, String pe) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("java", Map.of("state", java, "address", address));
        if (bedrock != 0) m.put("bedrock", Map.of("state", pe, "address", address.replaceFirst(":\\d+$", ""), "port", bedrock));
        return m;
    }

    /** up 外网能连，local 没写外网地址但本机能连，blocked 只有外网连不上，down 本机也连不上。外网偶尔丢一次不算，失败了再试一次。 */
    private static String state(String address, Try outside, Try inside) {
        if (!address.isEmpty() && (outside.ok() || outside.ok())) return "up";
        return !inside.ok() ? "down" : address.isEmpty() ? "local" : "blocked";
    }

    private interface Try {
        void run() throws Exception;

        default boolean ok() {
            try {
                run();
                return true;
            } catch (Exception e) {
                return false;
            }
        }
    }

    String address() throws IOException {
        Path f = root.resolve("deploy/address.txt");
        String s = Files.exists(f) ? Files.readString(f).replace("\uFEFF", "").strip() : "";
        return s.matches("[A-Za-z0-9.-]+(:\\d{1,5})?") ? s : "";
    }

    /** Geyser 的端口，没装 Geyser 时为 0。 */
    int bedrockPort() throws IOException {
        Path proxy = layout.proxy();
        if (proxy == null) return 0;
        Path dir = proxy.resolve("plugins/Geyser-Velocity"), f = dir.resolve("config.yml");
        if (!Files.exists(dir)) return 0;
        Matcher m = PORT.matcher(Files.exists(f) ? Files.readString(f) : "");
        return m.find() ? Integer.parseInt(m.group(1)) : 19132;
    }

    /** 和游戏一样：地址里没写端口就先查 SRV 记录，没有再用 25565。 */
    private static InetSocketAddress target(String address) {
        int colon = address.indexOf(':');
        if (colon > 0) return new InetSocketAddress(address.substring(0, colon), Integer.parseInt(address.substring(colon + 1)));
        try {
            Hashtable<String, String> env = new Hashtable<>(Map.of("java.naming.factory.initial", "com.sun.jndi.dns.DnsContextFactory", "com.sun.jndi.dns.timeout.initial", "1500", "com.sun.jndi.dns.timeout.retries", "2"));
            var srv = new javax.naming.directory.InitialDirContext(env).getAttributes("_minecraft._tcp." + address, new String[] {"SRV"}).get("SRV");
            if (srv != null) {
                String[] p = srv.get().toString().split(" ");
                return new InetSocketAddress(p[3].replaceFirst("\\.$", ""), Integer.parseInt(p[2]));
            }
        } catch (javax.naming.NamingException e) {
            // 没有 SRV 记录
        }
        return new InetSocketAddress(address, 25565);
    }

    /** 像游戏的服务器列表那样问一次状态。只看端口不够：有的映射在服务器没开时端口也通。 */
    private static void java(InetSocketAddress to) throws IOException {
        try (Socket s = new Socket()) {
            s.connect(to, WAIT);
            s.setSoTimeout(WAIT);
            byte[] host = to.getHostString().getBytes(StandardCharsets.UTF_8);
            ByteBuffer b = ByteBuffer.allocate(host.length + 12);
            b.put((byte) (host.length + 7)).put((byte) 0).put((byte) 0x81).put((byte) 0x06).put((byte) host.length).put(host).putShort((short) to.getPort()).put((byte) 1);
            b.put((byte) 1).put((byte) 0);
            s.getOutputStream().write(b.array(), 0, b.position());
            InputStream in = s.getInputStream();
            for (int i = 0; i < 2; i++) while ((new DataInputStream(in).readByte() & 0x80) != 0) {} // 跳过长度，再跳过包号
            if (new DataInputStream(in).readByte() == 0) throw new IOException("没有内容");
        }
    }

    /** 新版 Geyser 先走 TCP（HTTP），旧版走 UDP（RakNet），有一种回应就算。给 Geyser 配了 HTTPS 证书时认不出，要用到再加。 */
    private static void bedrock(String host, int port) throws IOException {
        try (Socket s = new Socket()) {
            s.connect(new InetSocketAddress(host, port), WAIT);
            s.setSoTimeout(WAIT);
            s.getOutputStream().write(("GET / HTTP/1.1\r\nHost: " + host + "\r\nConnection: close\r\n\r\n").getBytes(StandardCharsets.US_ASCII));
            if (new String(s.getInputStream().readNBytes(5), StandardCharsets.US_ASCII).equals("HTTP/")) return;
        } catch (IOException e) {
            // 再试 UDP
        }
        try (DatagramSocket s = new DatagramSocket()) {
            s.setSoTimeout(1500);
            byte[] ask = ByteBuffer.allocate(33).put((byte) 1).putLong(System.currentTimeMillis()).put(MAGIC).putLong(2).array();
            s.send(new DatagramPacket(ask, ask.length, new InetSocketAddress(host, port)));
            DatagramPacket reply = new DatagramPacket(new byte[2048], 2048);
            s.receive(reply);
            if (reply.getData()[0] != 0x1c) throw new IOException("不是基岩版服务器");
        }
    }
}
