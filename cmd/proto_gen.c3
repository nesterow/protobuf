module proto_gen;

import std::io;
import std::io::file;
import std::core::mem;
import std::core::string;

const int MAX_FIELDS = 32;
const int MAX_ONEOFS = 8;
const int MAX_VARIANTS = 32;
const int MAX_MESSAGES = 128;
const int MAX_ENUMS = 32;
const int MAX_ENUM_VALS = 32;

struct ProtoField {
    String type_name;
    String name;
    uint number;
    bool is_repeated;
    bool is_optional;
}

struct ProtoOneofVariant {
    String name;
    uint number;
    String type_name;
}

struct ProtoOneof {
    String name;
    ProtoOneofVariant[MAX_VARIANTS] variants;
    int variant_count;
}

struct ProtoMessage {
    String name;
    ProtoField[MAX_FIELDS] fields;
    int field_count;
    ProtoOneof[MAX_ONEOFS] oneofs;
    int oneof_count;
}

struct ProtoEnum {
    String name;
    String[MAX_ENUM_VALS] value_names;
    int[MAX_ENUM_VALS] values;
    int value_count;
}

// Global state
char[] g_src;
usz g_pos;
ProtoMessage[MAX_MESSAGES] g_messages;
int g_message_count;
ProtoEnum[MAX_ENUMS] g_enums;
int g_enum_count;

// Output buffer
char* g_out;
usz g_out_len;
usz g_out_cap;

// ===== Output buffer =====

fn void out_init() {
    g_out_cap = 65536;
    g_out = mem::new_array(char, (sz)g_out_cap).ptr;
    g_out_len = 0;
}

fn void out_free() {
    if (g_out != null) {
        mem::free(g_out);
        g_out = null;
    }
    g_out_len = 0;
    g_out_cap = 0;
}

fn void? out_ensure(usz needed) {
    if (g_out_len + needed <= g_out_cap) return;
    usz new_cap = g_out_cap * 2;
    if (new_cap < g_out_len + needed) { new_cap = g_out_len + needed; }
    void* new_data = mem::realloc(g_out, (sz)new_cap);
    if (new_data == null) return;
    g_out = (char*)(new_data);
    g_out_cap = new_cap;
}

fn void out_write(String s) {
    out_ensure(s.len)!!;
    for (usz i = 0; i < s.len; i++) {
        g_out[g_out_len + i] = s[i];
    }
    g_out_len += s.len;
}

fn void out_write_int(int val) {
    if (val < 0) {
        out_ensure(1)!!;
        g_out[g_out_len] = '-';
        g_out_len++;
        val = -val;
    }
    if (val == 0) {
        out_ensure(1)!!;
        g_out[g_out_len] = '0';
        g_out_len++;
        return;
    }
    char[12] tmp;
    int pos = 12;
    while (val > 0) {
        pos--;
        tmp[pos] = (char)('0' + (val % 10));
        val = val / 10;
    }
    usz len = (usz)(12 - pos);
    out_ensure(len)!!;
    for (int i = pos; i < 12; i++) {
        g_out[g_out_len] = tmp[i];
        g_out_len++;
    }
}

fn void out_write_uint(uint val) {
    if (val == 0) {
        out_ensure(1)!!;
        g_out[g_out_len] = '0';
        g_out_len++;
        return;
    }
    char[12] tmp;
    int pos = 12;
    while (val > 0) {
        pos--;
        tmp[pos] = (char)('0' + (int)(val % 10));
        val = val / 10;
    }
    usz len = (usz)(12 - pos);
    out_ensure(len)!!;
    for (int i = pos; i < 12; i++) {
        g_out[g_out_len] = tmp[i];
        g_out_len++;
    }
}

fn void emit(String s) { out_write(s); }
fn void emit_int(int v) { out_write_int(v); }
fn void emit_uint(uint v) { out_write_uint(v); }
fn void emitln(String s) { out_write(s); out_ensure(1)!!; g_out[g_out_len] = '\n'; g_out_len++; }
fn void emitln2(String a, String b) { out_write(a); out_write(b); out_ensure(1)!!; g_out[g_out_len] = '\n'; g_out_len++; }
fn void nl() { out_ensure(1)!!; g_out[g_out_len] = '\n'; g_out_len++; }

// ===== Parsing =====

