const std = @import("std");
const core = @import("core");
const ast = core.ast;
const token = core.token;
const types = core.types;

const CheckError = @import("type_checker.zig").CheckError;
const EvaluationError = @import("evaluator.zig").EvaluationError;
const Failure = core.Failure;
const LoadError = @import("loader.zig").LoadError;
const Loader = @import("loader.zig").Loader;
const NameError = @import("name_resolver.zig").NameError;
const NameResolver = @import("name_resolver.zig").NameResolver;
const TypeChecker = @import("type_checker.zig").TypeChecker;

pub const Analyzer = struct {
    arena: *std.heap.ArenaAllocator,
    loader: *Loader,
    name_resolver: NameResolver,
    type_checker: TypeChecker,
    failure: ?Failure = null,

    pub fn init(
        arena: *std.heap.ArenaAllocator,
        io: std.Io,
        loader: *Loader,
        type_registry: *types.Registry,
    ) Analyzer {
        const program: ast.Program = .{ .modules = loader.modules.items, .types = type_registry };
        return .{
            .arena = arena,
            .loader = loader,
            .name_resolver = NameResolver.init(arena, io, loader, type_registry),
            .type_checker = TypeChecker.init(arena, program),
        };
    }

    pub fn analyze(self: *Analyzer) AnalyzeError!ast.Program {
        self.name_resolver.type_checker = &self.type_checker;
        self.name_resolver.resolve() catch |resolve_error| {
            self.recordFailure(self.name_resolver.failure orelse self.type_checker.failure);
            return resolve_error;
        };
        const exposed_functions = self.name_resolver.resolveExposures() catch |resolve_error| {
            self.recordFailure(self.name_resolver.failure);
            return resolve_error;
        };
        const program: ast.Program = .{
            .modules = self.loader.modules.items,
            .types = self.type_checker.program.types,
            .exposed_functions = exposed_functions,
        };
        self.type_checker.program = program;
        self.type_checker.failure = null;
        self.type_checker.check() catch |type_error| {
            self.recordFailure(self.type_checker.failure orelse self.name_resolver.failure);
            return type_error;
        };
        try self.appendInstances();
        return program;
    }

    pub fn collectCallTrace(self: *const Analyzer, allocator: std.mem.Allocator, failure: Failure) std.mem.Allocator.Error![]const CallNote {
        var notes: std.ArrayList(CallNote) = .empty;
        if (self.type_checker.trace.len > 0) {
            for (self.type_checker.trace) |call| try notes.append(allocator, .{ .module = call.module, .location = call.location });
            return notes.items;
        }
        var function = failure.function;
        while (function) |current| {
            const call = self.type_checker.findCreatingCall(current) orelse break;
            function = call.caller;
            if (notes.items.len > 0) {
                const last = &notes.items[notes.items.len - 1];
                if (last.module == call.module and std.meta.eql(last.location, call.location)) {
                    last.count += 1;
                    continue;
                }
            }
            try notes.append(allocator, .{ .module = call.module, .location = call.location });
        }
        return notes.items;
    }

    fn recordFailure(self: *Analyzer, failure: ?Failure) void {
        var recorded = failure orelse return;
        if (recorded.function == null) recorded.function = self.type_checker.failed_function;
        self.failure = recorded;
    }

    fn appendInstances(self: *Analyzer) std.mem.Allocator.Error!void {
        for (self.loader.modules.items) |*module| {
            if (module.instances.items.len == 0) continue;
            const length = module.declarations.len;
            const declarations = try self.arena.allocator().alloc(ast.Declaration, length + module.instances.items.len);
            @memcpy(declarations[0..length], module.declarations);
            for (module.instances.items, declarations[length..]) |instance, *declaration| declaration.* = instance.*;
            module.declarations = declarations;
            module.instances = .empty;
        }
    }
};

pub const CallNote = struct {
    module: usize,
    location: token.Location,
    count: usize = 1,
};

pub const AnalyzeError = NameError || LoadError || CheckError || EvaluationError;

