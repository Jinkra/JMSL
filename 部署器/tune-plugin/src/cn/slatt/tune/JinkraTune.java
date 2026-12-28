package cn.slatt.tune;

import com.sun.management.HotSpotDiagnosticMXBean;
import java.io.IOException;
import java.lang.management.ManagementFactory;
import java.lang.management.MemoryPoolMXBean;
import java.lang.management.MemoryType;
import java.lang.management.MemoryUsage;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import org.bukkit.Bukkit;
import org.bukkit.World;
import org.bukkit.plugin.java.JavaPlugin;

/**
 * 每 10 秒看一次每刻耗时。连续两次超过 45 毫秒就降一档：先降模拟距离（最费性能，玩家不容易察觉），到底了再降视距。
 * 低于 30 毫秒保持一段时间后按相反顺序升回来，最高到配置文件里写的值。刚升上去又卡，下次就等更久，免得来回跳。
 * 只改运行中的值，不写配置文件。插件目录里有 off 文件时恢复原值，只上报不调整。
 *
 * 动态内存：部署器把这个子服现在该用多少内存（字节）写进 heap 文件，这里改 ZGC 的 SoftMaxHeapSize。
 * 目标调低后，用不到的内存会还给系统；真不够用时仍可以超过目标，直到启动参数里的 -Xmx。
 */
public final class JinkraTune extends JavaPlugin {
    private static final double HOT = 45, CALM = 30;
    private static final int MIN_SIMULATION = 4, MIN_VIEW = 5, WAIT = 12, LONGEST = 180;

    private record Range(int view, int simulation) {}

    private final Map<UUID, Range> normal = new HashMap<>();
    private int hot, calm, wait = WAIT, sinceRaise = LONGEST;
    private final HotSpotDiagnosticMXBean vm = ManagementFactory.getPlatformMXBean(HotSpotDiagnosticMXBean.class);
    private final boolean elastic = ManagementFactory.getGarbageCollectorMXBeans().stream().anyMatch(g -> g.getName().startsWith("ZGC"));
    private long target;
    private int age;

    @Override
    public void onEnable() {
        Bukkit.getScheduler().runTaskTimer(this, this::check, 200, 200);
        if (elastic) Bukkit.getScheduler().runTaskTimerAsynchronously(this, this::resize, 1, 60);
    }

    @Override
    public void onDisable() {
        try {
            Files.deleteIfExists(getDataFolder().toPath().resolve("status.json"));
        } catch (IOException ignored) {
            // 部署器会看文件时间，留下旧文件也不会误用
        }
    }

    private void resize() {
        try {
            Path f = getDataFolder().toPath().resolve("heap");
            if (!Files.exists(f)) return;
            long want = Math.min(Long.parseLong(Files.readString(f).trim()), Runtime.getRuntime().maxMemory());
            if (want == target || want < 512L << 20) return;
            vm.setVMOption("SoftMaxHeapSize", Long.toString(want));
            boolean less = want < target || target == 0;
            target = want;
            // 几乎没有分配时 ZGC 不会主动回收，内存就还不回去。ZGC 的回收不会让游戏停下来
            if (less && Runtime.getRuntime().totalMemory() > want) System.gc();
        } catch (IOException | IllegalArgumentException e) {
            // 部署器正在写，下次再读
        }
    }

    private void check() {
        for (World w : Bukkit.getWorlds()) normal.putIfAbsent(w.getUID(), new Range(w.getViewDistance(), w.getSimulationDistance()));
        double mspt = Bukkit.getAverageTickTime();
        // 刚启动时本来就慢，第一分钟只上报，不调整
        if (++age < 6) {
            report(mspt);
            return;
        }
        sinceRaise++;
        if (Files.exists(getDataFolder().toPath().resolve("off"))) {
            for (World w : Bukkit.getWorlds()) set(w, normal.get(w.getUID()));
            hot = calm = 0;
        } else {
            hot = mspt >= HOT ? hot + 1 : 0;
            calm = mspt <= CALM ? calm + 1 : 0;
            if (hot >= 2) {
                hot = 0;
                if (step(mspt >= 60 ? -2 : -1, mspt)) wait = sinceRaise <= WAIT ? Math.min(wait * 2, LONGEST) : wait;
            } else if (calm >= wait) {
                calm = 0;
                if (step(1, mspt)) sinceRaise = 0;
                else wait = WAIT;
            }
        }
        report(mspt);
    }

