package cn.slatt.console;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.function.BiConsumer;
import java.util.function.BooleanSupplier;

/** 关闭、重启、启动子服。做法和部署器一致：公告倒计时、把玩家送回大厅、留标记文件、发 stop。 */
final class Power {
    private final Config config;
    private final Layout layout;
    private final Status status;
    private final Consoles consoles;
    private volatile String step;
    /** 正在操作哪个子服，操作代理时为 proxy。 */
    private volatile String target;

    Power(Config config, Layout layout, Status status, Consoles consoles) {
        this.config = config;
        this.layout = layout;
        this.status = status;
        this.consoles = consoles;
    }

    /** 正在进行的步骤，空闲时为 null。 */
    String step() {
        return step;
    }

    String target() {
        return step == null ? null : target;
    }

    synchronized void run(String action, Layout.Server s, boolean confirmed, BiConsumer<String, Boolean> done) throws IOException {
        if (step != null) throw new Fail(409, "正在处理上一个操作：" + step);
        if (action.equals("restart-proxy")) {
            restartProxy(confirmed, done);
            return;
        }
        boolean up = status.up(s);
        switch (action) {
            case "stop", "restart" -> {
                boolean restart = action.equals("restart");
                String verb = restart ? "重启" : "关闭";
                if (!up) throw Fail.bad(s.name() + "没有在运行");
                List<String> online = status.players(s).stream().map(Status.Player::name).toList();
                Layout.Server home = home(s);
                if (!confirmed) throw Fail.confirm("确定" + verb + s.name() + "吗？" + (online.isEmpty() ? "现在没有人在线。" : "现在有 " + online.size() + " 人在线，会先公告倒计时 10 秒，然后"
                    + (home == null ? "断开连接。" : "把他们送到" + home.name() + (restart ? "，重启好再送回来。" : "。"))) + (restart ? "" : "关闭后要在这里或部署器窗口里重新启动。"));
                if (!marked(s)) {
                    // 别的项目自带的启动脚本不认标记文件，关了可能又自己启动，或停在窗口里，整件事交给部署器
                    launcher();
                    begin(s.id(), "等待部署器" + verb + s.name());
                    start(() -> {
                        Files.writeString(s.dir().resolve(".panel-start"), action);
                        await(() -> !up(s), 240, "4 分钟还没关掉，请看它的窗口");
                        if (restart) await(() -> ready(s), 300, "5 分钟还没启动好，请看它的窗口");
                        return "";
                    }, verb + s.name(), done);
                    return;
                }
                begin(s.id(), "准备" + verb + s.name());
                start(() -> stop(s, verb, restart, !online.isEmpty(), home), verb + s.name(), done);
            }
            case "start" -> {
                if (up) throw Fail.bad(s.name() + "已经在运行");
                if (s.blocked()) throw Fail.bad(s.problem());
                launcher();
                begin(s.id(), "等待部署器启动" + s.name());
                start(() -> {
                    Files.writeString(s.dir().resolve(".panel-start"), "console");
                    await(() -> ready(s), 300, "5 分钟还没启动好，请看它的窗口");
                    return "";
                }, "启动" + s.name(), done);
            }
            default -> throw Fail.bad("没有这个操作");
        }
    }

    private void launcher() throws IOException {
        Path alive = config.root().resolve("deploy/.launcher-alive");
        if (!Files.exists(alive) || System.currentTimeMillis() - Files.getLastModifiedTime(alive).toMillis() > 30_000)
            throw new Fail(503, "部署器窗口没有打开，或正停在操作界面，不能远程操作。请在服务器上打开部署器");
    }

    /** 启动脚本认不认标记文件。 */
    private static boolean marked(Layout.Server s) throws IOException {
        try (var list = Files.list(s.dir())) {
            for (Path p : list.filter(p -> p.getFileName().toString().toLowerCase().endsWith(".bat")).toList())
                if (Files.readString(p, java.nio.charset.StandardCharsets.ISO_8859_1).contains(".panel-restart")) return true;
        }
        return false;
    }

    private void restartProxy(boolean confirmed, BiConsumer<String, Boolean> done) throws IOException {
        if (layout.proxy() == null) throw Fail.bad("这里没有代理");
        if (!status.proxyUp()) throw Fail.bad("代理没有在运行，请在部署器里启动");
        if (!confirmed) {
            int online = 0;
            for (Layout.Server s : layout.servers()) if (up(s)) online += status.players(s).size();
            throw Fail.confirm("重启代理会断开所有在线玩家（现在 " + online + " 人），大约半分钟后可以重新进服。确定重启吗？");
        }
        begin(Layout.PROXY, "正在重启代理");
        start(() -> {
            consoles.run(Layout.PROXY, "shutdown");
            await(() -> !proxyUp(), 60, "1 分钟还没关掉，请看代理窗口");
            step = "等待代理重新启动";
            await(this::proxyUp, 120, "2 分钟还没启动好，请看代理窗口。它的窗口要开着才会自动重启");
            return "";
        }, "重启代理", done);
    }

