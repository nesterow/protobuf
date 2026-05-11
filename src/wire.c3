module vski::protobuf::wire;

import vski::protobuf;

<*
 * Encodes a 64-bit unsigned integer as a varint.
 * @param value : The value to encode.
 * @param buf : The buffer to write to (must be at least 10 bytes).
 * @return The number of bytes written.
 *>
fn usz encode_varint(ulong value, char* buf) {
    usz i = 0;
    while (value >= 0x80) {
        buf[i] = (char)((value & 0x7F) | 0x80);
        value >>= 7;
        i++;
    }
    buf[i] = (char)(value & 0x7F);
    return i + 1;
}

<*
 * Decodes a varint from a buffer.
 * @param buf : The buffer to read from.
 * @param len : The maximum number of bytes to read.
 * @param bytes_read : Pointer to store the number of bytes read.
 * @return The decoded value, or INVALID_VARINT fault.
 *>
fn ulong? decode_varint(char* buf, usz len, usz* bytes_read) {
    ulong result = 0;
    usz shift = 0;
    for (usz i = 0; i < len; i++) {
        if (i >= 10) return protobuf::INVALID_VARINT~;
        char b = buf[i];
        result |= (ulong)(b & 0x7F) << shift;
        if ((b & 0x80) == 0) {
            *bytes_read = i + 1;
            return result;
        }
        shift += 7;
    }
    return protobuf::INVALID_VARINT~;
}

<*
 * Zigzag encodes a 32-bit signed integer.
 *>
fn ulong zigzag_encode_32(int n) {
    return ((ulong)(n) << 1) ^ (ulong)(n >> 31);
}

<*
 * Zigzag encodes a 64-bit signed integer.
 *>
fn ulong zigzag_encode_64(long n) {
    return ((ulong)(n) << 1) ^ (ulong)(n >> 63);
}

<*
 * Zigzag decodes a 32-bit signed integer.
 *>
fn int zigzag_decode_32(ulong n) {
    return (int)((n >> 1) ^ (ulong)(-(long)(n & 1)));
}

<*
 * Zigzag decodes a 64-bit signed integer.
 *>
fn long zigzag_decode_64(ulong n) {
    return (long)((n >> 1) ^ (ulong)(-(long)(n & 1)));
}

<*
 * Combines a field number and wire type into a tag.
 *>
fn uint make_tag(uint field_number, WireType wire_type) {
    return (field_number << 3) | (uint)(wire_type);
}

<*
 * Extracts the field number from a tag.
 *>
fn uint field_number_from_tag(uint tag) {
    return tag >> 3;
}

<*
 * Extracts the wire type from a tag.
 *>
fn WireType wire_type_from_tag(uint tag) {
    return (WireType)(tag & 0x07);
}
