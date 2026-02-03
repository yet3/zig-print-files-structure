const std = @import("std");
const expect = std.testing.expect;
const expectError = std.testing.expectError;
const Scanner = @import("../scanner.zig").Scanner;
const cli = @import("../cli.zig");

const CLI_NAME = @constCast(cli.CLI_NAME);
const PATH = @constCast("./src");
const OUT_PATH = @constCast("./out");

fn strLessThan(context: void, lhs: []const u8, rhs: []const u8) bool {
    _ = context;
    return std.mem.lessThan(u8, lhs, rhs);
}

// ========= parseArgs ========= \\
test "parseArgs: pass with: path" {
    var args = [_][*:0]u8{
        CLI_NAME,
        PATH,
    };

    const settings = try cli.parseArgs(&args);
    try expect(std.mem.eql(u8, settings.root_path, PATH));
}

test "parseArgs: fail with missing path error" {
    var args = [_][*:0]u8{
        CLI_NAME,
    };

    const err = cli.parseArgs(&args) catch |e| e;
    try expectError(cli.CliError.NoPathArg, err);
}

test "parseArgs: pass with all shorthand options" {
    var args = [_][*:0]u8{
        CLI_NAME,
        PATH,
        @constCast("-sh"),
        @constCast("-d"),
        @constCast("14"),
        @constCast("-o"),
        OUT_PATH,
        @constCast("-s"),
    };

    const settings = try cli.parseArgs(&args);
    try expect(std.mem.eql(u8, settings.root_path, PATH));
    try expect(settings.skip_hidden);
    try expect(settings.max_depth == 14);
    try expect(std.mem.eql(u8, settings.output_path.?, OUT_PATH));
    try expect(settings.silent);
}

test "parseArgs: pass with all longhand options" {
    var args = [_][*:0]u8{
        CLI_NAME,
        PATH,
        @constCast("--skip-hidden"),
        @constCast("--depth"),
        @constCast("14"),
        @constCast("--out"),
        OUT_PATH,
        @constCast("--silent"),
    };

    const settings = try cli.parseArgs(&args);
    try expect(std.mem.eql(u8, settings.root_path, PATH));
    try expect(settings.skip_hidden);
    try expect(settings.max_depth == 14);
    try expect(std.mem.eql(u8, settings.output_path.?, OUT_PATH));
    try expect(settings.silent);
}

test "parseArgs: fail with unknown arg error" {
    var args = [_][*:0]u8{
        CLI_NAME,
        PATH,
        @constCast("--unknown"),
    };

    const err = cli.parseArgs(&args) catch |e| e;
    try expectError(cli.CliError.UnknownArg, err);
}

fn testExitEarly(opt: []const u8, as_cmd: bool) !void {
    if (!as_cmd) {
        var args = [_][*:0]u8{
            CLI_NAME,
            PATH,
            @ptrCast(@constCast(opt)),
        };

        const err_help = cli.parseArgs(&args) catch |e| e;
        try expectError(cli.CliError.EarlyExit, err_help);
    } else {
        var args = [_][*:0]u8{
            CLI_NAME,
            @ptrCast(@constCast(opt)),
        };

        const err_help = cli.parseArgs(&args) catch |e| e;
        try expectError(cli.CliError.EarlyExit, err_help);
    }
}

test "parseArgs: fail with early exit error" {
    // options
    try testExitEarly("--help", false);
    try testExitEarly("-h", false);
    try testExitEarly("--version", false);
    try testExitEarly("-v", false);

    // cmd
    try testExitEarly("help", true);
    try testExitEarly("version", true);
}
// ============================= \\

// ========= Scanner ========= \\
fn testCase(case: []const u8) !void {
    var gpa = std.heap.ArenaAllocator.init(std.heap.page_allocator);
    defer gpa.deinit();
    const alloc = gpa.allocator();

    var path_buff: [128]u8 = undefined;
    const root_path = try std.fmt.bufPrint(&path_buff, "src/testing/{s}/src", .{case});
    path_buff[root_path.len] = std.ascii.control_code.nul;

    var expected_path_buff: [128]u8 = undefined;
    const expected_path = try std.fmt.bufPrint(&expected_path_buff, "src/testing/{s}/expected.txt", .{case});

    const file = try std.fs.cwd().openFile(expected_path, .{});
    defer file.close();

    var buff: [1024]u8 = undefined;
    var reader = file.reader(&buff);

    const reader_args_str = try reader.interface.takeDelimiter(std.ascii.control_code.lf);
    var args_str: []const u8 = undefined;
    if (reader_args_str == null or reader_args_str.?.len == 0) {
        args_str = try alloc.dupe(u8, "-d 32");
    } else {
        args_str = try alloc.dupe(u8, reader_args_str.?);
    }
    defer alloc.free(args_str);
    std.debug.print("Args: {s}\n", .{args_str});

    var args_iter = std.mem.splitScalar(u8, args_str, ' ');
    var args_list = try std.ArrayList([*:0]u8).initCapacity(alloc, 6);
    defer args_list.deinit(alloc);

    try args_list.append(alloc, CLI_NAME);
    try args_list.append(alloc, @ptrCast(@constCast(root_path)));
    while (args_iter.next()) |arg| {
        var buf = try alloc.dupe(u8, arg);
        buf = try alloc.realloc(buf, buf.len + 1);
        buf[buf.len - 1] = std.ascii.control_code.nul;
        try args_list.append(alloc, @ptrCast(@constCast(buf)));
    }

    const args = try args_list.toOwnedSlice(alloc);
    defer alloc.free(args);
    const settings = try cli.parseArgs(args);

    var scanner = try Scanner.init(.{ .settings = &settings });
    defer scanner.deinit();

    try scanner.scanFiles(settings.root_path);

    const reader_expected_str = try reader.interface.takeDelimiter(0);
    const exptectd_result = try alloc.dupe(u8, reader_expected_str.?);
    defer alloc.free(exptectd_result);

    const result = try scanner.getString();

    std.debug.print("Result:\n{s}\n", .{result});
    std.debug.print("Expected:\n{s}\n", .{exptectd_result});

    try expect(std.mem.eql(u8, result, exptectd_result));
}

test "Scanner: output test cases" {
    const alloc = std.heap.page_allocator;

    var dir = try std.fs.cwd().openDir("src/testing", .{});
    defer dir.close();

    var cases_dirs = try std.ArrayList([]const u8).initCapacity(alloc, 16);
    defer cases_dirs.deinit(alloc);

    var iter = dir.iterate();
    while (try iter.next()) |entry| {
        switch (entry.kind) {
            .directory => {
                try cases_dirs.append(alloc, entry.name);
            },
            else => continue,
        }
    }

    std.mem.sort([]const u8, cases_dirs.items, {}, strLessThan);
    for (cases_dirs.items) |case_name| {
        std.debug.print("{s}\n", .{case_name});
        try testCase(case_name);
    }
}
// =========================== \\
