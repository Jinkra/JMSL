package jinkra.console;

import com.google.gson.Gson;
import com.google.gson.JsonObject;
import com.google.gson.JsonParseException;
import com.sun.net.httpserver.HttpExchange;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.Base64;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.PBEKeySpec;

/**
 * 账号密码登录，只有一个管理员账号，存在 data\account.json，密码只存加盐的 PBKDF2 结果。
 * 第一次使用要填 data\setup-code.txt 里的设置码，证明是能进这台服务器的人；不能只看是不是本机访问，内网穿透进来的也是 127.0.0.1。
 * 忘记密码：删掉 account.json 重新设置。
 */
final class Accounts implements Login {
    private record Account(String name, String salt, String hash, int rounds, String version) {}

    private static final int ROUNDS = 600_000, FREE_TRIES = 5;
    private static final long FIRST_WAIT = 30_000, MAX_WAIT = 5 * 60_000;
    private static final String LETTERS = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
    private static final SecureRandom RANDOM = new SecureRandom();
    private final Path file, code;
    /** 每个 IP 连续错了几次、什么时候能再试。 */
    private final Map<String, long[]> wrong = new ConcurrentHashMap<>();

    Accounts(Config config) throws IOException {
        Path dir = Files.createDirectories(config.home().resolve("data"));
        file = dir.resolve("account.json");
        code = dir.resolve("setup-code.txt");
        info();
    }

    /** 没有账号时准备好设置码，运行中删掉 account.json 也会走到这里。 */
    @Override
    public synchronized Map<String, Object> info() {
        try {
            boolean setup = !Files.exists(file);
            if (setup && !Files.exists(code)) {
                StringBuilder s = new StringBuilder();
                for (int i = 0; i < 10; i++) s.append(LETTERS.charAt(RANDOM.nextInt(LETTERS.length())));
                Files.writeString(code, s);
                Main.log("还没有设置账号。打开面板后填写设置码：" + s);
            }
            return Map.of("setup", setup);
        } catch (IOException e) {
            Main.log("读写 data 文件夹失败：" + e);
            throw new Fail(503, "读写面板的 data 文件夹失败");
        }
    }

    @Override
    public Check check(Identity who) {
        try {
            Account a = read();
            return a != null && a.version.equals(who.grant()) ? Check.VALID : Check.INVALID;
        } catch (IOException e) {
            return Check.UNKNOWN;
        }
    }

    @Override
    public synchronized void submit(Web web, HttpExchange x, String path, JsonObject in, String ip) throws IOException {
        if (!path.matches("/api/login/(setup|password)")) throw new Fail(404, "没有这个接口");
        long[] w = wrong.get(ip);
        long now = System.currentTimeMillis();
        if (w != null && now < w[1]) throw new Fail(429, "输错次数太多，请 " + (w[1] - now + 999) / 1000 + " 秒后再试");
        String name = Web.text(in, "name").strip(), password = Web.text(in, "password");
        Account a = read();
        if (path.endsWith("setup")) {
            if (a != null) throw new Fail(409, "已经设置过账号，请刷新页面登录");
            info();
            if (!same(Files.readString(code).strip(), Web.text(in, "code").strip().toUpperCase())) {
                failed(ip, w);
                web.audit("（未登录）", "", ip, "设置账号", "设置码不对", false);
                throw new Fail(403, "设置码不对");
            }
            if (!name.matches("[\\p{L}\\p{N}_.-]{1,20}")) throw Fail.bad("账号要 1 到 20 个字，只能用文字、数字和 _ . -");
            a = save(name, password);
            Files.deleteIfExists(code);
        } else {
            if (a == null) throw new Fail(409, "还没有设置账号，请刷新页面");
            // 账号名不对也照样算一遍密码，不让人从快慢看出账号对不对
            boolean good = matches(a, password);
            if (!a.name.equalsIgnoreCase(name) || !good) {
                failed(ip, w);
                web.audit("（未登录）", "", ip, "登录", "账号或密码不对", false);
                throw new Fail(403, "账号或密码不对");
            }
        }
        wrong.remove(ip);
        web.open(x, new Identity("admin", a.name, a.version), ip);
    }

    @Override
    public synchronized void password(String old, String fresh) throws IOException {
        Account a = read();
        if (a == null || !matches(a, old)) throw new Fail(403, "现在的密码不对");
        if (old.equals(fresh)) throw Fail.bad("新密码和现在的一样");
        save(a.name, fresh);
    }

    private void failed(String ip, long[] w) {
        long now = System.currentTimeMillis(), n = w == null || now - w[1] > MAX_WAIT ? 1 : w[0] + 1;
        if (wrong.size() > 5000) wrong.values().removeIf(v -> now - v[1] > MAX_WAIT);
        wrong.put(ip, new long[] {n, n < FREE_TRIES ? now : now + Math.min(MAX_WAIT, FIRST_WAIT << Math.min(10, n - FREE_TRIES))});
    }

    private Account read() throws IOException {
        if (!Files.exists(file)) return null;
        try {
            Account a = new Gson().fromJson(Files.readString(file), Account.class);
            if (a != null && a.name != null && a.salt != null && a.hash != null && a.version != null && a.rounds > 0) return a;
        } catch (JsonParseException e) {
            // 下面统一报错
        }
        throw new IOException("data\\account.json 已损坏，删掉它可以重新设置账号");
    }

    private Account save(String name, String password) throws IOException {
        if (password.length() < 8 || password.length() > 128) throw Fail.bad("密码要 8 到 128 位");
        if (password.equalsIgnoreCase(name)) throw Fail.bad("密码不能和账号一样");
        byte[] salt = new byte[16];
        RANDOM.nextBytes(salt);
        Account a = new Account(name, Base64.getEncoder().encodeToString(salt), hash(password, salt, ROUNDS), ROUNDS, Sessions.random());
        // 先写好再换上，中途断电不会留下半个文件
        Path tmp = file.resolveSibling("account.json.tmp");
        Files.writeString(tmp, new Gson().toJson(a));
        Files.move(tmp, file, StandardCopyOption.REPLACE_EXISTING);
        return a;
    }

    private static boolean matches(Account a, String password) {
        return password.length() <= 128 && same(a.hash, hash(password, Base64.getDecoder().decode(a.salt), a.rounds));
    }

    private static String hash(String password, byte[] salt, int rounds) {
        PBEKeySpec spec = new PBEKeySpec(password.toCharArray(), salt, rounds, 256);
        try {
            return Base64.getEncoder().encodeToString(SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).getEncoded());
        } catch (GeneralSecurityException e) {
            throw new IllegalStateException(e);
        } finally {
            spec.clearPassword();
        }
    }

    private static boolean same(String a, String b) {
        return MessageDigest.isEqual(a.getBytes(StandardCharsets.UTF_8), b.getBytes(StandardCharsets.UTF_8));
    }
}
