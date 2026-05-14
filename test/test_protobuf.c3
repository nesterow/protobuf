module vski::protobuf::test_protobuf;

import std::core::test;
import vski::protobuf;
import vski::protobuf::wire;
import vski::protobuf::buffer;
import vski::protobuf::encoder;
import vski::protobuf::decoder;
import vski::protobuf::message;

fn void test_varint_zero() @test {
    char[10] buf;
    usz n = wire::encode_varint(0, &buf[0]);
    test::eq(n, (usz)1);
    test::eq(buf[0], (char)0);
}

fn void test_varint_one() @test {
    char[10] buf;
    usz n = wire::encode_varint(1, &buf[0]);
    test::eq(n, (usz)1);
    test::eq(buf[0], (char)1);
}

fn void test_varint_127() @test {
    char[10] buf;
    usz n = wire::encode_varint(127, &buf[0]);
    test::eq(n, (usz)1);
    test::eq(buf[0], (char)127);
}

fn void test_varint_128() @test {
    char[10] buf;
    usz n = wire::encode_varint(128, &buf[0]);
    test::eq(n, (usz)2);
    test::eq((uint)(buf[0]), (uint)0x80);
    test::eq(buf[1], (char)1);
}

fn void test_varint_300() @test {
    char[10] buf;
    usz n = wire::encode_varint(300, &buf[0]);
    test::eq(n, (usz)2);
    test::eq((uint)(buf[0]), (uint)0xAC);
    test::eq(buf[1], (char)2);
}

fn void test_varint_max() @test {
    char[10] buf;
    usz n = wire::encode_varint(ulong::max, &buf[0]);
    test::eq(n, (usz)10);
}

fn void test_varint_roundtrip() @test {
    char[10] buf;
    ulong[10] vals = { 0, 1, 127, 128, 255, 256, 300, 16384, 1UL << 32, ulong::max };
    foreach (ulong v : vals) {
        usz n = wire::encode_varint(v, &buf[0]);
        usz br;
        ulong d = wire::decode_varint(&buf[0], n, &br)!!;
        test::eq(d, v);
        test::eq(br, n);
    }
}

fn void test_zigzag_32() @test {
    test::eq(wire::zigzag_encode_32(0), (ulong)0);
    test::eq(wire::zigzag_encode_32(-1), (ulong)1);
    test::eq(wire::zigzag_encode_32(1), (ulong)2);
    test::eq(wire::zigzag_encode_32(-2), (ulong)3);
    test::eq(wire::zigzag_decode_32(0), 0);
    test::eq(wire::zigzag_decode_32(1), -1);
    test::eq(wire::zigzag_decode_32(2), 1);
    test::eq(wire::zigzag_decode_32(3), -2);
}

fn void test_zigzag_64() @test {
    test::eq(wire::zigzag_encode_64(0), (ulong)0);
    test::eq(wire::zigzag_encode_64(-1), (ulong)1);
    test::eq(wire::zigzag_encode_64(1), (ulong)2);
    test::eq(wire::zigzag_decode_64(0), (long)0);
    test::eq(wire::zigzag_decode_64(1), (long)(-1));
    test::eq(wire::zigzag_decode_64(2), (long)1);
}

fn void test_make_tag_varint() @test {
    uint tag = wire::make_tag(1, WireType.VARINT);
    test::eq(tag, (uint)0x08);
    test::eq(wire::field_number_from_tag(tag), (uint)1);
    test::eq(wire::wire_type_from_tag(tag), WireType.VARINT);
}

fn void test_make_tag_length_delimited() @test {
    uint tag = wire::make_tag(2, WireType.LENGTH_DELIMITED);
    test::eq(tag, (uint)0x12);
    test::eq(wire::field_number_from_tag(tag), (uint)2);
    test::eq(wire::wire_type_from_tag(tag), WireType.LENGTH_DELIMITED);
}

fn void test_make_tag_bit32() @test {
    uint tag = wire::make_tag(8, WireType.BIT32);
    test::eq(tag, (uint)0x45);
    test::eq(wire::field_number_from_tag(tag), (uint)8);
    test::eq(wire::wire_type_from_tag(tag), WireType.BIT32);
}

fn void test_write_buffer_grow() @test {
    WriteBuffer wb;
    wb.init(4);
    defer wb.free();
    wb.write_byte(0x41)!!;
    wb.write_byte(0x42)!!;
    wb.write_byte(0x43)!!;
    wb.write_byte(0x44)!!;
    wb.write_byte(0x45)!!;
    test::eq(wb.len, (usz)5);
    test::eq((uint)(wb.data[0]), (uint)0x41);
    test::eq((uint)(wb.data[4]), (uint)0x45);
}

