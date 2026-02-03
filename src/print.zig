const std = @import("std");
const builtin = @import("builtin");
const is_debug = builtin.mode == .Debug;

pub fn print(comptime fmt: []const u8, args: anytype) void {
    if (is_debug) {
        std.debug.print(fmt, args);
        return;
    }

    var stdout_buffer: [1024]u8 = undefined;
    var stdout_writer = std.fs.File.stdout().writer(&stdout_buffer);
    const stdout = &stdout_writer.interface;
    stdout.print(fmt, args) catch {};
    stdout.flush() catch return;
}

pub fn printErr(comptime fmt: []const u8, args: anytype) void {
    print("\x1b[31merror: \x1b[0m", .{});
    print(fmt, args);
}
