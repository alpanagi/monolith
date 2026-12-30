## Identifiers

### 04/02 Case sensitivity

`Token` and `token` are distinct identifiers.

### 04/04 Reserved words

The `parser` module can declare `fn match(pattern: const(*[]u8)) -> bool`. Call it as `parser::match(pattern)`.

### 04/05 Path prefixes

- In `fn load(module: Module)`, `module.field` reads a field of the parameter.
- In `fn attach(parent: *Node)`, `parent.field` reads a field of the node.
- If the current module declares `struct parent`, `module::parent::value()` calls the struct's function. `parent::value()` calls the parent module's function.
- In `parent::parent::square`, each `parent::` moves up one level in the module tree.

### Naming conventions

- `Token` names a type, `ArrayList(u8)` applies a type constructor and `Token::Number` names a case.
- `Mode::Read`, `filesystem::Error::NotFound` and `File::Kind::SymbolicLink` capitalize each word in the case name.
- In `case Number { digits }`, `Number` names the case and the pattern binds `digits`.

## Built-In Types

### 05/06–09 Array types

- `[4]i32` holds four signed 32-bit integers.
- In `const primes: [_]i32 = { 2, 3, 5 }`, the compiler infers a length of three. It cannot infer the length from `undefined`.
- `[3][4]f32` holds three arrays of four floats each. In `[_][2]i32` the compiler infers the number of pairs.

### 05/10–13 Pointer types

| Type | Meaning | Length |
|---|---|---|
| `*bool` | A pointer to one boolean | No length field |
| `*[4]bool` | A pointer to an array of four booleans | Known at compile time |
| `*[many]bool` | A pointer to a sequence of booleans | Not carried |
| `*[]bool` | A slice of booleans | Carried at run time |

`*[]i32` is a slice of integers. `**[]i32` points to the slice itself.

Write `*[]u8` for a byte slice and `*[many]u8` for a pointer to bytes without a length. Neither `[]u8` nor `[many]u8` is a type on its own.

### 05/14 Pointers to unknown types

`*void` corresponds to C's `void *`. A sequence of such pointers has pointer type `*[many]*void`.

### 05/16 Read-only pointers

- The four read-only forms include `const(*bool)`, `const(*[4]u8)`, `const(*[]u8)` and `const(*[many]i32)`.
- `*const(*u8)` points to a read-only pointer. In `const(**u8)` the outer pointer is read-only.
- `var limit: const(u32)`, `const(Record)`, `const(T)` for a type parameter `T` and `const(const(*u8))` are invalid. Write `?const(*u8)` for an optional read-only pointer. The compiler rejects `const(?*u8)`.
- In `fn Bytes -> type = const(*[]u8)`, the qualifier applies to the slice. In `ArrayList(u8)`, the capitalized name calls a function that returns a type.

### 05/17 Optional types

`?i32` holds an integer or `null`. `?*i32` holds a pointer to an `i32` or `null`.

### 05/18–21 Tuple types

- `[i32, bool]` is a pair. `[i32]` and `[i32,]` are the same one-element tuple type. `[]` is the empty tuple type.
- `[2]i32` is an array of two integers. `[i32, i32]` is a tuple of two integers.

## Structs

### 06/01–07 Declarations

```mn
struct Point
    x: i32
    y: i32


struct Distance
    x: i32
    y: i32


struct Marker
```

`Point` and `Distance` have identical fields but are distinct types. `const marker: Marker = {}` creates a value without fields.

### 06/08–09 Nested types

```mn
const ByteDirectory = Directory(u8)
const WordDirectory = Directory(u16)


fn Directory(type T) -> type
    return struct
        first: Entry

        struct Entry
            value: T
            next: ?*Self = null
```

Inside `Entry`, `Self` names `Entry`. `ByteDirectory::Entry` and `WordDirectory::Entry` are distinct types. Their `value` fields have types `u8` and `u16`, respectively.

### 06/10–14 Fields

```mn
struct Node
    value: u32
    next: ?*Self = null
```

In `const node: Node = { value = 7 }`, `node.next` defaults to `null`. Copying `node` copies the pointer when present. Both copies then point to the same next node.

