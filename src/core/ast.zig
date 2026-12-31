const std = @import("std");
const token = @import("token.zig");
const types = @import("types.zig");

const Integer = @import("value.zig").Integer;
const Value = @import("value.zig").Value;

pub const module_root = "";
pub const module_parent = "^";
pub const module_vendor = "0vendor";
pub const case_without_enum_message = "a leading :: names a case or a function of the expected type, and no enum or struct is expected here; use module:: for a declaration of this module, and the name of its error set for an error";
pub const case_without_known_enum_message = "a leading :: names a case or a function of the expected type, and that type is not known from the surrounding code; use module:: for a declaration of this module";

pub const Program = struct {
    modules: []Module,
    types: *types.Registry,
    exposed_functions: []const ExposedFunction = &.{},

    pub fn isExposed(self: Program, function: Resolution.Function) bool {
        for (self.exposed_functions) |exposed| {
            if (std.meta.eql(exposed.function, function)) return true;
        }
        return false;
    }
};

pub const ExposedFunction = struct {
    name: []const u8,
    function: Resolution.Function,
};

pub const Module = struct {
    source_file: []const u8 = "",
    path: Path = &.{},
    declarations: []Declaration,
    paths: []const Path = &.{},
    has_range: bool = false,
    instances: std.ArrayList(*Declaration) = .empty,
    first_test_instance: ?usize = null,
};

pub const Declaration = struct {
    kind: DeclarationKind,
    location: token.Location,
    owner: ?usize = null,
    enclosing: ?usize = null,
    private: bool = false,
};

pub const DeclarationKind = union(enum) {
    function_declaration: FunctionSignature,
    function_definition: FunctionDefinition,
    constant_declaration: ConstantDeclaration,
    struct_definition: StructDefinition,
    enum_definition: EnumDefinition,
    typeclass_definition: TypeclassDefinition,
    instance_declaration: InstanceDeclaration,
    import: Import,
};

pub const FunctionDefinition = struct {
    signature: FunctionSignature,
    body: []Statement,
    default_of: ?Resolution.Typeclass = null,
    template: ?Resolution.Function = null,
    bindings: []const Binding = &.{},
    instance: ?InstanceReference = null,
    instance_arguments: []const types.Argument = &.{},
    pattern: bool = false,
    constraints: []const Constraint = &.{},
    check_only: bool = false,
    pristine: ?*const FunctionDefinition = null,
    instantiated: bool = false,
    allocator: ?*const types.Type = null,
    allocator_root: bool = false,
    need: Need = .unknown,
    need_reason: ?NeedReason = null,
    dropped_names: []const []const u8 = &.{},
    lenient: bool = false,
    body_progress: Progress = .pending,
    check_progress: Progress = .pending,
    test_text: ?[]const u8 = null,
    tracked_instance: ?Resolution.Function = null,
    nested: bool = false,
    enclosing_self_type: ?types.Type = null,
};

pub const NeedReason = struct {
    location: token.Location,
    callee: ?Resolution.Function = null,
};

pub const Need = enum {
    unknown,
    running,
    no,
    yes,
};

pub const allocator_parameter = "mn_allocator";
pub const context_local = "mn_context";
pub const replacement_parameter = "mn_replacement";

pub const Binding = struct {
    name: []const u8,
    target: Target,

    pub const Target = union(enum) {
        type: types.Type,
        constant: Resolution.Constant,
        constructor: types.Constructor,
        compile_time: types.Variable,
        function: Resolution.Function,
        typeclass: Resolution.Typeclass,
        captured: *Captured,
        enclosing_run_time: EnclosingRunTime,
    };
};

pub const Captured = struct {
    constant: *const ConstantDeclaration,
    hoisted: ?Resolution.Constant = null,
};

pub const EnclosingRunTime = enum {
    parameter,
    local,
};

pub const InstanceReference = struct {
    module: usize,
    declaration: usize,
};

pub const Progress = enum {
    pending,
    running,
    done,
};

pub const FunctionSignature = struct {
    receiver: ?Expression = null,
    typeclass: ?Expression = null,
    name: []const u8,
    declared: []InstanceParameter = &.{},
    parameters: []TypedName,
    variadic: bool = false,
    return_type: Expression,
    self_parameter: SelfParameter = .none,
    typeclass_receiver: ?usize = null,
    progress: Progress = .pending,
    @"inline": bool = false,
    compile_time: bool = false,
    inferred_error_set: ?token.Location = null,
    error_set: ?*types.Enum = null,
    private: bool = false,
};

pub const SelfParameter = enum {
    none,
    value,
    pointer,
    constant_pointer,
};

pub const Statement = struct {
    kind: StatementKind,
    location: token.Location,
};

pub const StatementKind = union(enum) {
    noop,
    @"return": ?Expression,
    discard: Expression,
    call: Expression,
    constant_declaration: ConstantDeclaration,
    tuple_declaration: TupleDeclaration,
    variable_declaration: VariableDeclaration,
    assignment: Assignment,
    @"if": If,
    @"while": While,
    @"for": For,
    match: Match,
    @"defer": Defer,
    @"break": Jump,
    @"continue": Jump,
    @"unreachable",
    value: Expression,
    replacement: Replacement,
    function: NestedFunction,
};

pub const ConstantDeclaration = struct {
    name: []const u8,
    type: ?Expression = null,
    value: Expression,
    resolved: bool = false,
    known: ?*Value = null,
    evaluating: bool = false,
    bound: bool = false,
    measured: bool = false,
    context: bool = false,
    context_used: bool = false,
    called_early: bool = false,
    tuple: ?TupleConstant = null,
};

pub const TupleConstant = union(enum) {
    initializer: Initializer,
    element: Element,

    pub const Initializer = struct {
        names: []ElementName,
        place: ?Value.Pointer = null,
    };

    pub const Element = struct {
        initializer: usize,
        position: usize,
    };
};

pub const TupleDeclaration = struct {
    names: []ElementName,
    value: Expression,
    variable: bool = false,
};

pub const ElementName = struct {
    name: []const u8,
    pointer: bool = false,
    variable: bool = false,
    location: token.Location,
    type: ?types.Type = null,
};

pub const StructDefinition = struct {
    name: []const u8,
    external: bool = false,
    @"inline": bool = false,
    fields: []Field,
    value: ?types.Type = null,
};

pub const EnumDefinition = struct {
    name: []const u8,
    kind: types.EnumKind = .enumeration,
    cases: []EnumCase,
    value: ?types.Type = null,
};

pub const EnumCase = struct {
    name: []const u8,
    type: ?Expression,
    location: token.Location,
};

pub const TypeclassDefinition = struct {
    name: []const u8,
    parameters: []TypeclassParameter,
    functions: []FunctionSignature,
    defaults: []?Default,
    resolved: bool = false,
};

pub const TypeclassParameter = struct {
    name: []const u8,
    arity: usize,
    requirements: []Expression = &.{},
    resolved_requirements: []Requirement = &.{},
    location: token.Location,
};

pub const Constraint = struct {
    typeclass: Resolution.Typeclass,
    arguments: []const types.Argument,
};

pub const Requirement = struct {
    typeclass: Resolution.Typeclass,
    arguments: []const types.Argument = &.{},
};

pub const Default = struct {
    body: []Statement,
    template: FunctionDefinition,
};

pub const InstanceDeclaration = struct {
    typeclass: Expression,
    parameters: []InstanceParameter = &.{},
    arguments: []Expression,
    functions: usize,
    defaults: []const usize = &.{},
    resolved: ?Resolution.Typeclass = null,
    resolved_arguments: []const types.Argument = &.{},
    progress: Progress = .pending,
    only_reads: bool = false,
};

pub const InstanceParameter = struct {
    name: []const u8,
    value_type: ?Expression = null,
    bound_type: ?types.Type = null,
    requirements: []Expression = &.{},
    resolved_requirements: []Requirement = &.{},
    location: token.Location,
};

pub const Import = struct {
    path: Path,
    crossings: []const bool = &.{},
    name: []const u8,
    public: bool = false,
    typeclass: ?Resolution.Typeclass = null,
};

pub const VariableDeclaration = struct {
    name: []const u8,
    type: ?Expression = null,
    value: Expression,
    deferred_use: ?Use = null,
    measured: bool = false,
};

pub const Use = struct {
    used: bool = false,
    modified: bool = false,
    discard: ?token.Location = null,
};

pub const Assignment = struct {
    target: Expression,
    operator: ?CompoundOperator = null,
    value: Expression,
};

pub const CompoundOperator = struct {
    operator: BinaryOperator,
    location: token.Location,
};

pub const If = struct {
    condition: Expression,
    names: []ElementName = &.{},
    tuple: bool = false,
    body: []Statement,
    else_body: ?[]Statement = null,
    known: ?bool = null,
    dropped_ends: bool = false,
    produces: bool = false,
};

pub const While = struct {
    label: ?[]const u8 = null,
    condition: Expression,
    names: []ElementName = &.{},
    tuple: bool = false,
    body: []Statement,
    else_body: ?[]Statement = null,
};

pub const For = struct {
    label: ?[]const u8 = null,
    compile_time: bool = false,
    iteration_size: usize = 0,
    names: []ElementName,
    tuple: bool = false,
    sequence: Sequence,
    body: []Statement,
    else_body: ?[]Statement = null,
    iterator: ?Iteration = null,

    pub fn bodyCount(self: For) usize {
        return if (self.compile_time) self.body.len / self.iteration_size else 1;
    }

    pub fn bodyAt(self: For, position: usize) []Statement {
        if (!self.compile_time) return self.body;
        return self.body[position * self.iteration_size ..][0..self.iteration_size];
    }
};

pub const Iteration = struct {
    iterator: Resolution.Function,
    cursor: types.Type,
    next: Resolution.Function,
    element: types.Type,
    iterator_values: []const Expression = &.{},
    next_values: []const Expression = &.{},
    iterator_receiver: ?Expression = null,
    next_receiver: ?Expression = null,
};

pub const Defer = struct {
    statement: *Statement,
    on_error: bool = false,
};

pub const Match = struct {
    value: Expression,
    branches: []Branch,
    names: []ElementName,
    produces: bool = false,
    gives_void: bool = false,
};

pub const Branch = struct {
    cases: []BranchCase,
    naming: Naming = .none,
    tuple: bool = false,
    first_name: usize = 0,
    name_count: usize = 1,
    body: []Statement,
    location: token.Location,
};

pub const BranchCase = struct {
    pattern: Expression,
    end: ?Expression = null,
    range: bool = false,
    kind: CaseKind = .case,
    index: ?usize = null,
    minimum: Integer = undefined,
    maximum: Integer = undefined,
};

pub const Naming = enum {
    none,
    payload,
    value,
};

pub const CaseKind = enum {
    case,
    value,
    null,
    integer,
};

pub const Sequence = union(enum) {
    value: Expression,
    range: Range,
};

pub const Range = struct {
    start: Expression,
    end: ?Expression = null,
    known_end: ?u64 = null,
    known_empty: bool = false,
    type: ?types.Type = null,
};

pub const Jump = struct {
    label: ?[]const u8 = null,
    loop: ?*const Statement = null,
};

pub const Replacement = struct {
    target: Expression,
    replacement: Expression,
    function: ?Resolution.Function = null,
    replacing: ?Resolution.Function = null,
    receiver: ?Expression = null,
};

pub const NestedFunction = struct {
    definition: *const FunctionDefinition,
    function: ?Resolution.Function = null,
};

pub const Expression = struct {
    kind: ExpressionKind,
    type: ?types.Type = null,
    denoted: ?types.Type = null,
    location: token.Location,
    implicit: bool = false,
};

pub const ExpressionKind = union(enum) {
    integer_literal: token.NumberLiteral,
    float_literal: token.NumberLiteral,
    boolean_literal: bool,
    string_literal: []const u8,
    undefined,
    null,
    identifier: Identifier,
    path_expression: PathExpression,
    member: Member,
    call: Call,
    method_call: MethodCall,
    negation: *Expression,
    binary: Binary,
    unary: Unary,
    address_of: *Expression,
    array_type: ArrayType,
    composite_literal: CompositeLiteral,
    case_literal: CaseLiteral,
    inferred_type: InferredType,
    lambda: NestedFunction,
    slice_type: SliceType,
    index: Index,
    slice: Slice,
    pointer_type: PointerType,
    optional_type: OptionalType,
    tuple_type: TupleType,
    function_type: FunctionType,
    field_access: FieldAccess,
    dereference: *Expression,
    unwrap: *Expression,
    @"try": *Expression,
    range: *Range,
    struct_type: *StructType,
    jump: *Statement,
    branching: *Statement,
};

pub const CaseLiteral = struct {
    name: []const u8,
    crossing: bool = false,
    arguments: []Argument = &.{},
    called: bool = false,
    braced: bool = false,
    expected: ?types.Type = null,
};

pub const InferredType = struct {
    expected: ?types.Type = null,
};

pub const Call = struct {
    known: ?*const Value = null,
    callee: Name,
    queried_typeclass: ?Resolution.Typeclass = null,
    deferred_bindings: ?[]const types.Bound = null,
    pointer_signature: ?*const types.Function = null,
    arguments: []Argument,
    typeclass_arguments: []const types.Argument = &.{},
    @"inline": bool = false,
    braces: Braces = .none,
    constructor: ?Resolution.Function = null,

    pub fn findField(self: Call) ?*Expression {
        if (self.callee != .identifier) return null;
        const resolution = self.callee.identifier.resolution orelse return null;
        return if (resolution == .field) resolution.field else null;
    }
};

