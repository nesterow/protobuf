module main;

import std::io;
import std::io::file;
import std::core::mem;
import vski::protobuf;
import vski::protobuf::buffer;
import vski::protobuf::encoder;
import vski::protobuf::decoder;

fn void main() {
    // 1. Encode a message in C3
    buffer::WriteBuffer wb;
    wb.init();
    defer wb.free();

    encoder::encode_uint32(&wb, 1, 1234)!!;
    encoder::encode_string(&wb, 2, "C3 Protobuf")!!;
    encoder::encode_fixed32(&wb, 3, 0xABCDEF01)!!;

    io::printn("C3: Encoding message...");
    io::printf("ID: %d, Name: %s, Score: 0x%08X\n", 1234, "C3 Protobuf", 0xABCDEF01);

    // Save to c3_message.bin
    file::save("c3_message.bin", wb.slice())!!;
    io::printn("C3: Saved to c3_message.bin");

    // 2. Wait for Go or just try to read if it exists
    if (file::exists("go_message.bin")) {
        io::printn("C3: Found go_message.bin, decoding...");
        char[] data = file::load(mem, "go_message.bin")!!;
        defer mem::free(data.ptr);

        buffer::ReadBuffer rb;
        rb.init(data);

        while (rb.remaining() > 0) {
            Field? f = decoder::read_field(&rb);
            if (catch f) break;

            switch (f.number) {
                case 1:
                    io::printf("C3 Decoded ID: %d\n", decoder::field_uint32(&f));
                case 2:
                    io::printf("C3 Decoded Name: %s\n", (String)decoder::field_string(&f));
                case 3:
                    io::printf("C3 Decoded Score: 0x%08X\n", decoder::field_fixed32(&f));
                default:
                    io::printf("C3 Decoded Unknown Field %d\n", f.number);
            }
        }
    } else {
        io::printn("C3: go_message.bin not found yet.");
    }
}
