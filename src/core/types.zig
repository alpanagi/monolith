const std = @import("std");
const ast = @import("ast.zig");
const token = @import("token.zig");

const Value = @import("value.zig").Value;

pub const Type = union(enum) {
    number: NumberType,
    boolean,
    void,
    type,
    @"struct": Struct,
    @"enum": *const Enum,
    array: *const Array,
    slice: *const Slice,
    pointer: *const Pointer,
    optional: *const Optional,
    result: *const Result,
    tuple: *const Tuple,
    function: *const Function,
    variable: Variable,
    application: *const Application,
};

pub const NumberType = enum {
    i8,
    i16,
    i32,
    i64,
    i128,
    isize,
    u8,
    u16,
    u32,
    u64,
    u128,
    usize,
    f16,
    f32,
    f64,
    f128,
};

pub const Struct = struct {
    module: usize,
    name: []const u8,
    external: bool = false,
    @"inline": bool = false,
    fields: []const Field,
    origin: ?*Origin = null,
};

pub const Enum = struct {
    module: usize,
    path: []const []const u8 = &.{},
    position: usize = 0,
    name: []const u8,
    kind: EnumKind = .enumeration,
    cases: []const Case = &.{},
    parts: []const *const Enum = &.{},
};

pub const EnumKind = enum {
    enumeration,
    error_set,
};

pub const Case = struct {
    name: []const u8,
    type: ?Type,
    declaring: *const Enum,
    tag: usize,
    location: token.Location,
};

pub const Origin = struct {
    call: ?struct {
        function: ast.Resolution.Function,
        bindings: []const Bound = &.{},
        parameters: []const Value,
    } = null,
    function: ?ast.Resolution.Function = null,
    arguments: []const Type = &.{},
    mixed_application: ?*const Application = null,
};

pub const Field = struct {
    name: []const u8,
    type: Type,
    private: bool = false,
    default: ?*ast.Expression = null,
    default_value: ?*?Value = null,
    location: token.Location,
};

pub const Array = struct {
    length: u64,
    element: Type,
    variables: bool = false,
    length_pattern: ?ValuePattern = null,

    fn lengthPattern(self: *const Array) ValuePattern {
        return self.length_pattern orelse .{ .known = .{ .type = .{ .number = .usize }, .value = .{ .integer = .{ .unsigned = self.length } } } };
    }
};

pub const Slice = struct {
    element: Type,
    constant: bool,
    variables: bool = false,
};

pub const Pointer = struct {
    target: Type,
    many: bool,
    constant: bool,
    variables: bool = false,
};

pub const Optional = struct {
    child: Type,
    variables: bool = false,
};

pub const Result = struct {
    error_set: *const Enum,
    value: Type,
    variables: bool = false,
};

pub const Tuple = struct {
    elements: []const Type,
    variables: bool = false,
};

pub const Function = struct {
    parameters: []const Type,
    return_type: Type,
    variables: bool = false,
};

pub const Variable = struct {
    scope: Scope,
    index: usize,
};

pub const Scope = enum {
    typeclass,
    instance,
    function,
    declared,
};

pub const Application = struct {
    constructor: Constructor,
    arguments: []const Type,
    values: []const ValuePattern = &.{},
    variables: bool = true,
};

pub const Constructor = union(enum) {
    variable: Variable,
    function: ast.Resolution.Function,
    typeclass_function: ast.Resolution.TypeclassFunction,
};

const placeholder_length: u64 = 1;

pub const Argument = union(enum) {
    type: Type,
    constructor: Constructor,
    value: Bound,

    pub fn same(self: Argument, other: Argument) bool {
        if (self == .value) return other == .value and self.value.same(other.value);
        return std.meta.eql(self, other);
    }
};

pub const ValuePattern = union(enum) {
    variable: Variable,
    known: Bound,
    computed: *const ast.Expression,

    fn same(self: ValuePattern, other: ValuePattern) bool {
        return switch (self) {
            .known => |bound| other == .known and bound.same(other.known),
            .variable => |variable| other == .variable and std.meta.eql(variable, other.variable),
            .computed => |computed| other == .computed and ast.sameComputation(computed, other.computed),
        };
    }
};

pub const Bound = struct {
    type: Type,
    value: Value,

    pub fn same(self: Bound, other: Bound) bool {
        return std.meta.eql(self.type, other.type) and self.value.isSameKey(other.value);
    }
};

