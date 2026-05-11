module vski::protobuf::encoder;

import vski::protobuf;
import vski::protobuf::wire;
import vski::protobuf::buffer;

<*
 * Writes a 32-bit unsigned integer in little-endian format.
 *>
fn void write_le32(char* buf, uint val) {
    buf[0] = (char)(val & 0xFF);
    buf[1] = (char)((val >> 8) & 0xFF);
    buf[2] = (char)((val >> 16) & 0xFF);
    buf[3] = (char)((val >> 24) & 0xFF);
}

<*
 * Writes a 64-bit unsigned integer in little-endian format.
 *>
fn void write_le64(char* buf, ulong val) {
    buf[0] = (char)(val & 0xFF);
    buf[1] = (char)((val >> 8) & 0xFF);
    buf[2] = (char)((val >> 16) & 0xFF);
    buf[3] = (char)((val >> 24) & 0xFF);
    buf[4] = (char)((val >> 32) & 0xFF);
    buf[5] = (char)((val >> 40) & 0xFF);
    buf[6] = (char)((val >> 48) & 0xFF);
    buf[7] = (char)((val >> 56) & 0xFF);
}

<*
 * Encodes a double field.
 *>
fn void? encode_double(WriteBuffer* buf, uint field, double val) {
    if (val == 0.0) return;
    buf.write_tag(field, WireType.BIT64)!;
    char[8] tmp;
    write_le64(&tmp[0], bitcast(val, ulong));
    buf.write_bytes(tmp[:8])!;
}

<*
 * Encodes a float field.
 *>
fn void? encode_float(WriteBuffer* buf, uint field, float val) {
    if (val == 0.0) return;
    buf.write_tag(field, WireType.BIT32)!;
    char[4] tmp;
    write_le32(&tmp[0], bitcast(val, uint));
    buf.write_bytes(tmp[:4])!;
}

<*
 * Encodes a signed 64-bit integer field.
 *>
fn void? encode_int64(WriteBuffer* buf, uint field, long val) {
    if (val == 0) return;
    buf.write_tag(field, WireType.VARINT)!;
    buf.write_varint((ulong)(val))!;
}

<*
 * Encodes an unsigned 64-bit integer field.
 *>
fn void? encode_uint64(WriteBuffer* buf, uint field, ulong val) {
    if (val == 0) return;
    buf.write_tag(field, WireType.VARINT)!;
    buf.write_varint(val)!;
}

<*
 * Encodes a signed 32-bit integer field.
 *>
fn void? encode_int32(WriteBuffer* buf, uint field, int val) {
    if (val == 0) return;
    buf.write_tag(field, WireType.VARINT)!;
    buf.write_varint((ulong)((long)(val)))!;
}

<*
 * Encodes an unsigned 32-bit integer field.
 *>
fn void? encode_uint32(WriteBuffer* buf, uint field, uint val) {
    if (val == 0) return;
    buf.write_tag(field, WireType.VARINT)!;
    buf.write_varint((ulong)(val))!;
}

<*
 * Encodes a signed 32-bit integer using zigzag encoding.
 *>
fn void? encode_sint32(WriteBuffer* buf, uint field, int val) {
    if (val == 0) return;
    buf.write_tag(field, WireType.VARINT)!;
    buf.write_varint(wire::zigzag_encode_32(val))!;
}

<*
 * Encodes a signed 64-bit integer using zigzag encoding.
 *>
fn void? encode_sint64(WriteBuffer* buf, uint field, long val) {
    if (val == 0) return;
    buf.write_tag(field, WireType.VARINT)!;
    buf.write_varint(wire::zigzag_encode_64(val))!;
}

<*
 * Encodes a fixed 32-bit unsigned integer field.
 *>
fn void? encode_fixed32(WriteBuffer* buf, uint field, uint val) {
    if (val == 0) return;
    buf.write_tag(field, WireType.BIT32)!;
    char[4] tmp;
    write_le32(&tmp[0], val);
    buf.write_bytes(tmp[:4])!;
}