fn void parse_all() {
    while (g_pos < g_src.len) {
        skip_ws();
        if (g_pos >= g_src.len) { break; }
        if (match_kw("syntax")) { skip_semi(); }
        else if (match_kw("package")) { skip_semi(); }
        else if (match_kw("import")) { skip_semi(); }
        else if (match_kw("option")) { skip_semi(); }
        else if (match_kw("message")) { parse_message(); }
        else if (match_kw("enum")) { parse_enum(); }
        else if (match_kw("service")) { skip_block(); }
        else { g_pos++; }
    }
}

fn void parse_message() {
    skip_ws();
    String name = read_ident();
    skip_ws();
    if (g_pos >= g_src.len || g_src[g_pos] != '{') { return; }
    g_pos++;

    int idx = g_message_count;
    g_message_count++;
    g_messages[idx].name = name;
    g_messages[idx].field_count = 0;
    g_messages[idx].oneof_count = 0;

    while (true) {
        skip_ws();
        if (g_pos >= g_src.len) { break; }
        if (g_src[g_pos] == '}') { g_pos++; break; }
        if (match_kw("option")) { skip_semi(); }
        else if (match_kw("reserved")) { skip_semi(); }
        else if (match_kw("extensions")) { skip_semi(); }
        else if (match_kw("oneof")) { parse_oneof(idx); }
        else if (match_kw("message")) { parse_message(); }
        else if (match_kw("enum")) { parse_enum(); }
        else { parse_field(idx); }
    }
}

fn void parse_field(int msg_idx) {
    bool is_repeated = false;
    bool is_optional = false;
    if (match_kw("repeated")) { is_repeated = true; skip_ws(); }
    else if (match_kw("optional")) { is_optional = true; skip_ws(); }
    String type_name = read_type();
    if (type_name.len == 0) { return; }
    skip_ws();
    String name = read_ident();
    if (name.len == 0) { return; }
    skip_ws();
    if (g_pos < g_src.len && g_src[g_pos] == '=') { g_pos++; }
    skip_ws();
    uint number = (uint)(read_number());
    skip_semi();

    int fi = g_messages[msg_idx].field_count;
    g_messages[msg_idx].field_count++;
    g_messages[msg_idx].fields[fi].type_name = type_name;
    g_messages[msg_idx].fields[fi].name = name;
    g_messages[msg_idx].fields[fi].number = number;
    g_messages[msg_idx].fields[fi].is_repeated = is_repeated;
    g_messages[msg_idx].fields[fi].is_optional = is_optional;
}

fn void parse_oneof(int msg_idx) {
    skip_ws();
    String oneof_name = read_ident();
    skip_ws();
    if (g_pos >= g_src.len || g_src[g_pos] != '{') { return; }
    g_pos++;

    int oi = g_messages[msg_idx].oneof_count;
    g_messages[msg_idx].oneof_count++;
    g_messages[msg_idx].oneofs[oi].name = oneof_name;
    g_messages[msg_idx].oneofs[oi].variant_count = 0;

    while (true) {
        skip_ws();
        if (g_pos >= g_src.len) { break; }
        if (g_src[g_pos] == '}') { g_pos++; break; }
        if (match_kw("option")) { skip_semi(); continue; }
        String type_name = read_type();
        skip_ws();
        String vname = read_ident();
        skip_ws();
        if (g_pos < g_src.len && g_src[g_pos] == '=') { g_pos++; }
        skip_ws();
        uint number = (uint)(read_number());
        skip_semi();

        int vi = g_messages[msg_idx].oneofs[oi].variant_count;
        g_messages[msg_idx].oneofs[oi].variant_count++;
        g_messages[msg_idx].oneofs[oi].variants[vi].name = vname;
        g_messages[msg_idx].oneofs[oi].variants[vi].number = number;
        g_messages[msg_idx].oneofs[oi].variants[vi].type_name = type_name;
    }
}

fn void parse_enum() {
    skip_ws();
    String name = read_ident();
    skip_ws();
    if (g_pos >= g_src.len || g_src[g_pos] != '{') { return; }
    g_pos++;

    int idx = g_enum_count;
    g_enum_count++;
    g_enums[idx].name = name;
    g_enums[idx].value_count = 0;

    while (true) {
        skip_ws();
        if (g_pos >= g_src.len) { break; }
        if (g_src[g_pos] == '}') { g_pos++; break; }
        if (match_kw("option")) { skip_semi(); continue; }
        if (match_kw("reserved")) { skip_semi(); continue; }
        String vname = read_ident();
        skip_ws();
        if (g_pos < g_src.len && g_src[g_pos] == '=') { g_pos++; }
        skip_ws();
        int val = read_number();
        skip_semi();

        int vi = g_enums[idx].value_count;
        g_enums[idx].value_count++;
        g_enums[idx].value_names[vi] = vname;
        g_enums[idx].values[vi] = val;
    }
}