A field of type `?Self` would contain the node by value. The optional alone cannot break the cycle.

### 06/12 Private field access in the same module

```mn
struct Counter
    private count: usize

    fn increment(self: *Self)
        self.count += 1


fn read(counter: Counter) -> usize
    return counter.private.count
```

### 06/15–18 Inline structs

```mn
fn Wrap(type T) -> type
    return inline struct
        value: T
```

Both calls to `Wrap(u8)` give the same type.

```mn
const first: Wrap(u8) = { value = 1 }
const second: Wrap(u8) = first
```

`second.value` is a `u8`. Assigning `second` directly to a `u8` is invalid.

The standard library defines a conversion from `const(*[]u8)` to `filesystem::Path` through `mn::convert::To`.

An inline struct with the field `next: ?*Self` is invalid. Use an ordinary struct for the linked nodes above.

### 06/19–22 External structs

```mn
external struct Window
    title: Title
    width: u32
    height: u32


inline struct Title
    private bytes: const(*[]u8)
```

`Window.title` has the layout of `const(*[]u8)`. The pointer comes first, followed by the `usize` length. The same layout applies to the parameter of `external fn set_title(title: Title)`.

A field of type `?const(*[]u8)` is invalid because optional slices have no defined external layout.

### 06/23–26 Methods

```mn
struct Counter
    count: u32 = 0

    fn increment(self: *Self)
        self.count += 1


    fn read(self: Self) -> u32 = self.count


fn main
    var counter: Counter = {}
    counter.increment()
    const pointer = &counter
    const count = pointer.read()
    _ = count
```

`counter.increment()` passes `&counter`. `pointer.read()` passes a copy of the counter and returns `1`. Writing the first parameter as `self: Counter` would make `read` callable as `Counter::read(counter)` but unavailable as a method.

### 06/27–28 Calling functions through a type

`const list: ArrayList(u8) = ::init()` calls `ArrayList(u8)::init()`.

## Enums

### 07/01–05 Declarations

```mn
enum Token
    End
    Empty: []
    Number: i64
    Pair: [i32, i32]

    fn number(value: i64) -> Self = ::Number { value }
```

### 07/06–07 Case literals

`Token::End` carries no value. `Token::Empty {}` carries the empty tuple.

| Declaration | Valid | Invalid |
| --- | --- | --- |
| `End` | `Token::End` | `Token::End {}` |
| `Empty: []` | `Token::Empty {}` | `Token::Empty` |
| `Number: i64` | `Token::Number { 42 }` | `Token::Number(42)` |
| `Pair: [i32, i32]` | `Token::Pair { 1, 2 }` | `Token::Pair { { 1, 2 } }` |

In `const token: Token = ::Number { 42 }`, the annotation supplies `Token`. Writing `::number(42)` calls the function that constructs the same value.

For a case `At: Point` carrying a struct, `::At { { x = 1, y = 2 } }` passes the entire struct as one value.

## Literals

### 08/01–04 Numeric literals

- `5u8` and `5.3f16` specify their types. In `const count: u8 = 5`, the annotation supplies the type.
- `1_000_u16` and `1.2_5e1_0_f64` use separators. `1__0`, `1_` and `1.0_e2` are invalid.
- `012` is invalid. `0x0F` and `1e03` allow leading zeros.

### 08/05–06 Integer literals

- `10`, `0xA`, `0o12` and `0b1010` represent the same integer.
- `-128i8` fits in `i8`. `128i8` and `-129i8` are out of range.

### 08/07–10 Floating-point literals

- `-12.3`, `5e-3`, `2.5E+3` and `5f32` are floating-point literals. `0b1f32` is invalid.
- For `f16`, `65505.0` rounds to `65504.0`. The compiler rejects `65520.0` because it rounds to infinity.

### 08/11–14 Character and string literals

- `const letter: u8 = 'a'` gives `letter` the value `97`.
- `"\u{41}\tB"` contains `A`, a tab and `B`. `'\u{41}'` is invalid in a character literal.

### 08/15–17 Braced literals

`const point: Point = { x = 1, y = 2 }` gets its struct type from the annotation.

