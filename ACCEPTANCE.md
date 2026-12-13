# 集群配置读取验收用例

状态为**待实现、未执行**。测试记录以 `K0982` 为前缀。

| 编号 | 准备和操作 | 预期结果 |
| --- | --- | --- |
| 01 | 为集群配置读取构造最小有效资源声明及服务快照，调用 current_context。对照组覆盖首次创建和相同声明再次执行。分别保存输入和输出 | 检查变更集与状态的可观察结果。对照服务模拟器检查资源状态收敛、超时与清理 |
| 02 | 给 `current_context` 传入超出声明范围的资源声明及服务快照，检查 `kubeconfig_diagnostic` | 服务拒绝时不伪造成功状态 |
| 03 | 在独立上下文中重放 01，交错执行一次失败路径 | 两份输入互不污染，成功样本仍符合 01，未遗留资源 |
| 04 | 验证 `EncryptionConfiguration` 编解码与真实 `kube-apiserver --encryption-provider-config` 落盘加密、`authz_union`、`KubeletConfiguration`、`table_render`、`kubeconfig_resolve_list` 与 `crictl_config_parse` | 32 字节密钥校验与主提供方顺序准确、拒绝匿名+AlwaysAllow 不安全 Kubelet 配置、多文件 KUBECONFIG 优先级与 `crictl.yaml` 校验正确 |

验收依据为「对照服务模拟器检查资源状态收敛、超时与清理」。需保存实际输入、预期结果和可重复的运行命令。仅提交文档不能视为验收通过。