// ===== Lexer helpers =====

fn bool match_kw(String keyword) {
    if (g_pos + keyword.len > g_src.len) { return false; }
    for (usz i = 0; i < keyword.len; i++) {
        if (g_src[g_pos + i] != keyword[i]) { return false; }
    }
    usz end = g_pos + keyword.len;
    if (end < g_src.len) {
        char c = g_src[end];
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '_') { return false; }
    }
    g_pos = end;
    return true;
}

fn void skip_ws() {
    while (g_pos < g_src.len) {
        char c = g_src[g_pos];
        if (c == ' ' || c == '\t' || c == '\n' || c == '\r') { g_pos++; }
        else if (c == '/' && g_pos + 1 < g_src.len && g_src[g_pos + 1] == '/') {
            g_pos += 2;
            while (g_pos < g_src.len && g_src[g_pos] != '\n') { g_pos++; }
        }
        else if (c == '/' && g_pos + 1 < g_src.len && g_src[g_pos + 1] == '*') {
            g_pos += 2;
            while (g_pos + 1 < g_src.len) {
                if (g_src[g_pos] == '*' && g_src[g_pos + 1] == '/') { g_pos += 2; break; }
                g_pos++;
            }
            if (g_pos + 1 >= g_src.len) { g_pos = g_src.len; }
        }
        else { break; }
    }
}

fn String read_ident() {
    usz start = g_pos;
    while (g_pos < g_src.len) {
        char c = g_src[g_pos];
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '_') { g_pos++; }
        else { break; }
    }
    if (g_pos == start) { return ""; }
    usz end = g_pos;
    usz len = end - start;
    char[] buf = mem::new_array(char, (sz)len);
    for (usz i = 0; i < len; i++) {
        buf[i] = g_src[start + i];
    }
    return (String)(buf);
}

fn String read_type() {
    skip_ws();
    return read_ident();
}

fn int read_number() {
    int result = 0;
    bool negative = false;
    if (g_pos < g_src.len && g_src[g_pos] == '-') { negative = true; g_pos++; }
    while (g_pos < g_src.len) {
        char c = g_src[g_pos];
        if (c >= '0' && c <= '9') { result = result * 10 + (int)(c - '0'); g_pos++; }
        else { break; }
    }
    if (negative) { result = -result; }
    return result;
}

fn void skip_semi() {
    while (g_pos < g_src.len && g_src[g_pos] != ';') { g_pos++; }
    if (g_pos < g_src.len) { g_pos++; }
}

fn void skip_block() {
    int depth = 0;
    while (g_pos < g_src.len) {
        if (g_src[g_pos] == '{') { depth++; }
        else if (g_src[g_pos] == '}') { depth--; if (depth <= 0) { g_pos++; break; } }
        g_pos++;
    }
}

// ===== Type mapping =====

fn String c3_type(String t) {
    if (t == "int32") { return "int"; }
    if (t == "int64") { return "long"; }
    if (t == "uint32") { return "uint"; }
    if (t == "uint64") { return "ulong"; }
    if (t == "sint32") { return "int"; }
    if (t == "sint64") { return "long"; }
    if (t == "fixed32") { return "uint"; }
    if (t == "fixed64") { return "ulong"; }
    if (t == "sfixed32") { return "int"; }
    if (t == "sfixed64") { return "long"; }
    if (t == "float") { return "float"; }
    if (t == "double") { return "double"; }
    if (t == "bool") { return "bool"; }
    if (t == "string") { return "String"; }
    if (t == "bytes") { return "char[]"; }
    return t;
}

fn bool is_scalar(String t) {
    if (t == "int32") { return true; }
    if (t == "int64") { return true; }
    if (t == "uint32") { return true; }
    if (t == "uint64") { return true; }
    if (t == "sint32") { return true; }
    if (t == "sint64") { return true; }
    if (t == "fixed32") { return true; }
    if (t == "fixed64") { return true; }
    if (t == "sfixed32") { return true; }
    if (t == "sfixed64") { return true; }
    if (t == "float") { return true; }
    if (t == "double") { return true; }
    if (t == "bool") { return true; }
    if (t == "string") { return true; }
    if (t == "bytes") { return true; }
    return false;
}