pub const Registry = struct {
    entries: std.ArrayList(Type) = .empty,
    arrays: std.ArrayList(*const Array) = .empty,
    slices: std.ArrayList(*const Slice) = .empty,
    pointers: std.ArrayList(*const Pointer) = .empty,
    optionals: std.ArrayList(*const Optional) = .empty,
    results: std.ArrayList(*const Result) = .empty,
    tuples: std.ArrayList(*const Tuple) = .empty,
    functions: std.ArrayList(*const Function) = .empty,
    applications: std.ArrayList(*const Application) = .empty,
    combined: std.ArrayList(*const Enum) = .empty,
    tags: usize = 1,
    first_test_entry: ?usize = null,

    pub fn add(
        self: *Registry,
        allocator: std.mem.Allocator,
        value_type: Type,
    ) std.mem.Allocator.Error!void {
        try self.entries.append(allocator, value_type);
    }

    pub fn addArray(
        self: *Registry,
        allocator: std.mem.Allocator,
        length: u64,
        element: Type,
    ) std.mem.Allocator.Error!*const Array {
        for (self.arrays.items) |array| {
            if (array.length_pattern == null and array.length == length and std.meta.eql(array.element, element)) return array;
        }
        const array = try allocator.create(Array);
        array.* = .{ .length = length, .element = element, .variables = hasVariables(element) };
        try self.arrays.append(allocator, array);
        return array;
    }

    pub fn addPatternArray(
        self: *Registry,
        allocator: std.mem.Allocator,
        pattern: ValuePattern,
        element: Type,
    ) std.mem.Allocator.Error!*const Array {
        if (pattern == .known) return self.addArray(allocator, @intCast(pattern.known.value.integer.unsigned), element);
        for (self.arrays.items) |array| {
            const previous = array.length_pattern orelse continue;
            if (previous.same(pattern) and std.meta.eql(array.element, element)) return array;
        }
        const array = try allocator.create(Array);
        array.* = .{ .length = placeholder_length, .element = element, .variables = true, .length_pattern = pattern };
        try self.arrays.append(allocator, array);
        return array;
    }

    pub fn readOnlyBytes(self: *Registry, allocator: std.mem.Allocator) std.mem.Allocator.Error!Type {
        return .{ .slice = try self.addSlice(allocator, .{ .number = .u8 }, true) };
    }

    pub fn addSlice(
        self: *Registry,
        allocator: std.mem.Allocator,
        element: Type,
        constant: bool,
    ) std.mem.Allocator.Error!*const Slice {
        for (self.slices.items) |slice| {
            if (slice.constant == constant and std.meta.eql(slice.element, element)) return slice;
        }
        const slice = try allocator.create(Slice);
        slice.* = .{ .element = element, .constant = constant, .variables = hasVariables(element) };
        try self.slices.append(allocator, slice);
        return slice;
    }

    pub fn addPointer(
        self: *Registry,
        allocator: std.mem.Allocator,
        pointer: Pointer,
    ) std.mem.Allocator.Error!*const Pointer {
        var marked = pointer;
        marked.variables = hasVariables(pointer.target);
        for (self.pointers.items) |existing| {
            if (std.meta.eql(existing.*, marked)) return existing;
        }
        const stored = try allocator.create(Pointer);
        stored.* = marked;
        try self.pointers.append(allocator, stored);
        return stored;
    }

    pub fn addOptional(
        self: *Registry,
        allocator: std.mem.Allocator,
        child: Type,
    ) std.mem.Allocator.Error!*const Optional {
        for (self.optionals.items) |optional| {
            if (std.meta.eql(optional.child, child)) return optional;
        }
        const optional = try allocator.create(Optional);
        optional.* = .{ .child = child, .variables = hasVariables(child) };
        try self.optionals.append(allocator, optional);
        return optional;
    }

    pub fn addResult(
        self: *Registry,
        allocator: std.mem.Allocator,
        error_set: *const Enum,
        value: Type,
    ) ResultError!*const Result {
        if (isErrorSet(value)) return error.ErrorSetAsSuccess;
        for (self.results.items) |result| {
            if (result.error_set == error_set and std.meta.eql(result.value, value)) return result;
        }
        const result = try allocator.create(Result);
        result.* = .{ .error_set = error_set, .value = value, .variables = hasVariables(value) };
        try self.results.append(allocator, result);
        return result;
    }

    pub fn addTuple(
        self: *Registry,
        allocator: std.mem.Allocator,
        elements: []const Type,
    ) std.mem.Allocator.Error!*const Tuple {
        for (self.tuples.items) |tuple| {
            if (isSameElements(tuple.elements, elements)) return tuple;
        }
        const tuple = try allocator.create(Tuple);
        tuple.* = .{ .elements = try allocator.dupe(Type, elements), .variables = anyVariables(elements) };
        try self.tuples.append(allocator, tuple);
        return tuple;
    }

    pub fn addFunction(
        self: *Registry,
        allocator: std.mem.Allocator,
        parameters: []const Type,
        return_type: Type,
    ) std.mem.Allocator.Error!*const Function {
        for (self.functions.items) |function| {
            if (!std.meta.eql(function.return_type, return_type)) continue;
            if (isSameElements(function.parameters, parameters)) return function;
        }
        const function = try allocator.create(Function);
        function.* = .{
            .parameters = try allocator.dupe(Type, parameters),
            .return_type = return_type,
            .variables = anyVariables(parameters) or hasVariables(return_type),
        };
        try self.functions.append(allocator, function);
        return function;
    }

    pub fn addCombined(
        self: *Registry,
        allocator: std.mem.Allocator,
        one: *const Enum,
        two: *const Enum,
    ) std.mem.Allocator.Error!*const Enum {
        if (!hasWholeParts(one) or !hasWholeParts(two)) {
            var selected: std.ArrayList(Case) = .empty;
            try selected.appendSlice(allocator, one.cases);
            for (two.cases) |case| {
                if (!containsCase(one, case)) try selected.append(allocator, case);
            }
            return self.addErrorCases(allocator, selected.items);
        }
        var parts: std.ArrayList(*const Enum) = .empty;
        for ([_]*const Enum{ one, two }) |side| {
            for (side.parts) |part| {
                if (std.mem.findScalar(*const Enum, parts.items, part) == null) try parts.append(allocator, part);
            }
        }
        if (parts.items.len == 1) return parts.items[0];
        std.mem.sort(*const Enum, parts.items, {}, isDeclaredBefore);
        var cases: std.ArrayList(Case) = .empty;
        for (parts.items) |part| try cases.appendSlice(allocator, part.cases);
        return self.addSelection(allocator, parts.items, cases.items);
    }

    pub fn addErrorCases(
        self: *Registry,
        allocator: std.mem.Allocator,
        selected: []const Case,
    ) std.mem.Allocator.Error!*const Enum {
        var parts: std.ArrayList(*const Enum) = .empty;
        for (selected) |case| {
            if (std.mem.findScalar(*const Enum, parts.items, case.declaring) == null) try parts.append(allocator, case.declaring);
        }
        if (parts.items.len == 1 and parts.items[0].cases.len == selected.len) return parts.items[0];
        std.mem.sort(*const Enum, parts.items, {}, isDeclaredBefore);
        var cases: std.ArrayList(Case) = .empty;
        for (parts.items) |part| {
            for (part.cases) |case| {
                const chosen = for (selected) |candidate| {
                    if (candidate.tag == case.tag) break true;
                } else false;
                if (chosen) try cases.append(allocator, case);
            }
        }
        return self.addSelection(allocator, parts.items, cases.items);
    }

    fn addSelection(
        self: *Registry,
        allocator: std.mem.Allocator,
        parts: []const *const Enum,
        cases: []const Case,
    ) std.mem.Allocator.Error!*const Enum {
        for (self.combined.items) |combined| {
            if (combined.parts.len != parts.len or combined.cases.len != cases.len) continue;
            const same_parts = for (parts) |part| {
                if (std.mem.findScalar(*const Enum, combined.parts, part) == null) break false;
            } else true;
            const same_cases = for (cases) |case| {
                if (!containsCase(combined, case)) break false;
            } else true;
            if (same_parts and same_cases) return combined;
        }
        var names: std.ArrayList([]const u8) = .empty;
        for (parts) |part| try names.append(allocator, part.name);
        const combined = try allocator.create(Enum);
        combined.* = .{
            .module = parts[0].module,
            .name = try std.mem.join(allocator, "_or_", names.items),
            .kind = .error_set,
            .cases = cases,
            .parts = parts,
        };
        try self.combined.append(allocator, combined);
        return combined;
    }

    pub fn addApplication(
        self: *Registry,
        allocator: std.mem.Allocator,
        constructor: Constructor,
        arguments: []const Type,
    ) std.mem.Allocator.Error!*const Application {
        return self.addMixedApplication(allocator, constructor, arguments, &.{});
    }

    pub fn addMixedApplication(
        self: *Registry,
        allocator: std.mem.Allocator,
        constructor: Constructor,
        arguments: []const Type,
        values: []const ValuePattern,
    ) std.mem.Allocator.Error!*const Application {
        for (self.applications.items) |application| {
            if (!std.meta.eql(application.constructor, constructor)) continue;
            if (!isSameElements(application.arguments, arguments) or values.len != application.values.len) continue;
            for (values, application.values) |value, previous| {
                if (!value.same(previous)) break;
            } else return application;
        }
        const application = try allocator.create(Application);
        application.* = .{ .constructor = constructor, .arguments = try allocator.dupe(Type, arguments), .values = try allocator.dupe(ValuePattern, values) };
        try self.applications.append(allocator, application);
        return application;
    }
};

pub const ResultError = std.mem.Allocator.Error || error{ErrorSetAsSuccess};

pub fn findBuiltInType(name: []const u8) ?Type {
    if (findNumberType(name)) |number| return .{ .number = number };
    if (std.mem.eql(u8, name, "bool")) return .boolean;
    if (std.mem.eql(u8, name, "void")) return .void;
    if (std.mem.eql(u8, name, "type")) return .type;
    return null;
}

pub fn isCompileTimeOnly(value_type: Type) bool {
    return containsTypeValue(value_type, null);
}

