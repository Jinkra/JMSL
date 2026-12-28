package jinkra.console;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/** 给各个服务器发命令：子服走 RCON，代理走 JinkraConsole 插件。 */
final class Consoles {
    private final Layout layout;
    private final Map<Path, Rcon> rcons = new ConcurrentHashMap<>();

    Consoles(Layout layout) {
        this.layout = layout;
    }

    Rcon rcon(Layout.Server s) {
        return rcons.computeIfAbsent(s.dir(), Rcon::new);
    }

    /** 能选的目标：每个子服，有代理时加上代理。 */
    List<Map<String, String>> list() throws IOException {
        List<Map<String, String>> list = new ArrayList<>();
        for (Layout.Server s : layout.servers()) list.add(Map.of("id", s.id(), "name", s.name()));
        if (layout.proxy() != null) list.add(Map.of("id", Layout.PROXY, "name", "代理"));
        return list;
    }

    String name(String id) throws IOException {
        return id.equals(Layout.PROXY) ? "代理" : layout.server(id).name();
    }

    Path dir(String id) throws IOException {
        if (!id.equals(Layout.PROXY)) return layout.server(id).dir();
        Path proxy = layout.proxy();
        if (proxy == null) throw Fail.bad("这里没有代理");
        return proxy;
    }

    String run(String id, String command) throws IOException {
        if (!id.equals(Layout.PROXY)) return rcon(layout.server(id)).run(command);
        proxy(List.of(command));
        return "";
    }

    /** 代理插件的收件目录，没有代理或没装插件时为 null。 */
    private Path inbox() throws IOException {
        Path proxy = layout.proxy();
        if (proxy == null) return null;
        Path in = proxy.resolve("plugins/jinkra-console/in");
        return Files.isDirectory(in) ? in : null;
    }

    boolean canProxy() throws IOException {
        return inbox() != null;
    }

    /** 让代理把玩家直接请出整个服务器的命令，由插件写在 can-kick 里。没有或版本太旧时为空。 */
    String kick() throws IOException {
        Path in = inbox(), file = in == null ? null : in.resolveSibling("can-kick");
        if (file == null || !Files.exists(file)) return "";
        String command = Files.readString(file).strip();
        return command.isEmpty() ? Brand.get("old-kick") : command;
    }

    void proxy(List<String> commands) throws IOException {
        for (String c : commands) if (c.isEmpty() || c.length() > Rcon.MAX_COMMAND || c.chars().anyMatch(Character::isISOControl)) throw Fail.bad("命令为空、太长或含有控制字符");
        Path in = inbox();
        if (in == null) throw new Fail(503, layout.proxy() == null ? "这里没有代理" : "代理还没有装上 JinkraConsole 插件，重启一次代理后才能发命令");
        List<Path> files = new ArrayList<>();
        for (String c : commands) {
            // 先写临时文件再改名，插件不会读到写了一半的命令
            Path tmp = Files.createTempFile(in, System.currentTimeMillis() + "-", ".tmp"), file = Path.of(tmp.toString().replaceFirst("tmp$", "cmd"));
            Files.writeString(tmp, c);
            Files.move(tmp, file, StandardCopyOption.ATOMIC_MOVE);
            files.add(file);
        }
        try {
            for (int i = 0; i < 60; i++) {
                Thread.sleep(50);
                if (files.stream().noneMatch(Files::exists)) return;
            }
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        }
        boolean left = false;
        for (Path f : files) left |= Files.deleteIfExists(f);
        if (left) throw new Fail(503, "代理没有响应，命令没有执行。它可能没有运行或正在启动");
    }

    void close() {
        rcons.values().forEach(Rcon::close);
    }
}
