package jinkra.console;

import static jinkra.console.SelfTest.check;
import static jinkra.console.SelfTest.get;
import static jinkra.console.SelfTest.post;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Properties;
import jinkra.console.SelfTest.Reply;
import jinkra.console.SelfTest.User;

/** 账号密码登录的测试。 */
final class LoginTest {
    static final String NAME = "管理员";
    private static final String WORD = "test-password-1";
    private static Path data;

    private LoginTest() {}

    static Properties prepare(Path home, boolean features) throws Exception {
        data = Files.createDirectories(home.resolve("data"));
        Files.deleteIfExists(data.resolve("account.json"));
        Files.deleteIfExists(data.resolve("setup-code.txt"));
        return new Properties();
    }

    /** 还没有账号就先设置，之后都是登录。 */
    static Reply signIn() throws Exception {
        return get("/api/login", null).json().get("setup").getAsBoolean() ? setup(code(), NAME, WORD) : enter(NAME, WORD);
    }

    static void login() throws Exception {
        check("第一次打开要设置账号", get("/api/login", null).json().get("setup").getAsBoolean());
        check("没有账号时不能登录", enter(NAME, WORD).status() == 409);
        check("设置码不对被拒", setup("WRONGCODE1", NAME, WORD).status() == 403 && !Files.exists(data.resolve("account.json")));
        check("网页拿不到设置码", !get("/api/login", null).text().contains(code()));
        check("密码太短被拒", setup(code(), NAME, "short").status() == 400);
        check("账号名不对被拒", setup(code(), "a b", WORD).status() == 400 && setup(code(), "", WORD).status() == 400);
        check("密码和账号一样被拒", setup(code(), "Admin-1234", "admin-1234").status() == 400);
        String old = code();
        check("设置账号后直接登录", signedIn(setup(old.toLowerCase(), NAME, WORD)));
        check("设置码用完就删", !Files.exists(data.resolve("setup-code.txt")) && !get("/api/login", null).json().get("setup").getAsBoolean());
        check("不能重复设置", setup(old, "other", WORD).status() == 409);
        String saved = Files.readString(data.resolve("account.json"));
        check("文件里没有密码原文", !saved.contains(WORD) && saved.contains("600000"));
        check("别的登录地址不存在", post("/api/login/other", "{}", null).status() == 404);
        for (int i = 0; i < 4; i++) check("密码不对被拒", enter(NAME, "wrong-password").status() == 403);
        check("账号不对和密码不对的提示一样", enter("nobody", WORD).error().equals("账号或密码不对"));
        check("连错五次要等，对的密码也不行", enter(NAME, WORD).status() == 429);
        Thread.sleep(31_000);
        check("等完可以登录", signedIn(enter(NAME, WORD)));
        password();
    }

    static void features(User u) {}

    private static void password() throws Exception {
        User u = SelfTest.signIn(), other = SelfTest.signIn();
        check("现在的密码不对，不能改密码", change(u, "wrong-password", "test-password-2").status() == 403);
        check("新密码太短被拒", change(u, WORD, "short").status() == 400);
        check("修改密码", change(u, WORD, "test-password-2").status() == 200);
        check("改完后所有会话都失效", get("/api/me", u).status() == 401 && get("/api/me", other).status() == 401);
        check("旧密码不能再登录", enter(NAME, WORD).status() == 403);
        check("新密码可以登录", signedIn(enter(NAME, "test-password-2")));
        Files.delete(data.resolve("account.json"));
        check("删掉账号文件可以重新设置", signedIn(setup(code(), NAME, WORD)));
        u = SelfTest.signIn();
        String audit = get("/api/audit", u).text();
        check("登录和改密码有记录，记录里没有密码", audit.contains("修改密码") && audit.contains("账号或密码不对") && !audit.contains("wrong-password") && !audit.contains("test-password"));
    }

    static void expiry() throws Exception {
        User u = SelfTest.signIn();
        Files.delete(data.resolve("account.json"));
        Thread.sleep(1200);
        check("账号被删后会话失效", get("/api/me", u).status() == 401);
    }

    private static String code() throws Exception {
        get("/api/login", null);
        return Files.readString(data.resolve("setup-code.txt"));
    }

    private static Reply setup(String code, String name, String word) throws Exception {
        return post("/api/login/setup", "{\"code\":\"" + code + "\",\"name\":\"" + name + "\",\"password\":\"" + word + "\"}", null);
    }

    private static Reply enter(String name, String word) throws Exception {
        return post("/api/login/password", "{\"name\":\"" + name + "\",\"password\":\"" + word + "\"}", null);
    }

    private static Reply change(User u, String old, String word) throws Exception {
        return post("/api/password", "{\"old\":\"" + old + "\",\"password\":\"" + word + "\"}", u);
    }

    private static boolean signedIn(Reply r) {
        return r.status() == 200 && r.raw().headers().allValues("set-cookie").stream().anyMatch(c -> c.startsWith("__Host-jmsl-session=") && !c.startsWith("__Host-jmsl-session=;"));
    }
}