pub fn containsVariable(value_type: Type, scope: Scope) bool {
    if (!hasVariables(value_type)) return false;
    return switch (value_type) {
        .variable => |variable| variable.scope == scope,
        .application => |application| {
            if (application.constructor == .variable and application.constructor.variable.scope == scope) return true;
            for (application.values) |value| {
                if (containsValueVariable(value, scope)) return true;
            }
            for (application.arguments) |argument| {
                if (containsVariable(argument, scope)) return true;
            }
            return false;
        },
        .number, .boolean, .void, .type, .@"struct", .@"enum" => false,
        .pointer => |pointer| containsVariable(pointer.target, scope),
        .slice => |slice| containsVariable(slice.element, scope),
        .array => |array| (array.length_pattern != null and containsValueVariable(array.length_pattern.?, scope)) or containsVariable(array.element, scope),
        .optional => |optional| containsVariable(optional.child, scope),
        .result => |result| containsVariable(result.value, scope),
        .tuple => |tuple| {
            for (tuple.elements) |element| {
                if (containsVariable(element, scope)) return true;
            }
            return false;
        },
        .function => |function| {
            for (function.parameters) |parameter| {
                if (containsVariable(parameter, scope)) return true;
            }
            return containsVariable(function.return_type, scope);
        },
    };
}

pub fn matchArgument(pattern: Argument, concrete: Argument, scope: Scope, assigned: []?Argument, reads_only: bool) bool {
    return switch (pattern) {
        .type => |pattern_type| concrete == .type and (matchReadOnly(pattern_type, concrete.type, scope, assigned, reads_only) orelse matchType(pattern_type, concrete.type, scope, assigned, true)),
        .constructor => |constructor| concrete == .constructor and matchConstructor(constructor, concrete.constructor, scope, assigned),
        .value => pattern.same(concrete),
    };
}

fn matchReadOnly(pattern: Type, concrete: Type, scope: Scope, assigned: []?Argument, reads_only: bool) ?bool {
    if (!reads_only) return null;
    if (pattern == .slice and pattern.slice.constant and concrete == .slice and !concrete.slice.constant) {
        return matchType(pattern.slice.element, concrete.slice.element, scope, assigned, true);
    }
    if (pattern == .pointer and pattern.pointer.constant and concrete == .pointer and !concrete.pointer.constant and pattern.pointer.many == concrete.pointer.many) {
        return matchType(pattern.pointer.target, concrete.pointer.target, scope, assigned, true);
    }
    return null;
}

pub fn matchType(pattern: Type, concrete: Type, scope: Scope, assigned: []?Argument, exact: bool) bool {
    switch (pattern) {
        .variable => |variable| {
            if (variable.scope != scope) return !exact or std.meta.eql(pattern, concrete);
            const earlier = assigned[variable.index] orelse {
                assigned[variable.index] = .{ .type = concrete };
                return true;
            };
            return earlier == .type and std.meta.eql(earlier.type, concrete);
        },
        .application => |application| {
            const other = getApplication(concrete, application.constructor == .function and (!exact or application.values.len != 0)) orelse return false;
            if (!matchConstructor(application.constructor, other.constructor, scope, assigned)) return false;
            const arguments = other.arguments;
            if (arguments.len != application.arguments.len) return false;
            if (exact or application.values.len != 0) {
                if (application.values.len != other.values.len) return false;
                for (application.values, other.values) |pattern_value, concrete_value| {
                    if (!matchValue(pattern_value, concrete_value, scope, assigned, exact)) return false;
                }
            }
            for (application.arguments, arguments) |argument, concrete_argument| {
                if (!matchType(argument, concrete_argument, scope, assigned, exact)) return false;
            }
            return true;
        },
        .number, .boolean, .void, .type, .@"struct", .@"enum" => return !exact or std.meta.eql(pattern, concrete),
        .pointer => |pointer| {
            if (concrete != .pointer or concrete.pointer.many != pointer.many) return false;
            if (exact and concrete.pointer.constant != pointer.constant) return false;
            return matchType(pointer.target, concrete.pointer.target, scope, assigned, exact);
        },
        .slice => |slice| {
            if (concrete != .slice) return false;
            if (exact and concrete.slice.constant != slice.constant) return false;
            return matchType(slice.element, concrete.slice.element, scope, assigned, exact);
        },
        .array => |array| {
            if (concrete != .array) return false;
            if (!matchValue(array.lengthPattern(), concrete.array.lengthPattern(), scope, assigned, exact)) return false;
            return matchType(array.element, concrete.array.element, scope, assigned, exact);
        },
        .optional => |optional| {
            if (concrete != .optional) return false;
            return matchType(optional.child, concrete.optional.child, scope, assigned, exact);
        },
        .result => |result| {
            if (concrete != .result or concrete.result.error_set != result.error_set) return false;
            return matchType(result.value, concrete.result.value, scope, assigned, exact);
        },
        .tuple => |tuple| {
            if (concrete != .tuple or concrete.tuple.elements.len != tuple.elements.len) return false;
            for (tuple.elements, concrete.tuple.elements) |element, concrete_element| {
                if (!matchType(element, concrete_element, scope, assigned, exact)) return false;
            }
            return true;
        },
        .function => |function| {
            if (concrete != .function or concrete.function.parameters.len != function.parameters.len) return false;
            for (function.parameters, concrete.function.parameters) |parameter, concrete_parameter| {
                if (!matchType(parameter, concrete_parameter, scope, assigned, exact)) return false;
            }
            return matchType(function.return_type, concrete.function.return_type, scope, assigned, exact);
        },
    }
}

fn getApplication(value_type: Type, mixed: bool) ?Application {
    return switch (value_type) {
        .application => |application| application.*,
        .@"struct" => |struct_type| {
            const origin = struct_type.origin orelse return null;
            if (origin.mixed_application) |application| return if (mixed) application.* else null;
            const function = origin.function orelse return null;
            return .{ .constructor = .{ .function = function }, .arguments = origin.arguments };
        },
        else => null,
    };
}

fn containsValueVariable(pattern: ValuePattern, scope: Scope) bool {
    return switch (pattern) {
        .known => false,
        .variable => |variable| variable.scope == scope,
        .computed => scope == .instance,
    };
}

fn matchValue(pattern: ValuePattern, concrete: ValuePattern, scope: Scope, assigned: []?Argument, exact: bool) bool {
    if (pattern == .computed) return scope == .instance or !exact or pattern.same(concrete);
    if (pattern == .known) return pattern.same(concrete);
    const variable = pattern.variable;
    if (variable.scope != scope) return !exact or pattern.same(concrete);
    if (concrete != .known) return false;
    const earlier = assigned[variable.index] orelse {
        assigned[variable.index] = .{ .value = concrete.known };
        return true;
    };
    return earlier == .value and earlier.value.same(concrete.known);
}

fn substituteValue(pattern: ValuePattern, arguments: []const Argument, scope: Scope) ValuePattern {
    if (pattern != .variable or pattern.variable.scope != scope or pattern.variable.index >= arguments.len) return pattern;
    const argument = arguments[pattern.variable.index];
    return if (argument == .value) .{ .known = argument.value } else pattern;
}

fn renameValue(pattern: ValuePattern, from: Scope, to: Scope) ValuePattern {
    if (pattern != .variable or pattern.variable.scope != from) return pattern;
    return .{ .variable = .{ .scope = to, .index = pattern.variable.index } };
}