### 08/18–19 Array literals

- `[3]i32 { 1, 2, 3 }` and `[_]i32 { 1, 2, 3 }` both have type `[3]i32`.
- In `const primes: [3]u8 = { 2, 3, 5 }`, the annotation supplies the array type.

### 08/20–21 Slice literals

- `const primes: const(*[]i32) = { 2, 3, 5 }` gives a read-only slice of three integers.
- `const items: *[]i32 = {}` gives an empty writable slice.

### 08/22–23 Tuple literals

- `[i32, bool] { 1, true }` specifies the tuple type. In `const pair: [u8, bool] = { 1, true }`, the annotation supplies it.
- `const pair = { 1u8, true }` gives `pair` type `[u8, bool]`. In `const pair = { 1, true }`, the first element has no type.
- `const empty = {}` gives `empty` the empty tuple type `[]`.

### 08/24–26 Struct literals

Here `Point` has fields `x` and `y`. The local names `x` and `y` have the corresponding field types.

| Literal | Meaning |
| --- | --- |
| `Point { x, y }` | `Point { x = x, y = y }` |
| `Point { y = 0, x }` | `Point { y = 0, x = x }` |
| `Point { x, x = 1 }` | The field `x` is given twice. |
| `Point { 1, 2 }` | Both field names are missing. |
| `Point { point.x, y }` | `point.x` requires an explicit field name. |
| `Point { z }` | For a local `z`, the compiler reports that `Point` has no field `z`. |

### 08/27–28 Undefined

`var count: u32 = undefined` leaves `count` uninitialized. Assigning `count = 0` makes it safe to read.

## Variables and Constants

### 09/04 Writable pointer in a constant

```mn
var count = 1u8
const pointer = &count
pointer.* = 2
```

### 09/05 Shadowing

```mn
const count = 1u8
const count = count + 1
```

### 09/08 Tuple destructuring

```mn
const point = { 2u8, 3u8 }
const { x, y } = point
var { next_x, next_y } = point
```

### 09/12 Pointer to a tuple element

```mn
var pair = { 1u8, true }
const { *count, _ } = pair
count.* += 1
```

## Expressions

### 10/09–11 Pointer conversions

- `*u8`, `*[4]u8`, `*[]u8` and `*[many]u8` convert to their respective read-only forms.
- A `*[4]u8` converts to a `*[]u8` of length four. A `const(*[4]u8)` converts to a `const(*[]u8)` of the same length.
- A `*[many]u8` converts to `*void`. For a writable byte slice, pass `slice.pointer` where `*void` is expected.

### 10/12–13 Optional conversions

- `?*u8` converts to `?const(*u8)`, `?*[many]u8` to `?const(*[many]u8)`, `?*[4]u8` to `?const(*[4]u8)` and `?*[]u8` to `?const(*[]u8)`.
- Neither `?u8` to `?u32` nor `?*[4]u8` to `?*[]u8` is an implicit conversion.
- The compiler rejects implicit conversions from `??*u8` to `??const(*u8)`, `E!*u8` to `E!const(*u8)` and `?[*u8, u8]` to `?[const(*u8), u8]`.

### 10/14–18 Number conversions

Valid

```mn
import mn

const small = 5u8
const wide = mn::convert(u16, small)
```

Invalid

```mn
const small = 5u8
const wide: u16 = small
```

- `mn::convert(u8, count)` converts the value of `count` to `u8` if it fits.
- `mn::truncate(i8, -1i32)` gives `-1`. `mn::truncate(u8, 300u32)` gives `44`.

### 10/19–22 Pointer casts

- `mn::cast(const(*Header), buffer.pointer)` treats the address as a read-only pointer to a header.
- For `items` of type `const(*[]Card)`, `mn::cast(*[many]u8, items.pointer)` removes the qualifier. Writing to a string literal through a cast is illegal behavior.
- `mn::align(next, mn::alignment(Card))` aligns the pointer for a `Card`.

### 10/28 Wrapping arithmetic

Expression

```mn
mn::math::add_wrapping(255u8, 1)
```

Result

```mn
0u8
```