fn bool is_msg_type(String t) {
    return !is_scalar(t);
}

fn bool is_packable(String t) {
    if (t == "string") { return false; }
    if (t == "bytes") { return false; }
    return is_scalar(t);
}

fn String enc_fn(String t) {
    if (t == "int32") { return "encode_int32"; }
    if (t == "int64") { return "encode_int64"; }
    if (t == "uint32") { return "encode_uint32"; }
    if (t == "uint64") { return "encode_uint64"; }
    if (t == "sint32") { return "encode_sint32"; }
    if (t == "sint64") { return "encode_sint64"; }
    if (t == "fixed32") { return "encode_fixed32"; }
    if (t == "fixed64") { return "encode_fixed64"; }
    if (t == "sfixed32") { return "encode_sfixed32"; }
    if (t == "sfixed64") { return "encode_sfixed64"; }
    if (t == "float") { return "encode_float"; }
    if (t == "double") { return "encode_double"; }
    if (t == "bool") { return "encode_bool"; }
    if (t == "string") { return "encode_string"; }
    if (t == "bytes") { return "encode_bytes"; }
    return "encode_int32";
}

fn String dec_fn(String t) {
    if (t == "int32") { return "field_int32"; }
    if (t == "int64") { return "field_int64"; }
    if (t == "uint32") { return "field_uint32"; }
    if (t == "uint64") { return "field_uint64"; }
    if (t == "sint32") { return "field_sint32"; }
    if (t == "sint64") { return "field_sint64"; }
    if (t == "fixed32") { return "field_fixed32"; }
    if (t == "fixed64") { return "field_fixed64"; }
    if (t == "sfixed32") { return "field_sfixed32"; }
    if (t == "sfixed64") { return "field_sfixed64"; }
    if (t == "float") { return "field_float"; }
    if (t == "double") { return "field_double"; }
    if (t == "bool") { return "field_bool"; }
    if (t == "string") { return "field_string"; }
    if (t == "bytes") { return "field_bytes"; }
    return "field_int32";
}

fn String to_upper(String s) {
    char[] buf = mem::new_array(char, (sz)s.len);
    for (usz i = 0; i < s.len; i++) {
        char c = s[i];
        if (c >= 'a' && c <= 'z') { buf[i] = (char)((int)c - 32); }
        else { buf[i] = c; }
    }
    return (String)(buf);
}

// ===== Code generation =====

fn void emit_struct_field(ProtoField* f) {
    if (f.is_repeated) {
        emit("    "); emit(c3_type(f.type_name)); emit("[] "); emit(f.name); emitln(";");
    } else if (f.is_optional) {
        emit("    "); emit(c3_type(f.type_name)); emit("* "); emit(f.name); emitln(";");
    } else {
        emit("    "); emit(c3_type(f.type_name)); emit(" "); emit(f.name); emitln(";");
    }
}