pub fn substitute(
    allocator: std.mem.Allocator,
    registry: *Registry,
    value_type: Type,
    arguments: []const Argument,
    scope: Scope,
) ResultError!Type {
    return switch (value_type) {
        .variable => |variable| {
            if (variable.scope != scope or variable.index >= arguments.len) return value_type;
            const argument = arguments[variable.index];
            return if (argument == .type) argument.type else value_type;
        },
        .number, .boolean, .void, .type, .@"struct", .@"enum" => value_type,
        .application => |application| {
            var constructor = application.constructor;
            if (constructor == .variable and constructor.variable.scope == scope and constructor.variable.index < arguments.len) {
                const argument = arguments[constructor.variable.index];
                if (argument == .constructor) constructor = argument.constructor;
            }
            const substituted = try allocator.alloc(Type, application.arguments.len);
            for (application.arguments, substituted) |argument, *result| {
                result.* = try substitute(allocator, registry, argument, arguments, scope);
            }
            const values = try allocator.alloc(ValuePattern, application.values.len);
            for (application.values, values) |value, *result| result.* = substituteValue(value, arguments, scope);
            return .{ .application = try registry.addMixedApplication(allocator, constructor, substituted, values) };
        },
        .pointer => |pointer| .{ .pointer = try registry.addPointer(allocator, .{
            .target = try substitute(allocator, registry, pointer.target, arguments, scope),
            .many = pointer.many,
            .constant = pointer.constant,
        }) },
        .slice => |slice| .{ .slice = try registry.addSlice(
            allocator,
            try substitute(allocator, registry, slice.element, arguments, scope),
            slice.constant,
        ) },
        .array => |array| {
            const element = try substitute(allocator, registry, array.element, arguments, scope);
            return .{ .array = try registry.addPatternArray(allocator, substituteValue(array.lengthPattern(), arguments, scope), element) };
        },
        .optional => |optional| .{ .optional = try registry.addOptional(
            allocator,
            try substitute(allocator, registry, optional.child, arguments, scope),
        ) },
        .result => |result| .{ .result = try registry.addResult(
            allocator,
            result.error_set,
            try substitute(allocator, registry, result.value, arguments, scope),
        ) },
        .tuple => |tuple| {
            const elements = try allocator.alloc(Type, tuple.elements.len);
            for (tuple.elements, elements) |element, *result| result.* = try substitute(allocator, registry, element, arguments, scope);
            return .{ .tuple = try registry.addTuple(allocator, elements) };
        },
        .function => |function| {
            const parameters = try allocator.alloc(Type, function.parameters.len);
            for (function.parameters, parameters) |parameter, *result| result.* = try substitute(allocator, registry, parameter, arguments, scope);
            const return_type = try substitute(allocator, registry, function.return_type, arguments, scope);
            return .{ .function = try registry.addFunction(allocator, parameters, return_type) };
        },
    };
}

pub fn renameScope(
    allocator: std.mem.Allocator,
    registry: *Registry,
    value_type: Type,
    from: Scope,
    to: Scope,
) ResultError!Type {
    return switch (value_type) {
        .variable => |variable| {
            if (variable.scope != from) return value_type;
            return .{ .variable = .{ .scope = to, .index = variable.index } };
        },
        .number, .boolean, .void, .type, .@"struct", .@"enum" => value_type,
        .application => |application| {
            var constructor = application.constructor;
            if (constructor == .variable and constructor.variable.scope == from) {
                constructor = .{ .variable = .{ .scope = to, .index = constructor.variable.index } };
            }
            const renamed = try allocator.alloc(Type, application.arguments.len);
            for (application.arguments, renamed) |argument, *result| {
                result.* = try renameScope(allocator, registry, argument, from, to);
            }
            const values = try allocator.alloc(ValuePattern, application.values.len);
            for (application.values, values) |value, *result| result.* = renameValue(value, from, to);
            return .{ .application = try registry.addMixedApplication(allocator, constructor, renamed, values) };
        },
        .pointer => |pointer| .{ .pointer = try registry.addPointer(allocator, .{
            .target = try renameScope(allocator, registry, pointer.target, from, to),
            .many = pointer.many,
            .constant = pointer.constant,
        }) },
        .slice => |slice| .{ .slice = try registry.addSlice(
            allocator,
            try renameScope(allocator, registry, slice.element, from, to),
            slice.constant,
        ) },
        .array => |array| {
            const element = try renameScope(allocator, registry, array.element, from, to);
            return .{ .array = try registry.addPatternArray(allocator, renameValue(array.lengthPattern(), from, to), element) };
        },
        .optional => |optional| .{ .optional = try registry.addOptional(
            allocator,
            try renameScope(allocator, registry, optional.child, from, to),
        ) },
        .result => |result| .{ .result = try registry.addResult(
            allocator,
            result.error_set,
            try renameScope(allocator, registry, result.value, from, to),
        ) },
        .tuple => |tuple| {
            const elements = try allocator.alloc(Type, tuple.elements.len);
            for (tuple.elements, elements) |element, *result| result.* = try renameScope(allocator, registry, element, from, to);
            return .{ .tuple = try registry.addTuple(allocator, elements) };
        },
        .function => |function| {
            const parameters = try allocator.alloc(Type, function.parameters.len);
            for (function.parameters, parameters) |parameter, *result| result.* = try renameScope(allocator, registry, parameter, from, to);
            const return_type = try renameScope(allocator, registry, function.return_type, from, to);
            return .{ .function = try registry.addFunction(allocator, parameters, return_type) };
        },
    };
}

pub fn canOwn(value_type: Type) bool {
    return switch (value_type) {
        .pointer, .slice, .variable, .application => true,
        .@"struct" => |struct_type| {
            for (struct_type.fields) |field| {
                if (canOwn(field.type)) return true;
            }
            return false;
        },
        .optional => |optional| canOwn(optional.child),
        .result => |result| canOwn(result.value),
        .array => |array| canOwn(array.element),
        .tuple => |tuple| {
            for (tuple.elements) |element| {
                if (canOwn(element)) return true;
            }
            return false;
        },
        .@"enum" => |enumeration| {
            for (enumeration.cases) |case| {
                if (case.type) |payload| {
                    if (canOwn(payload)) return true;
                }
            }
            return false;
        },
        .number, .boolean, .void, .type, .function => false,
    };
}

pub fn unifyArguments(one: []const Argument, two: []const Argument, sides: Sides) bool {
    if (one.len != two.len) return false;
    for (one, two) |one_argument, two_argument| {
        switch (one_argument) {
            .type => |one_type| {
                if (two_argument != .type) return false;
                if (!unifyType(.{ .type = one_type, .side = .one }, .{ .type = two_argument.type, .side = .two }, sides)) return false;
            },
            .constructor => |constructor| {
                if (two_argument != .constructor or !std.meta.eql(constructor, two_argument.constructor)) return false;
            },
            .value => unreachable,
        }
    }
    return true;
}

pub const Sides = struct {
    one: []?Unified,
    two: []?Unified,
    rigid: ?Side = null,

    fn find(self: Sides, side: Side) []?Unified {
        return switch (side) {
            .one => self.one,
            .two => self.two,
        };
    }
};

pub const Unified = struct {
    type: Type = .void,
    value: ?ValuePattern = null,
    side: Side,
};

