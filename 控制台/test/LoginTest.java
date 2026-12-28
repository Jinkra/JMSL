package jinkra.console;

import static jinkra.console.SelfTest.ORIGIN;
import static jinkra.console.SelfTest.check;
import static jinkra.console.SelfTest.get;
import static jinkra.console.SelfTest.param;
import static jinkra.console.SelfTest.post;
import static jinkra.console.SelfTest.send;

import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import com.sun.net.httpserver.HttpServer;
import java.net.InetSocketAddress;
import java.net.URI;
import java.net.http.HttpRequest;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.List;
import java.util.Properties;
import jinkra.console.SelfTest.Reply;
import jinkra.console.SelfTest.User;

/** 站务登录的测试，网站用假的。 */
final class LoginTest {
    static final String NAME = "测试站务";
    /** 假网站的状态：staff、revoked、down、not_staff、lying（返回 200 但不是站务）。 */
    private static volatile String site = "staff";
    private static volatile String challenge = "", redirect = "", code = "";
    /** 假网站最近收到的资源状态。 */
    private static volatile JsonObject report;

    private LoginTest() {}

    static Properties prepare(Path home, boolean features) throws Exception {
        Properties p = new Properties();
        p.setProperty("sso", "http://127.0.0.1:" + fakeSite().getAddress().getPort());
        p.setProperty("report-load", String.valueOf(features));
        return p;
    }

    static Reply signIn() throws Exception {
        String[] a = begin();
        return callback(a[0], a[1]);
    }

    static void login() throws Exception {
        check("资源状态默认不发给网站", report == null);
        String[] a = begin();
        check("state 不对时拒绝", callback(a[0], "x".repeat(43)).raw().headers().firstValue("location").orElse("").equals("/?error=login_failed"));
        check("登录请求只能用一次", !signedIn(callback(a[0], a[1])));
        a = begin();
        check("没有登录 cookie 时拒绝（登录 CSRF）", !signedIn(callback("", a[1])));
        for (String s : List.of("not_staff", "lying", "down", "garbage")) {
            site = s;
            a = begin();
            check("网站返回 " + s + " 时不放行", !signedIn(callback(a[0], a[1])));
        }
        site = "staff";
        String cookie = begin(true).firstValue("set-cookie").orElse("");
        check("登录 cookie 属性", cookie.contains("HttpOnly") && cookie.contains("Secure") && cookie.contains("SameSite=Lax"));
    }

    static void features(User u) throws Exception {
        for (int i = 0; i < 80 && report == null; i++) Thread.sleep(100);
        JsonObject sent = JsonParser.parseString(report.get("data").getAsString()).getAsJsonObject();
        check("资源状态会发给网站，只有七个数字", sent.keySet().equals(java.util.Set.of("at", "cpu", "memoryUsedGb", "memoryTotalGb", "uploadMbps", "tps", "mspt")));
        java.security.cert.Certificate cert = java.security.cert.CertificateFactory.getInstance("X.509").generateCertificate(
            new java.io.ByteArrayInputStream(java.util.Base64.getDecoder().decode(report.get("certificate").getAsString())));
        java.security.Signature sign = java.security.Signature.getInstance("SHA256withECDSA");
        sign.initVerify(cert);
        sign.update((Reporter.PREFIX + report.get("data").getAsString()).getBytes(StandardCharsets.UTF_8));
        check("资源状态的签名能用面板证书验证", sign.verify(java.util.Base64.getDecoder().decode(report.get("signature").getAsString())));
    }

    static void expiry() throws Exception {
        User u = SelfTest.signIn();
        site = "revoked";
        Thread.sleep(1200);
        check("撤销站务后会话失效", get("/api/me", u).status() == 401);
        site = "staff";
        u = SelfTest.signIn();
        site = "down";
        Thread.sleep(1200);
        check("网站连不上：还能看", get("/api/me", u).status() == 200);
        check("网站连不上：不能改", post("/api/command", "{\"command\":\"minecraft:list\"}", u).status() == 503);
        Thread.sleep(2000);
        check("网站一直连不上：退出登录", get("/api/me", u).status() == 401);
        String[] a = begin();
        check("网站连不上：不能新登录", !signedIn(callback(a[0], a[1])));
        site = "staff";
    }

    private static String[] begin() throws Exception {
        var h = begin(true);
        String cookie = h.firstValue("set-cookie").orElseThrow().split(";")[0], to = h.firstValue("location").orElseThrow();
        challenge = param(to, "code_challenge");
        redirect = java.net.URLDecoder.decode(param(to, "redirect_uri"), StandardCharsets.UTF_8);
        code = Sessions.random();
        return new String[] {cookie, param(to, "state")};
    }

    private static java.net.http.HttpHeaders begin(boolean ignored) throws Exception {
        return get("/login", null).raw().headers();
    }

    private static Reply callback(String cookie, String state) throws Exception {
        return send(HttpRequest.newBuilder(URI.create(ORIGIN + "/callback?code=" + code + "&state=" + state)).header("Cookie", cookie.isEmpty() ? "x=1" : cookie));
    }

    private static boolean signedIn(Reply r) {
        return r.raw().headers().allValues("set-cookie").stream().anyMatch(c -> c.startsWith("__Host-jmsl-session=") && !c.startsWith("__Host-jmsl-session=;"));
    }

    private static HttpServer fakeSite() throws Exception {
        HttpServer s = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        s.createContext("/", x -> {
            try (x) {
                JsonObject in = JsonParser.parseString(new String(x.getRequestBody().readAllBytes(), StandardCharsets.UTF_8)).getAsJsonObject();
                if (x.getRequestURI().getPath().endsWith("/report")) {
                    report = in;
                    byte[] ok = "{\"watching\":false}".getBytes(StandardCharsets.UTF_8);
                    x.sendResponseHeaders(200, ok.length);
                    x.getResponseBody().write(ok);
                    return;
                }
                boolean token = x.getRequestURI().getPath().endsWith("/token");
                int status = 200;
                String user = "{\"id\":\"u1\",\"username\":\"测试站务\",\"is_site_staff\":" + !site.equals("lying") + "}", body;
                boolean proof = !token || in.get("code").getAsString().equals(code) && in.get("redirect_uri").getAsString().equals(redirect)
                    && Sso.challenge(in.get("code_verifier").getAsString()).equals(challenge);
                if (site.equals("down")) {
                    status = 502;
                    body = "<html>bad gateway</html>";
                } else if (site.equals("garbage")) body = "[]";
                else if (!proof) {
                    status = 400;
                    body = "{\"success\":false}";
                } else if (site.equals("not_staff")) {
                    status = 403;
                    body = "{\"success\":false,\"reason\":\"not_staff\"}";
                } else body = token ? "{\"success\":true,\"grant\":\"g\",\"user\":" + user + "}"
                    : site.equals("revoked") ? "{\"success\":true,\"valid\":false,\"reason\":\"not_staff\"}" : "{\"success\":true,\"valid\":true,\"user\":" + user + "}";
                byte[] b = body.getBytes(StandardCharsets.UTF_8);
                x.sendResponseHeaders(status, b.length);
                x.getResponseBody().write(b);
            }
        });
        s.start();
        return s;
    }
}