pub const Name = union(enum) {
    identifier: Identifier,
    path_expression: PathExpression,
    member: Member,
};

pub const Braces = enum {
    none,
    written,
    gathered,
};

pub const Identifier = struct {
    name: []const u8,
    resolution: ?Resolution = null,
};

pub const PathExpression = struct {
    path: Path,
    crossings: []const bool = &.{},
    resolution: ?Resolution = null,
};

pub const Path = []const []const u8;

pub const Member = struct {
    owner: *Expression,
    name: []const u8,
    crossing: bool = false,
    resolution: ?Resolution = null,
    typeclass_arguments: []const types.Argument = &.{},
};

pub const MethodCall = struct {
    receiver: *Expression,
    name: []const u8,
    name_location: token.Location,
    crossing: bool = false,
    arguments: []Argument,
};

pub const Resolution = union(enum) {
    parameter: usize,
    function: Resolution.Function,
    type: types.Type,
    constant: Resolution.Constant,
    local: *const Statement,
    element: Resolution.Element,
    field: *Expression,
    typeclass_function: Resolution.TypeclassFunction,
    typeclass_method: Resolution.TypeclassFunction,
    case: Resolution.Case,
    builtin: Builtin,

    pub const Function = struct {
        module: usize,
        declaration: usize,
    };

    pub const Constant = struct {
        module: usize,
        declaration: usize,
    };

    pub const Typeclass = struct {
        module: usize,
        declaration: usize,
    };

    pub const Element = struct {
        statement: *const Statement,
        position: usize,
    };

    pub const Case = struct {
        enumeration: *const types.Enum,
        index: usize,
    };

    pub const TypeclassFunction = struct {
        typeclass: Resolution.Typeclass,
        function: usize,
    };
};

pub const Builtin = enum {
    some,
    panic,
    size,
    alignment,
    convert,
    truncate,
    cast,
    @"align",
    name,
    length,
    join,
    has_instance,
    @"error",
    add_wrapping,
    subtract_wrapping,
    multiply_wrapping,
    is_supported,
    load,
    store,
    exchange,
    exchange_if_equal,
    exchange_if_equal_weak,
    add,
    subtract,
    bit_and,
    bit_or,
    bit_xor,
    allocator,
};

pub const Binary = struct {
    operator: BinaryOperator,
    operator_location: token.Location,
    left: *Expression,
    right: *Expression,
};

pub const BinaryOperator = enum {
    multiply,
    divide,
    remainder,
    add,
    subtract,
    shift_left,
    shift_right,
    bitwise_and,
    bitwise_exclusive_or,
    bitwise_or,
    combine,
    result,
    @"orelse",
    @"catch",
    equal,
    not_equal,
    less_than,
    less_than_or_equal,
    greater_than,
    greater_than_or_equal,
    @"and",
    @"or",
};

pub const Unary = struct {
    operator: UnaryOperator,
    operand: *Expression,
};

pub const UnaryOperator = enum {
    negate,
    not,
    bitwise_not,
};

pub const ArrayType = struct {
    length: ?*Expression,
    element: *Expression,
    value: ?types.Type = null,
};

pub const CompositeLiteral = struct {
    type: ?*Expression,
    elements: []Argument,
    known: ?*Value = null,
};

pub const SliceType = struct {
    constant: bool,
    element: *Expression,
    value: ?types.Type = null,
};

pub const Index = struct {
    value: *Expression,
    index: *Expression,
    position: ?u64 = null,
};

pub const Slice = struct {
    value: *Expression,
    start: ?*Expression,
    end: ?*Expression,
};

pub const PointerType = struct {
    many: bool,
    constant: bool,
    target: *Expression,
    value: ?types.Type = null,
};

pub const OptionalType = struct {
    child: *Expression,
    value: ?types.Type = null,
};

pub const TupleType = struct {
    elements: []Expression,
    value: ?types.Type = null,
    deferred: bool = false,
};

pub const FunctionType = struct {
    parameters: []Expression,
    return_type: *Expression,
    value: ?types.Type = null,
};

pub const Argument = struct {
    name: ?[]const u8,
    value: Expression,
    location: token.Location,
    crossing: bool = false,
};

pub const FieldAccess = struct {
    value: *Expression,
    field: []const u8,
    field_location: token.Location,
    crossing: bool = false,
};

pub const StructType = struct {
    @"inline": bool = false,
    fields: []Field,
    functions: []Declaration,
    types: []Declaration = &.{},
    module: usize = 0,
    bindings: []const Binding = &.{},
    local_types: []const LocalType = &.{},
    prefix: []const u8 = "",

    pub const LocalType = struct {
        name: []const u8,
        resolution: Resolution,
    };
};

pub const TypedName = struct {
    name: []const u8,
    type: Expression,
    location: token.Location,
    kind: ParameterKind = .run_time,
    declared_position: ?usize = null,
    bound_type: ?types.Type = null,
    requirements: []Expression = &.{},
    resolved_requirements: []Requirement = &.{},
    constraint: ?Resolution.Typeclass = null,
    constraint_arguments: []const types.Argument = &.{},
    unknown_position: usize = 0,
    measured: bool = false,
    hidden: bool = false,
    was_comptime: bool = false,
};

pub fn fillConstraintArguments(
    allocator: std.mem.Allocator,
    parameter: TypedName,
    value_type: types.Type,
) std.mem.Allocator.Error![]types.Argument {
    if (parameter.constraint_arguments.len == 0) return allocator.dupe(types.Argument, &.{.{ .type = value_type }});
    const arguments = try allocator.dupe(types.Argument, parameter.constraint_arguments);
    arguments[parameter.unknown_position] = .{ .type = value_type };
    return arguments;
}

pub fn fillRequirementArguments(
    allocator: std.mem.Allocator,
    requirement: Requirement,
    value_type: types.Type,
) std.mem.Allocator.Error![]const types.Argument {
    if (requirement.arguments.len == 0) return allocator.dupe(types.Argument, &.{.{ .type = value_type }});
    return requirement.arguments;
}

pub fn decideRequirement(
    allocator: std.mem.Allocator,
    registry: *types.Registry,
    requirement: Requirement,
    value: types.Argument,
    assigned: []const ?types.Argument,
    scope: types.Scope,
) types.ResultError!?[]const ?types.Argument {
    const decided = try decideRequirementArguments(allocator, registry, requirement, value, assigned, scope);
    for (decided) |argument| {
        if (argument == null) return null;
    }
    return decided;
}

pub fn decideThroughRequirement(
    allocator: std.mem.Allocator,
    modules: []const Module,
    registry: *types.Registry,
    evaluator: ?TypeEvaluator,
    requirement: Requirement,
    value: types.Argument,
    assigned: []?types.Argument,
    scope: types.Scope,
) types.ResultError!?RequirementDecision {
    const decided = try decideRequirementArguments(allocator, registry, requirement, value, assigned, scope);
    for (decided) |argument| {
        if (argument == null) break;
    } else return null;
    const found = switch (try findInstance(allocator, modules, registry, evaluator, requirement.typeclass, decided)) {
        .missing => return .missing,
        .missing_requirement => return .missing_requirement,
        .ambiguous => |pair| return .{ .ambiguous = pair },
        .undecided => return .undecided,
        .found => |found| found,
    };
    const arguments = (try substituteInstanceArguments(allocator, modules, registry, evaluator, found)) orelse return .missing;
    for (requirement.arguments, decided, arguments) |pattern, argument, instance_argument| {
        if (argument != null) continue;
        if (!types.matchArgument(pattern, instance_argument, scope, assigned, false)) return .missing;
    }
    return .decided;
}

fn substituteInstanceArguments(
    allocator: std.mem.Allocator,
    modules: []const Module,
    registry: *types.Registry,
    evaluator: ?TypeEvaluator,
    found: FoundInstance,
) types.ResultError!?[]const types.Argument {
    const instance_declaration = modules[found.reference.module].declarations[found.reference.declaration].kind.instance_declaration;
    if (evaluator) |one| {
        if (hasValuePatterns(instance_declaration)) {
            return one.resolveInstanceHeader(one.context, found.reference, found.assigned);
        }
    }
    const arguments = try allocator.alloc(types.Argument, instance_declaration.resolved_arguments.len);
    for (instance_declaration.resolved_arguments, arguments) |pattern, *argument| {
        argument.* = switch (pattern) {
            .type => |value_type| argument: {
                const substituted = try types.substitute(allocator, registry, value_type, found.assigned, .instance);
                const one = evaluator orelse break :argument .{ .type = substituted };
                break :argument .{ .type = (try evaluateTypeCalls(allocator, registry, one, substituted)) orelse return null };
            },
            .constructor => |constructor| constructor: {
                if (constructor != .variable or constructor.variable.scope != .instance) break :constructor pattern;
                break :constructor found.assigned[constructor.variable.index];
            },
            .value => pattern,
        };
    }
    return arguments;
}

fn decideRequirementArguments(
    allocator: std.mem.Allocator,
    registry: *types.Registry,
    requirement: Requirement,
    value: types.Argument,
    assigned: []const ?types.Argument,
    scope: types.Scope,
) types.ResultError![]?types.Argument {
    if (requirement.arguments.len == 0) return allocator.dupe(?types.Argument, &.{value});
    const known = try fillUnassigned(allocator, assigned, scope);
    const decided = try allocator.alloc(?types.Argument, requirement.arguments.len);
    for (requirement.arguments, decided) |argument, *slot| {
        slot.* = switch (argument) {
            .type => |value_type| decided: {
                const substituted = try types.substitute(allocator, registry, value_type, known, scope);
                if (types.containsVariable(substituted, scope)) break :decided null;
                break :decided .{ .type = substituted };
            },
            .constructor, .value => argument,
        };
    }
    return decided;
}

pub fn fillUnassigned(allocator: std.mem.Allocator, assigned: []const ?types.Argument, scope: types.Scope) std.mem.Allocator.Error![]types.Argument {
    const known = try allocator.alloc(types.Argument, assigned.len);
    for (assigned, known, 0..) |optional_argument, *argument, index| {
        argument.* = optional_argument orelse .{ .type = .{ .variable = .{ .scope = scope, .index = index } } };
    }
    return known;
}

pub fn evaluateTypeCalls(
    allocator: std.mem.Allocator,
    registry: *types.Registry,
    evaluator: TypeEvaluator,
    value_type: types.Type,
) types.ResultError!?types.Type {
    if (!containsTypeCall(value_type)) return value_type;
    for ([_]types.Scope{ .typeclass, .instance, .function, .declared }) |scope| {
        if (types.containsVariable(value_type, scope)) return value_type;
    }
    return switch (value_type) {
        .application => |application| {
            if (application.values.len != 0) return value_type;
            const arguments = try allocator.alloc(types.Type, application.arguments.len);
            for (application.arguments, arguments) |argument, *evaluated| {
                evaluated.* = (try evaluateTypeCalls(allocator, registry, evaluator, argument)) orelse return null;
            }
            const call = try registry.addApplication(allocator, application.constructor, arguments);
            if (application.constructor != .function) return .{ .application = call };
            return evaluator.evaluate(evaluator.context, call);
        },
        .pointer => |pointer| .{ .pointer = try registry.addPointer(allocator, .{
            .target = (try evaluateTypeCalls(allocator, registry, evaluator, pointer.target)) orelse return null,
            .many = pointer.many,
            .constant = pointer.constant,
        }) },
        .slice => |slice| .{ .slice = try registry.addSlice(allocator, (try evaluateTypeCalls(allocator, registry, evaluator, slice.element)) orelse return null, slice.constant) },
        .array => |array| .{ .array = try registry.addArray(allocator, array.length, (try evaluateTypeCalls(allocator, registry, evaluator, array.element)) orelse return null) },
        .optional => |optional| .{ .optional = try registry.addOptional(allocator, (try evaluateTypeCalls(allocator, registry, evaluator, optional.child)) orelse return null) },
        .result => |result| {
            const value = try evaluateTypeCalls(allocator, registry, evaluator, result.value) orelse return null;
            return .{ .result = try registry.addResult(allocator, result.error_set, value) };
        },
        .tuple => |tuple| {
            const elements = try allocator.alloc(types.Type, tuple.elements.len);
            for (tuple.elements, elements) |element, *evaluated| {
                evaluated.* = (try evaluateTypeCalls(allocator, registry, evaluator, element)) orelse return null;
            }
            return .{ .tuple = try registry.addTuple(allocator, elements) };
        },
        .function => |function| {
            const parameters = try allocator.alloc(types.Type, function.parameters.len);
            for (function.parameters, parameters) |parameter, *evaluated| {
                evaluated.* = (try evaluateTypeCalls(allocator, registry, evaluator, parameter)) orelse return null;
            }
            const return_type = (try evaluateTypeCalls(allocator, registry, evaluator, function.return_type)) orelse return null;
            return .{ .function = try registry.addFunction(allocator, parameters, return_type) };
        },
        .number, .boolean, .void, .type, .@"struct", .@"enum", .variable => value_type,
    };
}