pub const Side = enum {
    one,
    two,
};

pub fn isDeclaredEnum(enumeration: *const Enum) bool {
    return enumeration.parts.len == 1 and enumeration.parts[0] == enumeration;
}

pub fn isErrorSet(value_type: Type) bool {
    return value_type == .@"enum" and value_type.@"enum".kind == .error_set;
}

pub fn isEnumPart(enumeration: *const Enum, combined: *const Enum) bool {
    if (enumeration.kind == .error_set and combined.kind == .error_set and enumeration.cases.len > 0) {
        for (enumeration.cases) |case| {
            if (!containsCase(combined, case)) return false;
        }
        return true;
    }
    for (enumeration.parts) |part| {
        if (std.mem.findScalar(*const Enum, combined.parts, part) == null) return false;
    }
    return true;
}

pub fn containsCase(enumeration: *const Enum, case: Case) bool {
    for (enumeration.cases) |candidate| {
        if (candidate.tag == case.tag) return true;
    }
    return false;
}

pub fn hasWholeParts(enumeration: *const Enum) bool {
    var count: usize = 0;
    for (enumeration.parts) |part| count += part.cases.len;
    return count == enumeration.cases.len;
}

pub fn containsStruct(value_type: Type, target: Struct) bool {
    return containsByValue(value_type, .{ .@"struct" = target }, null);
}

pub fn containsEnum(value_type: Type, target: *const Enum) bool {
    return containsByValue(value_type, .{ .@"enum" = target }, null);
}

pub fn holdsStruct(value_type: Type, target: Struct) bool {
    return holdsStructWithin(value_type, @intFromPtr(target.fields.ptr), null);
}

fn containsTypeValue(value_type: Type, visited: ?*const Visited) bool {
    return switch (value_type) {
        .type => true,
        .number, .boolean, .void, .variable, .application => false,
        .array => |array| containsTypeValue(array.element, visited),
        .slice => |slice| containsTypeValue(slice.element, visited),
        .pointer => |pointer| containsTypeValue(pointer.target, visited),
        .optional => |optional| containsTypeValue(optional.child, visited),
        .result => |result| containsTypeValue(result.value, visited),
        .tuple => |tuple| {
            for (tuple.elements) |element| {
                if (containsTypeValue(element, visited)) return true;
            }
            return false;
        },
        .function => |function| {
            for (function.parameters) |parameter| {
                if (containsTypeValue(parameter, visited)) return true;
            }
            return containsTypeValue(function.return_type, visited);
        },
        .@"struct" => |struct_type| {
            const identity = @intFromPtr(struct_type.fields.ptr);
            if (isVisited(visited, identity)) return false;
            const node: Visited = .{ .identity = identity, .parent = visited };
            for (struct_type.fields) |field| {
                if (containsTypeValue(field.type, &node)) return true;
            }
            return false;
        },
        .@"enum" => |enumeration| {
            const identity = @intFromPtr(enumeration);
            if (isVisited(visited, identity)) return false;
            const node: Visited = .{ .identity = identity, .parent = visited };
            for (enumeration.cases) |case| {
                if (containsTypeValue(case.type orelse continue, &node)) return true;
            }
            return false;
        },
    };
}

fn isVisited(visited: ?*const Visited, identity: usize) bool {
    var current = visited;
    while (current) |node| : (current = node.parent) {
        if (node.identity == identity) return true;
    }
    return false;
}

fn containsByValue(value_type: Type, target: Type, visited: ?*const Visited) bool {
    return switch (value_type) {
        .number, .boolean, .void, .type, .variable, .application, .slice, .pointer, .function => false,
        .array => |array| containsByValue(array.element, target, visited),
        .optional => |optional| containsByValue(optional.child, target, visited),
        .result => |result| containsByValue(.{ .@"enum" = result.error_set }, target, visited) or
            containsByValue(result.value, target, visited),
        .tuple => |tuple| {
            for (tuple.elements) |element| {
                if (containsByValue(element, target, visited)) return true;
            }
            return false;
        },
        .@"struct" => |struct_type| {
            if (target == .@"struct" and std.meta.eql(struct_type, target.@"struct")) return true;
            const identity = @intFromPtr(struct_type.fields.ptr);
            if (isVisited(visited, identity)) return false;
            const node: Visited = .{ .identity = identity, .parent = visited };
            for (struct_type.fields) |field| {
                if (containsByValue(field.type, target, &node)) return true;
            }
            return false;
        },
        .@"enum" => |enumeration| {
            if (target == .@"enum" and target.@"enum" == enumeration) return true;
            const identity = @intFromPtr(enumeration);
            if (isVisited(visited, identity)) return false;
            const node: Visited = .{ .identity = identity, .parent = visited };
            for (enumeration.cases) |case| {
                if (containsByValue(case.type orelse continue, target, &node)) return true;
            }
            return false;
        },
    };
}

fn holdsStructWithin(value_type: Type, target: usize, visited: ?*const Visited) bool {
    return switch (value_type) {
        .number, .boolean, .void, .type, .@"enum", .variable, .application => false,
        .array => |array| holdsStructWithin(array.element, target, visited),
        .slice => |slice| holdsStructWithin(slice.element, target, visited),
        .pointer => |pointer| holdsStructWithin(pointer.target, target, visited),
        .optional => |optional| holdsStructWithin(optional.child, target, visited),
        .result => |result| holdsStructWithin(result.value, target, visited),
        .tuple => |tuple| {
            for (tuple.elements) |element| {
                if (holdsStructWithin(element, target, visited)) return true;
            }
            return false;
        },
        .function => |function| {
            for (function.parameters) |parameter| {
                if (holdsStructWithin(parameter, target, visited)) return true;
            }
            return holdsStructWithin(function.return_type, target, visited);
        },
        .@"struct" => |struct_type| {
            const identity = @intFromPtr(struct_type.fields.ptr);
            if (identity == target) return true;
            if (isVisited(visited, identity)) return false;
            const node: Visited = .{ .identity = identity, .parent = visited };
            if (struct_type.@"inline" and holdsStructWithin(struct_type.fields[0].type, target, &node)) return true;
            const origin = struct_type.origin orelse return false;
            for (origin.arguments) |argument| {
                if (holdsStructWithin(argument, target, &node)) return true;
            }
            return false;
        },
    };
}

fn isDeclaredBefore(_: void, one: *const Enum, two: *const Enum) bool {
    const length = @min(one.path.len, two.path.len);
    for (one.path[0..length], two.path[0..length]) |one_part, two_part| {
        switch (std.mem.order(u8, one_part, two_part)) {
            .lt => return true,
            .gt => return false,
            .eq => {},
        }
    }
    if (one.path.len != two.path.len) return one.path.len < two.path.len;
    return one.position < two.position;
}

fn matchConstructor(pattern: Constructor, concrete: Constructor, scope: Scope, assigned: []?Argument) bool {
    if (pattern == .variable and pattern.variable.scope == scope) {
        const earlier = assigned[pattern.variable.index] orelse {
            assigned[pattern.variable.index] = .{ .constructor = concrete };
            return true;
        };
        return earlier == .constructor and std.meta.eql(earlier.constructor, concrete);
    }
    return std.meta.eql(pattern, concrete);
}

