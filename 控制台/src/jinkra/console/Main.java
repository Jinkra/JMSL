package jinkra.console;

import java.io.IOException;
import java.io.InputStream;
import java.net.BindException;
import java.net.URI;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.GeneralSecurityException;
import java.security.KeyStore;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.List;
import java.util.concurrent.TimeUnit;
import java.util.stream.Collectors;
import javax.net.ssl.KeyManagerFactory;
import javax.net.ssl.SSLContext;

/** JMSL 远程控制面板。用法：java -jar console.jar，设置在同目录的 config.properties。 */
public final class Main {
    /** 退出码 3 表示已经有一个面板在运行，run.bat 看到它就不再重试。 */
    private static final int ALREADY_RUNNING = 3;
    static final char[] PASS = Brand.get("cert-pass").toCharArray();

    private Main() {}

    public static void main(String[] args) throws Exception {
        // 断掉迟迟不发完请求的连接，避免被空连接占住；JDK 只在首次使用时读取
        System.setProperty("sun.net.httpserver.maxReqTime", "30");
        System.setProperty("sun.net.httpserver.maxRspTime", "60");
        System.setProperty("jdk.httpserver.maxConnections", "300");
        Path home = Path.of(Main.class.getProtectionDomain().getCodeSource().getLocation().toURI()).getParent();
        Config config = Config.load(home);
        try {
            Web web = new Web(config, tls(home.resolve("data"), config.origins()), Sessions.Limits.NORMAL);
            web.started(keys(home.resolve("data")));
        } catch (BindException e) {
            log("端口 " + config.port() + " 已被占用，面板可能已经在运行");
            System.exit(ALREADY_RUNNING);
        }
        log("面板已启动：" + String.join("  ", config.origins()) + "（监听 " + config.bind() + ":" + config.port() + "）");
    }

    static synchronized void log(String text) {
        System.out.println(LocalDateTime.now().format(DateTimeFormatter.ofPattern("MM-dd HH:mm:ss ")) + text);
    }

    /** 没有 cert.p12 时生成自签名证书。想用正式证书，换掉这个文件即可（格式 PKCS12，口令见 brand.properties 的 cert-pass）。 */
    static SSLContext tls(Path dir, List<String> origins) throws IOException, GeneralSecurityException {
        Path file = Files.createDirectories(dir).resolve("cert.p12");
        if (Files.exists(file)) try {
            keys(dir);
        } catch (IOException e) {
            // 别的版本生成的证书口令不同，打不开。留着原文件，重新生成一份
            Path old = dir.resolve("cert.p12.old");
            Files.move(file, old, java.nio.file.StandardCopyOption.REPLACE_EXISTING);
            log("打不开原来的证书，已改名为 " + old.getFileName() + " 并重新生成。如果那是你自己的证书，请把口令改成 " + Brand.get("cert-pass") + " 再放回去");
        }
        if (!Files.exists(file)) {
            String names = origins.stream().map(o -> URI.create(o).getHost()).distinct()
                .map(h -> (h.matches("[\\d.]+") ? "ip:" : "dns:") + h).collect(Collectors.joining(","));
            Process p = new ProcessBuilder(Path.of(System.getProperty("java.home"), "bin", "keytool").toString(),
                "-genkeypair", "-alias", "web", "-keyalg", "EC", "-groupname", "secp256r1", "-validity", "3650",
                "-dname", "CN=" + Brand.get("cert-name"), "-ext", "san=" + names, "-storetype", "PKCS12", "-keystore", file.toString(),
                "-storepass", new String(PASS)).redirectErrorStream(true).redirectOutput(ProcessBuilder.Redirect.DISCARD).start();
            try {
                if (!p.waitFor(30, TimeUnit.SECONDS) || p.exitValue() != 0) throw new IOException("keytool 生成证书失败");
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                throw new IOException(e);
            } finally {
                p.destroy();
            }
        }
        KeyManagerFactory keys = KeyManagerFactory.getInstance(KeyManagerFactory.getDefaultAlgorithm());
        keys.init(keys(dir), PASS);
        SSLContext context = SSLContext.getInstance("TLS");
        context.init(keys.getKeyManagers(), null, null);
        return context;
    }

    static KeyStore keys(Path dir) throws IOException, GeneralSecurityException {
        KeyStore store = KeyStore.getInstance("PKCS12");
        try (InputStream in = Files.newInputStream(dir.resolve("cert.p12"))) {
            store.load(in, PASS);
        }
        return store;
    }
}
