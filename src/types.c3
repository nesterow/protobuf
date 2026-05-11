module vski::protobuf;

<*
 * Errors that can occur during protobuf encoding or decoding.
 *>
faultdef INVALID_WIRE_TYPE,
         INVALID_FIELD_NUMBER,
         BUFFER_OVERFLOW,
         BUFFER_UNDERFLOW,
         INVALID_VARINT,
         UNEXPECTED_END;

<*
 * Protobuf wire types.
 *>
constdef WireType : int {
    VARINT = 0,
    BIT64 = 1,
    LENGTH_DELIMITED = 2,
    BIT32 = 5,
}

<*
 * Protobuf field types (for reference, mostly used in code generation).
 *>
constdef FieldType : int {
    DOUBLE = 1,
    FLOAT = 2,
    INT64 = 3,
    UINT64 = 4,
    INT32 = 5,
    FIXED64 = 6,
    FIXED32 = 7,
    BOOL = 8,
    STRING = 9,
    GROUP = 10,
    MESSAGE = 11,
    BYTES = 12,
    UINT32 = 13,
    ENUM = 14,
    SFIXED32 = 15,
    SFIXED64 = 16,
    SINT32 = 17,
    SINT64 = 18,
}