fn unifyType(one: Unified, two: Unified, sides: Sides) bool {
    const left = followBinding(one, sides);
    const right = followBinding(two, sides);
    if (isBindable(left, sides)) return bindVariable(left, right, sides);
    if (isBindable(right, sides)) return bindVariable(right, left, sides);
    switch (left.type) {
        .application => |application| {
            const found = getApplication(right.type, true) orelse return false;
            const arguments = found.arguments;
            if (!std.meta.eql(application.constructor, found.constructor) or arguments.len != application.arguments.len) return false;
            if (application.values.len != found.values.len) return false;
            for (application.values, found.values) |value, other| {
                if (!unifyValue(value, left.side, other, right.side, sides)) return false;
            }
            for (application.arguments, arguments) |argument, other| {
                if (!unifyType(.{ .type = argument, .side = left.side }, .{ .type = other, .side = right.side }, sides)) return false;
            }
            return true;
        },
        .@"struct" => {
            if (right.type == .application) return unifyType(right, left, sides);
            return std.meta.eql(left.type, right.type);
        },
        .number, .boolean, .void, .type, .variable, .@"enum" => return std.meta.eql(left.type, right.type),
        .pointer => |pointer| {
            const other = right.type;
            if (other != .pointer or other.pointer.many != pointer.many or other.pointer.constant != pointer.constant) return false;
            return unifyParts(pointer.target, left.side, other.pointer.target, right.side, sides);
        },
        .slice => |slice| {
            const other = right.type;
            if (other != .slice or other.slice.constant != slice.constant) return false;
            return unifyParts(slice.element, left.side, other.slice.element, right.side, sides);
        },
        .array => |array| {
            const other = right.type;
            if (other != .array or !unifyValue(array.lengthPattern(), left.side, other.array.lengthPattern(), right.side, sides)) return false;
            return unifyParts(array.element, left.side, other.array.element, right.side, sides);
        },
        .optional => |optional| {
            if (right.type != .optional) return false;
            return unifyParts(optional.child, left.side, right.type.optional.child, right.side, sides);
        },
        .result => |result| {
            if (right.type != .result or right.type.result.error_set != result.error_set) return false;
            return unifyParts(result.value, left.side, right.type.result.value, right.side, sides);
        },
        .tuple => |tuple| {
            const other = right.type;
            if (other != .tuple or other.tuple.elements.len != tuple.elements.len) return false;
            for (tuple.elements, other.tuple.elements) |element, other_element| {
                if (!unifyParts(element, left.side, other_element, right.side, sides)) return false;
            }
            return true;
        },
        .function => |function| {
            const other = right.type;
            if (other != .function or other.function.parameters.len != function.parameters.len) return false;
            for (function.parameters, other.function.parameters) |parameter, other_parameter| {
                if (!unifyParts(parameter, left.side, other_parameter, right.side, sides)) return false;
            }
            return unifyParts(function.return_type, left.side, other.function.return_type, right.side, sides);
        },
    }
}

fn unifyValue(one: ValuePattern, one_side: Side, two: ValuePattern, two_side: Side, sides: Sides) bool {
    const left = followValue(.{ .value = one, .side = one_side }, sides);
    const right = followValue(.{ .value = two, .side = two_side }, sides);
    const first = left.value.?;
    const second = right.value.?;
    if (left.side == right.side and first.same(second)) return true;
    if (first == .variable and sides.rigid != left.side) {
        sides.find(left.side)[first.variable.index] = right;
        return true;
    }
    if (second == .variable and sides.rigid != right.side) {
        sides.find(right.side)[second.variable.index] = left;
        return true;
    }
    if (first == .variable or second == .variable) return false;
    if (first == .computed and second == .known) return sides.rigid != left.side;
    if (second == .computed and first == .known) return sides.rigid != right.side;
    return first.same(second);
}

fn followValue(term: Unified, sides: Sides) Unified {
    var current = term;
    while (current.value.? == .variable) {
        current = sides.find(current.side)[current.value.?.variable.index] orelse return current;
    }
    return current;
}

fn unifyParts(one: Type, one_side: Side, two: Type, two_side: Side, sides: Sides) bool {
    return unifyType(.{ .type = one, .side = one_side }, .{ .type = two, .side = two_side }, sides);
}

fn followBinding(term: Unified, sides: Sides) Unified {
    var current = term;
    while (isInstanceVariable(current.type)) {
        current = sides.find(current.side)[current.type.variable.index] orelse return current;
    }
    return current;
}

fn bindVariable(variable: Unified, term: Unified, sides: Sides) bool {
    if (isInstanceVariable(term.type) and term.side == variable.side) {
        if (term.type.variable.index == variable.type.variable.index) return true;
    }
    if (occurs(variable, term, sides)) return false;
    sides.find(variable.side)[variable.type.variable.index] = term;
    return true;
}

fn occurs(variable: Unified, term: Unified, sides: Sides) bool {
    const current = followBinding(term, sides);
    return switch (current.type) {
        .variable => |other| isInstanceVariable(current.type) and current.side == variable.side and
            other.index == variable.type.variable.index,
        .number, .boolean, .void, .type, .@"struct", .@"enum" => false,
        .application => |application| {
            for (application.arguments) |argument| {
                if (occurs(variable, .{ .type = argument, .side = current.side }, sides)) return true;
            }
            return false;
        },
        .pointer => |pointer| occurs(variable, .{ .type = pointer.target, .side = current.side }, sides),
        .slice => |slice| occurs(variable, .{ .type = slice.element, .side = current.side }, sides),
        .array => |array| occurs(variable, .{ .type = array.element, .side = current.side }, sides),
        .optional => |optional| occurs(variable, .{ .type = optional.child, .side = current.side }, sides),
        .result => |result| occurs(variable, .{ .type = result.value, .side = current.side }, sides),
        .tuple => |tuple| {
            for (tuple.elements) |element| {
                if (occurs(variable, .{ .type = element, .side = current.side }, sides)) return true;
            }
            return false;
        },
        .function => |function| {
            for (function.parameters) |parameter| {
                if (occurs(variable, .{ .type = parameter, .side = current.side }, sides)) return true;
            }
            return occurs(variable, .{ .type = function.return_type, .side = current.side }, sides);
        },
    };
}

fn isBindable(term: Unified, sides: Sides) bool {
    return isInstanceVariable(term.type) and sides.rigid != term.side;
}

fn isInstanceVariable(value_type: Type) bool {
    return value_type == .variable and value_type.variable.scope == .instance;
}

const Visited = struct {
    identity: usize,
    parent: ?*const Visited,
};

pub fn findNumberType(name: []const u8) ?NumberType {
    return std.meta.stringToEnum(NumberType, name);
}

pub fn followPointer(value_type: Type) Type {
    if (value_type != .pointer) return value_type;
    return value_type.pointer.target;
}

