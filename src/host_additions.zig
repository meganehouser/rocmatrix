// =====================================================================
// src/host.zig に貼り付ける追加分
//
// 前提: テンプレートの host.zig にある以下をそのまま使う
//   - const std = @import("std");
//   - const builtin = @import("builtin");
//   - const abi = @import("roc_platform_abi.zig");
//   - var g_roc_host: ?*abi.RocHost
//
// abi.HostXxx_yyyResult という型名は `roc glue` が Host.roc から生成する。
// 生成された roc_platform_abi.zig を開いて、名前・フィールド名
// （tag / payload / .ok / .err、size の .cols / .rows）が合っているか確認すること。
// =====================================================================

// ---------- Try の組み立て用ヘルパー ----------

fn okUnit(comptime R: type) R {
    var r = std.mem.zeroes(R);
    r.tag = .Ok;
    return r;
}

fn okI64(comptime R: type, value: i64) R {
    var r = std.mem.zeroes(R);
    r.payload = .{ .ok = value };
    r.tag = .Ok;
    return r;
}

fn errFrom(comptime R: type, err: anyerror) R {
    const roc_host = g_roc_host.?;
    var r = std.mem.zeroes(R);
    r.payload = .{ .err = abi.RocStr.fromSlice(@errorName(err), roc_host) };
    r.tag = .Err;
    return r;
}

// ---------- Stdout.write! ----------

fn hostedStdoutWrite(str: abi.RocStr) callconv(.c) abi.HostStdout_writeResult {
    const R = abi.HostStdout_writeResult;
    const roc_host = g_roc_host.?;
    var owned = str;
    defer owned.decref(roc_host);

    const io = std.Io.Threaded.global_single_threaded.io();
    std.Io.File.stdout().writeStreamingAll(io, owned.asSlice()) catch |err| return errFrom(R, err);
    return okUnit(R);
}

// ---------- Tty ----------

// enable_raw! を呼ぶ前の端末設定。disable_raw! と終了時の後片付けで使う。
var g_orig_termios: ?std.posix.termios = null;

fn hostedTtyEnableRaw() callconv(.c) abi.HostTty_enable_rawResult {
    const R = abi.HostTty_enable_rawResult;
    const fd = std.posix.STDIN_FILENO;

    const orig = std.posix.tcgetattr(fd) catch |err| return errFrom(R, err);
    if (g_orig_termios == null) g_orig_termios = orig;

    var raw = orig;
    // 行バッファとエコーだけ切る（いわゆる cbreak モード）。
    // ISIG を残すので Ctrl-C は効く。OPOST を残すので \n の扱いも普段どおり。
    raw.lflag.ICANON = false;
    raw.lflag.ECHO = false;
    raw.cc[@intFromEnum(std.posix.V.MIN)] = 1;
    raw.cc[@intFromEnum(std.posix.V.TIME)] = 0;

    std.posix.tcsetattr(fd, .NOW, raw) catch |err| return errFrom(R, err);
    return okUnit(R);
}

fn restoreTerminal() void {
    if (g_orig_termios) |orig| {
        std.posix.tcsetattr(std.posix.STDIN_FILENO, .NOW, orig) catch {};
        g_orig_termios = null;
    }
}

fn hostedTtyDisableRaw() callconv(.c) abi.HostTty_disable_rawResult {
    restoreTerminal();
    return okUnit(abi.HostTty_disable_rawResult);
}

fn hostedTtySize() callconv(.c) abi.HostTty_sizeResult {
    const R = abi.HostTty_sizeResult;
    var ws: std.posix.winsize = undefined;
    const rc = std.posix.system.ioctl(std.posix.STDOUT_FILENO, std.posix.T.IOCGWINSZ, @intFromPtr(&ws));
    if (std.posix.errno(rc) != .SUCCESS) return errFrom(R, error.TerminalSizeUnavailable);

    var r = std.mem.zeroes(R);
    r.payload = .{ .ok = .{ .cols = @as(i64, ws.col), .rows = @as(i64, ws.row) } };
    r.tag = .Ok;
    return r;
}

fn hostedTtyReadKey(timeout_ms: i64) callconv(.c) abi.HostTty_read_keyResult {
    const R = abi.HostTty_read_keyResult;
    const fd = std.posix.STDIN_FILENO;

    var fds = [_]std.posix.pollfd{.{ .fd = fd, .events = std.posix.POLL.IN, .revents = 0 }};
    const timeout: i32 = @intCast(std.math.clamp(timeout_ms, 0, std.math.maxInt(i32)));
    const ready = std.posix.poll(&fds, timeout) catch |err| return errFrom(R, err);
    if (ready == 0) return okI64(R, -1); // 時間切れ: キーなし

    var buf: [1]u8 = undefined;
    const n = std.posix.read(fd, &buf) catch |err| return errFrom(R, err);
    if (n == 0) return okI64(R, -1); // EOF
    return okI64(R, buf[0]);
}

// ---------- Sleep ----------

fn hostedSleepMillis(ms: i64) callconv(.c) abi.HostSleep_millisResult {
    const total: u64 = @intCast(@max(ms, 0));
    std.posix.nanosleep(total / 1000, (total % 1000) * std.time.ns_per_ms);
    return okUnit(abi.HostSleep_millisResult);
}

// ---------- Random ----------

fn hostedRandomSeed() callconv(.c) abi.HostRandom_seedResult {
    const R = abi.HostRandom_seedResult;
    var buf: [8]u8 = undefined;
    std.posix.getrandom(&buf) catch |err| return errFrom(R, err);
    const x = std.mem.readInt(u64, &buf, .little);
    // アプリ側の MINSTD LCG がオーバーフローしない範囲に絞る
    return okI64(R, @intCast(x % 2147483647));
}

// ---------- エクスポート ----------
// テンプレートにある `if (!builtin.is_test)` の comptime ブロックの中に、
// 既存の 3 行（roc_stderr_line など）と並べて追加する。
//
//   @export(&hostedRandomSeed, .{ .name = "roc_random_seed", .visibility = .hidden });
//   @export(&hostedSleepMillis, .{ .name = "roc_sleep_millis", .visibility = .hidden });
//   @export(&hostedStdoutWrite, .{ .name = "roc_stdout_write", .visibility = .hidden });
//   @export(&hostedTtyDisableRaw, .{ .name = "roc_tty_disable_raw", .visibility = .hidden });
//   @export(&hostedTtyEnableRaw, .{ .name = "roc_tty_enable_raw", .visibility = .hidden });
//   @export(&hostedTtyReadKey, .{ .name = "roc_tty_read_key", .visibility = .hidden });
//   @export(&hostedTtySize, .{ .name = "roc_tty_size", .visibility = .hidden });
//
// さらに安全のため、platform_main で roc_main(...) が戻った直後に
//   restoreTerminal();
// を1行入れておくと、アプリが disable_raw! を呼び忘れても端末が元に戻る。
