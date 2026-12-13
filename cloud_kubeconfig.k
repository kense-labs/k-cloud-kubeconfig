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

// ---- k8s.io/apiserver EncryptionConfiguration & Union Authorization ----

let ENC_IDENTITY:  i32 = 0;
let ENC_AESCBC:    i32 = 1;
let ENC_SECRETBOX: i32 = 2;

let AUTHZ_NO_OPINION: i32 = 0;
let AUTHZ_ALLOW:      i32 = 1;
let AUTHZ_DENY:       i32 = 2;

struct EncKey {
    name:       u8[..128] = "",
    secret_b64: u8[..128] = "",
}

struct EncConfig {
    enabled:  bool        = true,
    provider: i32         = 1,
    keys:     EncKey[>..] = [],
}

fn b64_val(c: u8) -> i32 {
    if c >= 'A' && c <= 'Z' { return (c - 'A') as i32; }
    if c >= 'a' && c <= 'z' { return (c - 'a') as i32 + 26; }
    if c >= '0' && c <= '9' { return (c - '0') as i32 + 52; }
    if c == '+' { return 62; }
    if c == '/' { return 63; }
    return -1;
}

fn b64_is_32bytes(s: const u8[:]) -> bool {
    if s.len != 44 || s[43] != '=' { return false; }
    for i in 43 {
        if b64_val(s[i]) < 0 { return false; }
    }
    return (b64_val(s[42]) & 3) == 0;
}

fn valid_enc_name(s: const u8[:]) -> bool {
    if s.len == 0 || s.len > 128 { return false; }
    for c in s {
        if c <= 32 || c >= 127 || c == '"' || c == '\\' { return false; }
    }
    return true;
}

fn enc_keys_valid(keys: const EncKey[:]) -> bool {
    if keys.len == 0 || keys.len > 8 { return false; }
    for i in keys.len {
        if !valid_enc_name(keys[i].name[..]) || !b64_is_32bytes(keys[i].secret_b64[..]) { return false; }
        for j in i {
            if keys[i].name[..] == keys[j].name[..] { return false; }
        }
    }
    return true;
}

fn enc_provider_name(p: i32) -> const u8[:] {
    if p == ENC_AESCBC { return "aescbc"; }
    if p == ENC_SECRETBOX { return "secretbox"; }
    return "identity";
}

fn append_cipher_provider(out: u8[>..]&, pname: const u8[:], keys: const EncKey[:]) {
    format(out, "{\"", pname, "\":{\"keys\":[");
    for i in keys.len {
        if i > 0 { out.append(","); }
        format(out, "{\"name\":\"", keys[i].name[..], "\",\"secret\":\"", keys[i].secret_b64[..], "\"}");
    }
    out.append("]}}");
}

fn encryption_config_render(cfg: const EncConfig&, out: u8[>..]&) -> bool {
    if cfg.provider != ENC_IDENTITY && cfg.provider != ENC_AESCBC && cfg.provider != ENC_SECRETBOX { return false; }
    if cfg.provider == ENC_IDENTITY {
        if cfg.enabled || cfg.keys.len != 0 { return false; }
    } else {
        if !enc_keys_valid(cfg.keys[..]) { return false; }
    }
    var tmp: u8[>..] = [];
    tmp.append("{\"apiVersion\":\"apiserver.config.k8s.io/v1\",\"kind\":\"EncryptionConfiguration\",\"resources\":[{\"resources\":[\"secrets\"],\"providers\":[");
    if cfg.provider == ENC_IDENTITY {
        tmp.append("{\"identity\":{}}");
    } else if cfg.enabled {
        append_cipher_provider(tmp, enc_provider_name(cfg.provider), cfg.keys[..]);
        tmp.append(",{\"identity\":{}}");
    } else {
        tmp.append("{\"identity\":{}},");
        append_cipher_provider(tmp, enc_provider_name(cfg.provider), cfg.keys[..]);
    }
    tmp.append("]}]}");
    out.clear();
    out.append(tmp[..]);
    return true;
}