### 10/46–49 Field access

- `point.x` reads the field directly. For `pointer = &point`, `pointer.x` reads the same field.
- For `const primes: [_]i32 = { 2, 3, 5 }`, `primes.length` is three.
- For `bytes` of type `const(*[]u8)`, `bytes.pointer` has type `const(*[many]u8)`.

### 10/50–55 Indexing

- For `value` of type `[3]u8`, the compiler rejects `value[index]` in `for index in 0..5`. The same range check does not apply to `value[index + 1]`.
- If `T` is `[i32, bool]`, `T[0]` gives the type `i32`.
- `[i32,][0]` and `([i32])[0]` both give the type `i32`. The compiler reads `[i32][0]` as an array type and rejects it.
- `[i32]{ 42 }[0]` indexes the tuple value and gives `42`.

### 10/56–61 Slicing

`a[..]` takes the entire array or slice. Slicing a constant array, a read-only slice or a read-only pointer gives a read-only slice.

### 10/69 Optional construction

```mn
const count: ?u8 = some(5)
const absent: ??u8 = null
const present: ??u8 = some(null)
```

### 10/73–78 Type inference

- In `const mode: Mode = ::Write`, the annotation supplies `Mode`. In `mode == ::Write`, the other operand supplies it.
- `const mode = ::Read` leaves the enum unknown. `return ::OutOfMemory` cannot name an error.
- In `const mode: ?Mode = some(::Write)`, the compiler looks up `Write` in `Mode`.
- In `const deck: Deck = try ::load("cards")`, the annotation selects `Deck::load`.
- If `Deck::find` returns `Failure!?Deck`, then `const deck: ?Deck = try ::find()` propagates any error and leaves `deck` with type `?Deck`.
- `const deck: Deck = ::load("cards") catch {}` selects `Deck::load`. The fallback is a `Deck` literal.
- `const deck: Deck = ::first() orelse {}` selects `Deck::first`.
- For `fn make(type T) -> T`, `const size: u8 = make(_)` infers `u8` for `T`.
- In `const text: *[]u8 = try path.to(_)`, the compiler infers `*[]u8` for the type argument. In `const text = try path.to(_)`, the type argument is unknown.

### 10/77 Using the surrounding type

```mn
fn Slot(type T) -> type
    return struct
        value: ?T

        fn empty -> Self = { value = null }

const slot: Slot(u8) = ::empty()
```

The following call is invalid because `empty` takes no arguments from which to infer `T`.

```mn
const slot: Slot(u8) = Slot(_)::empty()
```

## Statements

### 11/10 Handling a failed call

```mn
flush() catch return
```

### 11/42 Destructuring an optional tuple

```mn
if found as { name, score }
    show(name, score)
```

### 11/50 Expanding a range at compile time

```mn
fn clear(values: *[u8, u32])
    comptime for index in 0..2
        values.*[index] = 0
```

After expansion

```mn
fn clear(values: *[u8, u32])
    values.*[0] = 0
    values.*[1] = 0
```

### 11/57 Destructuring a cursor element

```mn
for { name, score } in scores
    show(name, score)
```

### 11/70 Propagating errors from a match

```mn
const port = try match read_port()
    case (Missing) 8080u16
    else (_ as rest) rest
```

### 11/71 Matching an enum case with a tuple

```mn
case Point { x, y }
    draw(x, y)
```

### 11/77 Destructuring in a match

```mn
case [K, V] as { key, value }
    store(key, value)
```

## Functions

### 12/01 Function declarations

```mn
fn equal(a: u8, b: u8) -> bool = a == b
```

```mn
fn zero -> u8 = 0
```

### 12/03 Function bodies

```mn
fn add(a: u8, b: u8) -> u8 = a + b
```

```mn
fn add(a: u8, b: u8) -> u8
    return a + b
```

### 12/08 Supplying every argument

Valid

```mn
try stdout.println("Ready", {})
try stdout.println("Count: {}", { 3u8 })
```

Invalid

```mn
try stdout.println("Ready")
```

### 12/10 Type and value arguments

