package jinkra.console;

import com.google.gson.JsonObject;
import com.sun.net.httpserver.HttpExchange;
import java.io.IOException;
import java.security.GeneralSecurityException;
import java.security.KeyStore;
import java.util.Map;

/** 登录方式。面板其他部分只认这个接口，用哪个实现写在 brand.properties。 */
interface Login {
    enum Check { VALID, INVALID, UNKNOWN }

    /** grant 是复查身份用的凭据，不给网页。 */
    record Identity(String id, String name, String grant) {}

    /** 会话的身份还有没有效。暂时确认不了返回 UNKNOWN。 */
    Check check(Identity who);

    /** 登录页需要知道的状态，没登录也能看到。 */
    default Map<String, Object> info() {
        return Map.of();
    }

    /** 处理登录用的网页地址，例如跳转登录。返回 false 表示不是。 */
    default boolean page(Web web, HttpExchange x, String path, String origin, String ip) throws IOException {
        return false;
    }

    /** 处理 /api/login/ 下的提交。来源和格式已经校验过。 */
    default void submit(Web web, HttpExchange x, String path, JsonObject in, String ip) throws IOException {
        throw new Fail(404, "没有这个接口");
    }

    default void password(String old, String fresh) throws IOException {
        throw new Fail(404, "没有这个接口");
    }

    /** 面板启动后调用一次。 */
    default void started(Status status, KeyStore keys) throws GeneralSecurityException {}
}
