const std = @import("std");

const blueprint = @import("../blueprint.zig");
const Change = blueprint.Change;
const Children = blueprint.Children;
const Setter = blueprint.Setter;
const flex_zig = @import("flex.zig");
const geometry = @import("../geometry.zig");
const Constraint = geometry.Constraint;
const Extent = geometry.Extent;
const pass = @import("../layout.zig");
const Box = pass.Box;
const modifiers = @import("../modifiers.zig");
const Runtime = @import("../runtime.zig").Runtime;

pub const Axis = enum {
    horizontal,
    vertical,
};

pub const MainAlign = enum {
    between,
    center,
    end,
    start,
};

pub const CrossAlign = enum {
    center,
    end,
    start,
    stretch,
};

pub const Values = struct {
    gap: f32 = 0,
    main: MainAlign = .start,
    cross: CrossAlign = .start,
};

pub fn Node(Inner: type, comptime axis: Axis) type {
    return struct {
        box: Box = .{},
        values: Values = .{},
        children: Inner,

        const Self = @This();

        fn mainOf(size: Extent) f32 {
            return if (axis == .horizontal) size.width else size.height;
        }

        fn crossOf(size: Extent) f32 {
            return if (axis == .horizontal) size.height else size.width;
        }

        fn extent(along: f32, across: f32) Extent {
            return switch (axis) {
                .horizontal => .{
                    .width = along,
                    .height = across,
                },
                .vertical => .{
                    .width = across,
                    .height = along,
                },
            };
        }

        fn shown(self: *Self) usize {
            var count: usize = 0;
            inline for (&self.children) |*child| {
                if (!pass.isAbsent(child)) count += 1;
            }

            return count;
        }

        fn gaps(self: *Self) f32 {
            return self.values.gap * @as(f32, @floatFromInt(self.shown() -| 1));
        }

        fn limits(self: *Self, constraint: Constraint, min: f32, max: f32) Constraint {
            const across = crossOf(constraint.max);
            const stretched = self.values.cross == .stretch and !std.math.isInf(across);

            return .{
                .min = extent(min, if (stretched) across else 0),
                .max = extent(max, across),
            };
        }

        pub fn measure(self: *Self, rt: *Runtime, constraint: Constraint) Extent {
            const space = mainOf(constraint.max);
            const bounded = !std.math.isInf(space);
            var used = self.gaps();
            var across: f32 = 0;
            var factors: f32 = 0;

            inline for (&self.children) |*child| {
                const factor = pass.flexOf(child);

                if (factor > 0) {
                    factors += factor;
                } else {
                    const size = pass.measure(child, rt, self.limits(constraint, 0, geometry.inf));
                    used += mainOf(size);
                    across = @max(across, crossOf(size));
                }
            }

            const free = if (bounded) @max(0, space - used) else 0;

            inline for (&self.children) |*child| {
                const factor = pass.flexOf(child);

                if (factor > 0) {
                    const share = free * factor / factors;
                    const size = pass.measure(child, rt, self.limits(constraint, share, share));
                    used += mainOf(size);
                    across = @max(across, crossOf(size));
                }
            }

            const limit = crossOf(constraint.max);
            if (self.values.cross == .stretch and !std.math.isInf(limit))
                across = limit;

            const along = if (bounded and (factors > 0 or self.values.main != .start)) space else used;

            return constraint.constrain(extent(along, across));
        }

        pub fn layout(self: *Self) void {
            const size = self.box.size;
            const count = self.shown();
            var used = self.gaps();

            inline for (&self.children) |*child| {
                if (!pass.isAbsent(child)) used += mainOf(pass.boxOf(child).size);
            }

            const extra = @max(0, mainOf(size) - used);
            var along: f32 = switch (self.values.main) {
                .between, .start => 0,
                .center => extra / 2,
                .end => extra,
            };
            const step = if (self.values.main == .between and count > 1)
                self.values.gap + extra / @as(f32, @floatFromInt(count - 1))
            else
                self.values.gap;

            inline for (&self.children) |*child| {
                const box = pass.boxOf(child);
                const free = crossOf(size) - crossOf(box.size);
                const across: f32 = switch (self.values.cross) {
                    .start, .stretch => 0,
                    .center => free / 2,
                    .end => free,
                };
                const offset = extent(along, across);

                box.at = .{
                    .x = offset.width,
                    .y = offset.height,
                };
                if (!pass.isAbsent(child)) along += mainOf(box.size) + step;
            }
        }
    };
}

pub fn Flex(Inner: type, Marks: type, comptime axis: Axis) type {
    return struct {
        values: flex_zig.Values = .{},
        children: Inner,

        const Self = @This();

        pub const kind: blueprint.Kind = .view;
        pub const Values = flex_zig.Values;
        pub const Bound: type = Marks;
        pub const effects = .{
            .gap = Change.measure,
            .main = Change.measure,
            .cross = Change.measure,
        };
        pub const Node: type = flex_zig.Node(blueprint.Nodes(Inner), axis);

        pub fn Rebind(Next: type) type {
            return Flex(Inner, Next, axis);
        }

        pub const gap = Setter("gap").call;
        pub const main = Setter("main").call;
        pub const cross = Setter("cross").call;

        pub const apply = modifiers.apply;
        pub const bg = modifiers.bg;
        pub const clip = modifiers.clip;
        pub const cover = modifiers.cover;
        pub const flex = modifiers.flex;
        pub const frame = modifiers.frame;
        pub const offset = modifiers.offset;
        pub const onDrop = modifiers.onDrop;
        pub const onHover = modifiers.onHover;
        pub const onInput = modifiers.onInput;
        pub const onKey = modifiers.onKey;
        pub const onPointer = modifiers.onPointer;
        pub const onShortcut = modifiers.onShortcut;
        pub const onSize = modifiers.onSize;
        pub const onTap = modifiers.onTap;
        pub const onWheel = modifiers.onWheel;
        pub const opacity = modifiers.opacity;
        pub const padding = modifiers.padding;
        pub const scale = modifiers.scale;
    };
}

fn Plain(Given: type, comptime axis: Axis) type {
    return Flex(Children(Given), blueprint.Unbound(Values), axis);
}

pub fn row(children: anytype) Plain(@TypeOf(children), .horizontal) {
    return .{ .children = blueprint.children(children) };
}

pub fn column(children: anytype) Plain(@TypeOf(children), .vertical) {
    return .{ .children = blueprint.children(children) };
}
