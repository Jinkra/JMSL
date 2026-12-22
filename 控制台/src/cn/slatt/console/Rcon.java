package cn.slatt.console;

import java.io.ByteArrayOutputStream;
import java.io.DataInputStream;
import java.io.EOFException;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.Map;
import java.util.regex.Pattern;

/** 子服的 RCON 连接。保持长连接：每次新建连接都会在服务器日志里多两行。 */
final class Rcon {
    static final int MAX_COMMAND = 1000;
    private static final int LOGIN = 3, COMMAND = 2, MARK = 100, RESPONSE_CHUNK = 4096;
    /** LuckPerms 在后台线程回复，会零碎地混进当次或后面命令的回复里，一律去掉。 */
    private static final Pattern LUCKPERMS_LINE = Pattern.compile("(?m)^(?:§.)*\\[(?:§.)*L(?:§.)*P(?:§.)*].*\\R?");
    private final Path properties;
    private Socket socket;
    private DataInputStream in;
    private int id = 1;

    private record Packet(int id, byte[] body) {}

    Rcon(Path serverDir) {
        properties = serverDir.resolve("server.properties");
    }

    /** 执行一条命令。连接断开时：还没发出去就重连一次，已经发出去的不重发，避免执行两遍。 */
    synchronized String run(String command) {
        byte[] body = command.getBytes(StandardCharsets.UTF_8);
        if (body.length == 0 || body.length > MAX_COMMAND) throw Fail.bad("命令为空或太长");
        if (command.chars().anyMatch(Character::isISOControl)) throw Fail.bad("命令里不能有换行或控制字符");
        try {
            if (socket != null && stale()) close();
            if (socket == null) connect();
        } catch (IOException e) {
            close();
            throw new Fail(503, "连不上子服，它可能没有运行或正在启动");
        }
        try {
            int me = ++id;
            send(me, COMMAND, body);
            ByteArrayOutputStream all = new ByteArrayOutputStream();
            Packet p = read();
            all.writeBytes(p.body);
            if (p.body.length >= RESPONSE_CHUNK) {
                // 长回复会分成多包且没有结束标记：再发一个未知类型的包，收到它的回复就说明前面收完了
                int end = ++id;
                send(end, MARK, new byte[0]);
                while ((p = read()).id != end) all.writeBytes(p.body);
            }
            return LUCKPERMS_LINE.matcher(all.toString(StandardCharsets.UTF_8)).replaceAll("");
        } catch (IOException e) {
            close();
            throw new Fail(503, "子服没有及时回复，命令可能已经执行，请看日志确认");
        }
    }

    private boolean stale() {
        try {
            socket.setSoTimeout(1);
            in.read(); // 空闲时不该有数据；读到数据或连接结束都当作坏连接
            return true;
        } catch (java.net.SocketTimeoutException e) {
            return false;
        } catch (IOException e) {
            return true;
        } finally {
            try {
                socket.setSoTimeout(20_000);
            } catch (IOException ignored) {
            }
        }
    }

    private void connect() throws IOException {
        Map<String, String> p = PropsFile.values(properties);
        String password = p.getOrDefault("rcon.password", "");
        if (!"true".equals(p.get("enable-rcon")) || password.isEmpty())
            throw new Fail(503, "子服没有开启 RCON，用部署器启动它会自动开启");
        socket = new Socket();
        socket.connect(new InetSocketAddress("127.0.0.1", Integer.parseInt(p.getOrDefault("rcon.port", "25575"))), 3000);
        socket.setSoTimeout(20_000);
        in = new DataInputStream(socket.getInputStream());
        send(1, LOGIN, password.getBytes(StandardCharsets.UTF_8));
        if (read().id == -1) {
            close();
            throw new Fail(503, "RCON 密码不对，可能改过配置还没重启子服");
        }
    }

    private void send(int id, int type, byte[] body) throws IOException {
        ByteBuffer b = ByteBuffer.allocate(14 + body.length).order(ByteOrder.LITTLE_ENDIAN);
        b.putInt(10 + body.length).putInt(id).putInt(type).put(body).putShort((short) 0);
        socket.getOutputStream().write(b.array());
    }

    private Packet read() throws IOException {
        int length = Integer.reverseBytes(in.readInt());
        if (length < 10 || length > 1 << 16) throw new EOFException("RCON 数据不对");
        ByteBuffer b = ByteBuffer.wrap(in.readNBytes(length)).order(ByteOrder.LITTLE_ENDIAN);
        if (b.capacity() < length) throw new EOFException();
        int id = b.getInt();
        b.getInt();
        byte[] body = new byte[length - 10];
        b.get(body);
        return new Packet(id, body);
    }

    synchronized void close() {
        try {
            if (socket != null) socket.close();
        } catch (IOException ignored) {
        }
        socket = null;
    }
}