fn containsTypeCall(value_type: types.Type) bool {
    return switch (value_type) {
        .application => |application| application.constructor == .function or for (application.arguments) |argument| {
            if (containsTypeCall(argument)) break true;
        } else false,
        .pointer => |pointer| containsTypeCall(pointer.target),
        .slice => |slice| containsTypeCall(slice.element),
        .array => |array| containsTypeCall(array.element),
        .optional => |optional| containsTypeCall(optional.child),
        .result => |result| containsTypeCall(result.value),
        .tuple => |tuple| for (tuple.elements) |element| {
            if (containsTypeCall(element)) break true;
        } else false,
        .function => |function| containsTypeCall(function.return_type) or for (function.parameters) |parameter| {
            if (containsTypeCall(parameter)) break true;
        } else false,
        .number, .boolean, .void, .type, .@"struct", .@"enum", .variable => false,
    };
}

pub fn buildTypeCall(
    allocator: std.mem.Allocator,
    modules: []const Module,
    call: *const types.Application,
    location: token.Location,
) std.mem.Allocator.Error!Expression {
    const function = call.constructor.function;
    const arguments = try allocator.alloc(Argument, call.arguments.len);
    for (call.arguments, arguments) |argument, *slot| {
        const value: Expression = .{ .kind = .{ .identifier = .{ .name = "_", .resolution = .{ .type = argument } } }, .location = location };
        slot.* = .{ .name = null, .value = value, .location = location };
    }
    const name = extractFunctionSignature(findDeclaration(modules[function.module], function.declaration).*).name;
    return .{
        .kind = .{ .call = .{ .callee = .{ .identifier = .{ .name = name, .resolution = .{ .function = function } } }, .arguments = arguments } },
        .location = location,
    };
}

pub const TypeEvaluator = struct {
    context: *anyopaque,
    evaluate: *const fn (context: *anyopaque, call: *const types.Application) std.mem.Allocator.Error!?types.Type,
    resolveInstanceHeader: *const fn (context: *anyopaque, reference: InstanceReference, assigned: []const types.Argument) std.mem.Allocator.Error!?[]const types.Argument,
};

pub const RequirementDecision = union(enum) {
    decided,
    missing,
    missing_requirement,
    ambiguous: [2]InstanceReference,
    undecided,
};

pub const ParameterKind = enum {
    run_time,
    type,
    compile_time,
    implicit,
    any,
};

pub const Field = struct {
    name: []const u8,
    type: Expression,
    default: ?Expression = null,
    default_value: ?Value = null,
    location: token.Location,
    private: bool = false,
};

pub const Expressions = struct {
    items: [2]*const Expression = undefined,
    count: usize = 0,

    fn append(self: *Expressions, expression: *const Expression) void {
        self.items[self.count] = expression;
        self.count += 1;
    }
};

pub const Blocks = struct {
    statement: Statement,
    position: usize = 0,

    pub fn next(self: *Blocks) ?[]const Statement {
        const position = self.position;
        self.position += 1;
        if (self.statement.kind == .match) {
            const branches = self.statement.kind.match.branches;
            if (position >= branches.len) return null;
            return branches[position].body;
        }
        const blocks = extractBlocks(self.statement);
        if (position >= blocks.len) return null;
        return blocks[position];
    }
};

pub fn extractType(expression: Expression) types.Type {
    if (expression.denoted) |denoted| return denoted;
    return switch (expression.kind) {
        inline .identifier, .path_expression => |name| name.resolution.?.type,
        .array_type => |array_type| array_type.value.?,
        .slice_type => |slice_type| slice_type.value.?,
        .pointer_type => |pointer_type| pointer_type.value.?,
        .optional_type => |optional_type| optional_type.value.?,
        .tuple_type => |tuple_type| tuple_type.value.?,
        .function_type => |function_type| function_type.value.?,
        else => unreachable,
    };
}

pub fn extractDeclaredType(written: ?Expression, value: Expression) types.Type {
    const written_type = written orelse return value.type.?;
    return extractType(written_type);
}

pub fn findDeclaration(module: Module, index: usize) *Declaration {
    if (index < module.declarations.len) return &module.declarations[index];
    return module.instances.items[index - module.declarations.len];
}

pub fn sameComputation(one: *const Expression, two: *const Expression) bool {
    if (one == two) return true;
    if (one.kind == .identifier or one.kind == .path_expression) {
        const first = if (one.kind == .identifier) one.kind.identifier.resolution else one.kind.path_expression.resolution;
        const second = switch (two.kind) {
            inline .identifier, .path_expression => |name| name.resolution,
            else => return false,
        };
        return first != null and std.meta.eql(first, second);
    }
    if (std.meta.activeTag(one.kind) != std.meta.activeTag(two.kind)) return false;
    return switch (one.kind) {
        inline .integer_literal, .float_literal => |number, kind| {
            const other = @field(two.kind, @tagName(kind));
            return std.mem.eql(u8, number.text, other.text) and std.mem.eql(u8, number.suffix orelse "", other.suffix orelse "");
        },
        .boolean_literal => |value| value == two.kind.boolean_literal,
        .string_literal => |text| std.mem.eql(u8, text, two.kind.string_literal),
        .null, .undefined, .inferred_type => true,
        .lambda => |nested| nested.definition == two.kind.lambda.definition,
        .call => |call| {
            const other = two.kind.call;
            const first = switch (call.callee) {
                inline else => |name| name.resolution,
            };
            const second = switch (other.callee) {
                inline else => |name| name.resolution,
            };
            if (call.findField()) |field| {
                const other_field = other.findField() orelse return false;
                return sameComputation(field, other_field) and sameArguments(call.arguments, other.arguments);
            }
            return first != null and std.meta.eql(first, second) and sameArguments(call.arguments, other.arguments);
        },
        .method_call => |call| {
            const other = two.kind.method_call;
            return std.mem.eql(u8, call.name, other.name) and sameComputation(call.receiver, other.receiver) and sameArguments(call.arguments, other.arguments);
        },
        .unary => |unary| unary.operator == two.kind.unary.operator and sameComputation(unary.operand, two.kind.unary.operand),
        .binary => |binary| {
            const other = two.kind.binary;
            return binary.operator == other.operator and sameComputation(binary.left, other.left) and sameComputation(binary.right, other.right);
        },
        inline .negation, .address_of, .dereference, .unwrap, .@"try" => |operand, kind| sameComputation(operand, @field(two.kind, @tagName(kind))),
        .index => |index| sameComputation(index.value, two.kind.index.value) and sameComputation(index.index, two.kind.index.index),
        .slice => |slice| {
            const other = two.kind.slice;
            return sameComputation(slice.value, other.value) and sameOptionalExpression(slice.start, other.start) and sameOptionalExpression(slice.end, other.end);
        },
        .field_access => |access| std.mem.eql(u8, access.field, two.kind.field_access.field) and sameComputation(access.value, two.kind.field_access.value),
        .composite_literal => |literal| sameOptionalExpression(literal.type, two.kind.composite_literal.type) and sameArguments(literal.elements, two.kind.composite_literal.elements),
        .case_literal => |literal| std.mem.eql(u8, literal.name, two.kind.case_literal.name) and sameArguments(literal.arguments, two.kind.case_literal.arguments),
        .array_type, .pointer_type, .slice_type, .tuple_type, .optional_type, .function_type => std.meta.eql(extractType(one.*), extractType(two.*)),
        .member => |member| std.mem.eql(u8, member.name, two.kind.member.name) and sameComputation(member.owner, two.kind.member.owner),
        .identifier, .path_expression => unreachable,
        .range, .struct_type, .jump, .branching => false,
    };
}

fn sameArguments(one: []const Argument, two: []const Argument) bool {
    if (one.len != two.len) return false;
    for (one, two) |*left, *right| {
        if (!std.mem.eql(u8, left.name orelse "", right.name orelse "")) return false;
        if (!sameComputation(&left.value, &right.value)) return false;
    }
    return true;
}

fn sameOptionalExpression(one: ?*const Expression, two: ?*const Expression) bool {
    const first = one orelse return two == null;
    const second = two orelse return false;
    return sameComputation(first, second);
}

pub fn extractResolution(name: Name) Resolution {
    return switch (name) {
        inline else => |named| named.resolution.?,
    };
}

pub fn extractFunctionSignature(declaration: Declaration) FunctionSignature {
    return switch (declaration.kind) {
        .function_definition => |function| function.signature,
        .function_declaration => |function_declaration| function_declaration,
        .constant_declaration,
        .struct_definition,
        .enum_definition,
        .typeclass_definition,
        .instance_declaration,
        .import,
        => unreachable,
    };
}

pub fn matchesFunctionSignature(signature: FunctionSignature, function: types.Function) bool {
    if (signature.parameters.len != function.parameters.len) return false;
    if (!std.meta.eql(extractType(signature.return_type), function.return_type)) return false;
    for (signature.parameters, function.parameters) |parameter, expected| {
        if (!std.meta.eql(extractType(parameter.type), expected)) return false;
    }
    return true;
}

pub fn isGeneric(signature: FunctionSignature) bool {
    if (signature.declared.len > 0) return true;
    for (signature.parameters) |parameter| {
        if (parameter.kind != .run_time) return true;
    }
    return false;
}

pub fn findTypeDeclaration(module: Module, value_type: types.Type) ?usize {
    for (module.declarations, 0..) |declaration, index| {
        const value = switch (declaration.kind) {
            .struct_definition => |definition| definition.value,
            .enum_definition => |definition| definition.value,
            .function_definition,
            .function_declaration,
            .constant_declaration,
            .typeclass_definition,
            .instance_declaration,
            .import,
            => continue,
        } orelse continue;
        if (std.meta.eql(value, value_type)) return index;
    }
    return null;
}

pub fn isPrivate(declaration: Declaration) bool {
    return switch (declaration.kind) {
        .function_definition => |definition| definition.signature.private,
        .function_declaration => |signature| signature.private,
        .constant_declaration, .struct_definition, .enum_definition, .typeclass_definition, .instance_declaration, .import => declaration.private,
    };
}

pub fn countRelativeNames(path: Path) usize {
    if (std.mem.eql(u8, path[0], module_root)) return 1;
    var count: usize = 0;
    while (count < path.len and std.mem.eql(u8, path[count], module_parent)) count += 1;
    return count;
}

pub fn isRelativeName(name: []const u8) bool {
    return std.mem.eql(u8, name, module_root) or std.mem.eql(u8, name, module_parent);
}

pub fn renderPath(allocator: std.mem.Allocator, path: Path) std.mem.Allocator.Error![]const u8 {
    var text: std.ArrayList(u8) = .empty;
    for (path, 0..) |name, position| {
        if (position > 0) try text.appendSlice(allocator, "::");
        try text.appendSlice(allocator, renderName(name));
    }
    return text.items;
}

pub fn renderName(name: []const u8) []const u8 {
    if (std.mem.eql(u8, name, module_root)) return "module";
    if (std.mem.eql(u8, name, module_parent)) return "parent";
    if (std.mem.eql(u8, name, module_vendor)) return "vendor";
    return name;
}

pub fn renderTypeName(allocator: std.mem.Allocator, modules: []const Module, value_type: types.Type) std.mem.Allocator.Error![]const u8 {
    const renderer: TypeName = .{ .allocator = allocator, .modules = modules };
    return renderer.render(value_type);
}

pub fn renderQualifiedTypeName(allocator: std.mem.Allocator, program: Program, value_type: types.Type) std.mem.Allocator.Error![]const u8 {
    const renderer: TypeName = .{ .allocator = allocator, .modules = program.modules, .registry = program.types };
    return renderer.render(value_type);
}

