package cn.slatt.console;

import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import java.io.IOException;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Duration;
import java.util.Base64;

/** 和 slatt.cn 的对接：一次性授权码 + PKCE。面板不接触用户的密码和网站登录凭证。 */
final class Sso {
    enum Check { VALID, INVALID, UNKNOWN }

    record Identity(String id, String name, String grant) {}

    private final String site;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).followRedirects(HttpClient.Redirect.NEVER).build();

    Sso(String site) {
        this.site = site;
    }

    String authorizeUrl(String origin, String state, String verifier) {
        return site + "/sso/mc-panel?redirect_uri=" + URLEncoder.encode(origin + "/callback", StandardCharsets.UTF_8)
            + "&state=" + state + "&code_challenge=" + challenge(verifier);
    }

    static String challenge(String verifier) {
        try {
            return Base64.getUrlEncoder().withoutPadding().encodeToString(MessageDigest.getInstance("SHA-256").digest(verifier.getBytes(StandardCharsets.US_ASCII)));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    /** 授权码换身份。只有网站明确说是站务才放行，其余情况一律拒绝。 */
    Identity exchange(String origin, String code, String verifier) {
        JsonObject in = new JsonObject();
        in.addProperty("code", code);
        in.addProperty("redirect_uri", origin + "/callback");
        in.addProperty("code_verifier", verifier);
        HttpResponse<String> r;
        JsonObject o;
        try {
            r = post("/api/mc-panel/token", in);
            o = JsonParser.parseString(r.body()).getAsJsonObject();
        } catch (IOException | RuntimeException e) {
            throw new Fail(503, "site_down");
        }
        if (r.statusCode() >= 500 || r.statusCode() == 404) throw new Fail(503, "site_down");
        try {
            JsonObject user = o.getAsJsonObject("user");
            if (r.statusCode() == 200 && o.get("success").getAsBoolean() && user.get("is_site_staff").getAsBoolean())
                return new Identity(user.get("id").getAsString(), user.get("username").getAsString(), o.get("grant").getAsString());
        } catch (RuntimeException ignored) {
        }
        throw new Fail(403, r.statusCode() == 403 ? "not_staff" : "login_failed");
    }

    /** 复查站务标记。只有网站明确给出结果才算 VALID 或 INVALID，网络故障、报错都是 UNKNOWN。 */
    Check check(Identity who) {
        JsonObject in = new JsonObject();
        in.addProperty("grant", who.grant);
        try {
            HttpResponse<String> r = post("/api/mc-panel/check", in);
            if (r.statusCode() != 200) return Check.UNKNOWN;
            JsonObject o = JsonParser.parseString(r.body()).getAsJsonObject();
            if (!o.get("valid").getAsBoolean()) return Check.INVALID;
            JsonObject user = o.getAsJsonObject("user");
            return user.get("is_site_staff").getAsBoolean() && user.get("id").getAsString().equals(who.id) ? Check.VALID : Check.INVALID;
        } catch (IOException | RuntimeException e) {
            return Check.UNKNOWN;
        }
    }

    /** 把签过名的资源状态交给网站，返回现在有没有人在看。 */
    boolean report(JsonObject signed) throws IOException {
        HttpResponse<String> r = post("/api/monitor/minecraft/report", signed);
        if (r.statusCode() != 200) throw new IOException("网站返回 " + r.statusCode());
        try {
            return JsonParser.parseString(r.body()).getAsJsonObject().get("watching").getAsBoolean();
        } catch (RuntimeException e) {
            throw new IOException("网站的回应看不懂");
        }
    }

    private HttpResponse<String> post(String path, JsonObject body) throws IOException {
        try {
            return http.send(HttpRequest.newBuilder(URI.create(site + path)).timeout(Duration.ofSeconds(8))
                .header("Content-Type", "application/json").header("Accept", "application/json").header("User-Agent", "SLATT-MC-Console")
                .POST(HttpRequest.BodyPublishers.ofString(body.toString())).build(), HttpResponse.BodyHandlers.ofString());
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new IOException(e);
        }
    }
}
