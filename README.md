# C3 Protobuf

A lightweight, native Protocol Buffers (proto3) implementation for the [C3 programming language](https://c3-lang.org/).

## Features

- **Proto3 Support**: Adheres to proto3 semantics (e.g., default values omitted from wire).
- **Core Types**: Supports Varints, 32/64-bit fixed types, strings, bytes, and nested messages.
- **Packed Fields**: Efficient encoding/decoding for repeated primitive fields.
- **Memory Efficient**: Uses growable buffers with manual memory management or temporary pools.
- **Cross-Language Compatibility**: Verified interoperability with Go using the official `google.golang.org/protobuf` package.

## Project Structure

- `src/`: Core implementation (`buffer`, `wire`, `encoder`, `decoder`, `message`).
- `test/`: Unit test suite.
- `example/`: Cross-language example (C3 <-> Go). The Go implementation uses the official `protowire` package for ground-truth wire format validation.

## Building & Testing

### Build the library:
```bash
make build
```

### Run tests:
```bash
make test
```

### Run the example:
```bash
make -C example run
```

## License

MIT
