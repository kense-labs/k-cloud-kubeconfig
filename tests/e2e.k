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
    print("E2E OK");
}
