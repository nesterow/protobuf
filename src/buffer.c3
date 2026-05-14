module vski::protobuf::buffer;

import vski::protobuf;
import vski::protobuf::wire;
import std::core::mem;

<*
 * A growable buffer for writing protobuf data.
 *>
struct WriteBuffer {
    char* data;
    usz len;
    usz cap;
}

<*
 * Initializes the write buffer with an initial capacity.
 *>
fn void WriteBuffer.init(&self, usz initial_cap = 128) {
    self.cap = initial_cap;
    char[] slice = mem::new_array(char, (sz)self.cap);
    self.data = slice.ptr;
    self.len = 0;
}

<*
 * Frees the memory used by the write buffer.
 *>
fn void WriteBuffer.free(&self) {
    if (self.data != null) {
        mem::free(self.data);
        self.data = null;
    }
    self.len = 0;
    self.cap = 0;
}

<*
 * Resets the buffer length to zero without freeing memory.
 *>
fn void WriteBuffer.reset(&self) {
    self.len = 0;
}

<*
 * Ensures the buffer has enough capacity for the needed bytes.
 *>
fn void? WriteBuffer.ensure_cap(&self, usz needed) {
    if (self.len + needed <= self.cap) return;
    usz new_cap = self.cap * 2;
    if (new_cap < self.len + needed) new_cap = self.len + needed;
    void* new_data = mem::realloc(self.data, (sz)new_cap);
    if (new_data == null) return protobuf::BUFFER_OVERFLOW~;
    self.data = (char*)(new_data);
    self.cap = new_cap;
}

<*
 * Writes a single byte to the buffer.
 *>
fn void? WriteBuffer.write_byte(&self, char b) {
    self.ensure_cap(1)!;
    self.data[self.len] = b;
    self.len++;
}

<*
 * Writes a slice of bytes to the buffer.
 *>
fn void? WriteBuffer.write_bytes(&self, char[] src) {
    if (src.len == 0) return;
    self.ensure_cap(src.len)!;
    mem::copy(self.data + self.len, src.ptr, (sz)src.len);
    self.len += src.len;
}

<*
 * Writes a varint-encoded 64-bit unsigned integer.
 *>
fn void? WriteBuffer.write_varint(&self, ulong v) {
    char[10] tmp;
    usz n = wire::encode_varint(v, &tmp[0]);
    self.write_bytes(tmp[:n])!;
}

<*
 * Writes a protobuf tag (field number and wire type).
 *>
fn void? WriteBuffer.write_tag(&self, uint field_number, WireType wt) {
    self.write_varint((ulong)(wire::make_tag(field_number, wt)))!;
}

<*
 * Returns a slice of the data currently in the buffer.
 *>
fn char[] WriteBuffer.slice(&self) {
    return self.data[:self.len];
}

<*
 * A buffer for reading protobuf data.
 *>
struct ReadBuffer {
    char* data;
    usz len;
    usz pos;
}

<*
 * Initializes the read buffer with a source slice.
 *>
fn void ReadBuffer.init(&self, char[] src) {
    self.data = src.ptr;
    self.len = src.len;
    self.pos = 0;
}

<*
 * Returns the number of bytes remaining in the buffer.
 *>
fn usz ReadBuffer.remaining(&self) {
    return self.len - self.pos;
}

<*
 * Reads a single byte from the buffer.
 *>
fn char? ReadBuffer.read_byte(&self) {
    if (self.pos >= self.len) return protobuf::BUFFER_UNDERFLOW~;
    char b = self.data[self.pos];
    self.pos++;
    return b;
}

<*
 * Reads a specified number of bytes from the buffer.
 *>
fn char[]? ReadBuffer.read_bytes(&self, usz n) {
    if (self.pos + n > self.len) return protobuf::BUFFER_UNDERFLOW~;
    char[] result = (self.data + self.pos)[:n];
    self.pos += n;
    return result;
}

<*
 * Reads a varint-encoded 64-bit unsigned integer.
 *>
fn ulong? ReadBuffer.read_varint(&self) {
    usz bytes_read;
    ulong val = wire::decode_varint(self.data + self.pos, self.remaining(), &bytes_read)!;
    self.pos += bytes_read;
    return val;
}

<*
 * Reads a protobuf tag.
 *>
fn uint? ReadBuffer.read_tag(&self) {
    ulong? raw = self.read_varint();
    if (catch raw) return protobuf::BUFFER_UNDERFLOW~;
    return (uint)(raw);
}
