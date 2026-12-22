package cn.slatt.console;

import java.io.IOException;
import java.io.StringReader;
import java.io.UncheckedIOException;
import java.nio.ByteBuffer;
import java.nio.charset.CharacterCodingException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.HashMap;
import java.util.Map;
import java.util.Properties;

/** server.properties 的读写。改动只替换对应的行，其余内容（含注释和密码行）按原字节保留。 */
final class PropsFile {
    private PropsFile() {}

    static Map<String, String> values(Path file) {
        try {
            byte[] raw = Files.readAllBytes(file);
            String text;
            try {
                text = StandardCharsets.UTF_8.newDecoder().decode(ByteBuffer.wrap(raw)).toString();
            } catch (CharacterCodingException e) {
                text = new String(raw, StandardCharsets.ISO_8859_1);
            }
            Properties p = new Properties();
            p.load(new StringReader(text));
            Map<String, String> m = new HashMap<>();
            p.forEach((k, v) -> m.put((String) k, (String) v));
            return m;
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    static byte[] replace(byte[] raw, Map<String, String> changes) {
        String text = new String(raw, StandardCharsets.ISO_8859_1), eol = text.contains("\r\n") ? "\r\n" : "\n";
        StringBuilder out = new StringBuilder(text);
        changes.forEach((key, value) -> {
            String line = key + "=" + escape(value);
            var m = java.util.regex.Pattern.compile("(?m)^" + java.util.regex.Pattern.quote(key) + "[ \\t]*=[^\\r\\n]*").matcher(out);
            if (m.find()) out.replace(m.start(), m.end(), line);
            else {
                if (!out.isEmpty() && out.charAt(out.length() - 1) != '\n') out.append(eol);
                out.append(line).append(eol);
            }
        });
        return out.toString().getBytes(StandardCharsets.ISO_8859_1);
    }

    /** 中文等写成 \\uXXXX，任何编码都能正确读回。 */
    private static String escape(String value) {
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < value.length(); i++) {
            char c = value.charAt(i);
            if (c == '\\' || c == ':' || c == '=' || c == '#' || c == '!' || c == ' ' && i == 0) b.append('\\').append(c);
            else if (c < 32 || c > 126) b.append("\\u%04X".formatted((int) c));
            else b.append(c);
        }
        return b.toString();
    }
}
