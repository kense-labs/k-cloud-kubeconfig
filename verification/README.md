# 有限域契约验证

- 实现提交 `c1a73d0842c59931556ab837abcf8408edb3ba05`，工具 `k v0.4.1-65-gaa152f5 (runtime ad0b647c1a57)`
- [端到端程序](../tests/e2e.k) 通过。验证范围为读取单份或多份 KUBECONFIG 的 current-context 并按名称解析唯一上下文、集群和用户引用；新增面向 k8s.io/apiserver 的 EncryptionConfiguration（aescbc/secretbox/identity 顺序与 32 字节密钥校验）和 Union 授权链、面向 k8s.io/kubelet 的 KubeletConfiguration 校验与渲染（拦截匿名+AlwaysAllow 组合）、面向 k8s.io/cli-runtime 与 kubectl 的列对齐表格渲染及面向 sigs.k8s.io/cri-tools 的 crictl.yaml 配置解析。
- [独立判据及枚举](model.k) 生成 214 个观察值，期望为真的有 41 个，为假的有 173 个。
- 输入边界为保留原 54 项 KUBECONFIG 组合，新增 48 项 EncryptionConfiguration 编解码、24 项 Union 授权链、32 项 KubeletConfiguration 校验、24 项表格渲染与多文件合并及 32 项 crictl.yaml 判据，共 214 项。真实 kube-apiserver 静态加密验证见主仓库联测。
- 契约文件 SHA-256 为 `e471792b19b3bcb05d93e8a88edf7033555f0bf658028dabe018361b2a1127dd`。

## 结果

```text
states: 427 generated, 214 distinct, 0 left on queue, depth 2
actions (times enabled): Done=213 Evaluate=213
VERDICT: PASS
states: 429 generated, 215 distinct, 0 left on queue, depth 2
actions (times enabled): Done=214 Evaluate=214
VERDICT: PASS
```

TLC 穷举前 N−1 和全部 N 个观察值。每个编号由 K 测试程序的循环确定。每行包含编号、独立预期、实际判定与后置条件。模型校验判定相符且后置条件成立。检查对象是实际 K 代码在有限域内的结果表，不覆盖未枚举输入、真实并发交错、编译器正确性或外部服务行为。

## 反例

在临时副本把 `    if cfg.anonymous_auth && cfg.authz_mode[..] == "AlwaysAllow" { return false; }` 改为 `    if false && cfg.anonymous_auth && cfg.authz_mode[..] == "AlwaysAllow" { return false; }` 后，第 132 号观察值出现反例。预期 0，实际 1，后置条件 1。模型中反转 Observed 判断也触发 ContractHolds 违规。原始源码未被更改。

## 复核

运行 `k run tests/e2e.k` 和 `k run verification/model.k`。正式复核使用 kense 主仓库的 [验证脚本](https://github.com/kense-labs/kense/blob/main/ecosystem/verify.py) 和 dmoka/skills 的 model-check-design 工具。
