# 集群配置读取接口草案

建议导入名为 `cloud_kubeconfig`。以下为讨论用伪签名，未承诺 K ABI。

```text
current_context(input, options) -> Result
kubeconfig_diagnostic(error) -> Diagnostic
```

| 契约 | 含义 |
| --- | --- |
| 输入 | 资源声明及服务快照，首个夹具使用「为集群配置读取构造最小有效资源声明及服务快照，调用 current_context。对照组覆盖首次创建和相同声明再次执行」 |
| 成功 | 返回变更集与状态，可按[验收用例](ACCEPTANCE.md)复核 |
| 失败 | 保留错误分类和出错上下文。服务拒绝时不伪造成功状态 |
| 生命周期 | 调用方持有输入。跨调用保存的数据须显式复制或转移所有权 |

## API Server 加密配置、授权链、Kubelet、CLI 表格与 crictl 配置

- `encryption_config_render`、`encryption_config_parse`（`k8s.io/apiserver` `apiserver.config.k8s.io/v1`）：编解码 `EncryptionConfiguration`（`resources: ["secrets"]`），校验每把密钥 Base64 解码恰为 32 字节且名称唯一；启用加密时将主提供方（`aescbc` 或 `secretbox`）置于首位、`identity` 置末，停用时将 `identity` 置首；拒绝 `aesgcm`/`kms` 及超过 3 个提供方。
- `authz_union(decisions)`（`k8s.io/apiserver/pkg/authorization/union`）：`0=NoOpinion`、`1=Allow`、`2=Deny`，首个非 `NoOpinion` 短路生效，全部 `NoOpinion` 默认拒绝（`2`）。
- `kubelet_config_render(cfg, out)`（`k8s.io/kubelet` `kubelet.config.k8s.io/v1beta1`）：校验 `cgroupDriver`（`systemd`/`cgroupfs`）、`maxPods`（1..500）、`clusterDomain`/`clusterDNS` 并拒绝 `anonymous_auth=true` 与 `authz_mode=AlwaysAllow` 的无鉴权不安全组合。
- `table_render(headers, rows, out)`、`kubeconfig_resolve_list(docs, out)`（`k8s.io/cli-runtime` / `k8s.io/kubectl`）：列对齐表格输出与多份 KUBECONFIG 优先级合并。
- `crictl_config_parse(yaml_text, out)`（`sigs.k8s.io/cri-tools`）：解析 `runtime-endpoint`/`image-endpoint`（要求 `unix:///` 前缀）、`timeout`（1..300）、`debug` 与 `pull-image-on-create`。