    /** 所有世界一起升降。没有可调的了返回 false。 */
    private boolean step(int by, double mspt) {
        boolean simulation = false, view = false;
        for (World w : Bukkit.getWorlds()) {
            Range full = normal.get(w.getUID());
            if (by < 0) simulation |= w.getSimulationDistance() > Math.min(full.simulation, MIN_SIMULATION);
            else view |= w.getViewDistance() < full.view;
        }
        // 降的时候先降模拟距离，升的时候先升视距
        boolean useSimulation = by < 0 ? simulation : !view;
        String after = "";
        for (World w : Bukkit.getWorlds()) {
            Range full = normal.get(w.getUID());
            int v = w.getViewDistance(), s = w.getSimulationDistance();
            Range to = useSimulation ? new Range(v, Math.min(full.simulation, Math.max(Math.min(full.simulation, MIN_SIMULATION), s + by)))
                : new Range(Math.min(full.view, Math.max(Math.min(full.view, MIN_VIEW), v + by)), s);
            // 模拟距离不能比视距还大
            to = new Range(to.view, Math.min(to.simulation, to.view));
            if (to.view == v && to.simulation == s) continue;
            set(w, to);
            after += (after.isEmpty() ? "" : "，") + w.getName() + " 视距 " + to.view + "、模拟距离 " + to.simulation;
        }
        if (after.isEmpty()) return false;
        getLogger().info(String.format(Locale.ROOT, "每刻耗时 %.1f 毫秒，自动%s：%s", mspt, by < 0 ? "降低" : "恢复", after));
        return true;
    }

    private static void set(World w, Range r) {
        if (r.simulation != w.getSimulationDistance()) w.setSimulationDistance(r.simulation);
        if (r.view != w.getViewDistance()) w.setViewDistance(r.view);
    }

    private void report(double mspt) {
        // 回收后还留着的内存才是真正在用的
        long live = 0;
        for (MemoryPoolMXBean p : ManagementFactory.getMemoryPoolMXBeans()) {
            MemoryUsage u = p.getType() == MemoryType.HEAP ? p.getCollectionUsage() : null;
            if (u != null) live += u.getUsed();
        }
        World main = Bukkit.getWorlds().get(0);
        Range full = normal.get(main.getUID());
        String json = String.format(Locale.ROOT, "{\"mspt\":%.1f,\"tps\":%.1f,\"players\":%d,\"view\":%d,\"simulation\":%d,\"fullView\":%d,\"fullSimulation\":%d,\"live\":%d,\"max\":%d,\"committed\":%d,\"soft\":%d}",
            mspt, Math.min(20, Bukkit.getTPS()[0]), Bukkit.getOnlinePlayers().size(), main.getViewDistance(), main.getSimulationDistance(), full.view, full.simulation, live, Runtime.getRuntime().maxMemory(), Runtime.getRuntime().totalMemory(), elastic ? Long.parseLong(vm.getVMOption("SoftMaxHeapSize").getValue()) : 0);
        Path dir = getDataFolder().toPath();
        Bukkit.getScheduler().runTaskAsynchronously(this, () -> {
            try {
                Files.createDirectories(dir);
                Path tmp = Files.writeString(dir.resolve("status.tmp"), json);
                Files.move(tmp, dir.resolve("status.json"), StandardCopyOption.REPLACE_EXISTING);
            } catch (IOException ignored) {
                // 部署器正在读，下次再写
            }
        });
    }
}