<*
 * Encodes a fixed 64-bit unsigned integer field.
 *>
fn void? encode_fixed64(WriteBuffer* buf, uint field, ulong val) {
    if (val == 0) return;
    buf.write_tag(field, WireType.BIT64)!;
    char[8] tmp;
    write_le64(&tmp[0], val);
    buf.write_bytes(tmp[:8])!;
}

<*
 * Encodes a fixed 32-bit signed integer field.
 *>
fn void? encode_sfixed32(WriteBuffer* buf, uint field, int val) {
    if (val == 0) return;
    buf.write_tag(field, WireType.BIT32)!;
    char[4] tmp;
    write_le32(&tmp[0], bitcast(val, uint));
    buf.write_bytes(tmp[:4])!;
}

<*
 * Encodes a fixed 64-bit signed integer field.
 *>
fn void? encode_sfixed64(WriteBuffer* buf, uint field, long val) {
    if (val == 0) return;
    buf.write_tag(field, WireType.BIT64)!;
    char[8] tmp;
    write_le64(&tmp[0], bitcast(val, ulong));
    buf.write_bytes(tmp[:8])!;
}

<*
 * Encodes a boolean field.
 *>
fn void? encode_bool(WriteBuffer* buf, uint field, bool val) {
    if (!val) return;
    buf.write_tag(field, WireType.VARINT)!;
    buf.write_varint(1)!;
}

<*
 * Encodes a string field.
 *>
fn void? encode_string(WriteBuffer* buf, uint field, char[] val) {
    if (val.len == 0) return;
    buf.write_tag(field, WireType.LENGTH_DELIMITED)!;
    buf.write_varint((ulong)(val.len))!;
    buf.write_bytes(val)!;
}

<*
 * Encodes a bytes field.
 *>
fn void? encode_bytes(WriteBuffer* buf, uint field, char[] val) {
    if (val.len == 0) return;
    buf.write_tag(field, WireType.LENGTH_DELIMITED)!;
    buf.write_varint((ulong)(val.len))!;
    buf.write_bytes(val)!;
}

<*
 * Encodes a nested message field.
 *>
fn void? encode_message(WriteBuffer* buf, uint field, WriteBuffer* msg) {
    buf.write_tag(field, WireType.LENGTH_DELIMITED)!;
    buf.write_varint((ulong)(msg.len))!;
    buf.write_bytes(msg.slice())!;
}

<*
 * Encodes a packed repeated uint32 field.
 *>
fn void? encode_packed_uint32(WriteBuffer* buf, uint field, uint[] vals) {
    if (vals.len == 0) return;
    WriteBuffer tmp;
    tmp.init(vals.len * 2);
    defer tmp.free();
    foreach (v : vals) {
        tmp.write_varint((ulong)v)!;
    }
    buf.write_tag(field, WireType.LENGTH_DELIMITED)!;
    buf.write_varint((ulong)tmp.len)!;
    buf.write_bytes(tmp.slice())!;
}

<*
 * Encodes a packed repeated int32 field.
 *>
fn void? encode_packed_int32(WriteBuffer* buf, uint field, int[] vals) {
    if (vals.len == 0) return;
    WriteBuffer tmp;
    tmp.init(vals.len * 2);
    defer tmp.free();
    foreach (v : vals) {
        tmp.write_varint((ulong)((long)v))!;
    }
    buf.write_tag(field, WireType.LENGTH_DELIMITED)!;
    buf.write_varint((ulong)tmp.len)!;
    buf.write_bytes(tmp.slice())!;
}

<*
 * Encodes a packed repeated fixed32 field.
 *>
fn void? encode_packed_fixed32(WriteBuffer* buf, uint field, uint[] vals) {
    if (vals.len == 0) return;
    buf.write_tag(field, WireType.LENGTH_DELIMITED)!;
    buf.write_varint((ulong)(vals.len * 4))!;
    buf.ensure_cap(vals.len * 4)!;
    for (usz i = 0; i < vals.len; i++) {
        write_le32(buf.data + buf.len, vals[i]);
        buf.len += 4;
    }
}