```mn
fn Buffer(type T, comptime capacity: usize) -> type
    return struct
        items: [capacity]T

        fn make(items: [capacity]T) -> Self = { items }

const bytes: [2]u8 = { 5, 8 }
```

Valid

```mn
_ = Buffer(_, 2)::make(bytes)
```

Invalid

```mn
_ = Buffer(u8, _)::make(bytes)
```

### 12/11 Function types

```mn
const Compare = fn(i32, i32) -> bool
const Read = fn -> u8
const Notify = fn
```

### 12/13 Function pointers

```mn
fn add(a: u8, b: u8) -> u8 = a + b

const pointer: *fn(u8, u8) -> u8 = &add
```

### 12/24 Compile-time functions

```mn
comptime fn square(value: u32) -> u32 = value * value

fn add_offset(value: u32) -> u32 = value + square(4)
```

### 12/29 Access to enclosing parameters

Valid

```mn
fn scale(comptime factor: u8, value: u8) -> u8
    fn multiply(x: u8) -> u8 = x * factor
    return multiply(value)
```

Invalid

```mn
fn scale(factor: u8, value: u8) -> u8
    fn multiply(x: u8) -> u8 = x * factor
    return multiply(value)
```

### 12/34 Lambdas

```mn
const decrement: *fn(u8) -> u8 = fn(x) = x - 1
```

## Errors

### 13/01 Error sets

```mn
error ParseError
    Missing
    InvalidDigit: u8

error Never
```

### 13/04 Error cases

```mn
const missing = ParseError::Missing
const unexpected = ParseError::InvalidDigit { 'x' }
```

### 13/05 Combining error sets

```mn
error FileError
    Missing

const file_error: ParseError || FileError = FileError::Missing
const field_error: ParseError || FileError = ParseError::Missing
```

### 13/08 Converting values and errors to results

```mn
const port: ParseError!u16 = 8080
const failure: ParseError!u16 = ParseError::Missing
```

### 13/11 Propagating an error

```mn
const port = try read_port()
```

### 13/12 Fallback value and early return

```mn
const port = read_port() catch 8080
```

```mn
fn is_default_port -> bool
    const port = read_port() catch return false
    return port == 8080
```

If `read_port()` fails, `is_default_port()` returns `false` before comparing the port.

### 13/16 Inferring the remaining errors

```mn
error ParseError
    Missing
    InvalidDigit: u8

fn port_or_default(port: ParseError!u16) -> !u16
    match port
        case (Missing) return 8080
        else (_ as rest) return rest
```

The function handles `Missing` and propagates `InvalidDigit`.

### 13/20 Function pointers and inferred error sets

```mn
error ParseError
    Missing

fn read_port -> !u16 = ParseError::Missing

const read: *fn -> ParseError!u16 = &read_port
```

## Modules

### 14/01 Module paths

File

```text
shapes/round/circle.mn
```

Module

```mn
shapes::round::circle
```

### 14/02 Directory modules

File

```text
shapes/module.mn
```

Module

```mn
shapes
```

### 14/03 File and directory names

Valid

```text
shapes/
└── circle/
    ├── module.mn
    └── area.mn
```

Invalid

```text
shapes/
├── circle.mn
└── circle/
    └── area.mn
```

### 14/04 Conflicting paths

Files

```text
shapes/
├── module.mn
└── circle.mn
```

Invalid · shapes/module.mn

```mn
fn circle() = noop
```

Conflicting path

```mn
shapes::circle
```

### 14/12 Importing a reserved name

Valid

```mn
import mn::comptime as checks
```

Invalid

```mn
import mn::comptime
```

### 14/13 Paths to another module

Both versions of `shapes/grid.mn` call `side` from `shapes/square.mn`.

Imported path

```mn
import shapes::square

fn width -> usize = square::side()
```

Relative path

```mn
fn width -> usize = parent::square::side()
```

### 14/14 An alias in a grouped import

```mn
import mn::text::{ Parser as TextParser, IntegerOptions }
```

### 14/15 `self` in a grouped import

Grouped

```mn
import mn::text::{ self, Parser }
```

Equivalent

```mn
import mn::text
import mn::text::Parser
```

### 14/16 Range values

Inferred type