fn parse_cipher_keys(p: const val::Pool&, obj_id: i64, keys: EncKey[>..]&) -> bool {
    if obj_id < 0 || p.vals[obj_id].kind != val::KIND_OBJ { return false; }
    let karr = val::obj_get(p, obj_id, "keys");
    if karr < 0 || p.vals[karr].kind != val::KIND_ARR { return false; }
    let n = val::arr_len(p, karr);
    if n <= 0 || n > 8 { return false; }
    var parsed: EncKey[>..] = [];
    for i in n {
        let item = val::arr_get(p, karr, i);
        if item < 0 || p.vals[item].kind != val::KIND_OBJ { return false; }
        let name = val::obj_get_str(p, item, "name");
        let secret = val::obj_get_str(p, item, "secret");
        if !valid_enc_name(name) || !b64_is_32bytes(secret) { return false; }
        for j in parsed.len {
            if parsed[j].name[..] == name { return false; }
        }
        parsed.push(EncKey { name: name, secret_b64: secret });
    }
    keys.clear();
    for item in parsed { keys.push(item); }
    return true;
}

fn encryption_config_parse(text: const u8[:], out: EncConfig&) -> bool {
    if text.len == 0 || text.len > 1048576 || contains(text, 0) { return false; }
    var p = val::Pool { .. };
    let root, err = yaml::parse(p, text);
    if err.len > 0 || root < 0 || p.vals[root].kind != val::KIND_OBJ { return false; }
    if val::obj_get_str(p, root, "apiVersion") != "apiserver.config.k8s.io/v1" { return false; }
    if val::obj_get_str(p, root, "kind") != "EncryptionConfiguration" { return false; }
    let res_arr = val::obj_get(p, root, "resources");
    if res_arr < 0 || p.vals[res_arr].kind != val::KIND_ARR || val::arr_len(p, res_arr) < 1 { return false; }
    let r0 = val::arr_get(p, res_arr, 0);
    if r0 < 0 || p.vals[r0].kind != val::KIND_OBJ { return false; }
    let names = val::obj_get(p, r0, "resources");
    if names < 0 || p.vals[names].kind != val::KIND_ARR { return false; }
    var has_secrets = false;
    for i in val::arr_len(p, names) {
        if val::as_str(p, val::arr_get(p, names, i)) == "secrets" { has_secrets = true; }
    }
    if !has_secrets { return false; }
    let provs = val::obj_get(p, r0, "providers");
    if provs < 0 || p.vals[provs].kind != val::KIND_ARR { return false; }
    let plen = val::arr_len(p, provs);
    if plen < 1 || plen > 3 { return false; }

    var saw_identity = false;
    var saw_aescbc = false;
    var saw_secretbox = false;
    var enabled = false;
    var primary_provider = ENC_IDENTITY;
    var primary_keys: EncKey[>..] = [];

    for i in plen {
        let entry = val::arr_get(p, provs, i);
        if entry < 0 || p.vals[entry].kind != val::KIND_OBJ || p.vals[entry].count != 1 { return false; }
        let e = p.vals[entry].first;
        if e < 0 { return false; }
        let k = val::sget(p, p.entries[e].key);
        let v = p.entries[e].val;
        if k == "identity" {
            if saw_identity || v < 0 || p.vals[v].kind != val::KIND_OBJ { return false; }
            saw_identity = true;
            if i == 0 { enabled = false; }
        } else if k == "aescbc" || k == "secretbox" {
            let pid = if k == "aescbc" { ENC_AESCBC } else { ENC_SECRETBOX };
            if pid == ENC_AESCBC && saw_aescbc { return false; }
            if pid == ENC_SECRETBOX && saw_secretbox { return false; }
            var ks: EncKey[>..] = [];
            if !parse_cipher_keys(p, v, ks) { return false; }
            if pid == ENC_AESCBC { saw_aescbc = true; } else { saw_secretbox = true; }
            if i == 0 {
                enabled = true;
                primary_provider = pid;
                primary_keys.clear();
                for item in ks { primary_keys.push(item); }
            } else if primary_provider == ENC_IDENTITY {
                primary_provider = pid;
                primary_keys.clear();
                for item in ks { primary_keys.push(item); }
            }
        } else {
            return false;
        }
    }
    out.enabled = enabled;
    out.provider = primary_provider;
    out.keys.clear();
    for item in primary_keys { out.keys.push(item); }
    return true;
}