fn void emit_encode_field(ProtoField* f) {
    int n = (int)(f.number);
    if (f.is_repeated) {
        if (is_msg_type(f.type_name)) {
            emit("    foreach (item : self."); emit(f.name); emitln(") {");
            emitln("        buffer::WriteBuffer inner;");
            emitln("        inner.init();");
            emitln("        defer inner.free();");
            emitln("        item.encode(&inner)!!;");
            emit("        encoder::encode_message(buf, "); emit_int(n); emitln(", &inner)!!;");
            emitln("    }");
        } else if (is_packable(f.type_name)) {
            emit("    encoder::encode_packed_"); emit(f.type_name); emit("(buf, "); emit_int(n); emit(", self."); emit(f.name); emitln(")!!;");
        } else {
            emit("    foreach (item : self."); emit(f.name); emitln(") {");
            emit("        encoder::"); emit(enc_fn(f.type_name)); emit("(buf, "); emit_int(n); emitln(", item)!!;");
            emitln("    }");
        }
    } else if (f.is_optional) {
        emit("    if (self."); emit(f.name); emitln(" != null) {");
        if (is_msg_type(f.type_name)) {
            emit("        buffer::WriteBuffer inner_"); emit_int(n); emitln(";");
            emit("        inner_"); emit_int(n); emitln(".init();");
            emit("        defer inner_"); emit_int(n); emitln(".free();");
            emit("        (*self."); emit(f.name); emit(").encode(&inner_"); emit_int(n); emitln(")!!;");
            emit("        encoder::encode_message(buf, "); emit_int(n); emit(", &inner_"); emit_int(n); emitln(")!!;");
        } else {
            emit("        encoder::"); emit(enc_fn(f.type_name)); emit("(buf, "); emit_int(n); emit(", *self."); emit(f.name); emitln(")!!;");
        }
        emitln("    }");
    } else {
        if (is_msg_type(f.type_name)) {
            emit("    buffer::WriteBuffer inner_"); emit_int(n); emitln(";");
            emit("    inner_"); emit_int(n); emitln(".init();");
            emit("    defer inner_"); emit_int(n); emitln(".free();");
            emit("    self."); emit(f.name); emit(".encode(&inner_"); emit_int(n); emitln(")!!;");
            emit("    encoder::encode_message(buf, "); emit_int(n); emit(", &inner_"); emit_int(n); emitln(")!!;");
        } else {
            emit("    encoder::"); emit(enc_fn(f.type_name)); emit("(buf, "); emit_int(n); emit(", self."); emit(f.name); emitln(")!!;");
        }
    }
}

fn void emit_decode_field(ProtoField* f) {
    int n = (int)(f.number);
    emit("            case "); emit_int(n); emitln(":");
    if (f.is_repeated) {
        if (is_msg_type(f.type_name)) {
            emit("                "); emit(c3_type(f.type_name)); emitln(" item = {};");
            emitln("                item.decode(decoder::field_bytes(&f))!!;");
            emit("                self."); emit(f.name); emit(" = array::concat(mem, self."); emit(f.name); emit(", ("); emit(c3_type(f.type_name)); emitln("[]){ item });", );
        } else if (is_packable(f.type_name)) {
            emitln("                char[] packed = decoder::field_bytes(&f);");
            emitln("                buffer::ReadBuffer prb;");
            emitln("                prb.init(packed);");
            emitln("                while (prb.remaining() > 0) {");
            emitln("                    ulong v = prb.read_varint()!!;");
            emit("                    self."); emit(f.name); emit(" = array::concat(mem, self."); emit(f.name); emit(", ("); emit(c3_type(f.type_name)); emitln("[]){ ("); emit(c3_type(f.type_name)); emitln(")v });", );
            emitln("                }");
        } else {
            if (f.type_name == "string") {
                emit("                self."); emit(f.name); emit(" = array::concat(mem, self."); emit(f.name); emitln(", (String[]){ (String)(decoder::field_string(&f)) });", );
            } else {
                emit("                self."); emit(f.name); emit(" = array::concat(mem, self."); emit(f.name); emit(", ("); emit(c3_type(f.type_name)); emit("[]){ decoder::"); emit(dec_fn(f.type_name)); emitln("(&f) });", );
            }
        }
    } else if (f.is_optional) {
        if (is_msg_type(f.type_name)) {
            emit("                self."); emit(f.name); emit(" = mem::new("); emit(c3_type(f.type_name)); emitln(");");
            emit("                (*self."); emit(f.name); emitln(").decode(decoder::field_bytes(&f))!!;");
        } else {
            emit("                self."); emit(f.name); emit(" = mem::new("); emit(c3_type(f.type_name)); emitln(");");
            if (f.type_name == "string") {
                emit("                *self."); emit(f.name); emitln(" = (String)(decoder::field_string(&f));");
            } else {
                emit("                *self."); emit(f.name); emit(" = decoder::"); emit(dec_fn(f.type_name)); emitln("(&f);");
            }
        }
    } else {
        if (is_msg_type(f.type_name)) {
            emit("                self."); emit(f.name); emitln(".decode(decoder::field_bytes(&f))!!;");
        } else {
            if (f.type_name == "string") {
                emit("                self."); emit(f.name); emitln(" = (String)(decoder::field_string(&f));");
            } else {
                emit("                self."); emit(f.name); emit(" = decoder::"); emit(dec_fn(f.type_name)); emitln("(&f);");
            }
        }
    }
    emitln("                break;");
}

