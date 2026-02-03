const std = @import("std");
const expect = std.testing.expect;
const print = @import("print.zig").print;
const cli = @import("cli.zig");
const Scanner = @import("scanner.zig").Scanner;

const builtin = @import("builtin");
const is_debug = builtin.mode == .Debug;

pub fn main() !void {
    const settings = cli.parseArgs(std.os.argv) catch return;

    var scanner = try Scanner.init(.{
        .settings = &settings,
    });
    defer scanner.deinit();
    try scanner.scanFiles(settings.root_path);

    const output = try scanner.getString();
    if (!settings.silent) {
        print("{s}", .{output});
    }


    if (settings.output_path != null) {
        try scanner.write_to_file(settings.output_path.?);

        if (!settings.silent) {
            print("\nWrote {d} bytes to file {s}\n", .{ output.len, settings.output_path.? });
        }
    }
}

test {
    _ = @import("testing/tests.zig");
}