```mn
const span = 0..4
```

Explicit type

```mn
import mn::range::Range

const span: Range = 0..4
```

### 14/17 A function named with a reserved word

```mn
fn match(value: u8) -> bool = value == 0

fn main = _ = module::match(0)
```

### 14/18 Climbing two levels

From shapes/round/circle.mn

```mn
import parent::parent::square
```

Equivalent

```mn
import shapes::square
```

### 14/19 Importing the parent with `self`

Valid · shapes/circle.mn imports `shapes`

```mn
import parent::{ self }
```

Invalid · circle.mn would import the program root

```mn
import parent::{ self }
```

### 14/22 Public imports

shapes/geometry.mn

```mn
struct Point
    x: u8
```

shapes/module.mn

```mn
public import module::geometry::Point
```

main.mn

```mn
import shapes::Point

const origin = Point { x = 0 }
```

### 14/23 A public type inside a private struct

stats.mn

```mn
private struct Counter
    struct Options
```

Valid

```mn
import stats::private::Counter::Options
```

Invalid

```mn
public import stats::private::Counter::Options
```

### 14/24 Conflicting public paths

Existing path

```text
drawing/color.mn → drawing::color
```

Invalid · drawing/module.mn

```mn
public import terminal::color
```

## Privacy

### 15/04 Two private names in one path

things.mn

```mn
private struct Hidden

    private fn make -> Self = {}
```

Valid

```mn
_ = things::private::Hidden::private::make()
```

Invalid

```mn
_ = things::private::Hidden::make()
```

### 15/06 Grouped private imports

stats.mn

```mn
private fn low -> u8 = 1
private fn high -> u8 = 2
```

main.mn

```mn
import stats::private::{ low, high }

const total = low() + high()
```

### 15/07 Private fields with defaults

stats.mn

```mn
struct Counter
    private count: u8 = 0
```

Valid

```mn
import stats::Counter

const zero: Counter = { private.count = 0 }
const count = 3u8
const counter: Counter = { private.count }
```

Invalid

```mn
import stats::Counter

const counter: Counter = {}
```

Outside the declaring struct, `private.count` stands for `private.count = count`.

## Typeclasses

### 16/01 A typeclass and an instance

```mn
typeclass Empty(type T)
    fn is_empty(value: T) -> bool

instance Empty(const(*[]u8))
    fn is_empty(text: const(*[]u8)) -> bool = text.length == 0
```

### 16/04 Default implementation

```mn
typeclass Equal(type T)
    fn equal(a: T, b: T) -> bool
    fn different(a: T, b: T) -> bool = !a.equal(b)

instance Equal(u8)
    fn equal(a: u8, b: u8) -> bool = a == b
```

### 16/08 Type and compile-time parameters

```mn
typeclass Length(type T)
    fn length(items: T) -> usize

instance(type A, comptime N: usize) Length([N]A)
    fn length(_: [N]A) -> usize
        return N

const bytes = [3]u8 { 1, 2, 3 }
const flags = [2]bool { true, false }
```

Results

```text
bytes.length() = 3
flags.length() = 2
```

### 16/10 Combined constraints

```mn
import mn::compare::Order
import mn::hash::Hash

typeclass Key(type T: Hash and Order)

instance Key(u8)
```

### 16/11 Naming the constrained type

```mn
type T: Hash
type T: To(T, Path)
type T: To(Path, T)
```

### 16/12 A constraint using a later parameter

```mn
import mn::iterator::Iterator

fn(type I: Iterator(I, E), type E) first(items: *I) -> ?E
    return items.next()
```

### 16/14 Values with a Hash instance

```mn
import mn::hash::Hash

fn hash_of(value: Hash) -> u64 = value.hash()

const number_hash = hash_of(12u8)
const text_hash = hash_of("hello")
```

### 16/15 Converting a value to `T`

```mn
import mn::convert::To

fn convert(type T, value: To(_, T)) -> !T
    return value.to(T)
```

### 16/21 Pointer and value receivers

