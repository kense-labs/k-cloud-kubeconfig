# k-cloud-kubeconfig

K0982 · 集群配置读取 · **实验性实现** · [MIT](LICENSE) · [生态目录](https://github.com/kense-labs/kense/tree/main/ecosystem)

读取单份 YAML 的 current-context，按名称解析唯一上下文、集群和用户引用，返回命名空间与服务地址。配置只读，不保存令牌、不执行凭据插件，失败不覆盖已选上下文。不合并文件，不访问集群或验证证书。

## 使用与验证

在消费项目运行 `k add kense-labs/k-cloud-kubeconfig` 和 `k lock`，然后在源码中使用 `import cloud_kubeconfig;`。

[实现](cloud_kubeconfig.k) · [端到端示例](tests/e2e.k) · [验证记录与反例](verification/README.md)

~~~sh
k install --locked --offline
k test --locked --offline
k verify
k build --locked --offline
~~~

两个上下文名、0 至 2 条同名上下文与集群记录、三类协议，共 54 个组合。检查缺失和重名引用、协议拒绝、默认命名空间和错误原子性。

[设计](DESIGN.md)、[接口草案](API.md)和[验收规划](ACCEPTANCE.md)保留立项时的约定。已验证边界以当前证据为准。