fn void test_read_buffer_basic() @test {
    char[4] data = { 0x01, 0x02, 0x03, 0x04 };
    ReadBuffer rb;
    rb.init(&data);
    test::eq(rb.remaining(), (usz)4);
    char b = rb.read_byte()!!;
    test::eq(b, (char)0x01);
    test::eq(rb.remaining(), (usz)3);
    char[] sl = rb.read_bytes(2)!!;
    test::eq(sl.len, (sz)2);
    test::eq(sl[0], (char)0x02);
    test::eq(sl[1], (char)0x03);
}

fn void test_encode_decode_uint32() @test {
    WriteBuffer wb;
    wb.init();
    defer wb.free();
    encoder::encode_uint32(&wb, 1, 42)!!;
    ReadBuffer rb;
    rb.init(wb.slice());
    Field f = decoder::read_field(&rb)!!;
    test::eq(f.number, (uint)1);
    test::eq(f.wire_type, WireType.VARINT);
    test::eq(decoder::field_uint32(&f), (uint)42);
}

fn void test_encode_decode_string() @test {
    WriteBuffer wb;
    wb.init();
    defer wb.free();
    encoder::encode_string(&wb, 2, "hello world")!!;
    ReadBuffer rb;
    rb.init(wb.slice());
    Field f = decoder::read_field(&rb)!!;
    test::eq(f.number, (uint)2);
    test::eq(f.wire_type, WireType.LENGTH_DELIMITED);
    test::eq(decoder::field_string(&f).len, (sz)11);
}

fn void test_encode_decode_bool() @test {
    WriteBuffer wb;
    wb.init();
    defer wb.free();
    encoder::encode_bool(&wb, 3, true)!!;
    ReadBuffer rb;
    rb.init(wb.slice());
    Field f = decoder::read_field(&rb)!!;
    test::eq(f.number, (uint)3);
    test::eq(decoder::field_bool(&f), true);
}

fn void test_encode_decode_fixed32() @test {
    WriteBuffer wb;
    wb.init();
    defer wb.free();
    encoder::encode_fixed32(&wb, 4, 0xDEADBEEF)!!;
    ReadBuffer rb;
    rb.init(wb.slice());
    Field f = decoder::read_field(&rb)!!;
    test::eq(f.number, (uint)4);
    test::eq(f.wire_type, WireType.BIT32);
    test::eq(decoder::field_fixed32(&f), (uint)0xDEADBEEF);
}

fn void test_encode_decode_sint32() @test {
    WriteBuffer wb;
    wb.init();
    defer wb.free();
    encoder::encode_sint32(&wb, 5, -100)!!;
    ReadBuffer rb;
    rb.init(wb.slice());
    Field f = decoder::read_field(&rb)!!;
    test::eq(f.number, (uint)5);
    test::eq(f.wire_type, WireType.VARINT);
    test::eq(decoder::field_sint32(&f), -100);
}

fn void test_encode_decode_double() @test {
    WriteBuffer wb;
    wb.init();
    defer wb.free();
    encoder::encode_double(&wb, 6, 3.14159)!!;
    ReadBuffer rb;
    rb.init(wb.slice());
    Field f = decoder::read_field(&rb)!!;
    test::eq(f.number, (uint)6);
    test::eq(f.wire_type, WireType.BIT64);
    double val = decoder::field_double(&f);
    test::gt(val, 3.14158);
    test::lt(val, 3.14160);
}

fn void test_proto3_default_skip() @test {
    WriteBuffer wb;
    wb.init();
    defer wb.free();
    encoder::encode_uint32(&wb, 1, 0)!!;
    encoder::encode_bool(&wb, 2, false)!!;
    encoder::encode_string(&wb, 3, "")!!;
    encoder::encode_fixed32(&wb, 4, 0)!!;
    encoder::encode_int64(&wb, 5, 0)!!;
    test::eq(wb.len, (usz)0);
}