```mn
typeclass Depth(type T)
    fn depth(value: T) -> u8

instance Depth(u8)
    fn depth(_: u8) -> u8 = 0

instance Depth(const(*u8))
    fn depth(_: const(*u8)) -> u8 = 1

const number = 3u8
const pointer = &number
const result = pointer.depth()
```

Result

```text
result = 1
```

### 16/23 Choosing between methods

```mn
typeclass Bits(type T)
    fn size(value: T) -> usize

typeclass Bytes(type T)
    fn size(value: T) -> usize

instance Bits(u16)
    fn size(_: u16) -> usize = 16

instance Bytes(u16)
    fn size(_: u16) -> usize = 2
```

Valid

```mn
const bits = Bits::size(1u16)
const bytes = Bytes::size(1u16)
```

Invalid

```mn
const size = 1u16.size()
```

### 16/27 A more specific instance

```mn
typeclass Label(type T)
    fn label(value: T) -> const(*[]u8)

instance(type T) Label(*[]T)
    fn label(_: *[]T) -> const(*[]u8) = "slice"

instance Label(*[]u8)
    fn label(_: *[]u8) -> const(*[]u8) = "bytes"
```

Selected implementations

```text
*[]u8  → "bytes"
*[]u16 → "slice"
```

### 16/30 Inferring a type constructor and its argument

```mn
typeclass Extract(type F(type), type T)
    fn get(item: F(T)) -> T

fn Box(type T) -> type
    return struct
        value: T

instance Extract(Box, u16)
    fn get(item: Box(u16)) -> u16 = item.value

const item = Box(u16) { value = 42 }
const number = Extract::get(item)
```

Inferred types

```text
F = Box
T = u16
```

### 16/31 Inferring a compile-time value before evaluating an expression

```mn
fn Switch(comptime on: bool) -> type
    if (on)
        return struct
            fn is_on(_: Self) -> bool = true
    return struct
        fn is_on(_: Self) -> bool = false

typeclass Toggle(type A, type B)
    fn toggle(value: A) -> B

instance(comptime on: bool) Toggle(Switch(on), Switch(!on))
    fn toggle(_: Switch(on)) -> Switch(!on) = {}

const off = Switch(false) {}
const result = off.toggle()
```

Inferred value

```text
on = false
```

Return type

```text
Switch(true)
```

### 16/36 Read-only receiver

```mn
typeclass Reader(type T)
    fn read(value: *T) -> u8

instance Reader(u8)
    fn read(value: const(*u8)) -> u8 = value.*

fn read_byte(source: *Reader) -> u8 = source.read()

const byte = 7u8
const result = read_byte(&byte)
```

### 16/37 Tuple parameters

```mn
import mn::reflection::{ self, Tuple }

fn(type T: Tuple) count(_: T) -> usize
    return reflection::length(T)

const empty_length = count({})
const pair_length = count({ 1u8, true })
```

### 16/40 Fallback instances for arrays

Valid

```mn
import mn::memory::Deinit

fn main
    var numbers: [2]u32 = { 1, 2 }
    numbers.deinit()
```

Invalid

```mn
import mn::memory::Deinit

fn main
    var names: [2]const(*[]u8) = { "A", "B" }
    names.deinit()
```

## Allocators

### 17/04 Setting the current allocator

```mn
var heap = memory::Heap {}
with &heap
```

### 17/05 Switching allocators within a block

```mn
const previous = memory::allocator()
with &arena
const source = try filesystem::read(path)
with previous
return parse(source)
```

The arena holds the source bytes. The parser uses the caller's allocator.

### 17/07 Inspecting and using `memory::None`

Valid

```mn
var none = memory::None {}
with &none
_ = memory::allocator()
```

Invalid

```mn
var none = memory::None {}
with &none
_ = try memory::allocate(u8, 8)
```

### 17/10 Allocating without a current allocator

Valid

```mn
fn main -> !void
    var heap = memory::Heap {}
    const bytes = try heap.allocate(u8, 8)
    defer heap.free(bytes)
```

Invalid

```mn
fn main -> !void
    const bytes = try memory::allocate(u8, 8)
    defer memory::free(bytes)
```

## Compile-Time Evaluation

### 18/03 Computing an array length

