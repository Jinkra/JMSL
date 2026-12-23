package cn.slatt.console;

import com.google.gson.Gson;
import com.google.gson.JsonObject;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.KeyStore;
import java.security.PrivateKey;
import java.security.Signature;
import java.util.Base64;

/**
 * 把大厅的资源状态发给网站的状态页。由面板往外发，不靠网站连进来：两边跨境时，连进来的方向经常丢数据。
 * 用面板证书的私钥签名，网站按证书指纹认，不需要另外设密钥。
 */
final class Reporter {
    static final String PREFIX = "mc-load:"; // 和证书的其他用途分开
    private static final long IDLE = 60_000, WATCHED = 10_000;
    private final Status status;
    private final Sso sso;
    private final PrivateKey key;
    private final String algorithm, certificate;
    private String problem = "";

    Reporter(Status status, Sso sso, KeyStore keys) throws GeneralSecurityException {
        this.status = status;
        this.sso = sso;
        String alias = keys.aliases().nextElement();
        key = (PrivateKey) keys.getKey(alias, Main.PASS);
        algorithm = key.getAlgorithm().equals("RSA") ? "SHA256withRSA" : "SHA256withECDSA";
        certificate = Base64.getEncoder().encodeToString(keys.getCertificate(alias).getEncoded());
    }

    void start() {
        Thread.ofPlatform().daemon().name("report").start(() -> {
            while (true) {
                long wait = IDLE;
                try {
                    if (send()) wait = WATCHED;
                    if (!problem.isEmpty()) Main.log("资源状态恢复发送");
                    problem = "";
                } catch (IOException | GeneralSecurityException | RuntimeException e) {
                    // 同一个原因只记一次，免得刷屏
                    String now = String.valueOf(e.getMessage());
                    if (!now.equals(problem)) Main.log("资源状态没有发给网站：" + now);
                    problem = now;
                }
                try {
                    Thread.sleep(wait);
                } catch (InterruptedException e) {
                    return;
                }
            }
        });
    }

    /** 发一次，返回现在有没有人在看。 */
    boolean send() throws IOException, GeneralSecurityException {
        String data = new Gson().toJson(status.load());
        Signature s = Signature.getInstance(algorithm);
        s.initSign(key);
        s.update((PREFIX + data).getBytes(StandardCharsets.UTF_8));
        JsonObject o = new JsonObject();
        o.addProperty("data", data);
        o.addProperty("signature", Base64.getEncoder().encodeToString(s.sign()));
        o.addProperty("certificate", certificate);
        return sso.report(o);
    }
}
