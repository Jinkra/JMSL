package cn.slatt.console;

/** 可以直接展示给使用者的错误。confirm 为 true 时表示需要二次确认，不是失败。 */
final class Fail extends RuntimeException {
    final int status;
    final boolean confirm;

    Fail(int status, String message) {
        this(status, message, false);
    }

    private Fail(int status, String message, boolean confirm) {
        super(message, null, false, false);
        this.status = status;
        this.confirm = confirm;
    }

    static Fail bad(String message) {
        return new Fail(400, message);
    }

    static Fail confirm(String message) {
        return new Fail(409, message, true);
    }
}