test "analyze: rejects an error set as the success type of a result" {
    const declarations = "error First\n    Missing\nerror Second\n    Invalid\n";
    const examples = [_]struct { source: []const u8, row: usize, column: usize }{
        .{ .source = "fn read -> First!First = First::Missing", .row = 5, .column = 18 },
        .{ .source = "fn read -> First!Second = Second::Invalid", .row = 5, .column = 18 },
        .{ .source = "error Empty\nconst Response = Empty!Second", .row = 6, .column = 24 },
        .{ .source = "const Alias = Second\nconst Response = First!Alias", .row = 6, .column = 24 },
        .{ .source = "const Response = First!(First || Second)", .row = 5, .column = 25 },
        .{ .source = "const Callback = fn(u8) -> First!Second\nfn run(_: *Callback) = noop", .row = 5, .column = 34 },
        .{ .source = "struct Record\n    field: ?(First!Second)\nfn run(_: Record) = noop", .row = 6, .column = 20 },
        .{ .source = "fn read -> !Second = Second::Invalid", .row = 5, .column = 13 },
        .{ .source = "fn Response(type T) -> type = First!T\nconst Answer = Response(Second)", .row = 5, .column = 37 },
        .{ .source = "fn copy(type T, value: T) -> First!T = value\nfn run -> !void\n    _ = try copy(Second, Second::Invalid)", .row = 5, .column = 36 },
        .{ .source = "fn(type T) copy(value: T) -> !T = value\nfn run -> !void\n    _ = try copy(Second::Invalid)", .row = 5, .column = 31 },
        .{ .source = "typeclass Copy(type T)\n    fn copy(value: T) -> First!T = value\ninstance Copy(Second)", .row = 6, .column = 32 },
        .{ .source = "typeclass Copy(type T)\n    fn copy(value: T) -> !T = value\ninstance Copy(Second)", .row = 6, .column = 27 },
        .{ .source = "typeclass Pair(type A, type B)\nfn run(value: Pair(_, First!T), type T) = _ = value\nfn check = run(1u8, Second)", .row = 7, .column = 16 },
    };
    for (examples) |example| {
        var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
        defer arena.deinit();
        var program_directory = std.testing.tmpDir(.{});
        defer program_directory.cleanup();
        const program_path = try std.fs.path.join(arena.allocator(), &.{ ".zig-cache", "tmp", &program_directory.sub_path });
        var loader = Loader.init(program_path, program_path);
        const source = try std.mem.concat(arena.allocator(), u8, &.{ declarations, example.source });
        try program_directory.dir.writeFile(std.testing.io, .{ .sub_path = "main.mn", .data = source });
        try loader.loadMainModule(&arena, std.testing.io, "main");
        var type_registry: types.Registry = .{};
        var analyzer = Analyzer.init(&arena, std.testing.io, &loader, &type_registry);
        try std.testing.expectError(error.ErrorSetAsSuccess, analyzer.analyze());
        try std.testing.expectEqualStrings("the success type of a result cannot be an error set", analyzer.failure.?.message);
        try std.testing.expectEqual(token.Location{ .row = example.row, .column = example.column }, analyzer.failure.?.location.?);
    }
}

test "analyze: accepts plain error sets and results containing optional error sets" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var program_directory = std.testing.tmpDir(.{});
    defer program_directory.cleanup();
    const program_path = try std.fs.path.join(arena.allocator(), &.{ ".zig-cache", "tmp", &program_directory.sub_path });
    var loader = Loader.init(program_path, program_path);
    const source =
        \\error First
        \\    Missing
        \\error Second
        \\    Invalid
        \\fn read -> Second = Second::Invalid
        \\fn copy(type T, value: T) -> First!T = value
        \\fn run -> First!?Second = copy(?Second, some(read()))
        \\fn check -> First!?First = some(First::Missing)
        \\fn fail -> First!?First = First::Missing
    ;
    try program_directory.dir.writeFile(std.testing.io, .{ .sub_path = "main.mn", .data = source });
    try loader.loadMainModule(&arena, std.testing.io, "main");
    var type_registry: types.Registry = .{};
    var analyzer = Analyzer.init(&arena, std.testing.io, &loader, &type_registry);
    _ = try analyzer.analyze();
}