pub fn findLayout(value_type: Type) Layout {
    if (isZeroSized(value_type)) return .{ .size = 0, .alignment = 1 };
    return switch (value_type) {
        .number => |number| {
            const size: u64 = switch (number) {
                .i8, .u8 => 1,
                .i16, .u16, .f16 => 2,
                .i32, .u32, .f32 => 4,
                .i64, .u64, .isize, .usize, .f64 => 8,
                .i128, .u128, .f128 => 16,
            };
            return .{ .size = size, .alignment = size };
        },
        .boolean => .{ .size = 1, .alignment = 1 },
        .pointer => .{ .size = 8, .alignment = 8 },
        .slice => |slice| {
            const pointer: Pointer = .{ .target = slice.element, .many = true, .constant = slice.constant };
            var layout = findLayout(.{ .pointer = &pointer });
            layout.append(findLayout(.{ .number = .usize }));
            return layout.finish();
        },
        .array => |array| {
            const element = findLayout(array.element);
            return .{ .size = element.size * array.length, .alignment = element.alignment };
        },
        .optional => |optional| {
            if (isPointerOptional(value_type)) return findLayout(optional.child);
            var layout: Layout = .{ .size = 0, .alignment = 1 };
            layout.append(findLayout(optional.child));
            layout.append(findLayout(.boolean));
            return layout.finish();
        },
        .result => |result| {
            if (findBareValue(value_type)) |bare| return findLayout(bare);
            var layout: Layout = .{ .size = 0, .alignment = 1 };
            layout.append(findLayout(.{ .@"enum" = result.error_set }));
            layout.append(findLayout(result.value));
            return layout.finish();
        },
        .tuple => |tuple| {
            var layout: Layout = .{ .size = 0, .alignment = 1 };
            for (tuple.elements) |element| layout.append(findLayout(element));
            return layout.finish();
        },
        .@"struct" => |struct_type| {
            var layout: Layout = .{ .size = 0, .alignment = 1 };
            for (struct_type.fields) |field| layout.append(findLayout(field.type));
            return layout.finish();
        },
        .@"enum" => |enumeration| {
            var payload: Layout = .{ .size = 0, .alignment = 1 };
            for (enumeration.cases) |case| {
                const member = findLayout(case.type orelse continue);
                payload.size = @max(payload.size, member.size);
                payload.alignment = @max(payload.alignment, member.alignment);
            }
            var layout: Layout = .{ .size = 0, .alignment = 1 };
            layout.append(findLayout(.{ .number = .u32 }));
            layout.append(payload.finish());
            return layout.finish();
        },
        .void, .type, .function, .variable, .application => unreachable,
    };
}

pub const Layout = struct {
    size: u64,
    alignment: u64,

    fn append(self: *Layout, member: Layout) void {
        if (member.size == 0) return;
        self.size = std.mem.alignForward(u64, self.size, member.alignment) + member.size;
        self.alignment = @max(self.alignment, member.alignment);
    }

    fn finish(self: Layout) Layout {
        return .{ .size = std.mem.alignForward(u64, self.size, self.alignment), .alignment = self.alignment };
    }
};

pub fn isZeroSized(value_type: Type) bool {
    return hasNoSize(value_type, .bare);
}

pub fn isZeroSizedWithErrorTags(value_type: Type) bool {
    return hasNoSize(value_type, .tagged);
}

pub fn findBareValue(value_type: Type) ?Type {
    if (value_type != .result or value_type.result.error_set.cases.len > 0) return null;
    return value_type.result.value;
}

pub fn findUnwrappedField(value_type: Type) ?Field {
    if (value_type != .@"struct" or isZeroSizedWithErrorTags(value_type)) return null;
    const struct_type = value_type.@"struct";
    if (!struct_type.@"inline") return null;
    return struct_type.fields[0];
}

pub fn findInlineRepresentation(value_type: Type) Type {
    var current = value_type;
    while (findUnwrappedField(current)) |field| current = field.type;
    return current;
}

pub fn isPointerOptional(value_type: Type) bool {
    if (value_type != .optional) return false;
    return findInlineRepresentation(value_type.optional.child) == .pointer;
}

pub fn isAtomicType(value_type: Type) bool {
    const has_atomic_kind = switch (value_type) {
        .number => |number| switch (number) {
            .i8, .i16, .i32, .i64, .i128, .isize, .u8, .u16, .u32, .u64, .u128, .usize => true,
            .f16, .f32, .f64, .f128 => false,
        },
        .boolean, .pointer => true,
        .void, .type, .@"struct", .@"enum", .array, .slice, .optional, .result, .tuple, .function, .variable, .application => false,
    };
    return has_atomic_kind and findLayout(value_type).size <= findLayout(.{ .number = .usize }).size;
}

fn hasVariables(value_type: Type) bool {
    return switch (value_type) {
        .variable => true,
        .application => |application| application.variables,
        .number, .boolean, .void, .type, .@"struct", .@"enum" => false,
        .array => |array| array.variables,
        .slice => |slice| slice.variables,
        .pointer => |pointer| pointer.variables,
        .optional => |optional| optional.variables,
        .result => |result| result.variables,
        .tuple => |tuple| tuple.variables,
        .function => |function| function.variables,
    };
}

fn hasNoSize(value_type: Type, results: ResultForm) bool {
    switch (value_type) {
        .@"struct" => |struct_type| {
            for (struct_type.fields) |field| {
                if (!hasNoSize(field.type, results)) return false;
            }
            return true;
        },
        .array => |array| return array.length == 0 or hasNoSize(array.element, results),
        .tuple => |tuple| {
            for (tuple.elements) |element| {
                if (!hasNoSize(element, results)) return false;
            }
            return true;
        },
        .result => |result| return results == .bare and result.error_set.cases.len == 0 and hasNoSize(result.value, results),
        .void => return true,
        .number, .boolean, .type, .slice, .pointer, .optional, .function, .variable, .application, .@"enum" => {
            return false;
        },
    }
}

const ResultForm = enum {
    bare,
    tagged,
};

fn anyVariables(value_types: []const Type) bool {
    for (value_types) |value_type| {
        if (hasVariables(value_type)) return true;
    }
    return false;
}

fn isSameElements(one: []const Type, two: []const Type) bool {
    if (one.len != two.len) return false;
    for (one, two) |element_one, element_two| {
        if (!std.meta.eql(element_one, element_two)) return false;
    }
    return true;
}

test "Registry.add: records each type" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var type_registry: Registry = .{};

    const one: Type = .{ .@"struct" = .{ .module = 0, .name = "One", .fields = &.{} } };
    const two: Type = .{ .@"struct" = .{ .module = 0, .name = "Two", .fields = &.{} } };
    try type_registry.add(arena.allocator(), one);
    try type_registry.add(arena.allocator(), two);

    try std.testing.expectEqualStrings("One", type_registry.entries.items[0].@"struct".name);
    try std.testing.expectEqualStrings("Two", type_registry.entries.items[1].@"struct".name);
}

test "Registry.addArray: gives an array type one record for each length and element" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var type_registry: Registry = .{};

    const first = try type_registry.addArray(arena.allocator(), 2, .boolean);
    const second = try type_registry.addArray(arena.allocator(), 2, .boolean);
    const longer = try type_registry.addArray(arena.allocator(), 3, .boolean);

    try std.testing.expectEqual(first, second);
    try std.testing.expect(first != longer);
}

test "Registry.addSlice: gives a slice type one record for each element and mutability" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var type_registry: Registry = .{};

    const first = try type_registry.addSlice(arena.allocator(), .boolean, false);
    const second = try type_registry.addSlice(arena.allocator(), .boolean, false);
    const constant = try type_registry.addSlice(arena.allocator(), .boolean, true);

    try std.testing.expectEqual(first, second);
    try std.testing.expect(first != constant);
}

