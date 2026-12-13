# k-cloud-kubeconfig

K0982 · 集群配置读取 · **实验性实现** · [MIT](LICENSE) · [生态目录](https://github.com/kense-labs/kense/tree/main/ecosystem)

读取单份或多份 KUBECONFIG 的 current-context 并按名称解析唯一上下文、集群和用户引用；新增面向 k8s.io/apiserver 的 EncryptionConfiguration（aescbc/secretbox/identity 顺序与 32 字节密钥校验）和 Union 授权链、面向 k8s.io/kubelet 的 KubeletConfiguration 校验与渲染（拦截匿名+AlwaysAllow 组合）、面向 k8s.io/cli-runtime 与 kubectl 的列对齐表格渲染及面向 sigs.k8s.io/cri-tools 的 crictl.yaml 配置解析。

## 使用与验证

在消费项目运行 `k add kense-labs/k-cloud-kubeconfig` 和 `k lock`，然后在源码中使用 `import cloud_kubeconfig;`。

[实现](cloud_kubeconfig.k) · [端到端示例](tests/e2e.k) · [验证记录与反例](verification/README.md)

~~~sh
k install --locked --offline
k test --locked --offline
k verify
k build --locked --offline
~~~

保留原 54 项 KUBECONFIG 组合，新增 48 项 EncryptionConfiguration 编解码、24 项 Union 授权链、32 项 KubeletConfiguration 校验、24 项表格渲染与多文件合并及 32 项 crictl.yaml 判据，共 214 项。真实 kube-apiserver 静态加密验证见主仓库联测。

[设计](DESIGN.md)、[接口草案](API.md)和[验收规划](ACCEPTANCE.md)保留立项时的约定。已验证边界以当前证据为准。
