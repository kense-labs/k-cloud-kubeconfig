# 有限域契约验证

- 实现提交 `659faa0765abef7712d0fbe45efaac5f1660ce6b`，工具 `k v0.4.1-65-gaa152f5 (runtime ad0b647c1a57)`
- [端到端程序](../tests/e2e.k) 通过。验证范围为读取单份 YAML 的 current-context，按名称解析唯一上下文、集群和用户引用，返回命名空间与服务地址。配置只读，不保存令牌、不执行凭据插件，失败不覆盖已选上下文。不合并文件，不访问集群或验证证书。
- [独立判据及枚举](model.k) 生成 54 个观察值，期望为真的有 2 个，为假的有 52 个。
- 输入边界为两个上下文名、0 至 2 条同名上下文与集群记录、三类协议，共 54 个组合。检查缺失和重名引用、协议拒绝、默认命名空间和错误原子性。
- 契约文件 SHA-256 为 `fab0565ab9a982ef6ca41bdf76eaabc4897c4be646727ff21bbee0238e6181fc`。

## 结果

```text
states: 107 generated, 54 distinct, 0 left on queue, depth 2
actions (times enabled): Done=53 Evaluate=53
VERDICT: PASS
states: 109 generated, 55 distinct, 0 left on queue, depth 2
actions (times enabled): Done=54 Evaluate=54
VERDICT: PASS
```

TLC 穷举前 N−1 和全部 N 个观察值。每个编号由 K 测试程序的循环确定。每行包含编号、独立预期、实际判定与后置条件。模型校验判定相符且后置条件成立。检查对象是实际 K 代码在有限域内的结果表，不覆盖未枚举输入、真实并发交错、编译器正确性或外部服务行为。

## 反例

在临时副本把 `if result >= 0` 改为 `if result >= 999999` 后，第 15 号观察值出现反例。预期 0，实际 1，后置条件 1。模型中反转 Observed 判断也触发 ContractHolds 违规。原始源码未被更改。

## 复核

运行 `k run tests/e2e.k` 和 `k run verification/model.k`。正式复核使用 kense 主仓库的 [验证脚本](https://github.com/kense-labs/kense/blob/main/ecosystem/verify.py) 和 dmoka/skills 的 model-check-design 工具。