const TypeName = struct {
    allocator: std.mem.Allocator,
    modules: []const Module,
    registry: ?*const types.Registry = null,

    const Error = std.mem.Allocator.Error;

    fn render(self: TypeName, value_type: types.Type) Error![]const u8 {
        return switch (value_type) {
            .number => |number| @tagName(number),
            .boolean => "bool",
            .void => "void",
            .type => "type",
            .@"struct" => |structure| self.renderStruct(structure),
            .@"enum" => |enumeration| self.renderEnum(enumeration),
            .array => |array| std.fmt.allocPrint(self.allocator, "[{d}]{s}", .{ array.length, try self.render(array.element) }),
            .slice => |slice| renderPointer(self.allocator, .slice, slice.constant, try self.render(slice.element)),
            .pointer => |pointer| renderPointer(self.allocator, if (pointer.many) .many else .one, pointer.constant, try self.render(pointer.target)),
            .optional => |optional| std.fmt.allocPrint(self.allocator, "?{s}", .{try self.render(optional.child)}),
            .result => |result| std.fmt.allocPrint(self.allocator, "{s}!{s}", .{ try self.renderEnum(result.error_set), try self.render(result.value) }),
            .tuple => |tuple| std.fmt.allocPrint(self.allocator, "[{s}]", .{try self.renderList(tuple.elements)}),
            .function => |function| if (self.registry == null) "the type" else std.fmt.allocPrint(self.allocator, "fn({s}) -> {s}", .{ try self.renderList(function.parameters), try self.render(function.return_type) }),
            .variable, .application => "the type",
        };
    }

    fn renderList(self: TypeName, elements: []const types.Type) Error![]const u8 {
        const names = try self.allocator.alloc([]const u8, elements.len);
        for (elements, names) |element, *name| name.* = try self.render(element);
        return std.mem.join(self.allocator, ", ", names);
    }

    fn declared(self: TypeName, module: usize, name: []const u8) Error![]const u8 {
        const registry = self.registry orelse return name;
        if (std.mem.indexOf(u8, name, "::")) |separator| {
            for (registry.entries.items) |entry| {
                if (entry != .@"struct") continue;
                const parent = entry.@"struct";
                if (parent.origin == null or parent.module != module or !std.mem.eql(u8, parent.name, name[0..separator])) continue;
                return std.mem.concat(self.allocator, u8, &.{ try self.renderStruct(parent), name[separator..] });
            }
        }
        const path = try renderPath(self.allocator, self.modules[module].path);
        return std.mem.concat(self.allocator, u8, &.{ path, "::", name });
    }

    fn renderStruct(self: TypeName, structure: types.Struct) Error![]const u8 {
        const origin = structure.origin orelse return self.declared(structure.module, structure.name);
        if (self.registry != null) {
            if (origin.call) |call| {
                const signature = extractFunctionSignature(findDeclaration(self.modules[call.function.module], call.function.declaration).*);
                const arguments = try self.allocator.alloc([]const u8, signature.parameters.len);
                var bindings = call.bindings;
                var parameters = call.parameters;
                for (signature.parameters, arguments) |parameter, *name| {
                    switch (parameter.kind) {
                        .type, .compile_time => name.* = try self.renderValue(bindings[0].value),
                        .run_time, .any, .implicit => {
                            name.* = try self.renderValue(parameters[0]);
                            parameters = parameters[1..];
                        },
                    }
                    if (parameter.kind != .run_time) bindings = bindings[1..];
                }
                return std.fmt.allocPrint(self.allocator, "{s}({s})", .{ try self.functionName(call.function), try std.mem.join(self.allocator, ", ", arguments) });
            }
        }
        const function = origin.function orelse return self.declared(structure.module, structure.name);
        return std.fmt.allocPrint(self.allocator, "{s}({s})", .{ try self.functionName(function), try self.renderList(origin.arguments) });
    }

    fn functionName(self: TypeName, function: Resolution.Function) Error![]const u8 {
        const signature = extractFunctionSignature(findDeclaration(self.modules[function.module], function.declaration).*);
        if (self.registry != null) {
            if (signature.receiver) |receiver| {
                if (receiver.denoted) |owner| return std.mem.concat(self.allocator, u8, &.{ try self.render(owner), "::", signature.name });
            }
        }
        return self.declared(function.module, signature.name);
    }

    fn renderEnum(self: TypeName, enumeration: *const types.Enum) Error![]const u8 {
        if (self.registry == null or enumeration.parts.len <= 1) return self.declared(enumeration.module, enumeration.name);
        const names = try self.allocator.alloc([]const u8, enumeration.parts.len);
        for (enumeration.parts, names) |part, *name| name.* = try self.declared(part.module, part.name);
        return std.mem.join(self.allocator, " || ", names);
    }

    fn renderValue(self: TypeName, value: Value) Error![]const u8 {
        return switch (value) {
            .type => |argument| self.render(argument),
            .integer => |integer| switch (integer) {
                inline else => |number| std.fmt.allocPrint(self.allocator, "{d}", .{number}),
            },
            .float => |number| std.fmt.allocPrint(self.allocator, "{d}", .{number}),
            .boolean => |boolean| if (boolean) "true" else "false",
            .void => "void",
            .undefined => "undefined",
            .optional => |optional| if (optional) |child| std.fmt.allocPrint(self.allocator, "some({s})", .{try self.renderValue(child.*)}) else "null",
            .function => |function| std.mem.concat(self.allocator, u8, &.{ "&", try self.functionName(function) }),
            .enumeration, .failure => |enumeration| std.mem.concat(self.allocator, u8, &.{ try self.renderEnum(enumeration.case.declaring), "::", enumeration.case.name }),
            .aggregate, .slice => {
                const elements = if (value == .aggregate) value.aggregate else Value.findSliceElements(value.slice);
                const names = try self.allocator.alloc([]const u8, elements.len);
                for (elements, names) |element, *name| name.* = try self.renderValue(element);
                return std.fmt.allocPrint(self.allocator, "{{{s}}}", .{try std.mem.join(self.allocator, ", ", names)});
            },
            .pointer, .many => "_",
        };
    }
};

fn renderPointer(allocator: std.mem.Allocator, form: PointerForm, constant: bool, target: []const u8) std.mem.Allocator.Error![]const u8 {
    const prefix = switch (form) {
        .one => "*",
        .many => "*[many]",
        .slice => "*[]",
    };
    if (constant) return std.fmt.allocPrint(allocator, "const({s}{s})", .{ prefix, target });
    return std.fmt.allocPrint(allocator, "{s}{s}", .{ prefix, target });
}

const PointerForm = enum {
    one,
    many,
    slice,
};

pub fn isMain(signature: FunctionSignature) bool {
    return signature.receiver == null and std.mem.eql(u8, signature.name, "main");
}

pub fn isTest(declaration: Declaration) bool {
    return declaration.kind == .function_definition and declaration.kind.function_definition.test_text != null;
}

pub fn isTestOnly(module: Module, index: usize) bool {
    const declaration = findDeclaration(module, index).*;
    if (isTest(declaration)) return true;
    if (declaration.enclosing) |enclosing| {
        if (isTestOnly(module, enclosing)) return true;
    }
    const first = module.first_test_instance orelse return false;
    return index >= first;
}

pub fn findInstance(
    allocator: std.mem.Allocator,
    modules: []const Module,
    registry: *types.Registry,
    evaluator: ?TypeEvaluator,
    typeclass: Resolution.Typeclass,
    decided: []const ?types.Argument,
) std.mem.Allocator.Error!InstanceSearch {
    const exact = try searchInstance(allocator, modules, registry, evaluator, typeclass, decided, false);
    if (exact != .missing) return exact;
    const relaxed = try searchInstance(allocator, modules, registry, evaluator, typeclass, decided, true);
    if (relaxed != .missing) return relaxed;
    return findNothingOwningInstance(allocator, modules, typeclass, decided);
}

pub fn isNothingOwningInstance(modules: []const Module, module_index: usize, instance_declaration: InstanceDeclaration) bool {
    const typeclass = instance_declaration.resolved orelse return false;
    if (typeclass.module != module_index or !isNothingOwningTypeclass(modules, typeclass)) return false;
    if (instance_declaration.parameters.len != 1 or instance_declaration.resolved_arguments.len != 1) return false;
    const argument = instance_declaration.resolved_arguments[0];
    return argument == .type and argument.type == .variable and argument.type.variable.scope == .instance;
}

fn isNothingOwningTypeclass(modules: []const Module, typeclass: Resolution.Typeclass) bool {
    const path: []const []const u8 = &.{ "mn", "memory" };
    return isLibraryTypeclass(modules, typeclass, path, "Deinit") or isLibraryTypeclass(modules, typeclass, path, "Clone");
}

fn findNothingOwningInstance(
    allocator: std.mem.Allocator,
    modules: []const Module,
    typeclass: Resolution.Typeclass,
    decided: []const ?types.Argument,
) std.mem.Allocator.Error!InstanceSearch {
    if (!isNothingOwningTypeclass(modules, typeclass) or decided.len != 1) return .missing;
    const argument = decided[0] orelse return .missing;
    if (argument != .type or types.canOwn(argument.type)) return .missing;
    for (modules[typeclass.module].declarations, 0..) |declaration, index| {
        if (declaration.kind != .instance_declaration) continue;
        if (!std.meta.eql(declaration.kind.instance_declaration.resolved, typeclass)) continue;
        if (!isNothingOwningInstance(modules, typeclass.module, declaration.kind.instance_declaration)) continue;
        const reference: InstanceReference = .{ .module = typeclass.module, .declaration = index };
        return .{ .found = .{ .reference = reference, .assigned = try allocator.dupe(types.Argument, &.{argument}) } };
    }
    return .missing;
}

fn searchInstance(
    allocator: std.mem.Allocator,
    modules: []const Module,
    registry: *types.Registry,
    evaluator: ?TypeEvaluator,
    typeclass: Resolution.Typeclass,
    decided: []const ?types.Argument,
    relaxed: bool,
) std.mem.Allocator.Error!InstanceSearch {
    if (isTupleTypeclass(modules, typeclass)) {
        const argument = decided[0] orelse return .undecided;
        if (argument != .type or argument.type != .tuple) return .missing;
        const reference: InstanceReference = .{ .module = typeclass.module, .declaration = typeclass.declaration };
        return .{ .found = .{ .reference = reference, .assigned = &.{} } };
    }
    var candidates: std.ArrayList(Candidate) = .empty;
    for (modules, 0..) |module, module_index| {
        for (module.declarations, 0..) |declaration, index| {
            if (declaration.kind != .instance_declaration) continue;
            const instance_declaration = declaration.kind.instance_declaration;
            if (!std.meta.eql(instance_declaration.resolved, typeclass)) continue;
            if (instance_declaration.resolved_arguments.len != decided.len) continue;
            if (isNothingOwningInstance(modules, module_index, instance_declaration)) continue;
            const assigned = try allocator.alloc(?types.Argument, instance_declaration.parameters.len);
            @memset(assigned, null);
            const earlier = try allocator.alloc(?types.Argument, instance_declaration.parameters.len);
            const deferred = try allocator.alloc(bool, decided.len);
            @memset(deferred, false);
            const fits = for (instance_declaration.resolved_arguments, decided, deferred, 0..) |pattern, optional_argument, *later, position| {
                const argument = optional_argument orelse continue;
                const reads_only = relaxed and !isTargetParameter(modules, typeclass, position);
                @memcpy(earlier, assigned);
                if (types.matchArgument(pattern, argument, .instance, assigned, reads_only)) continue;
                if (evaluator == null or pattern != .type or !containsTypeCall(pattern.type)) break false;
                @memcpy(assigned, earlier);
                later.* = true;
            } else true;
            if (!fits) continue;
            const decision = decideFromRequirements(allocator, modules, registry, evaluator, instance_declaration, assigned) catch |failure| switch (failure) {
                error.ErrorSetAsSuccess => continue,
                error.OutOfMemory => return error.OutOfMemory,
            };
            if (decision == .missing) continue;
            const reference: InstanceReference = .{ .module = module_index, .declaration = index };
            if (evaluator != null and allAssigned(assigned) and hasValuePatterns(instance_declaration)) {
                const known = try fillUnassigned(allocator, assigned, .instance);
                const concrete = (try evaluator.?.resolveInstanceHeader(evaluator.?.context, reference, known)) orelse continue;
                const matches = for (concrete, decided, 0..) |argument, expected, position| {
                    const supplied = expected orelse continue;
                    const reads_only = relaxed and !isTargetParameter(modules, typeclass, position);
                    if (!types.matchArgument(argument, supplied, .instance, assigned, reads_only)) break false;
                } else true;
                if (!matches) continue;
            } else {
                const matches = matchDeferredArguments(allocator, modules, registry, evaluator, typeclass, instance_declaration, decided, deferred, assigned, relaxed);
                if (!try isApplicable(matches)) continue;
            }
            var requirements: std.ArrayList(FoundInstance) = .empty;
            const satisfied = satisfiesRequirements(allocator, modules, registry, evaluator, instance_declaration, assigned, &requirements);
            if (!try isApplicable(satisfied)) continue;
            const ambiguous: ?[2]InstanceReference = if (decision == .ambiguous) decision.ambiguous else null;
            try candidates.append(allocator, .{ .reference = reference, .assigned = assigned, .ambiguous = ambiguous, .requirements = requirements });
        }
    }
    if (candidates.items.len == 0) return .missing;
    const chosen = switch (try chooseMostSpecific(allocator, modules, candidates.items)) {
        .chosen => |chosen| chosen,
        .ambiguous => |pair| return .{ .ambiguous = pair },
    };
    if (chosen.ambiguous) |pair| return .{ .ambiguous = pair };
    const instance_declaration = modules[chosen.reference.module].declarations[chosen.reference.declaration].kind.instance_declaration;
    var requirements = chosen.requirements;
    if (instance_declaration.parameters.len > 0) {
        const satisfied = hasRequiredInstances(allocator, modules, registry, evaluator, typeclass, decided, &requirements);
        if (!try isApplicable(satisfied)) return .missing_requirement;
    }
    const assigned = try allocator.alloc(types.Argument, chosen.assigned.len);
    for (chosen.assigned, assigned) |optional_argument, *argument| {
        argument.* = optional_argument orelse return .undecided;
    }
    return .{ .found = .{ .reference = chosen.reference, .assigned = assigned, .requirements = requirements.items } };
}

fn isApplicable(match: types.ResultError!bool) std.mem.Allocator.Error!bool {
    return match catch |failure| switch (failure) {
        error.ErrorSetAsSuccess => false,
        error.OutOfMemory => error.OutOfMemory,
    };
}

fn hasValuePatterns(instance: InstanceDeclaration) bool {
    for (instance.parameters) |parameter| {
        if (parameter.value_type != null) return true;
    }
    for (instance.resolved_arguments) |argument| {
        if (argument == .type and containsValuePattern(argument.type)) return true;
    }
    return false;
}

fn containsValuePattern(value_type: types.Type) bool {
    return switch (value_type) {
        .application => |application| application.values.len != 0 or for (application.arguments) |argument| {
            if (containsValuePattern(argument)) break true;
        } else false,
        .array => |array| array.length_pattern != null or containsValuePattern(array.element),
        .slice => |slice| containsValuePattern(slice.element),
        .pointer => |pointer| containsValuePattern(pointer.target),
        .optional => |optional| containsValuePattern(optional.child),
        .result => |result| containsValuePattern(result.value),
        .tuple => |tuple| for (tuple.elements) |element| {
            if (containsValuePattern(element)) break true;
        } else false,
        .function => |function| containsValuePattern(function.return_type) or for (function.parameters) |parameter| {
            if (containsValuePattern(parameter)) break true;
        } else false,
        else => false,
    };
}

