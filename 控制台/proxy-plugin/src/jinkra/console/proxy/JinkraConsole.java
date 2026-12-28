package jinkra.console.proxy;

import com.google.inject.Inject;
import com.velocitypowered.api.event.Subscribe;
import com.velocitypowered.api.event.proxy.ProxyInitializeEvent;
import com.velocitypowered.api.plugin.annotation.DataDirectory;
import com.velocitypowered.api.proxy.ProxyServer;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.concurrent.TimeUnit;
import java.util.stream.Stream;
import net.kyori.adventure.text.Component;
import org.slf4j.Logger;

/**
 * 执行网页管理控制台交来的命令。Velocity 没有 RCON，所以用本机文件传递：
 * 面板把命令写成 plugins/jinkra-console/in/*.cmd，这里先删文件再以控制台身份执行，回复进代理日志。
 */
public final class JinkraConsole {
    private static final String KICK = "jmsl-kick";
    private final ProxyServer proxy;
    private final Logger log;
    private final Path in;

    @Inject
    public JinkraConsole(ProxyServer proxy, Logger log, @DataDirectory Path data) {
        this.proxy = proxy;
        this.log = log;
        in = data.resolve("in");
    }

    @Subscribe
    public void onStart(ProxyInitializeEvent event) throws IOException {
        Files.createDirectories(in);
        for (Path p : commands()) Files.deleteIfExists(p); // 代理没运行时留下的命令不补执行
        Files.writeString(in.resolveSibling("can-kick"), KICK); // 告诉面板用这个命令踢人
        proxy.getScheduler().buildTask(this, this::poll).repeat(200, TimeUnit.MILLISECONDS).schedule();
    }

    private synchronized void poll() {
        try {
            for (Path p : commands()) {
                String command = Files.readString(p).strip();
                // 面板等不到执行会自己删掉文件；谁删成功谁说了算，不会超时后又执行
                if (!Files.deleteIfExists(p) || command.isEmpty()) continue;
                if (command.startsWith(KICK + " ")) {
                    kick(command.split(" ", 3));
                    continue;
                }
                proxy.getCommandManager().executeAsync(proxy.getConsoleCommandSource(), command).whenComplete((known, error) -> {
                    if (error != null) log.error("网页控制台的命令执行出错", error);
                    else if (!known) log.warn("代理没有这个命令");
                });
            }
        } catch (IOException e) {
            log.warn("读取网页控制台的命令失败：{}", e.toString());
        }
    }

    /** 把玩家请出整个服务器。没有注册成命令，只有能写本机文件的面板用得到。 */
    private void kick(String[] words) {
        String reason = words.length > 2 && !words[2].isBlank() ? words[2].strip() : "你被管理员请出了服务器";
        proxy.getPlayer(words[1]).ifPresent(p -> {
            p.disconnect(Component.text(reason));
            log.info("网页控制台踢出了 {}：{}", words[1], reason);
        });
    }

    private List<Path> commands() throws IOException {
        try (Stream<Path> list = Files.list(in)) {
            return list.filter(p -> p.toString().endsWith(".cmd")).sorted().toList();
        }
    }
}
