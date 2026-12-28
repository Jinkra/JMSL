package jinkra.console;

import java.security.SecureRandom;
import java.util.Base64;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/** 登录会话，只存在内存里，面板重启后需要重新登录。 */
final class Sessions {
    /** 各种时限，测试时会缩短。 */
    record Limits(long idle, long total, long recheck, long blind) {
        static final Limits NORMAL = new Limits(30 * 60_000, 8 * 3600_000, 60_000, 10 * 60_000);
    }

    static final class Session {
        final Login.Identity who;
        final String csrf = random();
        final long created = System.currentTimeMillis();
        volatile long active = created, checked = created;

        Session(Login.Identity who) {
            this.who = who;
        }
    }

    private static final SecureRandom RANDOM = new SecureRandom();
    private final Map<String, Session> sessions = new ConcurrentHashMap<>();
    private final Login login;
    private final Limits limits;

    Sessions(Login login, Limits limits) {
        this.login = login;
        this.limits = limits;
        Thread.ofPlatform().daemon().name("recheck").start(() -> {
            while (true) {
                try {
                    Thread.sleep(Math.max(200, limits.recheck / 2));
                } catch (InterruptedException e) {
                    return;
                }
                sweep();
            }
        });
    }

    static String random() {
        byte[] b = new byte[32];
        RANDOM.nextBytes(b);
        return Base64.getUrlEncoder().withoutPadding().encodeToString(b);
    }

    String open(Login.Identity who) {
        String id = random();
        sessions.put(id, new Session(who));
        return id;
    }

    void close(String id) {
        if (id != null) sessions.remove(id);
    }

    void closeAll() {
        sessions.clear();
    }

    /** write 为 true 时要求刚确认过身份，确认不了就不执行。 */
    Session require(String id, boolean write) {
        Session s = id == null ? null : sessions.get(id);
        if (s == null) throw new Fail(401, "请先登录");
        long now = System.currentTimeMillis();
        if (now - s.active > limits.idle || now - s.created > limits.total) {
            sessions.remove(id);
            throw new Fail(401, "登录已过期，请重新登录");
        }
        if (now - s.checked > limits.recheck && (write || now - s.checked > limits.blind)) recheck(id, s);
        if (sessions.get(id) != s) throw new Fail(401, "身份已失效，请重新登录");
        if (write) {
            if (System.currentTimeMillis() - s.checked > limits.recheck) throw new Fail(503, "暂时无法确认登录身份，操作没有执行");
            s.active = now;
        }
        return s;
    }

    private void recheck(String id, Session s) {
        synchronized (s) {
            if (System.currentTimeMillis() - s.checked <= limits.recheck / 2) return; // 别的请求刚查过
            Login.Check result = login.check(s.who);
            if (result == Login.Check.VALID) s.checked = System.currentTimeMillis();
            else if (result == Login.Check.INVALID || System.currentTimeMillis() - s.checked > limits.blind) sessions.remove(id);
        }
    }

    private void sweep() {
        long now = System.currentTimeMillis();
        sessions.forEach((id, s) -> {
            if (now - s.active > limits.idle || now - s.created > limits.total) sessions.remove(id);
            // 提前一点复查，正常情况下操作时不用等
            else if (now - s.checked > limits.recheck / 2) recheck(id, s);
        });
    }
}