    /** 重启这个子服时玩家可以先去哪里等：默认子服。它自己就是默认子服，或代理帮不上忙时为 null。 */
    private Layout.Server home(Layout.Server s) throws IOException {
        Layout.Server main = layout.main();
        boolean can = !main.id().equals(s.id()) && main.joined() && s.joined() && s.problem().isEmpty() && s.id().matches("[\\w.-]+") && main.id().matches("[\\w.-]+");
        return can && status.up(main) && status.proxyUp() && consoles.canProxy() ? main : null;
    }

    private void begin(String id, String text) {
        target = id;
        step = text;
    }

    private boolean proxyUp() {
        try {
            return status.proxyUp();
        } catch (IOException e) {
            return false;
        }
    }

    private interface Job {
        /** 返回要补充在结果后面的话。 */
        String run() throws Exception;
    }

    private void start(Job job, String name, BiConsumer<String, Boolean> done) {
        Thread.ofPlatform().daemon().name("power").start(() -> {
            try {
                done.accept(name + "：完成" + job.run(), true);
            } catch (Exception e) {
                done.accept(name + "：" + e.getMessage(), false);
            } finally {
                status.refresh();
                step = null;
            }
        });
    }

    private String stop(Layout.Server s, String verb, boolean restart, boolean busy, Layout.Server home) throws Exception {
        Rcon rcon = consoles.rcon(s);
        if (busy) for (int t : new int[] {10, 5, 3, 2, 1}) {
            step = s.name() + verb + "倒计时 " + t + " 秒";
            rcon.run("say §e[公告] §f" + s.name() + "将在 §c" + t + " §f秒后" + verb + (home == null ? "，请稍候" : "，会先送你去" + home.name()));
            Thread.sleep(t == 10 ? 5000 : t == 5 ? 2000 : 1000);
        }
        List<String> moved = List.of();
        if (busy && home != null) {
            step = "把玩家送到" + home.name();
            moved = status.players(s).stream().map(Status.Player::name).filter(n -> n.matches("[\\w.+-]+")).toList();
            send(moved, home.id());
            // 没走成的人等一会儿就算了，和没有代理时一样断开
            for (int i = 0; i < 20 && !status.players(s).isEmpty(); i++) Thread.sleep(500);
        }
        step = "正在保存并关闭" + s.name();
        Path flag = s.dir().resolve(restart ? ".panel-restart" : ".panel-stop");
        Files.writeString(flag, "console");
        try {
            rcon.run("stop");
        } catch (Fail e) {
            // 服务器来不及回复就断开是正常的；根本没连上才算失败
            if (e.getMessage().startsWith("连不上")) {
                Files.deleteIfExists(flag);
                throw e;
            }
        }
        await(() -> !up(s), 180, "3 分钟还没关掉，请看它的窗口");
        rcon.close();
        if (!restart) return "";
        step = "等待" + s.name() + "重新启动";
        await(() -> ready(s), 300, "5 分钟还没启动好，请看它的窗口");
        if (moved.isEmpty()) return "";
        step = "把玩家送回" + s.name();
        // 只送还留在那边的人，自己去了别处或已经下线的不动
        List<String> waiting = status.players(home).stream().map(Status.Player::name).filter(moved::contains).toList();
        send(waiting, s.id());
        return "，已把 " + waiting.size() + " 人送回去";
    }

    private void send(List<String> players, String to) throws IOException {
        if (!players.isEmpty()) consoles.proxy(players.stream().map(p -> "send " + p + " " + to).toList());
    }

    private boolean up(Layout.Server s) {
        try {
            return status.up(s);
        } catch (IOException e) {
            return false;
        }
    }

    /** 端口比 RCON 早几秒打开，两个都通才算启动完成。 */
    private boolean ready(Layout.Server s) {
        try {
            if (!up(s)) return false;
            status.players(s);
            return true;
        } catch (Fail e) {
            return false;
        }
    }

    private static void await(BooleanSupplier until, int seconds, String message) throws InterruptedException {
        for (int i = 0; i < seconds; i++) {
            if (until.getAsBoolean()) return;
            Thread.sleep(1000);
        }
        throw new IllegalStateException(message);
    }
}
