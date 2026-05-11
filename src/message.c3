module vski::protobuf::message;

import vski::protobuf;
import vski::protobuf::buffer;
import vski::protobuf::decoder;

<*
 * A high-level representation of a protobuf message.
 *>
struct ProtoMessage {
    WriteBuffer buf;
}

<*
 * Initializes a new protobuf message.
 *>
fn void ProtoMessage.init(&self) {
    self.buf.init();
}

<*
 * Frees the message buffer.
 *>
fn void ProtoMessage.free(&self) {
    self.buf.free();
}

<*
 * Returns the encoded data of the message.
 *>
fn char[] ProtoMessage.data(&self) {
    return self.buf.slice();
}

<*
 * Returns the size of the encoded message in bytes.
 *>
fn usz ProtoMessage.size(&self) {
    return self.buf.len;
}

<*
 * Callback type for decoding messages.
 *>
alias FieldCallback = fn void(Field*);

<*
 * Decodes a protobuf message using a callback for each field.
 *>
fn void decode_message(char[] data, FieldCallback callback) {
    ReadBuffer rbuf;
    rbuf.init(data);
    while (rbuf.remaining() > 0) {
        Field? f = decoder::read_field(&rbuf);
        if (catch f) break;
        callback(&f);
    }
}
