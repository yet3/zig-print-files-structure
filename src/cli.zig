const std = @import("std");
const print = @import("print.zig").print;
const printErr = @import("print.zig").printErr;

pub const CLI_NAME = "print-files-structure";
const VERSION = "1.0.0";

pub const Settings = struct {
    root_path: []const u8 = "",
    skip_hidden: bool = false,
    silent: bool = false,
    max_depth: u16 = 32,
    output_path: ?[]const u8 = null,
};

const Arg = struct {
    options: []const []const u8,
    description: []const u8,
    with_value: ?[]const u8,
};

const Cmd = struct {
    cmd: []const u8,
    description: []const u8,
};

const ARGUMENTS = struct {
    pub const Help: Arg = .{
        .options = &.{ "-h", "--help" },
        .description = "Show this help message and exit",
        .with_value = null,
    };

    pub const Version: Arg = .{
        .options = &.{ "-v", "--version" },
        .description = "Show version information and exit",
        .with_value = null,
    };

    pub const SkipHidden: Arg = .{
        .options = &.{ "-sh", "--skip-hidden" },
        .description = "Skip hidden files and directories",
        .with_value = null,
    };

    pub const Depth: Arg = .{
        .options = &.{ "-d", "--depth" },
        .description = "Maximum depth of directories to traverse",
        .with_value = "INTEGER",
    };

    pub const Output: Arg = .{
        .options = &.{ "-o", "--out" },
        .description = "Relative path for the output file",
        .with_value = "PATH",
    };

    pub const Silent: Arg = .{
        .options = &.{ "-s", "--silent" },
        .description = "Suppress all console output except errors",
        .with_value = null,
    };
};
const COMMANDS = struct {
    pub const Help: Cmd = .{
        .cmd = "help",
        .description = ARGUMENTS.Help.description,
    };

    pub const Version: Cmd = .{
        .cmd = "version",
        .description = ARGUMENTS.Version.description,
    };
};

const Argv = [][*:0]u8;

pub const CliError = error{
    NoPathArg,
    UnknownArg,
    EarlyExit,
    InvalidArgValue,
    MissingArgValue,
};

pub fn parseArgs(argv: Argv) CliError!Settings {
    if (argv.len < 2) {
        printErr("path to directory must be provided!\n", .{});
        print("example: {s} ./src/\n", .{std.fs.path.basename(std.mem.span(argv[0]))});
        return CliError.NoPathArg;
    }

    var settings = Settings{};

    const first_arg: []const u8 = std.mem.span(argv[1]);
    if (isOpt(first_arg, &.{COMMANDS.Help.cmd})) {
        try help();
    } else if (isOpt(first_arg, &.{COMMANDS.Version.cmd})) {
        try version();
    } else {
        settings.root_path = first_arg;
    }

    var idx: u8 = 2;
    while (idx < argv.len) {
        const arg: []const u8 = std.mem.span(argv[idx]);

        if (isOpt(arg, ARGUMENTS.Help.options)) {
            try help();
        } else if (isOpt(arg, ARGUMENTS.Version.options)) {
            try version();
        } else if (isOpt(arg, ARGUMENTS.SkipHidden.options)) {
            settings.skip_hidden = true;
        } else if (isOpt(arg, ARGUMENTS.Silent.options)) {
            settings.silent = true;
        } else if (isOpt(arg, ARGUMENTS.Depth.options)) {
            idx += 1;
            try missingArgValue(argv, idx, arg);
            const str_value: []const u8 = std.mem.span(argv[idx]);

            const value = std.fmt.parseInt(u16, str_value, 10) catch {
                printErr("invalid value for argument '{s}'\n", .{arg});
                helpInfo();
                return CliError.InvalidArgValue;
            };

            settings.max_depth = value;
        } else if (isOpt(arg, ARGUMENTS.Output.options)) {
            idx += 1;
            try missingArgValue(argv, idx, arg);
            const str_value: []const u8 = std.mem.span(argv[idx]);
            settings.output_path = str_value;
        } else {
            printErr("unexpected argument '{s}' found\n", .{arg});
            helpInfo();
            return CliError.UnknownArg;
        }

        idx += 1;
    }

    return settings;
}

fn isOpt(
    arg: []const u8,
    opts: []const []const u8,
) bool {
    for (opts) |opt| {
        if (std.mem.eql(u8, arg, opt)) {
            return true;
        }
    }

    return false;
}

fn version() CliError!void {
    print("v{s}\n", .{VERSION});
    return CliError.EarlyExit;
}

fn missingArgValue(argv: Argv, idx: u8, arg: []const u8) CliError!void {
    if (idx >= argv.len) {
        printErr("missing value for argument '{s}'\n", .{arg});
        helpInfo();
        return CliError.MissingArgValue;
    }
}

fn helpInfo() void {
    print("\nFor more information, try '--help'.\n", .{});
}

fn printHelpHeader(header: []const u8) void {
    print("\n\x1b[1;4m{s}:\x1b[0m\n", .{header});
}

fn help() CliError!void {
    const MAX_LEN = 28;

    // === Usage === \\
    printHelpHeader("Usage");
    print("  {s} [PATH|COMMAND] [OPTIONS]\n", .{CLI_NAME});

    // === Examples === \\
    printHelpHeader("Examples");
    print("  {s} ./src \n", .{CLI_NAME});
    print("  {s} ./src --skip-hidden \n", .{CLI_NAME});
    print("  {s} ./src -d 10 --skip-hidden \n", .{CLI_NAME});
    print("  {s} ./src -o ./output.txt \n", .{CLI_NAME});

    // === COMMANDS === \\
    printHelpHeader("Commands");
    const cmds_info = @typeInfo(COMMANDS);
    inline for (cmds_info.@"struct".decls) |decl| {
        const cmd: Cmd = @field(COMMANDS, decl.name);
        print("  {s}{s}{s}\n", .{ cmd.cmd, " " ** (MAX_LEN - cmd.cmd.len), cmd.description });
    }

    // === OPTIONS === \\
    printHelpHeader("Options");
    const options_info = @typeInfo(ARGUMENTS);
    inline for (options_info.@"struct".decls) |decl| {
        const arg: Arg = @field(ARGUMENTS, decl.name);
        print("  ", .{});

        comptime var len: usize = 0;

        inline for (arg.options, 0..) |opt, idx| {
            print("{s}", .{opt});
            len += opt.len;
            if (idx < arg.options.len - 1) {
                print(", ", .{});
                len += 2;
            }
        }
        if (arg.with_value != null) {
            print(" <{s}>", .{arg.with_value.?});
            len += 3 + arg.with_value.?.len;
        }

        print("{s}{s}\n", .{ " " ** (MAX_LEN - len), arg.description });
    }

    return CliError.EarlyExit;
}
