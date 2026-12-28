const std = @import("std");
const window = @import("window");
const DragData = window.DragData;

const Interaction = @import("blueprint.zig").Interaction;
const Runtime = @import("runtime.zig").Runtime;
const task = @import("task.zig");

pub const Context = struct {
    rt: *Runtime,
    arena: *std.heap.ArenaAllocator,
    site: ?*anyopaque = null,
    find: ?task.Finder = null,
    handler: ?usize = null,

    /// `spec.action` runs on another thread, so it must not touch state.
    pub fn run(self: Context, spec: anytype) void {
        std.debug.assert(self.rt.in_handler and self.find != null);

        task.start(self, spec);
    }

    pub fn handle(self: Context, held: anytype) ?task.Handle(@typeInfo(@TypeOf(held)).pointer.child) {
        std.debug.assert(self.rt.in_handler and self.find != null);

        const T = @typeInfo(@TypeOf(held)).pointer.child;
        const found = self.find.?(self.site.?, self.rt, @typeName(T)) orelse return null;

        return .init(self.rt, found);
    }

    /// The text is good until the function that asked for it runs again.
    pub fn print(
        self: Context,
        comptime format: []const u8,
        args: anytype,
    ) []const u8 {
        return self.arena.allocator().print(format, args) catch "";
    }

    pub fn now(self: Context) f64 {
        return self.rt.now;
    }

    pub fn focus(self: Context) void {
        self.rt.events.wanted = self.handler;
    }

    pub fn copy(self: Context, text: []const u8) void {
        self.rt.copy(text);
    }

    /// The text is good until the next paste.
    pub fn paste(self: Context) []const u8 {
        return self.rt.paste();
    }

    /// Once it returns true, a cancel arrives instead of the release.
    pub fn drag(self: Context, data: DragData) bool {
        return self.rt.drag(data);
    }
};

pub const Param = union(enum) {
    context,
    extra,
    read: type,
    write: type,
};

pub fn classify(Given: type, Extra: type) Param {
    if (Given == Context) return .context;
    if (Given == Extra) return .extra;

    const info = @typeInfo(Given);
    if (info == .pointer and info.pointer.size == .one and @typeInfo(info.pointer.child) == .@"struct") {
        if (info.pointer.attrs.@"const") return .{ .read = info.pointer.child };
        if (info.pointer.child == Interaction)
            @compileError("ui.Interaction is written by ui only");

        return .{ .write = info.pointer.child };
    }

    @compileError(
        "a parameter of type " ++ @typeName(Given) ++ " is not filled in: take *const T, *T or ui.Context",
    );
}

pub fn Returns(comptime func: anytype) type {
    return @typeInfo(@TypeOf(func)).@"fn".return_type orelse @compileError(
        "the function must name its return type",
    );
}

pub fn Params(comptime func: anytype) []const ?type {
    return @typeInfo(@TypeOf(func)).@"fn".param_types;
}