pub fn allAssigned(assigned: []const ?types.Argument) bool {
    for (assigned) |argument| {
        if (argument == null) return false;
    }
    return true;
}

fn matchDeferredArguments(
    allocator: std.mem.Allocator,
    modules: []const Module,
    registry: *types.Registry,
    evaluator: ?TypeEvaluator,
    typeclass: Resolution.Typeclass,
    instance_declaration: InstanceDeclaration,
    decided: []const ?types.Argument,
    deferred: []const bool,
    assigned: []?types.Argument,
    relaxed: bool,
) types.ResultError!bool {
    for (instance_declaration.resolved_arguments, decided, deferred, 0..) |pattern, optional_argument, later, position| {
        if (!later) continue;
        const known = try fillUnassigned(allocator, assigned, .instance);
        const substituted = try types.substitute(allocator, registry, pattern.type, known, .instance);
        if (types.containsVariable(substituted, .instance)) return false;
        const evaluated = (try evaluateTypeCalls(allocator, registry, evaluator.?, substituted)) orelse return false;
        const reads_only = relaxed and !isTargetParameter(modules, typeclass, position);
        if (!types.matchArgument(.{ .type = evaluated }, optional_argument.?, .instance, assigned, reads_only)) return false;
    }
    return true;
}

fn chooseMostSpecific(allocator: std.mem.Allocator, modules: []const Module, candidates: []const Candidate) std.mem.Allocator.Error!Choice {
    for (candidates) |candidate| {
        const most_specific = for (candidates) |other| {
            if (std.meta.eql(candidate.reference, other.reference)) continue;
            if (!try isMoreSpecific(allocator, modules, candidate.reference, other.reference)) break false;
        } else true;
        if (most_specific) return .{ .chosen = candidate };
    }
    for (candidates, 0..) |one, position| {
        for (candidates[position + 1 ..]) |two| {
            if (try isMoreSpecific(allocator, modules, one.reference, two.reference)) continue;
            if (try isMoreSpecific(allocator, modules, two.reference, one.reference)) continue;
            return .{ .ambiguous = .{ one.reference, two.reference } };
        }
    }
    return .{ .ambiguous = .{ candidates[0].reference, candidates[1].reference } };
}

pub fn isMoreSpecific(allocator: std.mem.Allocator, modules: []const Module, specific: InstanceReference, general: InstanceReference) std.mem.Allocator.Error!bool {
    const one = modules[general.module].declarations[general.declaration].kind.instance_declaration;
    const two = modules[specific.module].declarations[specific.declaration].kind.instance_declaration;
    const sides: types.Sides = .{
        .one = try allocator.alloc(?types.Unified, one.parameters.len),
        .two = try allocator.alloc(?types.Unified, two.parameters.len),
        .rigid = .two,
    };
    @memset(sides.one, null);
    @memset(sides.two, null);
    return types.unifyArguments(one.resolved_arguments, two.resolved_arguments, sides);
}

pub fn renderInstance(allocator: std.mem.Allocator, modules: []const Module, reference: InstanceReference) std.mem.Allocator.Error![]const u8 {
    const instance_declaration = modules[reference.module].declarations[reference.declaration].kind.instance_declaration;
    const typeclass = instance_declaration.resolved.?;
    const name = modules[typeclass.module].declarations[typeclass.declaration].kind.typeclass_definition.name;
    var arguments: std.ArrayList([]const u8) = .empty;
    for (instance_declaration.resolved_arguments) |argument| {
        try arguments.append(allocator, switch (argument) {
            .type => |value_type| try renderInstanceType(allocator, modules, instance_declaration.parameters, value_type),
            .constructor => |constructor| switch (constructor) {
                .variable => |variable| instance_declaration.parameters[variable.index].name,
                .function => |function| extractFunctionSignature(findDeclaration(modules[function.module], function.declaration).*).name,
                .typeclass_function => "the type",
            },
            .value => unreachable,
        });
    }
    const module_name = try std.mem.join(allocator, "::", modules[reference.module].path);
    return std.fmt.allocPrint(allocator, "`{s}({s})` in `{s}`", .{ name, try std.mem.join(allocator, ", ", arguments.items), module_name });
}

fn renderInstanceType(
    allocator: std.mem.Allocator,
    modules: []const Module,
    parameters: []const InstanceParameter,
    value_type: types.Type,
) std.mem.Allocator.Error![]const u8 {
    return switch (value_type) {
        .variable => |variable| if (variable.scope == .instance) parameters[variable.index].name else "the type",
        .application => |application| name: {
            const constructor = switch (application.constructor) {
                .variable => |variable| if (variable.scope == .instance) parameters[variable.index].name else "the type",
                .function => |function| extractFunctionSignature(findDeclaration(modules[function.module], function.declaration).*).name,
                .typeclass_function => "the type",
            };
            var arguments: std.ArrayList([]const u8) = .empty;
            for (application.arguments) |argument| try arguments.append(allocator, try renderInstanceType(allocator, modules, parameters, argument));
            break :name std.fmt.allocPrint(allocator, "{s}({s})", .{ constructor, try std.mem.join(allocator, ", ", arguments.items) });
        },
        .optional => |optional| std.fmt.allocPrint(allocator, "?{s}", .{try renderInstanceType(allocator, modules, parameters, optional.child)}),
        .pointer => |pointer| renderPointer(allocator, if (pointer.many) .many else .one, pointer.constant, try renderInstanceType(allocator, modules, parameters, pointer.target)),
        .slice => |slice| renderPointer(allocator, .slice, slice.constant, try renderInstanceType(allocator, modules, parameters, slice.element)),
        .array => |array| name: {
            const element = try renderInstanceType(allocator, modules, parameters, array.element);
            if (array.length_pattern) |pattern| {
                const length = if (pattern == .variable) parameters[pattern.variable.index].name else "...";
                break :name std.fmt.allocPrint(allocator, "[{s}]{s}", .{ length, element });
            }
            break :name std.fmt.allocPrint(allocator, "[{d}]{s}", .{ array.length, element });
        },
        else => renderTypeName(allocator, modules, value_type),
    };
}

const Candidate = struct {
    reference: InstanceReference,
    assigned: []?types.Argument,
    ambiguous: ?[2]InstanceReference = null,
    requirements: std.ArrayList(FoundInstance),
};

const Choice = union(enum) {
    chosen: Candidate,
    ambiguous: [2]InstanceReference,
};

fn isTargetParameter(modules: []const Module, typeclass: Resolution.Typeclass, position: usize) bool {
    const definition = modules[typeclass.module].declarations[typeclass.declaration].kind.typeclass_definition;
    for (definition.functions) |signature| {
        for (signature.parameters) |parameter| {
            const bound = parameter.bound_type orelse continue;
            if (bound.variable.index == position) return true;
        }
    }
    return false;
}

pub fn isTupleTypeclass(modules: []const Module, typeclass: Resolution.Typeclass) bool {
    return isLibraryTypeclass(modules, typeclass, &.{ "mn", "reflection" }, "Tuple");
}

pub fn isElementTypeclass(modules: []const Module, typeclass: Resolution.Typeclass) bool {
    return isTupleTypeclass(modules, typeclass) or isLibraryTypeclass(modules, typeclass, &.{ "mn", "iterator" }, "Iterable");
}

pub fn isLibraryTypeclass(modules: []const Module, typeclass: Resolution.Typeclass, path: []const []const u8, name: []const u8) bool {
    const module = modules[typeclass.module];
    if (module.path.len != path.len) return false;
    for (module.path, path) |segment, expected| {
        if (!std.mem.eql(u8, segment, expected)) return false;
    }
    const declaration = module.declarations[typeclass.declaration];
    return std.mem.eql(u8, declaration.kind.typeclass_definition.name, name);
}

pub const InstanceSearch = union(enum) {
    missing,
    missing_requirement,
    ambiguous: [2]InstanceReference,
    undecided,
    found: FoundInstance,
};

pub const FoundInstance = struct {
    reference: InstanceReference,
    assigned: []const types.Argument,
    requirements: []const FoundInstance = &.{},
};

pub fn findInstanceMember(modules: []const Module, reference: InstanceReference, name: []const u8) ?Resolution.Function {
    const module = modules[reference.module];
    const instance_declaration = module.declarations[reference.declaration].kind.instance_declaration;
    const first = reference.declaration + 1;
    for (module.declarations[first .. first + instance_declaration.functions], first..) |function, index| {
        if (std.mem.eql(u8, function.kind.function_definition.signature.name, name)) {
            return .{ .module = reference.module, .declaration = index };
        }
    }
    for (instance_declaration.defaults) |index| {
        if (std.mem.eql(u8, module.declarations[index].kind.function_definition.signature.name, name)) {
            return .{ .module = reference.module, .declaration = index };
        }
    }
    return null;
}

fn hasRequiredInstances(
    allocator: std.mem.Allocator,
    modules: []const Module,
    registry: *types.Registry,
    evaluator: ?TypeEvaluator,
    typeclass: Resolution.Typeclass,
    decided: []const ?types.Argument,
    requirements: *std.ArrayList(FoundInstance),
) types.ResultError!bool {
    const definition = modules[typeclass.module].declarations[typeclass.declaration].kind.typeclass_definition;
    for (definition.parameters, decided) |parameter, optional_argument| {
        const argument = optional_argument orelse continue;
        for (parameter.resolved_requirements) |requirement| {
            const required = try decideRequirement(allocator, registry, requirement, argument, decided, .typeclass) orelse continue;
            const selected = try findInstance(allocator, modules, registry, evaluator, requirement.typeclass, required);
            if (selected != .found) return false;
            try requirements.append(allocator, selected.found);
        }
    }
    return true;
}

fn decideFromRequirements(
    allocator: std.mem.Allocator,
    modules: []const Module,
    registry: *types.Registry,
    evaluator: ?TypeEvaluator,
    instance_declaration: InstanceDeclaration,
    assigned: []?types.Argument,
) types.ResultError!RequirementDecision {
    var progress = true;
    while (progress) {
        progress = false;
        for (instance_declaration.parameters, 0..) |parameter, index| {
            const argument = assigned[index] orelse continue;
            for (parameter.resolved_requirements) |requirement| {
                const decision = try decideThroughRequirement(allocator, modules, registry, evaluator, requirement, argument, assigned, .instance) orelse continue;
                switch (decision) {
                    .decided => progress = true,
                    .missing, .missing_requirement => return .missing,
                    .ambiguous => return decision,
                    .undecided => {},
                }
            }
        }
    }
    return .decided;
}

fn satisfiesRequirements(
    allocator: std.mem.Allocator,
    modules: []const Module,
    registry: *types.Registry,
    evaluator: ?TypeEvaluator,
    instance_declaration: InstanceDeclaration,
    assigned: []const ?types.Argument,
    requirements: *std.ArrayList(FoundInstance),
) types.ResultError!bool {
    for (instance_declaration.parameters, assigned) |parameter, optional_argument| {
        const argument = optional_argument orelse continue;
        for (parameter.resolved_requirements) |requirement| {
            const decided = try decideRequirement(allocator, registry, requirement, argument, assigned, .instance) orelse continue;
            switch (try findInstance(allocator, modules, registry, evaluator, requirement.typeclass, decided)) {
                .missing, .missing_requirement => return false,
                .found => |found| try requirements.append(allocator, found),
                .ambiguous, .undecided => {},
            }
        }
    }
    return true;
}

pub fn findOwnMethod(modules: []const Module, receiver: types.Type, name: []const u8) ?Resolution.Function {
    const owner = switch (receiver) {
        .@"struct" => |struct_type| struct_type.module,
        .@"enum" => |enumeration| if (types.isDeclaredEnum(enumeration)) enumeration.module else return null,
        else => return null,
    };
    const index = findOwnFunction(modules[owner], receiver, name) orelse return null;
    return .{ .module = owner, .declaration = index };
}

fn findOwnFunction(module: Module, receiver: types.Type, name: []const u8) ?usize {
    for (0..module.declarations.len + module.instances.items.len) |index| {
        const declaration = findDeclaration(module, index).*;
        const signature = switch (declaration.kind) {
            .function_definition => |function| function.signature,
            .function_declaration,
            .constant_declaration,
            .struct_definition,
            .enum_definition,
            .typeclass_definition,
            .instance_declaration,
            .import,
            => continue,
        };
        const written = signature.receiver orelse continue;
        if (signature.typeclass != null or !std.mem.eql(u8, signature.name, name)) continue;
        if (std.meta.eql(extractType(written), receiver)) return index;
    }
    return null;
}

pub fn extractBlocks(statement: Statement) [2][]const Statement {
    return switch (statement.kind) {
        .@"if" => |conditional| .{ conditional.body, conditional.else_body orelse &.{} },
        .@"while" => |loop| .{ loop.body, loop.else_body orelse &.{} },
        .@"for" => |loop| .{ loop.body, loop.else_body orelse &.{} },
        .noop,
        .@"return",
        .discard,
        .call,
        .constant_declaration,
        .tuple_declaration,
        .variable_declaration,
        .assignment,
        .match,
        .@"defer",
        .@"break",
        .@"continue",
        .@"unreachable",
        .value,
        .replacement,
        .function,
        => .{ &.{}, &.{} },
    };
}

pub fn isEndingBlock(module: Module, statements: []const Statement) bool {
    for (statements) |statement| {
        if (isEndingStatement(module, statement)) return true;
    }
    return false;
}

