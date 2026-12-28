package jinkra.console;

import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import com.sun.net.httpserver.HttpExchange;
import java.io.IOException;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.KeyStore;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Duration;
import java.util.Base64;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/** 和 slatt.cn 的对接：一次性授权码 + PKCE。面板不接触用户的密码和网站登录凭证。 */
final class Sso implements Login {
    private record Pending(String origin, String state, String verifier, long created) {}

    private static final String LOGIN = "__Host-jmsl-login";
    private static final long LOGIN_TIME = 10 * 60_000;
    private static final int MAX_PENDING = 2000;
    private final Map<String, Pending> pending = new ConcurrentHashMap<>();
    private final boolean report;
    private final String site;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).followRedirects(HttpClient.Redirect.NEVER).build();

    Sso(Config config) throws IOException {
        site = config.more().getProperty("sso", "https://slatt.cn").strip().replaceFirst("/$", "");
        // 明文 http 只允许本机测试
        if (!site.startsWith("https://") && !"127.0.0.1".equals(URI.create(site).getHost())) throw new IOException("sso 必须是 https 地址");
        report = config.more().getProperty("report-load", "false").strip().equals("true");
    }

    /** 设置里打开了才把资源状态发给网站。 */
    @Override
    public void started(Status status, KeyStore keys) throws GeneralSecurityException {
        if (report) new Reporter(status, this, keys).start();
    }

    @Override
    public boolean page(Web web, HttpExchange x, String path, String origin, String ip) throws IOException {
        if (!path.equals("/login") && !path.equals("/callback")) return false;
        try {
            if (path.equals("/login")) begin(web, x, origin, ip);
            else callback(web, x, ip);
        } catch (Fail e) {
            Web.redirect(x, "/?error=" + (e.status == 429 ? "busy" : e.getMessage().matches("[a-z_]+") ? e.getMessage() : "login_failed"));
        }
        return true;
    }

    private void begin(Web web, HttpExchange x, String origin, String ip) throws IOException {
        web.limit("login " + ip, 30);
        long now = System.currentTimeMillis();
        pending.values().removeIf(p -> now - p.created > LOGIN_TIME);
        if (pending.size() >= MAX_PENDING) throw new Fail(429, "busy");
        Pending p = new Pending(origin, Sessions.random(), Sessions.random(), now);
        String id = Sessions.random();
        pending.put(id, p);
        // Lax：从 slatt.cn 跳回来时还要能带上
        Web.cookie(x, LOGIN, id, "Lax", 600);
        Web.redirect(x, authorizeUrl(origin, p.state, p.verifier));
    }

    private void callback(Web web, HttpExchange x, String ip) throws IOException {
        web.limit("login-callback " + ip, 30);
        String id = Web.cookie(x, LOGIN);
        Pending p = id == null ? null : pending.remove(id); // 每次登录请求只能用一次
        Web.cookie(x, LOGIN, "", "Lax", 0);
        Map<String, String> q = Web.query(x);
        String state = q.getOrDefault("state", ""), code = q.getOrDefault("code", "");
        if (p == null || System.currentTimeMillis() - p.created > LOGIN_TIME || !Web.same(p.state, state) || !code.matches("[A-Za-z0-9_-]{20,200}")) throw new Fail(400, "login_failed");
        Identity who;
        try {
            who = exchange(p.origin, code, p.verifier);
        } catch (Fail e) {
            web.audit("（未登录）", "", ip, "登录", "被拒绝：" + Map.of("not_staff", "不是站务或账号不可用", "site_down", "连不上网站").getOrDefault(e.getMessage(), "授权码无效"), false);
            throw e;
        }
        web.open(x, who, ip);
        Web.redirect(x, "/");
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
    @Override
    public Check check(Identity who) {
        JsonObject in = new JsonObject();
        in.addProperty("grant", who.grant());
        try {
            HttpResponse<String> r = post("/api/mc-panel/check", in);
            if (r.statusCode() != 200) return Check.UNKNOWN;
            JsonObject o = JsonParser.parseString(r.body()).getAsJsonObject();
            if (!o.get("valid").getAsBoolean()) return Check.INVALID;
            JsonObject user = o.getAsJsonObject("user");
            return user.get("is_site_staff").getAsBoolean() && user.get("id").getAsString().equals(who.id()) ? Check.VALID : Check.INVALID;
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
