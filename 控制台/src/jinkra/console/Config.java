package jinkra.console;

import java.io.IOException;
import java.io.InputStream;
import java.io.Reader;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Properties;
import java.util.stream.Stream;

/** 面板设置。home 是面板目录，root 是它的上级开服目录。server 和 dbUrl 留空就自动识别。more 是全部原始设置，给登录方式用。密码只在用到时从原文件读取，不存进这里。 */
record Config(Path home, String bind, int port, List<String> origins, String server, String dbUrl, String dbUser, Properties more) {
    Path root() {
        return home.getParent();
    }

    static Config load(Path home) throws IOException {
        Path file = home.resolve("config.properties");
        if (!Files.exists(file)) try (InputStream in = Config.class.getResourceAsStream("/config.properties")) {
            Files.copy(in, file);
        }
        Properties p = new Properties();
        try (Reader in = Files.newBufferedReader(file)) {
            p.load(in);
        }
        List<String> origins = Stream.of(p.getProperty("origins", "https://localhost:8768").split(","))
            .map(o -> o.strip().replaceFirst("/$", "").toLowerCase()).filter(o -> !o.isEmpty()).toList();
        for (String o : origins)
            if (!o.matches("https://[a-z0-9.-]+(:\\d{1,5})?")) throw new IOException("origins 里的地址不对，要写成 https://地址:端口 ：" + o);
        String server = p.getProperty("server", "").strip();
        return new Config(home, p.getProperty("bind", "127.0.0.1").strip(), Integer.parseInt(p.getProperty("port", "8768").strip()),
            origins, server, p.getProperty("db.url", "").strip(), p.getProperty("db.user", "").strip(), p);
    }
}
