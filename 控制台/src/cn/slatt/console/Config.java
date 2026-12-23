package cn.slatt.console;

import java.io.IOException;
import java.io.Reader;
import java.net.URI;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Properties;
import java.util.stream.Stream;

/** 面板设置。home 是面板目录（slatt\console），root 是它的上级开服目录。server 和 dbUrl 留空就自动识别。密码只在用到时从原文件读取，不存进这里。 */
record Config(Path home, String bind, int port, List<String> origins, String sso, String server, String dbUrl, String dbUser, boolean reportLoad) {
    private static final String DEFAULTS = """
        # SLATT团队MC服务器远程控制面板 设置，改完重启面板生效

        # 监听地址。127.0.0.1 只有本机能打开；要对外开放改成 0.0.0.0
        bind=127.0.0.1
        port=8768

        # 允许使用的访问地址，多个用逗号隔开。对外开放后把外部地址加进来，例如 https://localhost:8768,https://mc.example.com:12345
        # 这里的每个地址也要加进网站的 MC_PANEL_ORIGINS，否则不能登录
        origins=https://localhost:8768

        # 登录用的网站
        sso=https://slatt.cn

        # 改成 true 后，把处理器、内存、上传带宽和 TPS（只有这几个数字）发给上面的网站，给它的状态页用。没人看时每分钟一次
        # 数字来自大厅的 PlaceholderAPI 变量 %jinkra_stats%
        report-load=false
        """;

    Path root() {
        return home.getParent();
    }

    static Config load(Path home) throws IOException {
        Path file = home.resolve("config.properties");
        if (!Files.exists(file)) Files.writeString(file, DEFAULTS);
        Properties p = new Properties();
        try (Reader in = Files.newBufferedReader(file)) {
            p.load(in);
        }
        List<String> origins = Stream.of(p.getProperty("origins", "https://localhost:8768").split(","))
            .map(o -> o.strip().replaceFirst("/$", "").toLowerCase()).filter(o -> !o.isEmpty()).toList();
        for (String o : origins)
            if (!o.matches("https://[a-z0-9.-]+(:\\d{1,5})?")) throw new IOException("origins 里的地址不对，要写成 https://地址:端口 ：" + o);
        String sso = p.getProperty("sso", "https://slatt.cn").strip().replaceFirst("/$", "");
        // 明文 http 只允许本机测试
        if (!sso.startsWith("https://") && !"127.0.0.1".equals(URI.create(sso).getHost())) throw new IOException("sso 必须是 https 地址");
        String server = p.getProperty("server", "").strip();
        return new Config(home, p.getProperty("bind", "127.0.0.1").strip(), Integer.parseInt(p.getProperty("port", "8768").strip()),
            origins, sso, server, p.getProperty("db.url", "").strip(), p.getProperty("db.user", "").strip(),
            p.getProperty("report-load", "false").strip().equals("true"));
    }
}