fn void test_nested_message() @test {
    WriteBuffer inner;
    inner.init();
    defer inner.free();
    encoder::encode_uint32(&inner, 1, 42)!!;
    encoder::encode_string(&inner, 2, "inner")!!;

    WriteBuffer outer;
    outer.init();
    defer outer.free();
    encoder::encode_uint32(&outer, 1, 1)!!;
    encoder::encode_message(&outer, 2, &inner)!!;
    encoder::encode_uint32(&outer, 3, 99)!!;

    ReadBuffer rb;
    rb.init(outer.slice());

    Field f1 = decoder::read_field(&rb)!!;
    test::eq(f1.number, (uint)1);
    test::eq(decoder::field_uint32(&f1), (uint)1);

    Field f2 = decoder::read_field(&rb)!!;
    test::eq(f2.number, (uint)2);
    test::eq(f2.wire_type, WireType.LENGTH_DELIMITED);

    ReadBuffer inner_rb;
    inner_rb.init(decoder::field_bytes(&f2));
    Field inner_f1 = decoder::read_field(&inner_rb)!!;
    test::eq(inner_f1.number, (uint)1);
    test::eq(decoder::field_uint32(&inner_f1), (uint)42);

    Field inner_f2 = decoder::read_field(&inner_rb)!!;
    test::eq(inner_f2.number, (uint)2);

    Field f3 = decoder::read_field(&rb)!!;
    test::eq(f3.number, (uint)3);
    test::eq(decoder::field_uint32(&f3), (uint)99);
}

fn void test_encode_decode_fixed64() @test {
    WriteBuffer wb;
    wb.init();
    defer wb.free();
    encoder::encode_fixed64(&wb, 7, 0x123456789ABCDEF0UL)!!;
    ReadBuffer rb;
    rb.init(wb.slice());
    Field f = decoder::read_field(&rb)!!;
    test::eq(f.number, (uint)7);
    test::eq(f.wire_type, WireType.BIT64);
    test::eq(decoder::field_fixed64(&f), 0x123456789ABCDEF0UL);
}

fn void test_encode_decode_negative_int32() @test {
    WriteBuffer wb;
    wb.init();
    defer wb.free();
    encoder::encode_int32(&wb, 8, -1)!!;
    test::eq(wb.len, (usz)11); // 1 byte tag + 10 bytes varint
    ReadBuffer rb;
    rb.init(wb.slice());
    Field f = decoder::read_field(&rb)!!;
    test::eq(f.number, (uint)8);
    test::eq(decoder::field_int32(&f), -1);
}

fn void test_encode_decode_packed_uint32() @test {
    WriteBuffer wb;
    wb.init();
    defer wb.free();
    uint[3] vals = { 1, 300, 42 };
    encoder::encode_packed_uint32(&wb, 9, vals[..])!!;

    ReadBuffer rb;
    rb.init(wb.slice());
    Field f = decoder::read_field(&rb)!!;
    test::eq(f.number, (uint)9);
    test::eq(f.wire_type, WireType.LENGTH_DELIMITED);

    ReadBuffer prb;
    prb.init(decoder::field_bytes(&f));
    test::eq(prb.read_varint()!!, (ulong)1);
    test::eq(prb.read_varint()!!, (ulong)300);
    test::eq(prb.read_varint()!!, (ulong)42);
}

fn void test_encode_decode_packed_fixed32() @test {
    WriteBuffer wb;
    wb.init();
    defer wb.free();
    uint[2] vals = { 0x11223344, 0x55667788 };
    encoder::encode_packed_fixed32(&wb, 10, vals[..])!!;

    ReadBuffer rb;
    rb.init(wb.slice());
    Field f = decoder::read_field(&rb)!!;
    test::eq(f.number, (uint)10);
    test::eq(f.bytes_val.len, (sz)8);

    ReadBuffer prb;
    prb.init(decoder::field_bytes(&f));
    char[] b1 = prb.read_bytes(4)!!;
    test::eq(decoder::read_le32(b1.ptr), (uint)0x11223344);
    char[] b2 = prb.read_bytes(4)!!;
    test::eq(decoder::read_le32(b2.ptr), (uint)0x55667788);
}

fn void test_decode_message_callback() @test {
    WriteBuffer wb;
    wb.init();
    defer wb.free();
    encoder::encode_uint32(&wb, 1, 100)!!;
    encoder::encode_string(&wb, 2, "test")!!;
    encoder::encode_bool(&wb, 3, true)!!;

    int count = 0;
    ReadBuffer rb;
    rb.init(wb.slice());
    while (rb.remaining() > 0) {
        Field? f = decoder::read_field(&rb);
        if (catch f) break;
        count++;
        switch (f.number) {
            case 1: test::eq(decoder::field_uint32(&f), (uint)100);
            case 2: test::eq(decoder::field_string(&f).len, (sz)4);
            case 3: test::eq(decoder::field_bool(&f), true);
            default: {}
        }
    }
    test::eq(count, 3);
}