```mn
fn twice(value: usize) -> usize = value * 2

const width = twice(4)
const Row = [width]u8
```

### 18/05 Branch selection at compile time

```mn
external fn read_size -> usize

fn size(use_default: bool) -> usize
    if (use_default) return 16
    return read_size()
```

Valid

```mn
const capacity = size(true)
```

Invalid

```mn
const capacity = size(false)
```

### 18/10 Passing a type

```mn
fn identity(type T, value: T) -> T = value

const number = identity(u16, 42)
```

### 18/11 Passing a compile-time value

```mn
fn Buffer(comptime length: usize) -> type
    return [length]u8

const bytes: Buffer(3) = { 1, 2, 3 }
```

### 18/12 Accepting different argument types

```mn
fn count(items: any) -> usize = items.length

const pair: [2]u8 = { 1, 2 }
const numbers = count(pair)
const letters = count("abc")
```

### 18/14 Matching a bound type variable

```mn
typeclass Make(type T)
    fn make(type T) -> T

instance Make(u8)
    fn make(type T) -> T = 1
```

Valid

```mn
const one = Make(u8)::make(u8)
```

Invalid

```mn
const one = Make(u8)::make(u16)
```

### 18/15 Inferring a declared type

```mn
fn(type T) identity(value: T) -> T = value
```

The call `identity(42u16)` infers `T = u16`.

### 18/16 Inferring a declared type from the return type

```mn
fn(type T) empty -> ?T = null
```

The annotation supplies `?u8`, so `T` is `u8`.

```mn
const count: ?u8 = empty()
```

Without the annotation, nothing determines `T`.

```mn
const count = empty()
```

### 18/17 Inferring a declared type from a typeclass instance

```mn
fn(type I: Iterator(I, E), type E) count(items: *I) -> usize
    var total: usize = 0
    while (items.next() != null) total += 1
    return total
```

Given `instance Iterator(Countdown, u32)`, the call below infers `I = Countdown` from `&items` and `E = u32` from the matching instance.

```mn
var items: Countdown = { remaining = 3 }
const length = count(&items)
```

### 18/18 Inferring a slice element type

```mn
fn(type T) first(items: const(*[]T)) -> T
    return items[0]

const pair: [2]u16 = { 3, 7 }
const number = first(&pair)
```

### 18/25 Type constructor inference

```mn
fn Pair(type A, type B) -> type
    return struct
        first: A
        second: B

        fn make(first: A, second: B) -> Self
            return { first, second }
```

Each call returns a `Pair(u8, u16)`.

```mn
Pair(u8, u16)::make(5u8, 8u16)
Pair(u8, _)::make(5u8, 8u16)
Pair(_, u16)::make(5u8, 8u16)
Pair(_, _)::make(5u8, 8u16)
```

The following call is invalid because `Pair` itself has no `make` function.

```mn
Pair::make(5u8, 8u16)
```

### 18/26 Choosing the returned struct

```mn
fn Box(type T, type Tag) -> type
    if Tag == void
        return struct
            value: T

            fn make(value: T) -> Self = { value }
    return struct
        value: T
        tag: Tag

        fn make(value: T, tag: Tag) -> Self
            return { value, tag }
```

The caller supplies `Tag`, which selects the struct. Both calls infer `T = u8`.

```mn
Box(_, void)::make(5u8)
Box(_, bool)::make(5u8, true)
```

The following call is invalid because `Tag` determines which declaration of `make` applies.

```mn
Box(u8, _)::make(5u8, true)
```

### 18/28 Tuple length

Expression

```mn
mn::reflection::length([i32, bool])
```

Result

```mn
2
```

### 18/29 Joining tuple types

Expression

```mn
mn::reflection::join([u8], [bool])
```

Result

```mn
[u8, bool]
```

### 18/30 Fully qualified type names

Example

```mn
import geometry::Point as Position

mn::reflection::name(*Position)
```

Result

```mn
"*geometry::Point"
```

### 18/31 Checking for an instance

`true`

```mn
reflection::has_instance([u8, bool], reflection::Tuple)
```

`false`

```mn
reflection::has_instance(u8, reflection::Tuple)
```
