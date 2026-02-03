const std = @import("std");
const Settings = @import("cli.zig").Settings;
const printErr = @import("print.zig").printErr;

const DepthEntry = struct {
    has_files: bool,
    has_dirs: bool,
};
const DepthList = std.ArrayList(DepthEntry);

pub const NewScanner = struct {
    settings: *const Settings,
};

pub const Scanner = struct {
    gpa: std.heap.ArenaAllocator,
    str_builder: std.ArrayList(u8),
    depth_list: DepthList,

    skip_hidden: bool,
    max_depth: u16,

    read_slice: ?[]const u8 = null,

    pub fn init(data: NewScanner) !Scanner {
        var gpa = std.heap.ArenaAllocator.init(std.heap.page_allocator);
        const alloc = gpa.allocator();

        return Scanner{
            .gpa = gpa,
            .depth_list = try .initCapacity(alloc, 32),
            .str_builder = try .initCapacity(alloc, 1024),
            //
            .skip_hidden = data.settings.skip_hidden,
            .max_depth = data.settings.max_depth,
        };
    }

    pub fn deinit(self: *@This()) void {
        const alloc = self.gpa.allocator();
        self.str_builder.deinit(alloc);
        self.depth_list.deinit(alloc);
        self.gpa.deinit();
    }

    pub fn scanFiles(self: *@This(), root_path: []const u8) !void {
        const alloc = self.gpa.allocator();
        if (self.read_slice != null) {
            alloc.free(self.read_slice.?);
            self.read_slice = null;
        }

        var dir = std.fs.cwd().openDir(root_path, .{}) catch |err| {
            printErr("couldn't open path: '{s}'\n", .{root_path});
            return err;
        };

        defer dir.close();
        self.write("{s}/\n", .{try std.fs.path.relative(alloc, ".", root_path)});

        self.scanDir(dir, 0, true) catch {
            printErr("scanning root dir: {s}/\n", .{root_path});
            return;
        };
    }

    fn scanDir(self: *@This(), dir: std.fs.Dir, depth: u16, is_last_dir: bool) !void {
        if (depth > self.max_depth) {
            return;
        }
        const alloc = self.gpa.allocator();

        var iter = dir.iterate();

        var files_list = try std.ArrayList([]const u8).initCapacity(alloc, 32);
        defer files_list.deinit(alloc);

        var dirs_list = try std.ArrayList([]const u8).initCapacity(alloc, 16);
        defer dirs_list.deinit(alloc);

        while (try iter.next()) |entry| {
            const is_hidden = entry.name[0] == '.';
            if (is_hidden and self.skip_hidden) continue;

            switch (entry.kind) {
                .directory => {
                    try dirs_list.append(alloc, try alloc.dupe(u8, entry.name));
                },
                .file => {
                    try files_list.append(alloc, try alloc.dupe(u8, entry.name));
                },
                else => continue,
            }
        }

        try self.depth_list.insert(alloc, depth, .{
            .has_dirs = dirs_list.items.len > 0,
            .has_files = files_list.items.len > 0,
        });

        std.mem.sort([]const u8, dirs_list.items, {}, strLessThan);
        for (dirs_list.items, 0..) |dir_name, idx| {
            self.printBranchSymbols(is_last_dir, idx == dirs_list.items.len - 1 and files_list.items.len == 0, depth);

            var sub_dir = try dir.openDir(dir_name, .{});
            defer sub_dir.close();

            self.write("{s}/\n", .{ dir_name});
            self.scanDir(sub_dir, depth + 1, idx == dirs_list.items.len - 1) catch {
                printErr("scanning sub-dir: {s}/\n", .{dir_name});
                return;
            };
        }

        std.mem.sort([]const u8, files_list.items, {}, strLessThan);
        for (files_list.items, 0..) |file_name, idx| {
            self.printBranchSymbols(is_last_dir, idx == files_list.items.len - 1, depth);

            self.write("{s}\n", .{file_name});
        }
    }

    pub fn getString(self: *@This()) ![]const u8 {
        if (self.read_slice != null) {
            return self.read_slice.?;
        }

        self.read_slice = try self.str_builder.toOwnedSliceSentinel(self.gpa.allocator(), 0);
        return self.read_slice.?;
    }

    pub fn write_to_file(self: *@This(), output_path: []const u8) !void {
        var file = try std.fs.cwd().createFile(output_path, .{});
        defer file.close();
        _ = try file.write(try self.getString());
    }

    fn write(self: *@This(), comptime fmt: []const u8, args: anytype) void {
        self.str_builder.print(self.gpa.allocator(), fmt, args) catch {};
    }

    fn writePipe(self: *@This()) void {
        self.write(" │ ", .{});
    }
    fn writeTBranch(self: *@This()) void {
        self.write(" ├─ ", .{});
    }
    fn writeLBranch(self: *@This()) void {
        self.write(" └─ ", .{});
    }

    fn printBranchSymbols(self: *@This(), is_last_dir: bool, is_last_entry: bool, depth: u16) void {
        for (0..depth + 1) |d| {
            if (d == depth) {
                if (is_last_entry) {
                    self.writeLBranch();
                } else {
                    self.writeTBranch();
                }
            } else {
                const depth_entry = self.depth_list.items[d];
                if ((depth_entry.has_dirs and !is_last_dir) or depth_entry.has_files or (d == 0 and depth > 1 and depth_entry.has_dirs and is_last_entry and is_last_dir)) {
                    self.writePipe();
                } else {
                    self.write("   ", .{});
                }
            }
        }
    }
};

fn strLessThan(context: void, lhs: []const u8, rhs: []const u8) bool {
    _ = context;
    return std.mem.lessThan(u8, lhs, rhs);
}