fn isEndingStatement(module: Module, statement: Statement) bool {
    return switch (statement.kind) {
        .@"return", .@"break", .@"continue", .@"unreachable" => true,
        .call => |expression| isEndingCall(module, expression),
        .@"if" => |conditional| {
            const else_body = conditional.else_body orelse return false;
            return isEndingBlock(module, conditional.body) and isEndingBlock(module, else_body);
        },
        .match => |matching| {
            for (matching.branches) |branch| {
                if (!isEndingBlock(module, branch.body)) return false;
            }
            return true;
        },
        .noop, .discard, .constant_declaration, .tuple_declaration, .variable_declaration, .assignment, .@"while", .@"for", .@"defer", .value, .replacement, .function => false,
    };
}

pub fn extractExpressions(statement: *const Statement) Expressions {
    var expressions: Expressions = .{};
    switch (statement.kind) {
        .@"return" => |*value| if (value.*) |*returned| expressions.append(returned),
        .discard, .call, .value => |*expression| expressions.append(expression),
        .constant_declaration => |*constant| expressions.append(&constant.value),
        .tuple_declaration => |*declaration| expressions.append(&declaration.value),
        .variable_declaration => |*variable| expressions.append(&variable.value),
        .assignment => |*assignment| {
            expressions.append(&assignment.value);
            expressions.append(&assignment.target);
        },
        .@"if" => |*conditional| expressions.append(&conditional.condition),
        .@"while" => |*loop| expressions.append(&loop.condition),
        .@"for" => |*loop| switch (loop.sequence) {
            .value => |*value| expressions.append(value),
            .range => |*range| {
                expressions.append(&range.start);
                if (range.end) |*end| expressions.append(end);
            },
        },
        .match => |*matching| expressions.append(&matching.value),
        .noop, .@"defer", .@"break", .@"continue", .@"unreachable", .replacement, .function => {},
    }
    return expressions;
}

pub fn collectJumps(
    allocator: std.mem.Allocator,
    jumps: *std.ArrayList(*Statement),
    expression: *const Expression,
) std.mem.Allocator.Error!void {
    switch (expression.kind) {
        .integer_literal,
        .float_literal,
        .boolean_literal,
        .string_literal,
        .undefined,
        .null,
        .identifier,
        .path_expression,
        .array_type,
        .slice_type,
        .pointer_type,
        .optional_type,
        .tuple_type,
        .function_type,
        .struct_type,
        => {},
        .member => |member| try collectJumps(allocator, jumps, member.owner),
        .call => |call| {
            if (call.findField()) |field| try collectJumps(allocator, jumps, field);
            if (call.callee == .member) try collectJumps(allocator, jumps, call.callee.member.owner);
            for (call.arguments) |*argument| try collectJumps(allocator, jumps, &argument.value);
        },
        .method_call => |call| {
            try collectJumps(allocator, jumps, call.receiver);
            for (call.arguments) |*argument| try collectJumps(allocator, jumps, &argument.value);
        },
        .composite_literal => |literal| {
            for (literal.elements) |*element| try collectJumps(allocator, jumps, &element.value);
        },
        .case_literal => |literal| {
            for (literal.arguments) |*argument| try collectJumps(allocator, jumps, &argument.value);
        },
        .inferred_type, .lambda => {},
        .binary => |binary| {
            try collectJumps(allocator, jumps, binary.left);
            try collectJumps(allocator, jumps, binary.right);
        },
        .unary => |unary| try collectJumps(allocator, jumps, unary.operand),
        .negation, .address_of, .dereference, .unwrap, .@"try" => |operand| try collectJumps(allocator, jumps, operand),
        .index => |indexing| {
            try collectJumps(allocator, jumps, indexing.value);
            try collectJumps(allocator, jumps, indexing.index);
        },
        .slice => |slice| {
            try collectJumps(allocator, jumps, slice.value);
            if (slice.start) |start| try collectJumps(allocator, jumps, start);
            if (slice.end) |end| try collectJumps(allocator, jumps, end);
        },
        .field_access => |access| try collectJumps(allocator, jumps, access.value),
        .range => |range| {
            try collectJumps(allocator, jumps, &range.start);
            if (range.end) |*end| try collectJumps(allocator, jumps, end);
        },
        .jump => |statement| {
            try jumps.append(allocator, statement);
            if (statement.kind == .@"return") {
                if (statement.kind.@"return") |*value| try collectJumps(allocator, jumps, value);
            }
        },
        .branching => {},
    }
}

pub fn collectBranchings(
    allocator: std.mem.Allocator,
    branchings: *std.ArrayList(*Statement),
    expression: *const Expression,
) std.mem.Allocator.Error!void {
    switch (expression.kind) {
        .integer_literal,
        .float_literal,
        .boolean_literal,
        .string_literal,
        .undefined,
        .null,
        .identifier,
        .path_expression,
        .array_type,
        .slice_type,
        .pointer_type,
        .optional_type,
        .tuple_type,
        .function_type,
        .struct_type,
        => {},
        .member => |member| try collectBranchings(allocator, branchings, member.owner),
        .call => |call| {
            if (call.findField()) |field| try collectBranchings(allocator, branchings, field);
            if (call.callee == .member) try collectBranchings(allocator, branchings, call.callee.member.owner);
            for (call.arguments) |*argument| try collectBranchings(allocator, branchings, &argument.value);
        },
        .method_call => |call| {
            try collectBranchings(allocator, branchings, call.receiver);
            for (call.arguments) |*argument| try collectBranchings(allocator, branchings, &argument.value);
        },
        .composite_literal => |literal| {
            for (literal.elements) |*element| try collectBranchings(allocator, branchings, &element.value);
        },
        .case_literal => |literal| {
            for (literal.arguments) |*argument| try collectBranchings(allocator, branchings, &argument.value);
        },
        .inferred_type, .lambda => {},
        .binary => |binary| {
            try collectBranchings(allocator, branchings, binary.left);
            try collectBranchings(allocator, branchings, binary.right);
        },
        .unary => |unary| try collectBranchings(allocator, branchings, unary.operand),
        .negation, .address_of, .dereference, .unwrap, .@"try" => |operand| try collectBranchings(allocator, branchings, operand),
        .index => |indexing| {
            try collectBranchings(allocator, branchings, indexing.value);
            try collectBranchings(allocator, branchings, indexing.index);
        },
        .slice => |slice| {
            try collectBranchings(allocator, branchings, slice.value);
            if (slice.start) |start| try collectBranchings(allocator, branchings, start);
            if (slice.end) |end| try collectBranchings(allocator, branchings, end);
        },
        .field_access => |access| try collectBranchings(allocator, branchings, access.value),
        .range => |range| {
            try collectBranchings(allocator, branchings, &range.start);
            if (range.end) |*end| try collectBranchings(allocator, branchings, end);
        },
        .jump => |statement| {
            if (statement.kind == .@"return") {
                if (statement.kind.@"return") |*value| try collectBranchings(allocator, branchings, value);
            }
        },
        .branching => |statement| try branchings.append(allocator, statement),
    }
}

pub fn collectStatementBranchings(
    allocator: std.mem.Allocator,
    branchings: *std.ArrayList(*Statement),
    statement: *const Statement,
) std.mem.Allocator.Error!void {
    const expressions = extractExpressions(statement);
    for (expressions.items[0..expressions.count]) |expression| try collectBranchings(allocator, branchings, expression);
}

pub fn collectStatementJumps(
    allocator: std.mem.Allocator,
    jumps: *std.ArrayList(*Statement),
    statement: *const Statement,
) std.mem.Allocator.Error!void {
    const expressions = extractExpressions(statement);
    for (expressions.items[0..expressions.count]) |expression| try collectJumps(allocator, jumps, expression);
}

pub fn findWrappingOperator(builtin: Builtin) ?BinaryOperator {
    return switch (builtin) {
        .add_wrapping => .add,
        .subtract_wrapping => .subtract,
        .multiply_wrapping => .multiply,
        .some, .panic, .size, .alignment, .convert, .truncate, .cast, .@"align", .name, .length, .join, .has_instance, .@"error", .is_supported, .allocator => null,
        .load, .store, .exchange, .exchange_if_equal, .exchange_if_equal_weak, .add, .subtract, .bit_and, .bit_or, .bit_xor => null,
    };
}

pub fn isAtomicOperation(builtin: Builtin) bool {
    return switch (builtin) {
        .load, .store, .exchange, .exchange_if_equal, .exchange_if_equal_weak, .add, .subtract, .bit_and, .bit_or, .bit_xor => true,
        .some, .panic, .size, .alignment, .convert, .truncate, .cast, .@"align", .name, .length, .join, .has_instance, .@"error" => false,
        .add_wrapping, .subtract_wrapping, .multiply_wrapping, .is_supported, .allocator => false,
    };
}

pub fn countAtomicOrderings(builtin: Builtin) usize {
    return if (builtin == .exchange_if_equal or builtin == .exchange_if_equal_weak) 2 else 1;
}

pub fn isJumpExpression(expression: Expression) bool {
    return expression.kind == .jump or isBuiltinCall(expression, .panic);
}

pub fn isBuiltinCall(expression: Expression, builtin: Builtin) bool {
    if (expression.kind != .call) return false;
    const resolution = switch (expression.kind.call.callee) {
        inline else => |name| name.resolution orelse return false,
    };
    return resolution == .builtin and resolution.builtin == builtin;
}

pub fn isEndingCall(module: Module, expression: Expression) bool {
    if (expression.kind != .call) return false;
    if (isBuiltinCall(expression, .panic) or isBuiltinCall(expression, .@"error")) return true;
    if (expression.kind.call.callee != .path_expression) return false;
    const path = expression.kind.call.callee.path_expression;
    if (path.resolution != null) return false;
    const names = path.path;
    const panic = std.mem.eql(u8, names[names.len - 1], "panic");
    if (!panic and !std.mem.eql(u8, names[names.len - 1], "error")) return false;
    if (!panic and names.len == 3) return std.mem.eql(u8, names[0], "mn") and std.mem.eql(u8, names[1], "comptime");
    if (names.len != 2) return false;
    if (panic and std.mem.eql(u8, names[0], "mn")) return true;
    for (module.declarations) |declaration| {
        if (declaration.kind != .import) continue;
        const import = declaration.kind.import;
        if (!std.mem.eql(u8, import.name, names[0]) or !std.mem.eql(u8, import.path[0], "mn")) continue;
        if (panic) return import.path.len == 1;
        return import.path.len == 2 and std.mem.eql(u8, import.path[1], "comptime");
    }
    return false;
}

pub fn iterateBlocks(statement: Statement) Blocks {
    return .{ .statement = statement };
}

pub fn findBranching(statement: *const Statement) ?*Statement {
    const value = switch (statement.kind) {
        .@"return" => |value| value orelse return null,
        .constant_declaration => |constant| constant.value,
        .tuple_declaration => |declaration| declaration.value,
        .variable_declaration => |variable| variable.value,
        .assignment => |assignment| assignment.value,
        .noop, .discard, .call, .@"if", .@"while", .@"for", .match, .@"defer", .@"break", .@"continue", .@"unreachable", .value, .replacement, .function => return null,
    };
    if (value.kind != .branching) return null;
    return value.kind.branching;
}

pub fn extractLabel(statement: Statement) ?[]const u8 {
    return switch (statement.kind) {
        .@"while" => |loop| loop.label,
        .@"for" => |loop| loop.label,
        .noop,
        .@"return",
        .discard,
        .call,
        .constant_declaration,
        .tuple_declaration,
        .variable_declaration,
        .assignment,
        .@"if",
        .match,
        .@"defer",
        .@"break",
        .@"continue",
        .@"unreachable",
        .value,
        .replacement,
        .function,
        => null,
    };
}

pub fn extractElementType(sequence: Sequence) types.Type {
    return switch (sequence) {
        .range => .{ .number = .usize },
        .value => |value| switch (types.followPointer(value.type.?)) {
            .array => |array| array.element,
            .slice => |slice| slice.element,
            .number, .boolean, .void, .type, .@"struct", .@"enum", .pointer, .optional, .result, .tuple, .function, .variable, .application => {
                unreachable;
            },
        },
    };
}

pub fn isCopiedElement(loop: For, position: usize) bool {
    if (loop.names[position].pointer) return false;
    const element = findIterationPart(loop, position);
    return element == .pointer and !element.pointer.many;
}

pub fn findIterationPart(loop: For, position: usize) types.Type {
    const element = loop.iterator.?.element;
    if (!loop.tuple) return element;
    return element.tuple.elements[position];
}

pub fn extractElementNames(statement: Statement) []ElementName {
    return switch (statement.kind) {
        .@"for" => |loop| loop.names,
        .tuple_declaration => |declaration| declaration.names,
        .match => |matching| matching.names,
        .@"if" => |conditional| conditional.names,
        .@"while" => |loop| loop.names,
        .noop,
        .@"return",
        .discard,
        .call,
        .constant_declaration,
        .variable_declaration,
        .assignment,
        .@"defer",
        .@"break",
        .@"continue",
        .@"unreachable",
        .value,
        .replacement,
        .function,
        => unreachable,
    };
}

pub fn findElementName(element: Resolution.Element) ElementName {
    return extractElementNames(element.statement.*)[element.position];
}

pub fn isTupleCondition(statement: Statement) bool {
    return switch (statement.kind) {
        .@"if" => |conditional| conditional.tuple,
        .@"while" => |loop| loop.tuple,
        else => unreachable,
    };
}

pub fn extractBranchNames(matching: Match, branch: Branch) []ElementName {
    return matching.names[branch.first_name..][0..branch.name_count];
}