test "Registry.addPointer: gives a pointer type one record for each target, count and mutability" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var type_registry: Registry = .{};

    const pointer: Pointer = .{ .target = .boolean, .many = false, .constant = false };
    const first = try type_registry.addPointer(arena.allocator(), pointer);
    const second = try type_registry.addPointer(arena.allocator(), pointer);
    const many = try type_registry.addPointer(arena.allocator(), .{ .target = .boolean, .many = true, .constant = false });
    const constant = try type_registry.addPointer(arena.allocator(), .{ .target = .boolean, .many = false, .constant = true });

    try std.testing.expectEqual(first, second);
    try std.testing.expect(first != many);
    try std.testing.expect(first != constant);
}

test "Registry.addOptional: gives an optional type one record for each child" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var type_registry: Registry = .{};

    const first = try type_registry.addOptional(arena.allocator(), .boolean);
    const second = try type_registry.addOptional(arena.allocator(), .boolean);
    const nested = try type_registry.addOptional(arena.allocator(), .{ .optional = first });

    try std.testing.expectEqual(first, second);
    try std.testing.expect(first != nested);
}

test "Registry.addTuple: gives a tuple type one record for each list of elements" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var type_registry: Registry = .{};

    const first = try type_registry.addTuple(arena.allocator(), &.{ .boolean, .void });
    const second = try type_registry.addTuple(arena.allocator(), &.{ .boolean, .void });
    const reversed = try type_registry.addTuple(arena.allocator(), &.{ .void, .boolean });
    const longer = try type_registry.addTuple(arena.allocator(), &.{ .boolean, .void, .boolean });

    try std.testing.expectEqual(first, second);
    try std.testing.expect(first != reversed);
    try std.testing.expect(first != longer);
}

test "Registry.addFunction: gives a function type one record for each signature" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var type_registry: Registry = .{};

    const first = try type_registry.addFunction(arena.allocator(), &.{.boolean}, .void);
    const second = try type_registry.addFunction(arena.allocator(), &.{.boolean}, .void);
    const other_return = try type_registry.addFunction(arena.allocator(), &.{.boolean}, .boolean);
    const other_parameters = try type_registry.addFunction(arena.allocator(), &.{}, .void);

    try std.testing.expectEqual(first, second);
    try std.testing.expect(first != other_return);
    try std.testing.expect(first != other_parameters);
}

test "findBuiltInType: finds number types, bool and void" {
    try std.testing.expectEqual(Type{ .number = .u8 }, findBuiltInType("u8").?);
    try std.testing.expectEqual(Type{ .number = .usize }, findBuiltInType("usize").?);
    try std.testing.expectEqual(Type.boolean, findBuiltInType("bool").?);
    try std.testing.expectEqual(Type.void, findBuiltInType("void").?);
}

test "findBuiltInType: finds nothing for other names" {
    try std.testing.expectEqual(null, findBuiltInType("Bool"));
    try std.testing.expectEqual(null, findBuiltInType("String"));
    try std.testing.expectEqual(null, findBuiltInType("Void"));
    try std.testing.expectEqual(null, findBuiltInType("Integer"));
    try std.testing.expectEqual(null, findBuiltInType("char"));
    try std.testing.expectEqual(null, findBuiltInType("string"));
}

test "findNumberType: finds only number types" {
    try std.testing.expectEqual(NumberType.f64, findNumberType("f64").?);
    try std.testing.expectEqual(null, findNumberType("bool"));
}

test "followPointer: follows a single and a multiple value pointer one level" {
    const single: Pointer = .{ .target = .boolean, .many = false, .constant = false };
    const many: Pointer = .{ .target = .boolean, .many = true, .constant = true };
    const nested: Pointer = .{ .target = .{ .pointer = &single }, .many = false, .constant = false };

    try std.testing.expectEqual(Type.boolean, followPointer(.{ .pointer = &single }));
    try std.testing.expectEqual(Type.boolean, followPointer(.{ .pointer = &many }));
    try std.testing.expectEqual(Type{ .pointer = &single }, followPointer(.{ .pointer = &nested }));
    try std.testing.expectEqual(Type.boolean, followPointer(.boolean));
}

test "matchType: a constructor with value arguments supplies types for Self but cannot bind a constructor parameter" {
    const constructor: Constructor = .{ .function = .{ .module = 0, .declaration = 1 } };
    const mixed: Application = .{ .constructor = constructor, .arguments = &.{.boolean} };
    var origin: Origin = .{ .mixed_application = &mixed };
    const concrete: Type = .{ .@"struct" = .{ .module = 0, .name = "Buffer", .fields = &.{}, .origin = &origin } };
    const element: Type = .{ .variable = .{ .scope = .declared, .index = 1 } };
    const known: Application = .{ .constructor = constructor, .arguments = &.{element} };
    const unknown: Application = .{ .constructor = .{ .variable = .{ .scope = .declared, .index = 0 } }, .arguments = &.{element} };
    var assigned: [2]?Argument = .{ null, null };

    try std.testing.expect(!matchType(.{ .application = &unknown }, concrete, .declared, &assigned, false));
    try std.testing.expect(!matchType(.{ .application = &known }, concrete, .declared, &assigned, true));
    try std.testing.expectEqual(null, assigned[0]);
    try std.testing.expectEqual(null, assigned[1]);
    try std.testing.expect(matchType(.{ .application = &known }, concrete, .declared, &assigned, false));
    try std.testing.expectEqual(Type.boolean, assigned[1].?.type);
}

test "findLayout: lays out a result whose error set has no cases as its value, alone and inside an optional and an array" {
    const empty: Enum = .{ .module = 0, .name = "", .kind = .error_set };
    const bare: Result = .{ .error_set = &empty, .value = .{ .number = .u64 } };
    const optional: Optional = .{ .child = .{ .result = &bare } };
    const optional_value: Optional = .{ .child = .{ .number = .u64 } };
    const array: Array = .{ .length = 3, .element = .{ .result = &bare } };
    const array_value: Array = .{ .length = 3, .element = .{ .number = .u64 } };

    try std.testing.expectEqual(findLayout(.{ .number = .u64 }), findLayout(.{ .result = &bare }));
    try std.testing.expectEqual(findLayout(.{ .optional = &optional_value }), findLayout(.{ .optional = &optional }));
    try std.testing.expectEqual(findLayout(.{ .array = &array_value }), findLayout(.{ .array = &array }));
}

test "isZeroSized: treats an array of void as zero-sized" {
    const voids: Array = .{ .length = 3, .element = .void };
    const numbers: Array = .{ .length = 3, .element = .{ .number = .i32 } };

    try std.testing.expect(isZeroSized(.{ .array = &voids }));
    try std.testing.expect(!isZeroSized(.{ .array = &numbers }));
}

test "isZeroSized: treats a result of void whose error set has no cases as zero-sized" {
    const empty: Enum = .{ .module = 0, .name = "", .kind = .error_set };
    const bare: Result = .{ .error_set = &empty, .value = .void };

    try std.testing.expect(isZeroSized(.{ .result = &bare }));
}

test "isZeroSizedWithErrorTags: keeps a result of void whose error set has no cases sized" {
    const empty: Enum = .{ .module = 0, .name = "", .kind = .error_set };
    const bare: Result = .{ .error_set = &empty, .value = .void };

    try std.testing.expect(!isZeroSizedWithErrorTags(.{ .result = &bare }));
}