fn authz_union(decisions: const i32[:]) -> i32 {
    for d in decisions {
        if d < AUTHZ_NO_OPINION || d > AUTHZ_DENY { return AUTHZ_DENY; }
    }
    for d in decisions {
        if d == AUTHZ_ALLOW { return AUTHZ_ALLOW; }
        if d == AUTHZ_DENY { return AUTHZ_DENY; }
    }
    return AUTHZ_DENY;
}

// ---- k8s.io/kubelet KubeletConfiguration ----

struct KubeletConfig {
    cgroup_driver:  u8[..32]  = "systemd",
    cluster_domain: u8[..128] = "cluster.local",
    cluster_dns:    u8[..64]  = "10.43.0.10",
    max_pods:       i64       = 110,
    anonymous_auth: bool      = false,
    authz_mode:     u8[..32]  = "Webhook",
    read_only_port: i64       = 0,
}

fn valid_domain(s: const u8[:]) -> bool {
    if s.len == 0 || s.len > 128 || s[0] == '.' || s[0] == '-' || s[s.len - 1] == '.' || s[s.len - 1] == '-' { return false; }
    var prev: u8 = 0;
    for c in s {
        if (c < 'a' || c > 'z') && !ascii::is_digit(c) && c != '-' && c != '.' { return false; }
        if c == '.' && prev == '.' { return false; }
        prev = c;
    }
    return true;
}