pub fn findNameBranch(matching: Match, position: usize) usize {
    for (matching.branches, 0..) |branch, index| {
        if (position < branch.first_name + branch.name_count) return index;
    }
    unreachable;
}

pub fn isWritableElement(element: Resolution.Element) bool {
    return switch (element.statement.kind) {
        .tuple_declaration => |declaration| declaration.variable,
        else => findElementName(element).variable,
    };
}

pub fn hasPointerName(names: []const ElementName) bool {
    for (names) |name| {
        if (name.pointer) return true;
    }
    return false;
}

pub fn isDiscardedName(name: []const u8) bool {
    return std.mem.eql(u8, name, "_");
}

pub fn isAlias(constant: ConstantDeclaration) bool {
    if (constant.context or constant.tuple != null) return false;
    return switch (constant.value.kind) {
        inline .identifier, .path_expression => |name| name.resolution == null,
        .tuple_type => |tuple| constant.type == null and !tuple.deferred,
        .array_type, .slice_type, .pointer_type, .optional_type, .function_type => {
            return constant.type == null;
        },
        else => false,
    };
}

pub fn isNullComparison(binary: Binary) bool {
    if (binary.operator != .equal and binary.operator != .not_equal) return false;
    return binary.left.kind == .null or binary.right.kind == .null;
}

pub fn findArgument(arguments: []const Argument, name: []const u8) ?usize {
    for (arguments, 0..) |argument, index| {
        const argument_name = argument.name orelse continue;
        if (std.mem.eql(u8, argument_name, name)) return index;
    }
    return null;
}

pub fn findConstantRoot(expression: Expression) ?Resolution.Constant {
    return switch (expression.kind) {
        inline .identifier, .path_expression => |name| switch (name.resolution.?) {
            .constant => |constant| constant,
            .parameter, .function, .type, .local, .element, .field, .typeclass_function, .typeclass_method, .case, .builtin => null,
        },
        .field_access => |access| {
            if (access.value.type.? == .pointer) return null;
            return findConstantRoot(access.value.*);
        },
        .index => |indexing| findElementConstantRoot(indexing.value.*),
        else => null,
    };
}

pub fn findElementConstantRoot(value: Expression) ?Resolution.Constant {
    return switch (value.type.?) {
        .array, .tuple => findConstantRoot(value),
        .number, .boolean, .void, .type, .@"struct", .@"enum", .slice, .pointer, .optional, .result, .function, .variable, .application => null,
    };
}

pub fn cloneFunctionDefinition(
    allocator: std.mem.Allocator,
    definition: FunctionDefinition,
) std.mem.Allocator.Error!FunctionDefinition {
    return .{
        .signature = try cloneFunctionSignature(allocator, definition.signature),
        .body = try cloneStatements(allocator, definition.body),
        .default_of = definition.default_of,
    };
}

pub fn cloneExpression(allocator: std.mem.Allocator, expression: Expression) std.mem.Allocator.Error!Expression {
    const kind: ExpressionKind = switch (expression.kind) {
        .integer_literal,
        .float_literal,
        .boolean_literal,
        .string_literal,
        .undefined,
        .null,
        .identifier,
        .path_expression,
        => expression.kind,
        .member => |member| .{ .member = .{
            .owner = try cloneExpressionPointer(allocator, member.owner),
            .name = member.name,
            .crossing = member.crossing,
        } },
        .call => |*call| kind: {
            const field = call.findField() orelse break :kind .{ .call = try cloneCall(allocator, call) };
            const access = field.kind.field_access;
            break :kind .{ .method_call = try cloneMethodCall(allocator, &.{
                .receiver = access.value,
                .name = access.field,
                .name_location = access.field_location,
                .crossing = access.crossing,
                .arguments = call.arguments,
            }) };
        },
        .method_call => |*call| .{ .method_call = try cloneMethodCall(allocator, call) },
        .negation => |operand| .{ .negation = try cloneExpressionPointer(allocator, operand) },
        .binary => |binary| .{ .binary = .{
            .operator = binary.operator,
            .operator_location = binary.operator_location,
            .left = try cloneExpressionPointer(allocator, binary.left),
            .right = try cloneExpressionPointer(allocator, binary.right),
        } },
        .unary => |unary| .{ .unary = .{
            .operator = unary.operator,
            .operand = try cloneExpressionPointer(allocator, unary.operand),
        } },
        .address_of => |operand| .{ .address_of = try cloneExpressionPointer(allocator, operand) },
        .array_type => |array_type| .{ .array_type = .{
            .length = try cloneOptionalExpressionPointer(allocator, array_type.length),
            .element = try cloneExpressionPointer(allocator, array_type.element),
        } },
        .composite_literal => |literal| .{ .composite_literal = .{
            .type = try cloneOptionalExpressionPointer(allocator, literal.type),
            .elements = try cloneArguments(allocator, literal.elements),
        } },
        .lambda => |nested| .{ .lambda = .{ .definition = nested.definition } },
        .inferred_type => |inferred| .{ .inferred_type = inferred },
        .case_literal => |literal| .{ .case_literal = .{
            .name = literal.name,
            .crossing = literal.crossing,
            .arguments = try cloneArguments(allocator, literal.arguments),
            .called = literal.called,
            .braced = literal.braced,
            .expected = literal.expected,
        } },
        .slice_type => |slice_type| .{ .slice_type = .{
            .constant = slice_type.constant,
            .element = try cloneExpressionPointer(allocator, slice_type.element),
        } },
        .index => |indexing| .{ .index = .{
            .value = try cloneExpressionPointer(allocator, indexing.value),
            .index = try cloneExpressionPointer(allocator, indexing.index),
        } },
        .slice => |slice| .{ .slice = .{
            .value = try cloneExpressionPointer(allocator, slice.value),
            .start = try cloneOptionalExpressionPointer(allocator, slice.start),
            .end = try cloneOptionalExpressionPointer(allocator, slice.end),
        } },
        .pointer_type => |pointer_type| .{ .pointer_type = .{
            .many = pointer_type.many,
            .constant = pointer_type.constant,
            .target = try cloneExpressionPointer(allocator, pointer_type.target),
        } },
        .optional_type => |optional_type| .{ .optional_type = .{
            .child = try cloneExpressionPointer(allocator, optional_type.child),
        } },
        .tuple_type => |tuple_type| .{ .tuple_type = .{
            .elements = try cloneExpressions(allocator, tuple_type.elements),
        } },
        .function_type => |function_type| .{ .function_type = .{
            .parameters = try cloneExpressions(allocator, function_type.parameters),
            .return_type = try cloneExpressionPointer(allocator, function_type.return_type),
        } },
        .field_access => |access| .{ .field_access = .{
            .value = try cloneExpressionPointer(allocator, access.value),
            .field = access.field,
            .field_location = access.field_location,
            .crossing = access.crossing,
        } },
        .dereference => |operand| .{ .dereference = try cloneExpressionPointer(allocator, operand) },
        .unwrap => |operand| .{ .unwrap = try cloneExpressionPointer(allocator, operand) },
        .@"try" => |operand| .{ .@"try" = try cloneExpressionPointer(allocator, operand) },
        .range => |range| .{ .range = try cloneRange(allocator, range) },
        .struct_type => |struct_type| kind: {
            const cloned = try allocator.create(StructType);
            cloned.* = .{ .@"inline" = struct_type.@"inline", .fields = struct_type.fields, .functions = struct_type.functions, .types = struct_type.types };
            break :kind .{ .struct_type = cloned };
        },
        .jump => |statement| .{ .jump = try cloneNestedStatement(allocator, statement) },
        .branching => |statement| .{ .branching = try cloneNestedStatement(allocator, statement) },
    };
    return .{ .kind = kind, .location = expression.location, .implicit = expression.implicit };
}

pub fn cloneField(allocator: std.mem.Allocator, field: Field) std.mem.Allocator.Error!Field {
    return .{
        .name = field.name,
        .type = try cloneExpression(allocator, field.type),
        .default = try cloneOptionalExpression(allocator, field.default),
        .location = field.location,
        .private = field.private,
    };
}

fn cloneCall(allocator: std.mem.Allocator, call: *const Call) std.mem.Allocator.Error!Call {
    return .{
        .callee = switch (call.callee) {
            .identifier, .path_expression => call.callee,
            .member => |member| .{ .member = .{
                .owner = try cloneExpressionPointer(allocator, member.owner),
                .name = member.name,
                .crossing = member.crossing,
            } },
        },
        .arguments = try cloneArguments(allocator, call.arguments),
        .braces = call.braces,
        .constructor = call.constructor,
    };
}

fn cloneMethodCall(allocator: std.mem.Allocator, call: *const MethodCall) std.mem.Allocator.Error!MethodCall {
    return .{
        .receiver = try cloneExpressionPointer(allocator, call.receiver),
        .name = call.name,
        .name_location = call.name_location,
        .crossing = call.crossing,
        .arguments = try cloneArguments(allocator, call.arguments),
    };
}

fn cloneFunctionSignature(
    allocator: std.mem.Allocator,
    signature: FunctionSignature,
) std.mem.Allocator.Error!FunctionSignature {
    const parameters = try allocator.alloc(TypedName, signature.parameters.len);
    for (signature.parameters, parameters) |parameter, *cloned| {
        cloned.* = .{
            .name = parameter.name,
            .type = try cloneExpression(allocator, parameter.type),
            .location = parameter.location,
            .kind = parameter.kind,
            .requirements = parameter.requirements,
            .resolved_requirements = parameter.resolved_requirements,
            .bound_type = parameter.bound_type,
            .declared_position = parameter.declared_position,
            .constraint = parameter.constraint,
            .constraint_arguments = parameter.constraint_arguments,
            .unknown_position = parameter.unknown_position,
        };
    }
    return .{
        .receiver = try cloneOptionalExpression(allocator, signature.receiver),
        .typeclass = try cloneOptionalExpression(allocator, signature.typeclass),
        .name = signature.name,
        .declared = signature.declared,
        .parameters = parameters,
        .return_type = try cloneExpression(allocator, signature.return_type),
        .self_parameter = signature.self_parameter,
        .typeclass_receiver = signature.typeclass_receiver,
        .@"inline" = signature.@"inline",
        .compile_time = signature.compile_time,
        .inferred_error_set = signature.inferred_error_set,
        .private = signature.private,
    };
}

fn cloneStatements(allocator: std.mem.Allocator, statements: []const Statement) std.mem.Allocator.Error![]Statement {
    const cloned = try allocator.alloc(Statement, statements.len);
    for (statements, cloned) |statement, *copy| copy.* = try cloneStatement(allocator, statement);
    return cloned;
}

fn cloneOptionalStatements(
    allocator: std.mem.Allocator,
    statements: ?[]const Statement,
) std.mem.Allocator.Error!?[]Statement {
    const present = statements orelse return null;
    return try cloneStatements(allocator, present);
}

pub fn cloneStatement(allocator: std.mem.Allocator, statement: Statement) std.mem.Allocator.Error!Statement {
    const kind: StatementKind = switch (statement.kind) {
        .noop => .noop,
        .@"return" => |value| .{ .@"return" = try cloneOptionalExpression(allocator, value) },
        .discard => |expression| .{ .discard = try cloneExpression(allocator, expression) },
        .call => |expression| .{ .call = try cloneExpression(allocator, expression) },
        .constant_declaration => |constant| .{ .constant_declaration = .{
            .name = constant.name,
            .type = try cloneOptionalExpression(allocator, constant.type),
            .value = try cloneExpression(allocator, constant.value),
            .context = constant.context,
        } },
        .tuple_declaration => |declaration| .{ .tuple_declaration = .{
            .names = try allocator.dupe(ElementName, declaration.names),
            .value = try cloneExpression(allocator, declaration.value),
            .variable = declaration.variable,
        } },
        .variable_declaration => |variable| .{ .variable_declaration = .{
            .name = variable.name,
            .type = try cloneOptionalExpression(allocator, variable.type),
            .value = try cloneExpression(allocator, variable.value),
        } },
        .assignment => |assignment| .{ .assignment = .{
            .target = try cloneExpression(allocator, assignment.target),
            .operator = assignment.operator,
            .value = try cloneExpression(allocator, assignment.value),
        } },
        .@"if" => |conditional| .{ .@"if" = .{
            .condition = try cloneExpression(allocator, conditional.condition),
            .names = try allocator.dupe(ElementName, conditional.names),
            .tuple = conditional.tuple,
            .body = try cloneStatements(allocator, conditional.body),
            .else_body = try cloneOptionalStatements(allocator, conditional.else_body),
        } },
        .@"while" => |loop| .{ .@"while" = .{
            .label = loop.label,
            .condition = try cloneExpression(allocator, loop.condition),
            .names = try allocator.dupe(ElementName, loop.names),
            .tuple = loop.tuple,
            .body = try cloneStatements(allocator, loop.body),
            .else_body = try cloneOptionalStatements(allocator, loop.else_body),
        } },
        .@"for" => |loop| .{ .@"for" = .{
            .label = loop.label,
            .compile_time = loop.compile_time,
            .names = try allocator.dupe(ElementName, loop.names),
            .tuple = loop.tuple,
            .sequence = switch (loop.sequence) {
                .value => |value| .{ .value = try cloneExpression(allocator, value) },
                .range => |range| .{ .range = .{
                    .start = try cloneExpression(allocator, range.start),
                    .end = try cloneOptionalExpression(allocator, range.end),
                } },
            },
            .body = try cloneStatements(allocator, loop.body),
            .else_body = try cloneOptionalStatements(allocator, loop.else_body),
        } },
        .match => |matching| .{ .match = .{
            .value = try cloneExpression(allocator, matching.value),
            .branches = try cloneBranches(allocator, matching.branches),
            .names = try allocator.dupe(ElementName, matching.names),
        } },
        .@"defer" => |deferred| .{ .@"defer" = try cloneDefer(allocator, deferred) },
        .@"break" => |jump| .{ .@"break" = .{ .label = jump.label } },
        .@"continue" => |jump| .{ .@"continue" = .{ .label = jump.label } },
        .@"unreachable" => .@"unreachable",
        .value => |expression| .{ .value = try cloneExpression(allocator, expression) },
        .replacement => |replacement| .{ .replacement = .{
            .target = try cloneExpression(allocator, replacement.target),
            .replacement = try cloneExpression(allocator, replacement.replacement),
        } },
        .function => |nested| .{ .function = .{ .definition = nested.definition } },
    };
    return .{ .kind = kind, .location = statement.location };
}

