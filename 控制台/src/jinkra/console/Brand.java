package jinkra.console;

import java.io.IOException;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.UncheckedIOException;
import java.nio.charset.StandardCharsets;
import java.util.Properties;

/** 这个版本的名字和登录方式，写在程序包的 brand.properties 里。定制版只换 brand.properties、config.properties、web/brand.js、web/logo.png 和自己的 Login。 */
final class Brand {
    private static final Properties P = new Properties();

    static {
        try (InputStream in = Brand.class.getResourceAsStream("/brand.properties")) {
            P.load(new InputStreamReader(in, StandardCharsets.UTF_8));
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    private Brand() {}

    static String get(String key) {
        return P.getProperty(key, "");
    }

    static Login login(Config config) throws IOException {
        try {
            return (Login) Class.forName("jinkra.console." + get("login")).getDeclaredConstructor(Config.class).newInstance(config);
        } catch (java.lang.reflect.InvocationTargetException e) {
            if (e.getCause() instanceof IOException io) throw io;
            throw new IllegalStateException(e.getCause());
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException("登录方式不可用：" + get("login"), e);
        }
    }
}
