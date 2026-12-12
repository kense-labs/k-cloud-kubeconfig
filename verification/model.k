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
}