fn cloneNestedStatement(allocator: std.mem.Allocator, statement: *const Statement) std.mem.Allocator.Error!*Statement {
    const cloned = try allocator.create(Statement);
    cloned.* = try cloneStatement(allocator, statement.*);
    return cloned;
}

fn cloneDefer(allocator: std.mem.Allocator, deferred: Defer) std.mem.Allocator.Error!Defer {
    const inner = try allocator.create(Statement);
    inner.* = try cloneStatement(allocator, deferred.statement.*);
    return .{ .statement = inner, .on_error = deferred.on_error };
}

fn cloneRange(allocator: std.mem.Allocator, range: *const Range) std.mem.Allocator.Error!*Range {
    const cloned = try allocator.create(Range);
    cloned.* = .{
        .start = try cloneExpression(allocator, range.start),
        .end = try cloneOptionalExpression(allocator, range.end),
    };
    return cloned;
}

fn cloneBranches(allocator: std.mem.Allocator, branches: []const Branch) std.mem.Allocator.Error![]Branch {
    const cloned = try allocator.alloc(Branch, branches.len);
    for (branches, cloned) |branch, *copy| {
        const cases = try allocator.alloc(BranchCase, branch.cases.len);
        for (branch.cases, cases) |case, *case_copy| {
            case_copy.* = .{
                .pattern = try cloneExpression(allocator, case.pattern),
                .end = try cloneOptionalExpression(allocator, case.end),
                .range = case.range,
            };
        }
        copy.* = .{
            .cases = cases,
            .naming = branch.naming,
            .tuple = branch.tuple,
            .first_name = branch.first_name,
            .name_count = branch.name_count,
            .body = try cloneStatements(allocator, branch.body),
            .location = branch.location,
        };
    }
    return cloned;
}

fn cloneOptionalExpression(allocator: std.mem.Allocator, expression: ?Expression) std.mem.Allocator.Error!?Expression {
    const present = expression orelse return null;
    return try cloneExpression(allocator, present);
}

fn cloneExpressionPointer(allocator: std.mem.Allocator, expression: *const Expression) std.mem.Allocator.Error!*Expression {
    const cloned = try allocator.create(Expression);
    cloned.* = try cloneExpression(allocator, expression.*);
    return cloned;
}

fn cloneOptionalExpressionPointer(
    allocator: std.mem.Allocator,
    expression: ?*const Expression,
) std.mem.Allocator.Error!?*Expression {
    const present = expression orelse return null;
    return try cloneExpressionPointer(allocator, present);
}

fn cloneExpressions(allocator: std.mem.Allocator, expressions: []const Expression) std.mem.Allocator.Error![]Expression {
    const cloned = try allocator.alloc(Expression, expressions.len);
    for (expressions, cloned) |expression, *copy| copy.* = try cloneExpression(allocator, expression);
    return cloned;
}

fn cloneArguments(allocator: std.mem.Allocator, arguments: []const Argument) std.mem.Allocator.Error![]Argument {
    const cloned = try allocator.alloc(Argument, arguments.len);
    for (arguments, cloned) |argument, *copy| {
        copy.* = .{
            .name = argument.name,
            .value = try cloneExpression(allocator, argument.value),
            .location = argument.location,
            .crossing = argument.crossing,
        };
    }
    return cloned;
}

test "renderTypeName: writes every slice and many as a form of pointer" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    const bytes: types.Slice = .{ .element = .{ .number = .u8 }, .constant = false };
    const read_only: types.Slice = .{ .element = .{ .number = .u8 }, .constant = true };
    const to_slice: types.Pointer = .{ .target = .{ .slice = &bytes }, .many = false, .constant = false };
    const read_only_to_slice: types.Pointer = .{ .target = .{ .slice = &read_only }, .many = false, .constant = true };
    const many: types.Pointer = .{ .target = .{ .number = .u8 }, .many = true, .constant = true };
    const lines: types.Slice = .{ .element = .{ .slice = &read_only }, .constant = true };

    try std.testing.expectEqualStrings("*[]u8", try renderTypeName(allocator, &.{}, .{ .slice = &bytes }));
    try std.testing.expectEqualStrings("const(*[]u8)", try renderTypeName(allocator, &.{}, .{ .slice = &read_only }));
    try std.testing.expectEqualStrings("**[]u8", try renderTypeName(allocator, &.{}, .{ .pointer = &to_slice }));
    try std.testing.expectEqualStrings("const(*const(*[]u8))", try renderTypeName(allocator, &.{}, .{ .pointer = &read_only_to_slice }));
    try std.testing.expectEqualStrings("const(*[many]u8)", try renderTypeName(allocator, &.{}, .{ .pointer = &many }));
    try std.testing.expectEqualStrings("const(*[]const(*[]u8))", try renderTypeName(allocator, &.{}, .{ .slice = &lines }));
}

test "extractBlocks: finds the body and the else block of a loop" {
    const location: token.Location = .{ .row = 1, .column = 1 };
    var body = [_]Statement{.{ .kind = .noop, .location = location }};
    var else_body = [_]Statement{ .{ .kind = .noop, .location = location }, .{ .kind = .noop, .location = location } };
    const loop: Statement = .{
        .kind = .{ .@"while" = .{
            .condition = .{ .kind = .{ .boolean_literal = true }, .location = location },
            .body = &body,
            .else_body = &else_body,
        } },
        .location = location,
    };

    const blocks = extractBlocks(loop);
    try std.testing.expectEqual(@as([]const Statement, &body), blocks[0]);
    try std.testing.expectEqual(@as([]const Statement, &else_body), blocks[1]);
}

test "extractBlocks: finds an empty else block for an if without one" {
    const location: token.Location = .{ .row = 1, .column = 1 };
    var body = [_]Statement{.{ .kind = .noop, .location = location }};
    const conditional: Statement = .{
        .kind = .{ .@"if" = .{
            .condition = .{ .kind = .{ .boolean_literal = true }, .location = location },
            .body = &body,
        } },
        .location = location,
    };

    const blocks = extractBlocks(conditional);
    try std.testing.expectEqual(@as([]const Statement, &body), blocks[0]);
    try std.testing.expectEqual(0, blocks[1].len);
}

test "iterateBlocks: walks the body of every branch of a match" {
    const location: token.Location = .{ .row = 1, .column = 1 };
    var one = [_]Statement{.{ .kind = .noop, .location = location }};
    var two = [_]Statement{.{ .kind = .noop, .location = location }};
    var branches = [_]Branch{
        .{ .cases = &.{}, .body = &one, .location = location },
        .{ .cases = &.{}, .body = &two, .location = location },
    };
    const matching: Statement = .{
        .kind = .{ .match = .{
            .value = .{ .kind = .{ .identifier = .{ .name = "value" } }, .location = location },
            .branches = &branches,
            .names = &.{},
        } },
        .location = location,
    };

    var blocks = iterateBlocks(matching);
    try std.testing.expectEqual(@as([]const Statement, &one), blocks.next().?);
    try std.testing.expectEqual(@as([]const Statement, &two), blocks.next().?);
    try std.testing.expectEqual(null, blocks.next());
}

test "findBranching: finds the if that gives the value of a declaration" {
    const location: token.Location = .{ .row = 1, .column = 1 };
    var one = [_]Statement{.{ .kind = .noop, .location = location }};
    var two = [_]Statement{.{ .kind = .noop, .location = location }};
    var conditional: Statement = .{
        .kind = .{ .@"if" = .{
            .condition = .{ .kind = .{ .identifier = .{ .name = "ready" } }, .location = location },
            .body = &one,
            .else_body = &two,
        } },
        .location = location,
    };
    const declaration: Statement = .{
        .kind = .{ .constant_declaration = .{
            .name = "value",
            .value = .{ .kind = .{ .branching = &conditional }, .location = location },
        } },
        .location = location,
    };

    try std.testing.expectEqual(&conditional, findBranching(&declaration).?);
}

test "extractElementType: finds the element of the array a pointer points to" {
    const location: token.Location = .{ .row = 1, .column = 1 };
    const array: types.Array = .{ .length = 3, .element = .boolean };
    const pointer: types.Pointer = .{ .target = .{ .array = &array }, .many = false, .constant = true };
    const sequence: Sequence = .{ .value = .{
        .kind = .{ .identifier = .{ .name = "data" } },
        .type = .{ .pointer = &pointer },
        .location = location,
    } };

    try std.testing.expectEqual(types.Type.boolean, extractElementType(sequence));
}

test "extractElementType: finds usize elements in a range" {
    const location: token.Location = .{ .row = 1, .column = 1 };
    const sequence: Sequence = .{ .range = .{
        .start = .{ .kind = .{ .integer_literal = .{ .text = "0", .suffix = null } }, .location = location },
    } };

    try std.testing.expectEqual(types.Type{ .number = .usize }, extractElementType(sequence));
}

test "findNameBranch: finds the branch that gives each name when a branch takes a tuple apart" {
    const location: token.Location = .{ .row = 1, .column = 1 };
    var names = [_]ElementName{
        .{ .name = "_", .location = location },
        .{ .name = "key", .location = location },
        .{ .name = "value", .location = location },
        .{ .name = "rest", .location = location },
    };
    var branches = [_]Branch{
        .{ .cases = &.{}, .body = &.{}, .location = location },
        .{ .cases = &.{}, .tuple = true, .first_name = 1, .name_count = 2, .body = &.{}, .location = location },
        .{ .cases = &.{}, .first_name = 3, .body = &.{}, .location = location },
    };
    const matching: Match = .{
        .value = .{ .kind = .{ .identifier = .{ .name = "value" } }, .location = location },
        .branches = &branches,
        .names = &names,
    };

    try std.testing.expectEqual(0, findNameBranch(matching, 0));
    try std.testing.expectEqual(1, findNameBranch(matching, 1));
    try std.testing.expectEqual(1, findNameBranch(matching, 2));
    try std.testing.expectEqual(2, findNameBranch(matching, 3));
}

test "findConstantRoot: finds the constant that stores a field or an element" {
    const constant: Resolution.Constant = .{ .module = 0, .declaration = 1 };
    const location: token.Location = .{ .row = 1, .column = 1 };
    const field: types.Field = .{ .name = "elements", .type = .boolean, .location = location };
    const data_type: types.Type = .{ .@"struct" = .{ .module = 0, .name = "Data", .fields = &.{field} } };
    const tuple: types.Tuple = .{ .elements = &.{ data_type, data_type } };
    var data: Expression = .{
        .kind = .{ .identifier = .{ .name = "data", .resolution = .{ .constant = constant } } },
        .type = .{ .tuple = &tuple },
        .location = location,
    };
    var position: Expression = .{ .kind = .{ .boolean_literal = true }, .type = .boolean, .location = location };
    var element: Expression = .{
        .kind = .{ .index = .{ .value = &data, .index = &position } },
        .type = data_type,
        .location = location,
    };
    const access: Expression = .{
        .kind = .{ .field_access = .{ .value = &element, .field = "elements", .field_location = location } },
        .type = .boolean,
        .location = location,
    };

    try std.testing.expectEqual(constant, findConstantRoot(access).?);
}

test "findConstantRoot: finds nothing behind a pointer or a slice" {
    const constant: Resolution.Constant = .{ .module = 0, .declaration = 1 };
    const location: token.Location = .{ .row = 1, .column = 1 };
    const pointer: types.Pointer = .{ .target = .boolean, .many = true, .constant = true };
    const slice: types.Slice = .{ .element = .boolean, .constant = true };
    var through_pointer: Expression = .{
        .kind = .{ .identifier = .{ .name = "data", .resolution = .{ .constant = constant } } },
        .type = .{ .pointer = &pointer },
        .location = location,
    };
    var through_slice: Expression = .{
        .kind = .{ .identifier = .{ .name = "data", .resolution = .{ .constant = constant } } },
        .type = .{ .slice = &slice },
        .location = location,
    };
    var position: Expression = .{ .kind = .{ .boolean_literal = true }, .type = .boolean, .location = location };
    const access: Expression = .{
        .kind = .{ .field_access = .{ .value = &through_pointer, .field = "value", .field_location = location } },
        .type = .boolean,
        .location = location,
    };
    const element: Expression = .{
        .kind = .{ .index = .{ .value = &through_slice, .index = &position } },
        .type = .boolean,
        .location = location,
    };

    try std.testing.expectEqual(null, findConstantRoot(access));
    try std.testing.expectEqual(null, findConstantRoot(element));
}