test "analyze: leaves conditions on local constants that need the current allocator for runtime" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var program_directory = std.testing.tmpDir(.{});
    defer program_directory.cleanup();
    const program_path = try std.fs.path.join(arena.allocator(), &.{ ".zig-cache", "tmp", &program_directory.sub_path });
    var loader = Loader.init(program_path, "library");
    const source =
        \\import mn::memory
        \\fn main
        \\    var heap = memory::Heap::init()
        \\    with &heap
        \\    const number = memory::create(i32) catch unreachable
        \\    defer memory::destroy(number)
        \\    number.* = 1
        \\    if (number.* != 1) unreachable
        \\    const other = create_number()
        \\    defer memory::destroy(other)
        \\    other.* = 2
        \\    if (other.* != 2) unreachable
        \\    if (other.* == 1) unreachable
        \\    if (twice(2) != 4) unknown()
        \\fn create_number -> *i32 = memory::create(i32) catch unreachable
        \\fn twice(value: i32) -> i32 = value * 2
    ;
    try program_directory.dir.writeFile(std.testing.io, .{ .sub_path = "main.mn", .data = source });
    try loader.loadMainModule(&arena, std.testing.io, "main");
    var type_registry: types.Registry = .{};
    var analyzer = Analyzer.init(&arena, std.testing.io, &loader, &type_registry);
    _ = try analyzer.analyze();
    const body = loader.modules.items[0].declarations[1].kind.function_definition.body;
    try std.testing.expectEqual(null, body[5].kind.@"if".known);
    try std.testing.expectEqual(null, body[9].kind.@"if".known);
    try std.testing.expectEqual(null, body[10].kind.@"if".known);
    try std.testing.expectEqual(false, body[11].kind.@"if".known);
}

test "analyze: a call in a condition uses the wrapper's allocator parameter" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var program_directory = std.testing.tmpDir(.{});
    defer program_directory.cleanup();
    const program_path = try std.fs.path.join(arena.allocator(), &.{ ".zig-cache", "tmp", &program_directory.sub_path });
    var loader = Loader.init(program_path, "library");
    const source =
        \\import mn::memory
        \\fn check -> bool
        \\    const number = memory::create(i32) catch unreachable
        \\    defer memory::destroy(number)
        \\    number.* = 1
        \\    return number.* != 1
        \\fn wrapper
        \\    if (check()) unreachable
        \\fn main
        \\    var heap = memory::Heap::init()
        \\    with &heap
        \\    wrapper()
    ;
    try program_directory.dir.writeFile(std.testing.io, .{ .sub_path = "main.mn", .data = source });
    try loader.loadMainModule(&arena, std.testing.io, "main");
    var type_registry: types.Registry = .{};
    var analyzer = Analyzer.init(&arena, std.testing.io, &loader, &type_registry);
    _ = try analyzer.analyze();
    const module = loader.modules.items[0];
    const call = module.declarations[3].kind.function_definition.body[2].kind.call.kind.call;
    const wrapper = ast.extractResolution(call.callee).function;
    const body = ast.findDeclaration(module, wrapper.declaration).kind.function_definition.body;
    const condition = body[0].kind.@"if".condition.kind.call;
    try std.testing.expectEqual(1, condition.arguments.len);
    try std.testing.expectEqual(ast.Resolution{ .parameter = 0 }, condition.arguments[0].value.kind.identifier.resolution.?);
}

