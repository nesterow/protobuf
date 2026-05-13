module vski::protobuf::decoder;

import vski::protobuf;
import vski::protobuf::wire;
import vski::protobuf::buffer;
import std::core::mem;

<*
 * Represents a decoded protobuf field.
 *>
struct Field {
    uint number;
    WireType wire_type;
    ulong varint_val;
    char[] bytes_val;
    uint fixed32_val;
    ulong fixed64_val;
}

<*
 * Reads a 32-bit unsigned integer in little-endian format from a buffer.
 *>
fn uint read_le32(char* buf) {
    return (uint)(buf[0] & 0xFF)
         | ((uint)(buf[1] & 0xFF) << 8)
         | ((uint)(buf[2] & 0xFF) << 16)
         | ((uint)(buf[3] & 0xFF) << 24);
}

<*
 * Reads a 64-bit unsigned integer in little-endian format from a buffer.
 *>
fn ulong read_le64(char* buf) {
    return (ulong)(buf[0] & 0xFF)
         | ((ulong)(buf[1] & 0xFF) << 8)
         | ((ulong)(buf[2] & 0xFF) << 16)
         | ((ulong)(buf[3] & 0xFF) << 24)
         | ((ulong)(buf[4] & 0xFF) << 32)
         | ((ulong)(buf[5] & 0xFF) << 40)
         | ((ulong)(buf[6] & 0xFF) << 48)
         | ((ulong)(buf[7] & 0xFF) << 56);
}

<*
 * Reads the next field from the buffer.
 * @param buf : The read buffer.
 * @return The decoded field, or an error fault.
 *>
fn Field? read_field(ReadBuffer* buf) {
    if (buf.remaining() == 0) return protobuf::UNEXPECTED_END~;

    uint raw_tag;
    if (try val = buf.read_tag()) {
        raw_tag = val;
    } else {
        return protobuf::UNEXPECTED_END~;
    }

    uint fnum = wire::field_number_from_tag(raw_tag);
    WireType wt = wire::wire_type_from_tag(raw_tag);

    Field f;
    mem::clear(&f, Field.sizeof);
    f.number = fnum;
    f.wire_type = wt;

    switch (wt) {
        case WireType.VARINT: {
            if (try val = buf.read_varint()) {
                f.varint_val = val;
            } else {
                return protobuf::UNEXPECTED_END~;
            }
            return f;
        }
        case WireType.BIT64: {
            if (try val = buf.read_bytes(8)) {
                f.fixed64_val = read_le64(val.ptr);
            } else {
                return protobuf::UNEXPECTED_END~;
            }
            return f;
        }
        case WireType.LENGTH_DELIMITED: {
            ulong len;
            if (try val = buf.read_varint()) {
                len = val;
            } else {
                return protobuf::UNEXPECTED_END~;
            }

            if (try val = buf.read_bytes((usz)(len))) {
                f.bytes_val = val;
            } else {
                return protobuf::UNEXPECTED_END~;
            }
            return f;
        }
        case WireType.BIT32: {
            if (try val = buf.read_bytes(4)) {
                f.fixed32_val = read_le32(val.ptr);
            } else {
                return protobuf::UNEXPECTED_END~;
            }
            return f;
        }
        default:
            return protobuf::INVALID_WIRE_TYPE~;
    }
}

<*
 * Skips the next field in the buffer.
 *>
fn void? decode_skip_field(ReadBuffer* buf, WireType wt) {
    switch (wt) {
        case WireType.VARINT: {
            buf.read_varint()!!;
            return;
        }
        case WireType.BIT64: {
            buf.read_bytes(8)!!;
            return;
        }
        case WireType.LENGTH_DELIMITED: {
            ulong len = buf.read_varint()!!;
            buf.read_bytes((usz)(len))!!;
            return;
        }
        case WireType.BIT32: {
            buf.read_bytes(4)!!;
            return;
        }
        default:
            return protobuf::INVALID_WIRE_TYPE~;
    }
}

// Field value extraction helpers

fn double field_double(Field* f) {
    return bitcast(f.fixed64_val, double);
}

fn float field_float(Field* f) {
    return bitcast(f.fixed32_val, float);
}

fn long field_int64(Field* f) {
    return (long)(f.varint_val);
}

fn ulong field_uint64(Field* f) {
    return f.varint_val;
}

fn int field_int32(Field* f) {
    return (int)(f.varint_val);
}

fn uint field_uint32(Field* f) {
    return (uint)(f.varint_val);
}

fn int field_sint32(Field* f) {
    return wire::zigzag_decode_32(f.varint_val);
}

fn long field_sint64(Field* f) {
    return wire::zigzag_decode_64(f.varint_val);
}

fn uint field_fixed32(Field* f) {
    return f.fixed32_val;
}

fn ulong field_fixed64(Field* f) {
    return f.fixed64_val;
}

fn int field_sfixed32(Field* f) {
    return bitcast(f.fixed32_val, int);
}

fn long field_sfixed64(Field* f) {
    return bitcast(f.fixed64_val, long);
}

fn bool field_bool(Field* f) {
    return f.varint_val != 0;
}

fn char[] field_string(Field* f) {
    return f.bytes_val;
}

fn char[] field_bytes(Field* f) {
    return f.bytes_val;
}
