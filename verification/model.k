import std;
import cloud_kubeconfig from "..";
fn law(index: i64, expected: bool, actual: bool, post: bool) {
    print(index, " ", if expected { 1 } else { 0 }, " ", if actual { 1 } else { 0 }, " ", if post { 1 } else { 0 });
}
fn main() {
    var k = 0;
    for id in ["dev", "prod"] { for clusters in 3 { for contexts in 3 { for transport in ["https://", "http://", "file://"] {
        var data = str("current-context: ", id, "\ncontexts:");
        if contexts == 0 { data.append(" []"); }
        for i in contexts { data.append("\n  - name: dev\n    context: {cluster: k}"); }
        data.append("\nclusters:"); if clusters == 0 { data.append(" []"); }
        for i in clusters { format(data, "\n  - name: k\n    cluster: {server: '", transport, "localhost:8080'}"); }
        var result = cloud_kubeconfig::Context { name: "before", .. };
        let ok = cloud_kubeconfig::current_context(data, result) == 0;
        let want = id == "dev" && clusters == 1 && contexts == 1 && transport != "file://";
        law(k, want, ok, if ok { result.ns[..] == "default" && result.cluster[..] == "k" } else { result.name[..] == "before" }); k += 1;
    } } } }

    // 48 EncryptionConfiguration observations (32 render+roundtrip + 16 direct parse)
    let k32a = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
    let k32b = "QkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkI=";
    let kbad = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA==";
    for en_i in 2 {
        let en = en_i == 1;
        for pid in [0, 1, 2, 9] {
            for km in 4 {
                var keys: cloud_kubeconfig::EncKey[>..] = [];
                if km == 1 { keys.push(cloud_kubeconfig::EncKey { name: "k1", secret_b64: k32a }); }
                else if km == 2 {
                    keys.push(cloud_kubeconfig::EncKey { name: "k1", secret_b64: k32a });
                    keys.push(cloud_kubeconfig::EncKey { name: "k2", secret_b64: k32b });
                } else if km == 3 {
                    keys.push(cloud_kubeconfig::EncKey { name: "k1", secret_b64: kbad });
                }
                let cfg = cloud_kubeconfig::EncConfig { enabled: en, provider: pid as i32, keys: copy(keys) };
                var doc: u8[>..] = str("unchanged");
                let ok = cloud_kubeconfig::encryption_config_render(cfg, doc);
                let want = if pid == 0 { !en && km == 0 } else if pid == 1 || pid == 2 { km == 1 || km == 2 } else { false };
                var post = false;
                if ok {
                    var parsed = cloud_kubeconfig::EncConfig { .. };
                    let pok = cloud_kubeconfig::encryption_config_parse(doc[..], parsed);
                    post = pok && parsed.enabled == en && parsed.provider == (pid as i32) && parsed.keys.len == cfg.keys.len;
                } else {
                    post = doc[..] == "unchanged";
                }
                law(k, want, ok, post); k += 1;
            }
        }
    }
    let parse_docs: const u8[:][] = [
        "{\"apiVersion\":\"apiserver.config.k8s.io/v1\",\"kind\":\"EncryptionConfiguration\",\"resources\":[{\"resources\":[\"secrets\"],\"providers\":[{\"aescbc\":{\"keys\":[{\"name\":\"k1\",\"secret\":\"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=\"}]}},{\"identity\":{}}]}]}",
        "{\"apiVersion\":\"apiserver.config.k8s.io/v1\",\"kind\":\"EncryptionConfiguration\",\"resources\":[{\"resources\":[\"secrets\"],\"providers\":[{\"secretbox\":{\"keys\":[{\"name\":\"k1\",\"secret\":\"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=\"}]}},{\"identity\":{}}]}]}",
        "{\"apiVersion\":\"apiserver.config.k8s.io/v1\",\"kind\":\"EncryptionConfiguration\",\"resources\":[{\"resources\":[\"secrets\"],\"providers\":[{\"identity\":{}},{\"aescbc\":{\"keys\":[{\"name\":\"k1\",\"secret\":\"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=\"}]}}]}]}",
        "{\"apiVersion\":\"apiserver.config.k8s.io/v1\",\"kind\":\"EncryptionConfiguration\",\"resources\":[{\"resources\":[\"secrets\"],\"providers\":[{\"identity\":{}}]}]}",
        "{\"apiVersion\":\"apiserver.config.k8s.io/v1\",\"kind\":\"EncryptionConfiguration\",\"resources\":[{\"resources\":[\"secrets\"],\"providers\":[{\"aescbc\":{\"keys\":[{\"name\":\"k1\",\"secret\":\"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=\"}]}},{\"secretbox\":{\"keys\":[{\"name\":\"k2\",\"secret\":\"QkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkI=\"}]}},{\"identity\":{}}]}]}",
        "{\"apiVersion\":\"apiserver.config.k8s.io/v1\",\"kind\":\"EncryptionConfiguration\",\"resources\":[{\"resources\":[\"secrets\"],\"providers\":[{\"aesgcm\":{\"keys\":[{\"name\":\"k1\",\"secret\":\"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=\"}]}}]}]}",
        "{\"apiVersion\":\"apiserver.config.k8s.io/v1\",\"kind\":\"EncryptionConfiguration\",\"resources\":[{\"resources\":[\"secrets\"],\"providers\":[{\"kms\":{\"name\":\"v\"}}]}]}",
        "{\"apiVersion\":\"apiserver.config.k8s.io/v1\",\"kind\":\"EncryptionConfiguration\",\"resources\":[{\"resources\":[\"secrets\"],\"providers\":[{\"aescbc\":{\"keys\":[{\"name\":\"k1\",\"secret\":\"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=\"}]}},{\"secretbox\":{\"keys\":[{\"name\":\"k2\",\"secret\":\"QkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkI=\"}]}},{\"identity\":{}},{\"identity\":{}}]}]}",
        "{\"apiVersion\":\"apiserver.config.k8s.io/v1\",\"kind\":\"EncryptionConfiguration\",\"resources\":[{\"resources\":[\"secrets\"],\"providers\":[{\"aescbc\":{\"keys\":[{\"name\":\"k1\",\"secret\":\"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=\"},{\"name\":\"k1\",\"secret\":\"QkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkI=\"}]}}]}]}",
        "{\"apiVersion\":\"apiserver.config.k8s.io/v1\",\"kind\":\"EncryptionConfiguration\",\"resources\":[{\"resources\":[\"secrets\"],\"providers\":[{\"aescbc\":{\"keys\":[{\"name\":\"k1\",\"secret\":\"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA==\"}]}}]}]}",
        "{\"apiVersion\":\"apiserver.config.k8s.io/v1\",\"kind\":\"EncryptionConfiguration\",\"resources\":[{\"resources\":[\"secrets\"],\"providers\":[{\"aescbc\":{\"keys\":[{\"name\":\"k1\",\"secret\":\"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA\"}]}}]}]}",
        "{\"apiVersion\":\"apiserver.config.k8s.io/v1\",\"kind\":\"EncryptionConfiguration\",\"resources\":[{\"resources\":[\"secrets\"],\"providers\":[{\"aescbc\":{\"keys\":[{\"name\":\"k1\",\"secret\":\"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB=\"}]}}]}]}",
        "{\"apiVersion\":\"v1\",\"kind\":\"EncryptionConfiguration\",\"resources\":[{\"resources\":[\"secrets\"],\"providers\":[{\"identity\":{}}]}]}",
        "{\"apiVersion\":\"apiserver.config.k8s.io/v1\",\"kind\":\"Config\",\"resources\":[{\"resources\":[\"secrets\"],\"providers\":[{\"identity\":{}}]}]}",
        "{\"apiVersion\":\"apiserver.config.k8s.io/v1\",\"kind\":\"EncryptionConfiguration\",\"resources\":[{\"resources\":[\"configmaps\"],\"providers\":[{\"identity\":{}}]}]}",
        "{\"apiVersion\":\"apiserver.config.k8s.io/v1\",\"kind\":\"EncryptionConfiguration\",\"resources\":[{\"resources\":[\"secrets\"],\"providers\":[]}]}",
    ];
    for i in 16 {
        var parsed = cloud_kubeconfig::EncConfig { enabled: false, provider: 99, keys: [] };
        let ok = cloud_kubeconfig::encryption_config_parse(parse_docs[i], parsed);
        let want = i < 5;
        let post = if ok {
            if i == 0 || i == 4 { parsed.enabled && parsed.provider == 1 }
            else if i == 1 { parsed.enabled && parsed.provider == 2 }
            else if i == 2 { !parsed.enabled && parsed.provider == 1 }
            else { !parsed.enabled && parsed.provider == 0 }
        } else { parsed.provider == 99 };
        law(k, want, ok, post); k += 1;
    }

    // 24 authz_union observations
    for d0 in 3 {
        for d1 in 3 {
            for d2 in 2 {
                let decs: i32[3] = [d0 as i32, d1 as i32, d2 as i32];
                let got = cloud_kubeconfig::authz_union(decs[..]);
                let want_allow = if d0 != 0 { d0 == 1 } else if d1 != 0 { d1 == 1 } else { d2 == 1 };
                let ok = got == cloud_kubeconfig::AUTHZ_ALLOW;
                law(k, want_allow, ok, got == cloud_kubeconfig::AUTHZ_ALLOW || got == cloud_kubeconfig::AUTHZ_DENY); k += 1;
            }
        }
    }
    let edge_decs: i32[3][6] = [
        [0, 0, 2],
        [1, 2, 0],
        [2, 1, 0],
        [0, 3, 1],
        [1, 9, 0],
        [0, 0, 0],
    ];
    for i in 6 {
        let got = if i == 5 { cloud_kubeconfig::authz_union([]) } else { cloud_kubeconfig::authz_union(edge_decs[i][..]) };
        let want_allow = i == 1;
        law(k, want_allow, got == cloud_kubeconfig::AUTHZ_ALLOW, got == cloud_kubeconfig::AUTHZ_ALLOW || got == cloud_kubeconfig::AUTHZ_DENY); k += 1;
    }

    // 32 kubelet_config_render observations
    for di in 2 {
        for mi in 2 {
            for ai in 2 {
                for azi in 2 {
                    for dnsi in 2 {
                        let kcfg = cloud_kubeconfig::KubeletConfig {
                            cgroup_driver:  if di == 0 { "systemd" } else { "bad" },
                            cluster_domain: "cluster.local",
                            cluster_dns:    if dnsi == 0 { "10.43.0.10" } else { "not-an-ip" },
                            max_pods:       if mi == 0 { 110 } else { 0 },
                            anonymous_auth: ai == 1,
                            authz_mode:     if azi == 0 { "Webhook" } else { "AlwaysAllow" },
                            read_only_port: 0,
                        };
                        var kdoc: u8[>..] = str("prev");
                        let ok = cloud_kubeconfig::kubelet_config_render(kcfg, kdoc);
                        let want = di == 0 && mi == 0 && dnsi == 0 && !(ai == 1 && azi == 1);
                        let post = if ok { contains(kdoc[..], '"') } else { kdoc[..] == "prev" };
                        law(k, want, ok, post); k += 1;
                    }
                }
            }
        }
    }

    // 12 table_render observations
    for cols in 4 {
        for mode in 3 {
            var tbl: u8[>..] = str("keep");
            var ok = false;
            if cols == 0 {
                let h: const u8[:][] = [];
                let r: const u8[:][] = [];
                ok = cloud_kubeconfig::table_render(h, r, tbl);
            } else if cols == 1 {
                let h:  const u8[:][] = ["A"];
                let r1: const u8[:][] = ["x"];
                let r2: const u8[:][] = ["x\ny"];
                ok = if mode == 0 { cloud_kubeconfig::table_render(h, r1, tbl) }
                     else if mode == 1 { cloud_kubeconfig::table_render(h, r2, tbl) }
                     else { cloud_kubeconfig::table_render(h, r2, tbl) };
            } else if cols == 2 {
                let h:  const u8[:][] = ["A", "B"];
                let r0: const u8[:][] = ["1", "2"];
                let r1: const u8[:][] = ["1"];
                let r2: const u8[:][] = ["1", "2\r"];
                ok = if mode == 0 { cloud_kubeconfig::table_render(h, r0, tbl) }
                     else if mode == 1 { cloud_kubeconfig::table_render(h, r1, tbl) }
                     else { cloud_kubeconfig::table_render(h, r2, tbl) };
            } else {
                let h:  const u8[:][] = ["A", "B", "C"];
                let r0: const u8[:][] = ["1", "2", "3"];
                let r1: const u8[:][] = ["1", "2"];
                let r2: const u8[:][] = ["1\n", "2", "3"];
                ok = if mode == 0 { cloud_kubeconfig::table_render(h, r0, tbl) }
                     else if mode == 1 { cloud_kubeconfig::table_render(h, r1, tbl) }
                     else { cloud_kubeconfig::table_render(h, r2, tbl) };
            }
            let want = cols > 0 && mode == 0;
            let post = if ok { tbl.len > 0 && tbl[tbl.len - 1] == '\n' } else { tbl[..] == "keep" };
            law(k, want, ok, post); k += 1;
        }
    }

    // 12 kubeconfig_resolve_list observations
    let kd_a = "current-context: prod\ncontexts:\n- name: prod\n  context:\n    cluster: c1\n    namespace: kube-system\n    user: u1\n";
    let kd_b = "current-context: dev\nclusters:\n- name: c1\n  cluster:\n    server: https://127.0.0.1:6443\nusers:\n- name: u1\n  user:\n    token: t\n";
    let kd_full = "current-context: dev\ncontexts:\n- name: dev\n  context:\n    cluster: c2\nclusters:\n- name: c2\n  cluster:\n    server: https://10.0.0.1:6443\n";
    let kd_bad_srv = "current-context: dev\ncontexts:\n- name: dev\n  context:\n    cluster: c2\nclusters:\n- name: c2\n  cluster:\n    server: file:///etc/passwd\n";
    let kd_broken = "current-context: [broken";
    let kd_noctx = "clusters:\n- name: c1\n  cluster:\n    server: https://127.0.0.1:6443\n";
    for i in 12 {
        var ctx = cloud_kubeconfig::Context { name: "old", .. };
        var rc: i64 = 1;
        if i == 0 { let ds: const u8[:][] = []; rc = cloud_kubeconfig::kubeconfig_resolve_list(ds, ctx); }
        else if i == 1 { let ds: const u8[:][] = [kd_full]; rc = cloud_kubeconfig::kubeconfig_resolve_list(ds, ctx); }
        else if i == 2 { let ds: const u8[:][] = [kd_a, kd_b]; rc = cloud_kubeconfig::kubeconfig_resolve_list(ds, ctx); }
        else if i == 3 { let ds: const u8[:][] = ["", kd_full]; rc = cloud_kubeconfig::kubeconfig_resolve_list(ds, ctx); }
        else if i == 4 { let ds: const u8[:][] = [kd_full, kd_a, kd_b]; rc = cloud_kubeconfig::kubeconfig_resolve_list(ds, ctx); }
        else if i == 5 { let ds: const u8[:][] = [kd_a, kd_b, kd_full]; rc = cloud_kubeconfig::kubeconfig_resolve_list(ds, ctx); }
        else if i == 6 { let ds: const u8[:][] = [kd_a]; rc = cloud_kubeconfig::kubeconfig_resolve_list(ds, ctx); }
        else if i == 7 { let ds: const u8[:][] = [kd_full, kd_broken]; rc = cloud_kubeconfig::kubeconfig_resolve_list(ds, ctx); }
        else if i == 8 { let ds: const u8[:][] = [kd_bad_srv]; rc = cloud_kubeconfig::kubeconfig_resolve_list(ds, ctx); }
        else if i == 9 { let ds: const u8[:][] = [kd_noctx]; rc = cloud_kubeconfig::kubeconfig_resolve_list(ds, ctx); }
        else if i == 10 { let ds: const u8[:][] = [""]; rc = cloud_kubeconfig::kubeconfig_resolve_list(ds, ctx); }
        else { let ds: const u8[:][] = [kd_b]; rc = cloud_kubeconfig::kubeconfig_resolve_list(ds, ctx); }
        let ok = rc == 0;
        let want = i >= 1 && i <= 5;
        let post = if ok {
            if i == 2 || i == 5 { ctx.name[..] == "prod" && ctx.ns[..] == "kube-system" }
            else { ctx.name[..] == "dev" && ctx.ns[..] == "default" }
        } else { ctx.name[..] == "old" };
        law(k, want, ok, post); k += 1;
    }

    // 32 crictl_config_parse observations
    let cri_eps: const u8[:][] = [
        "unix:///run/k3s/containerd/containerd.sock",
        "tcp://127.0.0.1:2375",
        "unix:///run/../etc/passwd",
        "",
    ];
    let cri_ts: i64[4] = [10, 0, 301, 60];
    for ei in 4 {
        for ti in 4 {
            for di in 2 {
                var y = str("runtime-endpoint: \"", cri_eps[ei], "\"\ntimeout: ", cri_ts[ti], "\ndebug: ", if di == 1 { "true" } else { "false" }, "\n");
                var out = cloud_kubeconfig::CrictlConfig { timeout: 77, .. };
                let ok = cloud_kubeconfig::crictl_config_parse(y[..], out);
                let want = ei == 0 && (ti == 0 || ti == 3);
                let post = if ok { out.image_endpoint[..] == cri_eps[0] && out.timeout == cri_ts[ti] && out.debug == (di == 1) } else { out.timeout == 77 };
                law(k, want, ok, post); k += 1;
            }
        }
    }
}
