import std;
import cloud_kubeconfig from "..";
fn main() {
    let y = "apiVersion: v1\nkind: Config\ncurrent-context: dev\ncontexts:\n- name: dev\n  context:\n    cluster: local\n    namespace: test-ns\n    user: app\nclusters:\n- name: local\n  cluster:\n    server: https://localhost:6443\nusers:\n- name: app\n  user:\n    token: hidden\n";
    var cfg = cloud_kubeconfig::Context { .. };
    assert(cloud_kubeconfig::current_context(y, cfg) == 0 && cfg.ns[..] == "test-ns" && cfg.user[..] == "app" && cfg.server[..] == "https://localhost:6443");
    var second = cloud_kubeconfig::Context { .. };
    assert(cloud_kubeconfig::current_context(y, second) == 0 && second.name[..] == cfg.name[..]);
    let bad = "current-context: other\ncontexts: []\n";
    let rc = cloud_kubeconfig::current_context(bad, cfg); assert(cloud_kubeconfig::kubeconfig_diagnostic(rc) == "context unavailable" && cfg.name[..] == "dev");
    assert(cloud_kubeconfig::current_context("current-context: [broken", cfg) != 0 && cfg.cluster[..] == "local");
    assert(cloud_kubeconfig::current_context(y, cfg) == 0 && cfg.ns[..] == second.ns[..]);

    // EncryptionConfiguration render + parse roundtrip
    let k32a = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
    let k32b = "QkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkI=";
    var ecfg = cloud_kubeconfig::EncConfig { enabled: true, provider: cloud_kubeconfig::ENC_AESCBC, keys: [cloud_kubeconfig::EncKey { name: "key1", secret_b64: k32a }] };
    var edoc: u8[>..] = [];
    assert(cloud_kubeconfig::encryption_config_render(ecfg, edoc));
    var eparsed = cloud_kubeconfig::EncConfig { .. };
    assert(cloud_kubeconfig::encryption_config_parse(edoc[..], eparsed) && eparsed.enabled && eparsed.provider == cloud_kubeconfig::ENC_AESCBC && eparsed.keys.len == 1 && eparsed.keys[0].name[..] == "key1");
    // Disabled keeps identity first and decrypt keys second
    ecfg.enabled = false;
    ecfg.keys.push(cloud_kubeconfig::EncKey { name: "key2", secret_b64: k32b });
    assert(cloud_kubeconfig::encryption_config_render(ecfg, edoc));
    assert(cloud_kubeconfig::encryption_config_parse(edoc[..], eparsed) && !eparsed.enabled && eparsed.keys.len == 2);
    // Reject aesgcm and bad key length
    assert(!cloud_kubeconfig::encryption_config_parse("{\"apiVersion\":\"apiserver.config.k8s.io/v1\",\"kind\":\"EncryptionConfiguration\",\"resources\":[{\"resources\":[\"secrets\"],\"providers\":[{\"aesgcm\":{\"keys\":[{\"name\":\"k\",\"secret\":\"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=\"}]}}]}]}", eparsed));
    assert(!cloud_kubeconfig::encryption_config_parse("{\"apiVersion\":\"apiserver.config.k8s.io/v1\",\"kind\":\"EncryptionConfiguration\",\"resources\":[{\"resources\":[\"secrets\"],\"providers\":[{\"aescbc\":{\"keys\":[{\"name\":\"k\",\"secret\":\"short==\"}]}}]}]}", eparsed));

    // Union authorizer
    assert(cloud_kubeconfig::authz_union([0, 1, 2]) == cloud_kubeconfig::AUTHZ_ALLOW);
    assert(cloud_kubeconfig::authz_union([0, 2, 1]) == cloud_kubeconfig::AUTHZ_DENY);
    assert(cloud_kubeconfig::authz_union([0, 0]) == cloud_kubeconfig::AUTHZ_DENY);

    // KubeletConfiguration
    var kcfg = cloud_kubeconfig::KubeletConfig { .. };
    var kdoc: u8[>..] = [];
    assert(cloud_kubeconfig::kubelet_config_render(kcfg, kdoc));
    kcfg.anonymous_auth = true;
    kcfg.authz_mode = "AlwaysAllow";
    assert(!cloud_kubeconfig::kubelet_config_render(kcfg, kdoc));

    // Table renderer & multi-KUBECONFIG resolution
    var tbl: u8[>..] = [];
    let hdrs:  const u8[:][] = ["NAME", "STATUS"];
    let cells: const u8[:][] = ["node-1", "Ready", "node-2", "NotReady"];
    assert(cloud_kubeconfig::table_render(hdrs, cells, tbl));
    assert(tbl[..] == "NAME     STATUS\nnode-1   Ready\nnode-2   NotReady\n");
    let kc1 = "current-context: prod\ncontexts:\n- name: prod\n  context:\n    cluster: c1\n    namespace: kube-system\n";
    let kc2 = "current-context: dev\nclusters:\n- name: c1\n  cluster:\n    server: https://127.0.0.1:6443\n";
    var merged = cloud_kubeconfig::Context { .. };
    let kdocs: const u8[:][] = [kc1, kc2];
    assert(cloud_kubeconfig::kubeconfig_resolve_list(kdocs, merged) == 0 && merged.name[..] == "prod" && merged.ns[..] == "kube-system" && merged.server[..] == "https://127.0.0.1:6443");

    // crictl.yaml
    var cri = cloud_kubeconfig::CrictlConfig { .. };
    assert(cloud_kubeconfig::crictl_config_parse("runtime-endpoint: unix:///run/k3s/containerd/containerd.sock\ntimeout: 15\ndebug: true\n", cri));
    assert(cri.image_endpoint[..] == "unix:///run/k3s/containerd/containerd.sock" && cri.timeout == 15 && cri.debug);
    assert(!cloud_kubeconfig::crictl_config_parse("runtime-endpoint: tcp://127.0.0.1:2375\ntimeout: 10\n", cri));

    print("E2E OK");
}
