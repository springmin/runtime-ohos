# Dynamic app-local OpenSSL spike 决策（2026-11-30）

Status: **frozen**。GA 继续使用 static OpenSSL 3.6.5 shim；dynamic app-local
OpenSSL 只保留为 fork-only、opt-in 的 servicing/portability 候选，不进入默认
打包路径，也不提交上游。

> **2026-12-10 update:** OpenSSL 3.6 is now EOL (2026-11-01); 3.5.10 is the
> current LTS. The consolidated security review, static/dynamic history and
> version decision are in
> [`2026-12-10-ohos-openssl-security-decision.md`](2026-12-10-ohos-openssl-security-decision.md).
> The 11.0.2 target is OpenSSL 3.5.10 LTS + ICU 75.1, subject to the parallel
> crypto and device validation listed there.

## 结论

- **不改变 GA 默认**：SDK/runtime/workload 继续携带并链接 static OpenSSL
  3.6.5 shim。
- **不为 dynamic app-local 维护默认发布流程**：它需要额外签名/分发
  `libssl.so.3`、`libcrypto.so.3` 和 dynamic shim，并单独承担 OpenSSL
  CVE 更新与 ABI 兼容责任。
- **保留 opt-in 可能性**：只有在出现明确的“独立于 SDK 升级 OpenSSL”需求时，
  再按 bounded design 做 `app-local` 模式；仍保持 fork-only，不提交上游。
- Spike 结论、脚本和证据冻结在 `spike/ohos-dynamic-openssl` 分支；
  `MEASUREMENTS.md` 是完整测量记录。

## 最终证据（2026-11-30）

真机 `RUNS=7`，每个变体 7 次冷启动，全部 RSA/TLS PASS：

| 变体 | HAP 字节 | libs 未压缩 | start min / median / max (ms) | RSA | TLS |
|---|---:|---:|---|---|---|
| `static-jit` | 124,505,570 | 93,383,346 | 757 / **771** / 830 | 7/7 | 7/7 |
| `dynamic-jit` | 123,126,006 | 95,847,563 | 715 / **755** / 806 | 7/7 | 7/7 |
| `dynamic-aot` | 12,760,274 | 15,133,122 | 736 / **767** / 790 | 7/7 | 7/7 |
| `static-aot` | 14,693,155 | 13,217,426 | 714 / **775** / 788 | 7/7 | 7/7 |

- 中位数只差约 **20 ms**（755–775 ms），没有可用的启动优势。
- dynamic JIT HAP 只小 **1.38 MB**，且是签名压缩差异；未压缩 libs 反而大
  **2.46 MB**。
- static-AOT 3.6.5 基线已补齐；其 HAP 比 dynamic-AOT 大 1.93 MB，但未压缩
  libs 小 1.92 MB。
- TLS 使用默认证书链校验：`cert_errors=None`，
  `subject="CN=example.com"`，
  `issuer="CN=Cloudflare TLS Issuing ECC CA 3, O=SSL Corporation, C=US"`。
- 测量口径：`aa start` 到新应用 PID 出现的 monotonic 时间（spawn-time
  proxy），按新 PID 过滤 hilog；每个 run 最多重试 3 次。详见
  `spike/ohos-dynamic-openssl/MEASUREMENTS.md`（matrix commit
  `a592e3ef201`）。

## 理由

- 没有 startup/memory 收益，dynamic 的三份签名 ELF 只增加分发和 CVE 维护
  面；1.38 MB 的 HAP 差异不足以抵消这些成本。
- App-local AOT 是第二条打包路径（NativeAOT app library + app-local libs），
  依赖 `SystemNative_*`/`openharmony_app_main` 回归检查；static shim 保持
  “一个 SDK-owned 组件”。
- static 3.6.5 已经由 r3 SDK/workload 门禁、真实 AOT HAP、设备门禁验证；
  dynamic 不改变这个结论。

## 切换条件

The concrete trigger/technical/security/validation gates are in
[`2026-12-11-ohos-dynamic-openssl-switch-conditions.md`](2026-12-11-ohos-dynamic-openssl-switch-conditions.md).

## 何时重新评估

只有出现具体需求才重新开启，例如客户要求在不发 SDK 的情况下修复 OpenSSL
CVE，或需要自行 pin OpenSSL 版本。届时的最小设计边界：

1. `OpenHarmonyOpenSslMode=static|app-local`，默认 static；
2. 固定 libssl/libcrypto 版本与 SHA256，构建期检查 SONAME/RUNPATH、
   禁止混入 static shim；
3. 运行期 `OPENSSL_version` 校验 + RSA/TLS 自检，失败 fail closed；
4. 单独的 device CI job；GA 门禁仍只跑 static；
5. CVE 更新 runbook、license/notice 和 ABI 兼容策略。

不要把 dynamic 作为 GA 默认，也不要提交上游。

## 归档

- Spike 分支：`spike/ohos-dynamic-openssl`；矩阵提交 `a592e3ef201`。
- 源码/证据 tarball：
  `/data/storage/el2/base/tmp/opencode/evidence/dynamic-openssl-spike-2026-11-30.tar.gz`
  - sha256 见同目录 `dynamic-openssl-spike-2026-11-30.tar.gz.sha256`
- HAP 二进制不进入归档（可由脚本重建）；签名 HAP 摘要记录在
  `spike/ohos-dynamic-openssl/evidence/static-aot-2026-11-30.txt`。
