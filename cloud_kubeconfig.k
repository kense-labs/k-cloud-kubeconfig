namespace cloud_kubeconfig;
import std;
import .internal.yaml;
import .internal.val;
struct Context { name: u8[..255] = "", cluster: u8[..255] = "", ns: u8[..63] = "", user: u8[..255] = "", server: u8[..1024] = "" }
fn kubeconfig_diagnostic(rc: i64) -> const u8[:] {
    if rc == 0 { return "ok"; } if rc == 1 { return "invalid configuration"; } if rc == 2 { return "context unavailable"; }
    if rc == 3 { return "cluster unavailable"; } if rc == 4 { return "user unavailable"; } return "invalid server or namespace";
}
fn lookup(p: const val::Pool&, root: i64, list: const u8[:], key: const u8[:], name: const u8[:]) -> i64 {
    let array = val::obj_get(p, root, list); if array < 0 || p.vals[array].kind != val::KIND_ARR || name.len == 0 || name.len > 255 { return -1; }
    var result = -1;
    for i in val::arr_len(p, array) {
        let entry = val::arr_get(p, array, i);
        if val::obj_get_str(p, entry, "name") == name {
            if result >= 0 { return -1; }
            result = val::obj_get(p, entry, key);
            if result < 0 || p.vals[result].kind != val::KIND_OBJ { return -1; }
        }
    }
    return result;
}
fn valid_ns(s: const u8[:]) -> bool {
    if s.len == 0 || s.len > 63 || s[0] == '-' || s[s.len - 1] == '-' { return false; }
    for c in s { if (c < 'a' || c > 'z') && !ascii::is_digit(c) && c != '-' { return false; } }
    return true;
}
fn current_context(text: const u8[:], out: Context&) -> i64 {
    if text.len == 0 || text.len > 1048576 || contains(text, 0) { return 1; }
    var p = val::Pool { .. }; let root, err = yaml::parse(p, text);
    if err.len > 0 || root < 0 || p.vals[root].kind != val::KIND_OBJ { return 1; }
    let name = val::obj_get_str(p, root, "current-context");
    let ctx = lookup(p, root, "contexts", "context", name); if ctx < 0 { return 2; }
    let cluster = val::obj_get_str(p, ctx, "cluster"); let ns = val::obj_get_str(p, ctx, "namespace");
    let user = val::obj_get_str(p, ctx, "user");
    let ref = lookup(p, root, "clusters", "cluster", cluster); if ref < 0 { return 3; }
    if user.len > 0 && lookup(p, root, "users", "user", user) < 0 { return 4; }
    let server = val::obj_get_str(p, ref, "server");
    if server.len > 1024 || contains(server, 64) || contains(server, 35) || contains(server, 63) { return 5; }
    let start = if starts_with(server, "https://") { 8 } else if starts_with(server, "http://") { 7 } else { 0 };
    if start == 0 || server.len <= start || server[start] == '/' { return 5; }
    for c in server { if c <= 32 || c == 127 { return 5; } }
    if ns.len > 0 && !valid_ns(ns) { return 5; }
    out = Context { name, cluster, if ns.len == 0 { "default" } else { ns }, user, server }; return 0;
}
