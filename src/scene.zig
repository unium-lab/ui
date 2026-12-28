const gfx = @import("gfx");
const window = @import("window");

pub fn check(Scene: type) void {
    for ([_][]const u8{
        "root",
        "fonts",
        "background",
        "vsync",
    }) |name| {
        if (@typeInfo(Scene) != .@"struct" or !@hasField(Scene, name))
            @compileError(@typeName(Scene) ++ " is not a scene: it has no " ++ name);
    }

    if (!@hasDecl(Scene, "open"))
        @compileError(@typeName(Scene) ++ " is not a scene: it has no open");
}

pub fn Window(Root: type) type {
    return struct {
        root: Root,
        title: [:0]const u8 = "",
        app_id: [:0]const u8 = "",
        width: u32 = 800,
        height: u32 = 600,
        fonts: []const [:0]const u8 = &.{},
        background: gfx.Color = .white,
        vsync: bool = true,

        pub fn open(self: @This(), app: *window.App) window.Error!window.Window {
            return app.createWindow(.{
                .title = self.title,
                .app_id = self.app_id,
                .width = self.width,
                .height = self.height,
            });
        }
    };
}