fn void emit_oneof_tag(ProtoMessage* msg, ProtoOneof* oneof) {
    emit("constdef "); emit(msg.name); emit("_"); emit(oneof.name); emitln("_tag : int {");
    emitln("    NONE = 0,");
    for (int i = 0; i < oneof.variant_count; i++) {
        emit("    "); emit(to_upper(oneof.variants[i].name)); emit(" = "); emit_int((int)(oneof.variants[i].number)); emitln(",");
    }
    emitln("}");
    nl();
}

fn void emit_encode_oneof(ProtoMessage* msg, ProtoOneof* oneof) {
    for (int i = 0; i < oneof.variant_count; i++) {
        ProtoOneofVariant* v = &oneof.variants[i];
        int n = (int)(v.number);
        emit("    if (self."); emit(oneof.name); emit("_tag == "); emit(msg.name); emit("_"); emit(oneof.name); emit("_tag."); emit(to_upper(v.name)); emit(" && self."); emit(v.name); emitln(" != null) {");
        if (is_msg_type(v.type_name)) {
            emit("        buffer::WriteBuffer inner_"); emit_int(n); emitln(";");
            emit("        inner_"); emit_int(n); emitln(".init();");
            emit("        defer inner_"); emit_int(n); emitln(".free();");
            emit("        (*self."); emit(v.name); emit(").encode(&inner_"); emit_int(n); emitln(")!!;");
            emit("        encoder::encode_message(buf, "); emit_int(n); emit(", &inner_"); emit_int(n); emitln(")!!;");
        } else {
            emit("        encoder::"); emit(enc_fn(v.type_name)); emit("(buf, "); emit_int(n); emit(", *self."); emit(v.name); emitln(")!!;");
        }
        emitln("    }");
    }
}

fn void emit_decode_oneof(ProtoMessage* msg, ProtoOneof* oneof) {
    for (int i = 0; i < oneof.variant_count; i++) {
        ProtoOneofVariant* v = &oneof.variants[i];
        int n = (int)(v.number);
        emit("            case "); emit_int(n); emitln(":");
        if (is_msg_type(v.type_name)) {
            emit("                self."); emit(v.name); emit(" = mem::new("); emit(c3_type(v.type_name)); emitln(");");
            emit("                (*self."); emit(v.name); emitln(").decode(decoder::field_bytes(&f))!!;");
        } else {
            emit("                self."); emit(v.name); emit(" = mem::new("); emit(c3_type(v.type_name)); emitln(");");
            if (v.type_name == "string") {
                emit("                *self."); emit(v.name); emitln(" = (String)(decoder::field_string(&f));");
            } else {
                emit("                *self."); emit(v.name); emit(" = decoder::"); emit(dec_fn(v.type_name)); emitln("(&f);");
            }
        }
        emit("                self."); emit(oneof.name); emit("_tag = "); emit(msg.name); emit("_"); emit(oneof.name); emit("_tag."); emit(to_upper(v.name)); emitln(";");
        emitln("                break;");
    }
}

// ===== Main =====