test "analyze: rejects invalid shared library functions and conflicting exposed names" {
    const cases: []const struct { source: []const u8, function: []const u8 = "first::value", modules: []const []const u8 = &.{}, failure: AnalyzeError } = &.{
        .{ .source = "private fn value -> i32 = 1", .failure = error.PrivateExposure },
        .{ .source = "const value = 1", .failure = error.NotAFunction },
        .{ .source = "external fn value -> i32", .failure = error.NotAFunction },
        .{ .source = "fn value(type T, number: T) -> T = number", .failure = error.InvalidExposure },
        .{ .source = "inline fn value -> i32 = 1", .failure = error.InvalidExposure },
        .{ .source = "comptime fn value -> i32 = 1", .failure = error.InvalidExposure },
        .{ .source = "struct Data\n    number: i32\nfn value(data: Data) -> i32 = data.number", .failure = error.InternalStructInExternalFunction },
        .{ .source = "import mn::memory\nfn value -> memory::Error!usize\n    const bytes = try memory::allocate(u8, 2)\n    defer memory::free(bytes)\n    return bytes.length", .failure = error.MissingAllocator },
        .{ .source = "fn main = noop", .function = "first::main", .failure = error.InvalidExposure },
        .{ .source = "fn value -> i32 = 2", .modules = &.{"second"}, .failure = error.DuplicateFunction },
        .{ .source = "external fn value -> i32", .function = "second::value", .modules = &.{"first"}, .failure = error.DuplicateFunction },
    };
    for (cases) |example| {
        var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
        defer arena.deinit();
        var program_directory = std.testing.tmpDir(.{});
        defer program_directory.cleanup();
        const program_path = try std.fs.path.join(arena.allocator(), &.{ ".zig-cache", "tmp", &program_directory.sub_path });
        var loader = Loader.init(program_path, "library");
        try program_directory.dir.writeFile(std.testing.io, .{ .sub_path = "first.mn", .data = example.source });
        try program_directory.dir.writeFile(std.testing.io, .{ .sub_path = "second.mn", .data = "fn value -> i32 = 1" });
        try loader.loadLibraryModules(&arena, std.testing.io, &.{example.function}, example.modules);
        var type_registry: types.Registry = .{};
        var analyzer = Analyzer.init(&arena, std.testing.io, &loader, &type_registry);
        try std.testing.expectError(example.failure, analyzer.analyze());
        try std.testing.expect(analyzer.failure != null);
    }
}

test "analyze: validates every module tuple constant declaration" {
    const cases: []const struct { source: []const u8, failure: AnalyzeError } = &.{
        .{ .source = "const { _, _ } = 1u8", .failure = error.NotTuple },
        .{ .source = "const { _, _ } = { 1u8, true, 3u8 }", .failure = error.WrongNameCount },
        .{ .source = "const { item, item } = { 1u8, true }", .failure = error.DuplicateConstant },
        .{ .source = "const item = 0u8\nconst { _, item } = { 1u8, true }", .failure = error.DuplicateConstant },
        .{ .source = "const { Self, _ } = { 1u8, true }", .failure = error.ReservedName },
        .{ .source = "const { *item, _ } = { 1u8, true }", .failure = error.NotAddressable },
        .{ .source = "const { item, _ } = pair\nconst pair = { item, true }", .failure = error.ConstantRefersToItself },
        .{ .source = "external fn number() -> u8\nconst { _, _ } = { 1u8, number() }", .failure = error.ExternalCall },
        .{ .source = "const pair = { 1u8, true }\nconst { *item, _ } = pair\nfn main = item.* = 2", .failure = error.NotWritable },
    };
    for (cases) |example| {
        var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
        defer arena.deinit();
        var program_directory = std.testing.tmpDir(.{});
        defer program_directory.cleanup();
        const program_path = try std.fs.path.join(arena.allocator(), &.{ ".zig-cache", "tmp", &program_directory.sub_path });
        var loader = Loader.init(program_path, program_path);
        try program_directory.dir.writeFile(std.testing.io, .{ .sub_path = "main.mn", .data = example.source });
        try loader.loadMainModule(&arena, std.testing.io, "main");
        var type_registry: types.Registry = .{};
        var analyzer = Analyzer.init(&arena, std.testing.io, &loader, &type_registry);
        try std.testing.expectError(example.failure, analyzer.analyze());
    }
}