fn valid_dns_ip(s: const u8[:]) -> bool {
    if s.len < 2 || s.len > 64 { return false; }
    var has_sep = false;
    for c in s {
        let hex = (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F');
        if !hex && c != '.' && c != ':' { return false; }
        if c == '.' || c == ':' { has_sep = true; }
    }
    return has_sep;
}

fn kubelet_config_render(cfg: const KubeletConfig&, out: u8[>..]&) -> bool {
    if cfg.cgroup_driver[..] != "systemd" && cfg.cgroup_driver[..] != "cgroupfs" { return false; }
    if cfg.max_pods < 1 || cfg.max_pods > 500 { return false; }
    if cfg.read_only_port < 0 || cfg.read_only_port > 65535 { return false; }
    if cfg.authz_mode[..] != "Webhook" && cfg.authz_mode[..] != "AlwaysAllow" { return false; }
    if cfg.anonymous_auth && cfg.authz_mode[..] == "AlwaysAllow" { return false; }
    if !valid_domain(cfg.cluster_domain[..]) || !valid_dns_ip(cfg.cluster_dns[..]) { return false; }
    var tmp: u8[>..] = [];
    let anon_str = if cfg.anonymous_auth { "true" } else { "false" };
    format(tmp, "{\"apiVersion\":\"kubelet.config.k8s.io/v1beta1\",\"kind\":\"KubeletConfiguration\",\"cgroupDriver\":\"",
        cfg.cgroup_driver[..], "\",\"clusterDomain\":\"", cfg.cluster_domain[..], "\",\"clusterDNS\":[\"",
        cfg.cluster_dns[..], "\"],\"maxPods\":", cfg.max_pods, ",\"readOnlyPort\":", cfg.read_only_port,
        ",\"authentication\":{\"anonymous\":{\"enabled\":", anon_str,
        "},\"webhook\":{\"enabled\":true}},\"authorization\":{\"mode\":\"", cfg.authz_mode[..], "\"}}");
    out.clear();
    out.append(tmp[..]);
    return true;
}

// ---- k8s.io/cli-runtime & k8s.io/kubectl table rendering & multi-KUBECONFIG ----

fn cell_safe(s: const u8[:]) -> bool {
    for c in s {
        if c == 0 || c == '\n' || c == '\r' { return false; }
    }
    return true;
}

fn table_render(headers: const u8[:][:], rows: const u8[:][:], out: u8[>..]&) -> bool {
    let cols = headers.len;
    if cols == 0 || cols > 16 || rows.len % cols != 0 { return false; }
    var widths: i64[16] = [0; 16];
    for c in cols {
        if !cell_safe(headers[c]) { return false; }
        widths[c] = headers[c].len;
    }
    for i in rows.len {
        if !cell_safe(rows[i]) { return false; }
        let c = i % cols;
        if rows[i].len > widths[c] { widths[c] = rows[i].len; }
    }
    var tmp: u8[>..] = [];
    for c in cols {
        tmp.append(headers[c]);
        if c + 1 < cols {
            let spaces = (widths[c] - headers[c].len) + 3;
            for _ in spaces { tmp.push(' '); }
        }
    }
    tmp.push('\n');
    let nrows = rows.len / cols;
    for r in nrows {
        for c in cols {
            let cell = rows[r * cols + c];
            tmp.append(cell);
            if c + 1 < cols {
                let spaces = (widths[c] - cell.len) + 3;
                for _ in spaces { tmp.push(' '); }
            }
        }
        tmp.push('\n');
    }
    out.clear();
    out.append(tmp[..]);
    return true;
}

fn valid_server_url(server: const u8[:]) -> bool {
    if server.len > 1024 || contains(server, 64) || contains(server, 35) || contains(server, 63) { return false; }
    let start = if starts_with(server, "https://") { 8 } else if starts_with(server, "http://") { 7 } else { 0 };
    if start == 0 || server.len <= start || server[start] == '/' { return false; }
    for c in server { if c <= 32 || c == 127 { return false; } }
    return true;
}

fn kubeconfig_resolve_list(docs: const u8[:][:], out: Context&) -> i64 {
    if docs.len == 0 || docs.len > 16 { return 1; }
    var non_empty: i64       = 0;
    var cur_name:  u8[..255] = "";
    for i in docs.len {
        let t = docs[i];
        if t.len == 0 { continue; }
        if t.len > 1048576 || contains(t, 0) { return 1; }
        var p = val::Pool { .. };
        let r, err = yaml::parse(p, t);
        if err.len > 0 || r < 0 || p.vals[r].kind != val::KIND_OBJ { return 1; }
        non_empty += 1;
        if cur_name.len == 0 {
            let nm = val::obj_get_str(p, r, "current-context");
            if nm.len > 0 {
                if nm.len > 255 { return 2; }
                cur_name = nm;
            }
        }
    }
    if non_empty == 0 { return 1; }
    if cur_name.len == 0 { return 2; }

    var found_ctx = false;
    var cluster: u8[..255] = "";
    var ns:      u8[..63]  = "";
    var user:    u8[..255] = "";
    for i in docs.len {
        if docs[i].len == 0 { continue; }
        var p = val::Pool { .. };
        let r, _ = yaml::parse(p, docs[i]);
        let ctx = lookup(p, r, "contexts", "context", cur_name[..]);
        if ctx >= 0 {
            let cl = val::obj_get_str(p, ctx, "cluster");
            let nsv = val::obj_get_str(p, ctx, "namespace");
            let u = val::obj_get_str(p, ctx, "user");
            if cl.len > 255 || nsv.len > 63 || u.len > 255 { return 5; }
            cluster = cl; ns = nsv; user = u;
            found_ctx = true;
            break;
        }
    }
    if !found_ctx { return 2; }

    var found_cluster = false;
    var server: u8[..1024] = "";
    for i in docs.len {
        if docs[i].len == 0 { continue; }
        var p = val::Pool { .. };
        let r, _ = yaml::parse(p, docs[i]);
        let ref = lookup(p, r, "clusters", "cluster", cluster[..]);
        if ref >= 0 {
            let sv = val::obj_get_str(p, ref, "server");
            if sv.len > 1024 { return 5; }
            server = sv;
            found_cluster = true;
            break;
        }
    }
    if !found_cluster { return 3; }

    if user.len > 0 {
        var found_user = false;
        for i in docs.len {
            if docs[i].len == 0 { continue; }
            var p = val::Pool { .. };
            let r, _ = yaml::parse(p, docs[i]);
            if lookup(p, r, "users", "user", user[..]) >= 0 { found_user = true; break; }
        }
        if !found_user { return 4; }
    }
    if !valid_server_url(server[..]) { return 5; }
    if ns.len > 0 && !valid_ns(ns[..]) { return 5; }
    out = Context {
        name:    cur_name[..],
        cluster: cluster[..],
        ns:      if ns.len == 0 { "default" } else { ns[..] },
        user:    user[..],
        server:  server[..],
    };
    return 0;
}

// ---- sigs.k8s.io/cri-tools crictl.yaml ----

struct CrictlConfig {
    runtime_endpoint:     u8[..256] = "",
    image_endpoint:       u8[..256] = "",
    timeout:              i64       = 10,
    debug:                bool      = false,
    pull_image_on_create: bool      = false,
}

fn valid_cri_endpoint(ep: const u8[:]) -> bool {
    if ep.len <= 8 || ep.len > 256 || !starts_with(ep, "unix:///") { return false; }
    for i in ep.len {
        let c = ep[i];
        if c <= 32 || c >= 127 { return false; }
        if i + 1 < ep.len && c == '.' && ep[i + 1] == '.' { return false; }
    }
    return true;
}

fn crictl_config_parse(yaml_text: const u8[:], out: CrictlConfig&) -> bool {
    if yaml_text.len == 0 || yaml_text.len > 65536 || contains(yaml_text, 0) { return false; }
    var p = val::Pool { .. };
    let root, err = yaml::parse(p, yaml_text);
    if err.len > 0 || root < 0 || p.vals[root].kind != val::KIND_OBJ { return false; }
    let rt = val::obj_get_str(p, root, "runtime-endpoint");
    if !valid_cri_endpoint(rt) { return false; }
    let img_id = val::obj_get(p, root, "image-endpoint");
    var img: u8[..256] = rt;
    if img_id >= 0 {
        if p.vals[img_id].kind != val::KIND_STR { return false; }
        let s = val::as_str(p, img_id);
        if s.len > 0 {
            if !valid_cri_endpoint(s) { return false; }
            img = s;
        }
    }
    var timeout: i64 = 10;
    let tid = val::obj_get(p, root, "timeout");
    if tid >= 0 {
        if p.vals[tid].kind != val::KIND_INT { return false; }
        timeout = p.vals[tid].ival;
        if timeout < 1 || timeout > 300 { return false; }
    }
    var debug = false;
    let did = val::obj_get(p, root, "debug");
    if did >= 0 {
        if p.vals[did].kind != val::KIND_BOOL { return false; }
        debug = p.vals[did].bval;
    }
    var pull = false;
    let pid = val::obj_get(p, root, "pull-image-on-create");
    if pid >= 0 {
        if p.vals[pid].kind != val::KIND_BOOL { return false; }
        pull = p.vals[pid].bval;
    }
    out = CrictlConfig {
        runtime_endpoint:     rt,
        image_endpoint:       img[..],
        timeout:              timeout,
        debug:                debug,
        pull_image_on_create: pull,
    };
    return true;
}
