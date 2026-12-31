## Core

Someone who knows the domain does not need to read the code to understand how
it functions. It is intuitive.

## Principles

- Every concept gets its own struct.
- Every concept gets its own file.
- Related external bindings can share a file. When the library extends a
  binding with behavior of its own, the resulting concept gets its own file.
- A concept is defined by what it means, not by the data it holds. One that
  holds a single value is still a concept, e.g. a temperature, which holds one
  number and is still not just a number. A struct that adds nothing to the
  value it holds is not a concept.
- A concept can have no state. It is then a marker struct with methods, or a
  typeclass.
- A slice or an array of a concept is not a concept of its own. It is part of
  the concept and lives in its file, e.g. a slice of files belongs to the
  file.

## Members

- A field is a value the concept holds.
- All fields of a concept are public by default. `private` expresses the
  author's intent that callers should not depend on the field directly.
- A property is a computed value of the concept. It is a method named with a
  noun, such as `length()`.
- Any other method is named with a verb, such as `read_entries()`.
- What a method needs from another concept is a required parameter, not
  something the concept holds, e.g. `fence.wait(device)`.
- An enum or an options struct that belongs to one concept is nested in it,
  e.g. `File::OpenOptions`.

## Lifecycle

- `init` constructs a valid value. It checks constraints the type system
  cannot express and returns an error if the arguments violate them, such as
  11 for a value that must be between 0 and 10.
- `deinit` releases the memory the concept manages itself.
- `create` and `destroy` belong to the concept responsible for another
  concept's lifetime. A device creates and destroys a fence with
  `device.create_fence()` and `device.destroy_fence(fence)`.
- A concept's errors describe only failures of its own operations. Since a
  device creates a fence, errors from creating the fence belong to the device.
- Name domain operations in the language of the domain, such as `open` and
  `close` for a file. An `open` function may call `create`, which may call
  `init`. Likewise, `close` may call `destroy`, which may call `deinit`.

## Conversions

- A concept knows how to convert itself into something else. It does not know
  how something else is converted into it: that belongs to the source.
- An external type cannot hold its own conversions. The concept that stands
  for it holds the conversion from it.