fn int main(String[] args) {
    if (args.len < 3) {
        io::eprintn("usage: proto_gen <file.proto> <output.c3> [module_name] [import_prefix]");
        io::eprintn("");
        io::eprintn("  <file.proto>       Path to the .proto schema file");
        io::eprintn("  <output.c3>        Path to write the generated C3 file");
        io::eprintn("  [module_name]      Module declaration for the output (default: proto_generated)");
        io::eprintn("  [import_prefix]    Import prefix for protobuf libs (default: vski::protobuf)");
        return 1;
    }

    String proto_path = args[1];
    String output_path = args[2];
    String module_name = args.len > 3 ? args[3] : "proto_generated";
    String import_prefix = args.len > 4 ? args[4] : "vski::protobuf";

    char[]? maybe_data = file::load(mem, proto_path);
    if (catch maybe_data) {
        io::eprintf("error: cannot read '%s'\n", proto_path);
        return 1;
    }
    char[] data = maybe_data;
    defer mem::free(data.ptr);
    g_src = data;
    g_pos = 0;
    g_message_count = 0;
    g_enum_count = 0;

    parse_all();

    out_init();
    defer out_free();

    // Module header
    emit("module "); emit(module_name); emitln(";");
    nl();
    emit("import "); emit(import_prefix); emitln("::buffer;");
    emit("import "); emit(import_prefix); emitln("::encoder;");
    emit("import "); emit(import_prefix); emitln("::decoder;");
    emitln("import std::core::mem;");
    emitln("import std::core::array;");
    nl();

    // Enums
    for (int ei = 0; ei < g_enum_count; ei++) {
        ProtoEnum* e = &g_enums[ei];
        emit("constdef "); emit(e.name); emitln(" : int {");
        for (int vi = 0; vi < e.value_count; vi++) {
            emit("    "); emit(e.value_names[vi]); emit(" = "); emit_int(e.values[vi]); emitln(",");
        }
        emitln("}");
        nl();
    }

    // Struct definitions
    for (int mi = 0; mi < g_message_count; mi++) {
        ProtoMessage* msg = &g_messages[mi];
        emit("struct "); emit(msg.name); emitln(" {");
        bool has_fields = msg.field_count > 0 || msg.oneof_count > 0;
        for (int fi = 0; fi < msg.field_count; fi++) {
            emit_struct_field(&msg.fields[fi]);
        }
        for (int oi = 0; oi < msg.oneof_count; oi++) {
            ProtoOneof* oneof = &msg.oneofs[oi];
            nl();
            emit("    "); emit(msg.name); emit("_"); emit(oneof.name); emit("_tag "); emit(oneof.name); emitln("_tag;");
            for (int vi = 0; vi < oneof.variant_count; vi++) {
                emit("    "); emit(c3_type(oneof.variants[vi].type_name)); emit("* "); emit(oneof.variants[vi].name); emitln(";");
            }
        }
        if (!has_fields) {
            emitln("    int _reserved;");
        }
        emitln("}");
        nl();
    }

    // Oneof tag constdefs
    for (int mi = 0; mi < g_message_count; mi++) {
        ProtoMessage* msg = &g_messages[mi];
        for (int oi = 0; oi < msg.oneof_count; oi++) {
            emit_oneof_tag(msg, &msg.oneofs[oi]);
        }
    }

    // Encode methods
    for (int mi = 0; mi < g_message_count; mi++) {
        ProtoMessage* msg = &g_messages[mi];
        if (msg.field_count == 0 && msg.oneof_count == 0) {
            emit("fn void? "); emit(msg.name); emitln(".encode(&self, buffer::WriteBuffer* buf) {");
            emitln("}");
            nl();
            continue;
        }
        emit("fn void? "); emit(msg.name); emitln(".encode(&self, buffer::WriteBuffer* buf) {");
        for (int fi = 0; fi < msg.field_count; fi++) {
            emit_encode_field(&msg.fields[fi]);
        }
        for (int oi = 0; oi < msg.oneof_count; oi++) {
            emit_encode_oneof(msg, &msg.oneofs[oi]);
        }
        emitln("}");
        nl();
    }

    // Decode methods
    for (int mi = 0; mi < g_message_count; mi++) {
        ProtoMessage* msg = &g_messages[mi];
        if (msg.field_count == 0 && msg.oneof_count == 0) {
            emit("fn void? "); emit(msg.name); emitln(".decode(&self, char[] data) {");
            emitln("}");
            nl();
            continue;
        }
        emit("fn void? "); emit(msg.name); emitln(".decode(&self, char[] data) {");
        emitln("    buffer::ReadBuffer rbuf;");
        emitln("    rbuf.init(data);");
        emitln("    while (rbuf.remaining() > 0) {");
        emitln("        decoder::Field? maybe_f = decoder::read_field(&rbuf);");
        emitln("        if (catch maybe_f) { return; }");
        emitln("        decoder::Field f = maybe_f;");
        emitln("        switch (f.number) {");
        for (int fi = 0; fi < msg.field_count; fi++) {
            emit_decode_field(&msg.fields[fi]);
        }
        for (int oi = 0; oi < msg.oneof_count; oi++) {
            emit_decode_oneof(msg, &msg.oneofs[oi]);
        }
        emitln("            default:");
        emitln("                decoder::decode_skip_field(&rbuf, f.wire_type)!!;");
        emitln("        }");
        emitln("    }");
        emitln("}");
        nl();
    }

    // Write output file
    char[] output_slice = g_out[:g_out_len];
    if (catch file::save(output_path, output_slice)) {
        io::eprintf("error: cannot write to '%s'\n", output_path);
        return 1;
    }

    io::printf("generated %d messages, %d enums -> %s\n", g_message_count, g_enum_count, output_path);
    return 0;
}