test "collectCallTrace: lists the calls that created nested instances in order" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var program_directory = std.testing.tmpDir(.{});
    defer program_directory.cleanup();
    const program_path = try std.fs.path.join(
        arena.allocator(),
        &.{ ".zig-cache", "tmp", &program_directory.sub_path },
    );
    var loader = @import("loader.zig").Loader.init(program_path, program_path);
    try program_directory.dir.writeFile(std.testing.io, .{ .sub_path = "main.mn", .data = "import mn\nfn inner(comptime flag: bool)\n    if (flag) mn::comptime::error(\"boom\")\nfn outer(comptime flag: bool) = inner(flag)\nfn main() = outer(true)" });
    try loader.loadMainModule(&arena, std.testing.io, "main");
    var type_registry: types.Registry = .{};
    var analyzer = Analyzer.init(&arena, std.testing.io, &loader, &type_registry);

    try std.testing.expectError(error.ComptimeError, analyzer.analyze());
    try std.testing.expectEqual(token.Location{ .row = 3, .column = 15 }, analyzer.failure.?.location.?);
    const trace = try analyzer.collectCallTrace(arena.allocator(), analyzer.failure.?);
    try std.testing.expectEqual(2, trace.len);
    try std.testing.expectEqual(token.Location{ .row = 4, .column = 33 }, trace[0].location);
    try std.testing.expectEqual(1, trace[0].count);
    try std.testing.expectEqual(token.Location{ .row = 5, .column = 13 }, trace[1].location);
    try std.testing.expectEqual(1, trace[1].count);
}

test "collectCallTrace: folds a call repeated by recursive instances into one note with its count" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var program_directory = std.testing.tmpDir(.{});
    defer program_directory.cleanup();
    const program_path = try std.fs.path.join(
        arena.allocator(),
        &.{ ".zig-cache", "tmp", &program_directory.sub_path },
    );
    var loader = @import("loader.zig").Loader.init(program_path, program_path);
    try program_directory.dir.writeFile(std.testing.io, .{ .sub_path = "main.mn", .data = "import mn\nfn count(comptime n: usize)\n    if (n == 0) mn::comptime::error(\"done\")\n    else count(n - 1)\nfn main() = count(3)" });
    try loader.loadMainModule(&arena, std.testing.io, "main");
    var type_registry: types.Registry = .{};
    var analyzer = Analyzer.init(&arena, std.testing.io, &loader, &type_registry);

    try std.testing.expectError(error.ComptimeError, analyzer.analyze());
    try std.testing.expectEqual(token.Location{ .row = 3, .column = 17 }, analyzer.failure.?.location.?);
    const trace = try analyzer.collectCallTrace(arena.allocator(), analyzer.failure.?);
    try std.testing.expectEqual(2, trace.len);
    try std.testing.expectEqual(token.Location{ .row = 4, .column = 10 }, trace[0].location);
    try std.testing.expectEqual(3, trace[0].count);
    try std.testing.expectEqual(token.Location{ .row = 5, .column = 13 }, trace[1].location);
    try std.testing.expectEqual(1, trace[1].count);
}

test "collectCallTrace: gives no notes for an error outside an instance" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var program_directory = std.testing.tmpDir(.{});
    defer program_directory.cleanup();
    const program_path = try std.fs.path.join(
        arena.allocator(),
        &.{ ".zig-cache", "tmp", &program_directory.sub_path },
    );
    var loader = @import("loader.zig").Loader.init(program_path, program_path);
    try program_directory.dir.writeFile(std.testing.io, .{ .sub_path = "main.mn", .data = "import mn\nfn main() = mn::comptime::error(\"plain\")" });
    try loader.loadMainModule(&arena, std.testing.io, "main");
    var type_registry: types.Registry = .{};
    var analyzer = Analyzer.init(&arena, std.testing.io, &loader, &type_registry);

    try std.testing.expectError(error.ComptimeError, analyzer.analyze());
    try std.testing.expectEqual(token.Location{ .row = 2, .column = 13 }, analyzer.failure.?.location.?);
    try std.testing.expectEqual(0, (try analyzer.collectCallTrace(arena.allocator(), analyzer.failure.?)).len);
}
