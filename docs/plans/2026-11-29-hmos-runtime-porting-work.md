# HMOS runtime 仓移植工作分析（.NET 10 VMR 快照，2026-11-29）

> 分析对象：`/storage/Users/currentUser/Huawei Share/dotnet.zipdotnet/dotnet/src/runtime`
> 产品基线：.NET 10.0.4 / SDK 10.0.104；`src/source-manifest.json` 记录的 runtime 上游 commit 为 `081d220c`（2026-02-18）。
> 结论：**该 runtime 工作树不是纯上游 VMR，而是“官方 10.0.4 基线 + HarmonyOS/HMOS 下游补丁”的完整移植分支。**
> 边界：本文只分析 runtime 仓；`Microsoft.HarmonyOS` 托管平台库、`load_runtime.har`、NAPI channel、HTTP/Bluetooth HAR 等在 `dotnet-harmonyos` workload 仓，另文分析。

## 0. 先更正一个结论

此前一轮曾把 `dotnet.zipdotnet/dotnet` 判为“纯上游 VMR 快照”，这个结论**不成立**。原因是第一次只按少量扩展名 grep，漏掉了 `src/runtime` 下的 HMOS 专用目录和大量条件编译。重新按 `hmos|ohos` 全树检索后可以确认：

- `src/runtime/src/mono/msbuild/hmos/`、`src/runtime/src/mono/nuget/Microsoft.NET.Runtime.HarmonyOS.Sdk/`、`src/runtime/src/tasks/HmosAppBuilder/`、`src/runtime/dotnet-hmos-test/` 都是 HMOS 专用目录；
- CoreCLR、Mono、NativeAOT、native libs、BCL、installer、tests 都有 HMOS 分支；
- `source-manifest.json` 只记录上游同步基线，**不代表工作树没有本地 HMOS 改动**。

因此，本文把该快照当作“HMOS runtime 移植分支”来分析，而不是上游 `dotnet/runtime`。

## 1. 规模与证据

### 1.1 量化

在 `src/runtime` 下执行：

```bash
rg -i -l 'hmos|ohos' . | wc -l                 # 约 494 个文件命中
rg -i -l 'hmos|ohos' src | rg -v 'tests|/test/' | wc -l  # 约 231 个非测试源码文件
find . -iname '*hmos*' | wc -l                # 35 个 HMOS 专用文件/目录
find . -iname '*hmos*' -type f | xargs wc -l  # 约 7.2k 行
```

命中里包含测试、注释和平台判断，因此不能全部算作“改动行”；但它足以说明这不是几个 ifdef，而是跨子系统的移植。

### 1.2 与“workload 仓”的分界

| 层 | 所在仓 | 内容 |
|---|---|---|
| runtime / 构建 / packs | `dotnet.zipdotnet/dotnet/src/runtime`（本文） | CoreCLR、Mono、NativeAOT、PAL/JIT/GC、native libs、BCL 平台分支、ILCompiler/crossgen2、runtime packs、HAP builder、设备测试 |
| workload / 应用模型 / NAPI | `dotnet-harmonyos` | `Microsoft.HarmonyOS` 平台库、`load_runtime.har`、`channel_base`/`dotnet-bridge`、HTTP/Bluetooth HAR、`Microsoft.HarmonyOS.Sdk.net10` 的 workload 包装、HAP 应用模板 |
| 应用 UI | Avalonia fork | `Avalonia.HarmonyOS`、XComponent/EGL/Skia、`AvaloniaAbility` |

本文只覆盖第一层。runtime 仓里的 `HmosAppBuilder` 已经能独立生成 HAP，因此它不只是“runtime 本体”，也包含 runtime 侧的 HAP 打包引擎。

## 2. 平台、RID 与构建系统

### 2.1 `hmos` 作为独立目标平台

- `eng/RuntimeIdentifier.props`
  - `TargetsHmos`：`TargetOS == hmos`；
  - `TargetsLinux`：HMOS 归入 Linux 家族，`TargetsLinuxMusl=true`；
  - `PortableOS=hmos-musl`，`TargetRid=hmos-musl-arm64` / `hmos-musl-arm`；
  - `TargetsUnix` 包含 HMOS。
- `eng/OSArch.props`
  - 从 `hmos-musl-*` RID 反推 `TargetOS=hmos`；
  - `hmos-musl-arm` → `TargetArchitecture=arm`，其余默认 arm64；
  - `PlatformTarget=AnyCPU`（HMOS arm/arm64）。
- `src/libraries/Microsoft.NETCore.Platforms/src/runtime.json` 与 `PortableRuntimeIdentifierGraph.json`
  - 增加 `hmos`、`hmos-musl`、`hmos-musl-arm`、`hmos-musl-arm64`；
  - `hmos-musl` 直接 `#import` `linux-musl`，`hmos-musl-arm64` 再 import `linux-musl-arm64`；
  - 这是“最大化复用 Linux/musl 资产”的关键设计。

### 2.2 OHOS 工具链

- `Directory.Build.props`
  - 解析 `HmosSdkDir`（`HMOS_SDK_ROOT` 或仓库内默认路径）；
  - 设置 `ohos.toolchain.cmake`、`aarch64-unknown-linux-ohos-clang`、`llvm-ar`、sysroot；
  - 设置 `_UseHmosSdkToolchainDefaults`、`DisableUnsupportedError`；
  - `UseSystemZlib=true`（HMOS 不构建 in-tree zlib-ng）。
- `eng/native/build-commons.sh`、`gen-buildsys.sh`、`gen-buildsys.cmd`
  - `--os hmos` 使用 `$HMOS_SDK_ROOT/native/build/cmake/ohos.toolchain.cmake`；
  - 传 `-DOHOS_ARCH=arm64-v8a/armeabi-v7a/x86_64`；
  - Windows 交叉编译也走同一 toolchain。
- `eng/native/configureplatform.cmake`、`configurecompiler.cmake`
  - 新增 `CLR_CMAKE_HOST_HMOS` / `CLR_CMAKE_TARGET_HMOS`；
  - HMOS 同时是 `TARGET_UNIX`、`TARGET_LINUX`、`TARGET_LINUX_MUSL`；
  - 定义 `TARGET_HMOS`；
  - 交叉编译不能执行 target probe，直接预设 semaphore/clock/realpath 等结果。
- `src/coreclr/runtime.proj`、`src/native/libs/build-native.proj`
  - 传 `-DCLR_CMAKE_TARGET_OS=hmos`、`-DOHOS_STL=c++_static`；
  - `TargetArchitecture=arm` 时加 `-DARM_SOFTFP=1`；
  - HMOS 的 native libs 强制 `FORCE_HMOS_OPENSSL=1`、`FEATURE_DISTRO_AGNOSTIC_SSL=1`。
- `eng/Subsets.props`
  - HMOS 默认构建 `clr.nativeaotruntime + clr.nativeaotlibs + mono + libs + packs`；
  - 不构建 host pack、bundle、dotnet-host 等桌面组件；
  - `BuildHmosMonoAOTCrossCompiler` 控制 `hmos-arm64` 的 `mono-aot-cross`。

### 2.3 NuGet / ICU

- `NuGet.config` 增加 `dotnet-hmos` 源，映射 `Microsoft.NETCore.Runtime.ICU.Transport.HarmonyOS`。
- `eng/Versions.props`：
  - `HmosIcuTransportVersion=74.2.0`
  - `HmosIcuDataFileName=icudt74l.dat`

## 3. CoreCLR 移植

### 3.1 PAL

- `src/coreclr/pal/src/init/pal.cpp`
  - HMOS 上 `/` 不可写：如果启动时当前目录是 `/`，切到 `TMPDIR`；
  - `INIT_SharedFilesPath` 使用 `TMPDIR` 作为共享内存/Pipe 路径；
  - `TEMP_DIRECTORY_PATH` 改为 `/data/local/tmp/`。
- `src/coreclr/pal/src/exception/signal.cpp`
  - HMOS 的线程注入信号从 `SIGRTMIN` 改为 `SIGUSR1`（`__OHOS__`）。
- `src/coreclr/pal/src/CMakeLists.txt`
  - HMOS 不链接 `gcc_s/pthread/rt`；
  - PAL 单独构建 `libunwind-pal`，使用 HMOS 的 libunwind include 路径。
- `src/coreclr/pal/src/configure.cmake`
  - 交叉编译时预设 `REALPATH`、`sched_getcpu`、`semaphore` 等 probe 结果；
  - HMOS 禁用 GSS/Heimdal 头探测。
- `src/coreclr/minipal/Unix/doublemapping.cpp`
  - HMOS musl 没有 `shm_open`，改用 `memfd_create` + `MFD_CLOEXEC`。
- `src/coreclr/debug/dbgutil/elfreader.cpp`
  - HMOS/musl 的动态段是 RVA，需要先算 load bias。
- `src/coreclr/inc/crosscomp.h`
  - HMOS 的 DAC mutex 大小按 Linux 处理（64）。

### 3.2 GC

- `src/coreclr/gc/unix/configure.cmake`
  - HMOS 交叉编译不能执行 `/proc/self/statm` 探测，直接假设不可用，让 GC 走 fallback。

### 3.3 JIT：显式空引用检查

HMOS 上不能依赖“访问低地址触发 SIGSEGV，再翻译成 NullReferenceException”，因此 JIT 增加了显式空检查：

- `src/coreclr/jit/gentree.h`
  - 新增 `SCK_NULLREF` throw helper kind。
- `src/coreclr/jit/flowgraph.cpp`
  - 为每个 EH region 预留 NULLREF helper；
  - 把 `SCK_NULLREF` 映射到 `CORINFO_HELP_THROWNULLREF`。
- `src/coreclr/jit/lower.cpp`
  - 新增 `GetHmosNullCheckBase`、`StabilizeHmosNullCheckBase`、`InsertHmosNullCheckBefore`、`InsertHmosExplicitNullCheck`；
  - 对 `GT_IND`、`GT_STOREIND`、`GT_CMPXCHG`、`GT_XADD` 等间接访问，在 lowering 阶段插入显式 `GT_NULLCHECK`；
  - NativeAOT 下允许 4KB 的 translated null area，其余地址仍由显式检查兜底；
  - 对 `GT_INDEX_ADDR` 不走显式检查（避免重复/破坏数组访问）。
- `src/coreclr/jit/lowerarmarch.cpp`
  - 结构体参数 `GT_BLK` 也插入显式空检查。
- `src/coreclr/jit/codegencommon.cpp`
  - 生成 `cmp + throw` 序列，替代 faulting load；
  - NativeAOT 的 null area 大小固定 4KB，CoreCLR 用 `eeGetPageSize()`。
- `src/coreclr/jit/stacklevelsetter.cpp`
  - 为 NativeAOT 的 `GT_CALL`/可能抛 NRE 的节点设置 `SCK_NULLREF`。
- `src/coreclr/jit/importercalls.cpp`
  - 接口调用 stub 也强制 `GTF_CALL_NULLCHECK`。

Mono 侧对应的是 `MONO_ARCH_EXPLICIT_NULL_CHECKS`（`src/mono/mono/mini/mini-arm64.h`），思路一致。

### 3.4 VM / TLS

- `src/coreclr/vm/threadstatics.cpp`
  - HMOS/Android 上禁用优化后的 TLS 访问，因为使用 emulated TLS；
  - 禁用 `GetTLSResolverAddress`、`GetThreadStaticsVariableOffset` 等 ARM64 TLS resolver 逻辑。
- `src/coreclr/vm/arm64/asmhelpers.S`
  - 对应地排除 HMOS 的 TLS resolver 汇编。

### 3.5 CoreCLR host / R2R

- `src/coreclr/CMakeLists.txt`
  - HMOS 不构建 single-file host。
- `src/coreclr/hosts/corerun/CMakeLists.txt`
  - HMOS 不链接 `pthread`。
- `src/coreclr/crossgen-corelib.proj`、`src/installer/pkg/sfx/.../Microsoft.NETCore.App.Runtime.CoreCLR.sfxproj`
  - HMOS 的 R2R/crossgen 使用 `--targetos:linux`，沿用 Linux ABI；
  - crossgen2 的 HMOS host artifacts 路径单独处理。

## 4. Mono 移植

### 4.1 Mono 构建

- `src/mono/CMakeLists.txt`
  - `HOST_HMOS` / `TARGET_HMOS`；
  - HMOS 使用 `HOST_LINUX`、`TARGET_LINUX_MUSL`；
  - `-Wl,-z,now`、`-Wl,-z,relro`、`-Wl,-z,noexecstack`；
  - 64 位库按 16KB page 对齐（`-z,max-page-size=16384`）。
- `src/mono/cmake/config.h.in`
  - 新增 `HOST_HMOS` / `TARGET_HMOS` 宏。
- `src/mono/mono.proj`
  - HMOS 使用 OHOS toolchain、`OHOS_STL=none`、`ARM_SOFTFP`；
  - `MonoComponentsStatic=false`，使用动态 Mono 组件；
  - AOT cross 编译 `aarch64-unknown-linux-ohos` / `armv7-unknown-linux-ohos`；
  - macOS 主机上从 HMOS SDK 取 `llvm-ar`、`llvm-nm`、`llvm-ranlib`、`llvm-link` 等；
  - HMOS 强制 `DISABLE_INTERPRETER=0`，保留解释器。

### 4.2 Mono 日志

- `src/mono/mono/utils/mono-log-hmos.c`
  - Mono 日志写 `OH_LOG_PrintMsg` / hilog。
- `src/mono/mono/eglib/goutput.c`
  - GLib 的 stdout/stderr 也重定向到 hilog；
  - 4KB 长日志分段。

### 4.3 线程与信号

- `src/mono/mono/utils/mono-threads-linux.c`
  - HMOS/musl 的 `pthread_getattr_np` 返回的栈边界不可靠，改为解析 `/proc/self/maps` 找当前栈；
  - 避免 `copy_stack_data_internal` 算出负的 stackdata_size，触发 `Cannot transition thread from STATE_BLOCKING`。
- `src/mono/mono/utils/mono-threads-posix.c`
  - HMOS 使用 `gettid()` 作为 native handle。
- `src/mono/mono/utils/mono-threads-posix-signals.c`
  - HMOS 从 `SIGUSR1` 开始找 suspension signal，而不是 `SIGRTMIN+1`。
- `src/mono/mono/utils/mono-threads-state-machine.c`
  - HMOS 上 `STATE_BLOCKING` 的重复 suspend 请求按幂等成功处理（GC 扫描安全）。
- `src/mono/mono/metadata/boehm-gc.c`
  - HMOS/Android 不设置 `GC_set_no_dls(TRUE)`，避免 `GC_find_limit` 崩溃。

### 4.4 Mono AOT

- `src/mono/mono/mini/aot-compiler.c`
  - HMOS ARM 启用 NEON/VFP（`-mattr=+vfp2,+neon`、`-mfpu=neon`），因为 `Vector<T>` 需要 128-bit SIMD；
  - HMOS 使用 `clang --shared` 作为 linker；
  - HMOS 不做 ARM 的 `strip --strip-symbol=$a/$d`。
- `src/mono/mono/mini/aot-runtime.c`
  - HMOS 跳过 AOT GUID 校验，因为 `mono-aot-cross` 和运行时的 GUID 字节序可能不同；AOT 模块随应用打包，风险可控。
- `src/mono/mono/mini/driver.c`
  - 新增 `--aot-path=`，支持从 HAP 的 `libs/arm64-v8a` 动态加载 `.dll.so`。
- `src/mono/mono/mini/tramp-arm64.c`
  - OHOS `ld.lld` 会在 PLT 前插入 NOP，需要跳过；
  - 支持 `adr x16, #imm` 形式的 PLT，而不是只有 `adrp`。
- `src/mono/mono/offsets/offsets-tool.py`
  - 新增 `armv7-unknown-linux-ohos` 和 `aarch64-unknown-linux-ohos` offsets 生成；
  - 使用 HMOS sysroot 和 `HOST_HMOS`/`TARGET_HMOS` 定义。
- `src/mono/mono/mini/mini-arm.c` / `mini-arm.h`
  - HMOS/Android 强制 thumb；
  - `ohos` triple 设置 EABI；
  - 交叉编译时禁用 ARM soft debugger。
- `src/mono/mono/mini/mini-arm64.h`
  - `MONO_ARCH_EXPLICIT_NULL_CHECKS`。

### 4.5 Mono 构建管线

- `src/mono/msbuild/hmos/build/HmosBuild.props` / `HmosBuild.targets`
  - 判断 `HmosApplication`、`UseMonoRuntime`、`UseNativeAOTRuntime`；
  - 选择 `HmosBuildDependsOn`：Mono 路径做 AOT、native library、app bundle、HAP、签名；NativeAOT 路径做 ILC、bundle；CoreCLR 路径跳过 Mono AOT；
  - 调用 `HmosAppBuilderTask` 生成 HAP 工程；
  - 通过 `hvigor` + `ohpm` + `devecocli` + `hdc` 构建/签名/安装。
- `src/mono/nuget/Microsoft.NET.Runtime.HarmonyOS.Sdk`
  - 提供 HMOS RID bootstrap、RID graph、OHOS toolchain 属性；
  - 自动导入 `Microsoft.NET.Runtime.LibraryBuilder.Sdk.net10`。
- `src/mono/nuget/Microsoft.NET.Runtime.HarmonyOS.NativeAot.Sdk`
  - 给 NativeAOT 项目注入 `RuntimePackLabels=NativeAOT`、HMOS toolchain、sysroot。

## 5. NativeAOT 移植

### 5.1 编译器目标

- `src/coreclr/tools/Common/TypeSystem/Common/TargetDetails.cs`
  - 新增 `TargetOS.Hmos`。
- `src/coreclr/tools/Common/CommandLineHelpers.cs`、`ILCompilerRootCommand.cs`、`Crossgen2RootCommand.cs`
  - 支持 `--targetos hmos`。
- `src/coreclr/tools/Common/JitInterface/CorInfoImpl.cs`
  - HMOS ARM64 和 Linux 一样压缩 CFI。
- `src/coreclr/tools/aot/ILCompiler.ReadyToRun/ObjectWriter/TargetExtensions.cs`
  - HMOS 映射到 Linux object model。
- `src/coreclr/tools/aot/ILCompiler/Program.cs` 和 `CorInfoImpl.RyuJit.cs`
  - HMOS ARM64 支持 inlined thread statics。
- `src/coreclr/tools/aot/ILCompiler.Diagnostics/PerfMapWriter.cs`
  - HMOS 使用 Linux perf-map 格式。

### 5.2 NativeAOT runtime

- `src/coreclr/nativeaot/CMakeLists.txt`、`Runtime/CMakeLists.txt`
  - HMOS 使用 `FEATURE_EMULATED_TLS`；
  - HMOS NativeAOT runtime 使用 emulated TLS 以匹配 SDK 工具链的静态库符号模型。
- `src/coreclr/nativeaot/Runtime/unix/PalUnix.cpp`
  - HMOS 用 `pthread_key_create` + `pthread_setspecific` 做线程销毁通知；
  - 与 Linux/Android 走同一路径。
- `src/coreclr/nativeaot/Runtime/unix/UnixSignals.h`
  - HMOS 使用 `SIGUSR1` 作为注入/激活信号。

### 5.3 NativeAOT 链接与打包

- `src/coreclr/nativeaot/BuildIntegration/Microsoft.NETCore.Native.targets`
  - HMOS 使用 `--targetos:linux`（Linux object model）；
  - HMOS linker 额外加 `-Wl,--undefined-version`。
- `Microsoft.NETCore.Native.Unix.targets`
  - HMOS 的 `TargetTriple` 为 `aarch64-unknown-linux-ohos`；
  - `CrossCompileAbi=ohos`；
  - 使用 `lld`；
  - 链接 `c++;c++abi`、`hilog_ndk.z`、`time_service_ndk`；
  - 不使用 `-gz=zlib`；
  - HMOS 不能动态链 OpenSSL，`StaticOpenSslLinking=true` 时特殊处理；
  - 通过 `-L$(HmosToolchainLibDir)` 找 HMOS SDK 库。
- `Microsoft.DotNet.ILCompiler.SingleEntry.targets`
  - 解析 `hmos-musl-*` RID；
  - arm 使用 `armel`（softfp）ABI；
  - HMOS 的 NativeAOT runtime pack 命名/路径单独处理。
- `src/installer/pkg/projects/Microsoft.DotNet.ILCompiler`
  - HMOS 使用 `nativeaot/BuildIntegration` 作为 build 目录；
  - 支持 `hmos-musl-arm/arm64` 的 ILCompiler 包。
- JIT 的 4KB null area + 显式空检查（见 3.3）。

## 6. Native libs 与 BCL 平台层

### 6.1 `System.Native`

`src/native/libs/System.Native` 里的 HMOS 修复：

- `pal_networking.c`
  - HMOS 的 `gethostname` 可能返回 `"localhost"`，解析 localhost 时不能把物理网卡地址算进去；
  - HMOS 有 `in_pktinfo`，但 `HAVE_IN_PKTINFO` 可能没定义，单独处理 interface index；
  - HMOS 的 `accept` 可能继承监听 socket 的 `O_NONBLOCK`，托管侧期望新 fd 是阻塞的，显式 `FcntlSetIsNonBlocking(accepted, 0)`。
- `pal_memory.c`
  - HMOS 用 `malloc_usable_size`。
- `pal_datetime.c`
  - HMOS 通过 `OH_TimeService_GetTimeZone` 取默认时区，并链接 `libtime_service_ndk`。
- `pal_time.c`
  - HMOS 使用 `CLOCK_BOOTTIME`。
- `pal_interfaceaddresses.c`
  - HMOS/Android 的 ethtool speed 字段处理不同。
- `configure.cmake`
  - 交叉编译时预置 `HAVE_SHM_OPEN...`、`HAVE_CLOCK_MONOTONIC`、`HAVE_CLOCK_REALTIME`；
  - HMOS 不支持 GSS/Heimdal，`HAVE_HEIMDAL_HEADERS=0`。

### 6.2 ICU / 全球化

`src/native/libs/System.Globalization.Native`：

- 新增 `pal_icushim_internal_hmos.h`
  - HMOS SDK 只暴露部分 ICU 头，补齐 `ucurr_*`、`udatpg_*`、`ures_*`、`usearch_*`、`UCurrNameStyle`、`UMeasurementSystem` 等声明；
  - `U_DISABLE_RENAMING=1`。
- `pal_icushim.c`
  - HMOS 通过 `dlopen("libhmicui18n.z.so", RTLD_LAZY | RTLD_NOLOAD)` 和 `libhmicuuc.z.so` 找已加载的 ICU；
  - ICU 符号带版本后缀，遍历 50..255 找可用版本；
  - 设置 `ICU_DATA=/data/storage/el2/base/files/icu/`。
- `CMakeLists.txt` / `configure.cmake`
  - HMOS 链接 `libicu`，跳过 `ucurr.h` 探测；
  - `HAVE_UDAT_STANDALONE_SHORTER_WEEKDAYS=1`、`HAVE_UCOL_CLONE=0`。

### 6.3 OpenSSL / 加密

`src/native/libs/System.Security.Cryptography.Native`：

- 新增完整 `Hmos/include/openssl/*` 头文件快照，因为 HMOS SDK 的 OpenSSL 头不完整；
- `opensslshim.c`
  - HMOS 从 `/system/lib64/platformsdk/libssl_openssl.z.so` / `/system/lib/platformsdk/libssl_openssl.z.so` 加载系统 OpenSSL；
- `extra_libs.cmake`
  - `FORCE_HMOS_OPENSSL` 时使用内置头；
  - `FEATURE_DISTRO_AGNOSTIC_SSL=1`。
- BCL 的 `System.Security.Cryptography` 在 HMOS 上 `UseOpenSsl=true`。

### 6.4 minipal / EventPipe

- `src/native/minipal/log.c`
  - HMOS 日志写 `OH_LOG_Print` / hilog。
- `src/native/minipal/configure.cmake`
  - HMOS 预置 `clock_gettime` 可用。
- `src/native/eventpipe/configure.cmake`
  - HMOS 使用 TCP 作为 EventPipe 传输，禁用默认监听端口。
- `ds-portable-rid.c`
  - HMOS 的 portable RID 为 `hmos-musl`。
- `ep-event-source.c`
  - OS 信息返回 `"HMOS"`。

### 6.5 BCL 层

主要新增/修改：

- `OperatingSystem.cs`
  - 新增 `OperatingSystem.IsHMOS()`；`IsLinux()` 在 HMOS 上返回 false。
- `System.Runtime/ref/System.Runtime.cs`
  - 暴露 `IsHMOS()`。
- `ConsolePal.HMOS.cs` / `Internal/Console.HMOS.cs`
  - 标准输出/错误写 hilog；
  - 不支持控制台输入、颜色、光标、窗口等。
- `Environment.Hmos.cs`
  - `LocalApplicationData` 使用 `TMPDIR` 的父目录 `files`；
  - `UserProfile`、`ApplicationData`、`Desktop`、`Documents` 等映射到 HMOS 沙箱。
- `TimeZoneInfo.Unix.Hmos.cs`
  - 解析 HarmonyOS 的二进制 `tzdata`（24 字节头 + 48 字节索引 + TZif 数据）；
  - 读取 `/system/etc/zoneinfo/tzdata` 和 `timezone_list.cfg`；
  - 处理 legacy Argentina alias；
  - 对相同 tzdata payload 的多个 ID 做去重。
- `FileStatus.Unix.cs`
  - HMOS 不支持 `chmod`，`SetAttributes` 抛 `NotSupportedException`。
- `DateTimeFormatInfo.cs`
  - HMOS 的中日韩日期格式中，日后缀后跟日名需要特殊允许。
- `GlobalizationMode.Unix.cs`
  - HMOS 的 ICU 加载失败消息走移动平台文案。
- `System.Net.Http`
  - `HttpClientHandler.AnyMobile.InvokeNativeHandler.cs` 增加 HMOS 分支：
    - `NativeHandlerType = "System.Net.Http.HarmonyOSMessageHandler, Microsoft.HarmonyOS"`；
    - `GetHttpMessageHandlerType = "HarmonyOS.Runtime.RuntimeOptions, Microsoft.HarmonyOS"`；
  - 用 `UnsafeAccessor` 把 `HttpClientHandler` 的属性转发给 `HarmonyOSMessageHandler`；
  - HMOS 上 HTTP/3 默认关闭。
- `System.Net.NetworkInformation`
  - 新增 `HmosIPGlobalProperties`、`HmosIPGlobalStatistics`；
  - HMOS 不支持 `NetworkAddressChange.Unix`，改用 2 秒一次的轮询实现 `NetworkAddressChange.Hmos.cs`。
- `System.Net.Security`
  - HMOS 支持自定义证书信任。
- `System.Diagnostics.Process`
  - HMOS 搜索 `/system/bin`、`/bin`。
- `System.IO.Ports`
  - 新增 `GetPortNames_HMOS`。
- `System.IO.IsolatedStorage`、`System.IO.Compression`
  - 走移动/Unix 实现。
- `Microsoft.Extensions.Logging.Console`
  - HMOS 视为无 shell 平台，禁用 ANSI 颜色。
- `Microsoft.VisualBasic.Core`
  - HMOS 不支持 `File.SetAttributes`，`FileCopy` 跳过属性复制。
- `System.Net.Primitives`、`System.Net.Sockets`
  - HMOS 走 Unix 实现。
- `Common/Interop/HMOS/Interop.Hilog.cs`
  - Hilog P/Invoke。
- `UnixCommandLinePing.cs`
  - HMOS ping 位于 `/system/bin`，不支持 fragmentation 选项。

## 7. Installer / Runtime Pack

- `netcoreappRIDs.props`、`ILCompilerRIDs.props`
  - `hmos-musl-arm`、`hmos-musl-arm64` 作为 official build RID；
  - ARM 使用 `armel`/softfp。
- `Microsoft.NETCore.App.Runtime.CoreCLR.sfxproj`、`Mono.sfxproj`
  - HMOS 构建对应的 CoreCLR/Mono runtime pack；
  - Mono 使用 mobile-like 布局，包含静态库；
  - R2R 使用 `--targetos:linux`。
- `HmosIcu.RuntimePack.targets`
  - 校验 `libhmicui18n.z.so`、`libhmicuuc.z.so` 和唯一一个 `icudt*.dat`；
  - `HmosIcuTransportVersion=74.2.0`，`HmosIcuDataFileName=icudt74l.dat`。
- `MonoCrossAOT.hmos-arm64.sfxproj`、`monocrossaot.proj`
  - 构建 `hmos-arm64` 的 `mono-aot-cross`；
  - `BuildHmosMonoAOTCrossCompiler` 控制是否加入。
- `Microsoft.DotNet.ILCompiler.pkgproj`
  - HMOS 使用 `nativeaot/BuildIntegration` 作为 build 目录。
- `eng/Signing.props`
  - HMOS 的 `Microsoft.NET.Runtime.HarmonyOS.Sdk` 和 `Microsoft.NET.Runtime.HarmonyOS.NativeAot.Sdk` 包进入签名列表。
- `eng/Subsets.props`
  - HMOS 只构建 NativeAOT/Mono/libs/packs，不构建 host/bundle。

## 8. Runtime 侧的 HAP 构建引擎

这部分不是 workload 仓独有的，runtime 仓本身也带了完整的 HAP 构建器。

### 8.1 `src/tasks/HmosAppBuilder`

- `HmosAppBuilder.cs`
  - 复制 HAP 模板；
  - 根据 `RuntimeFlavor` 选择 `napi_init-mono.cpp` / `napi_init-coreclr.cpp` / `napi_init-nativeaot.cpp` / `napi_init-console.cpp`；
  - 把 Mono/ICU/AOT/native 依赖 staged 到 `entry/libs/<abi>` 和 `rawfile/managed`；
  - 把 `runtimeconfig.bin`、AOT `.dll.so`、`icudt*.dat` 放到正确位置；
  - 生成/替换 `EntryAbility.ets`、`Index.ets`、`module.json5`、`app.json5` 中的 bundleName、权限、库名；
  - 生成 CMake 的 `HMOS_RUNTIME_SOURCE`、`HMOS_RUNTIME_IDENTIFIER`、`HMOS_MAIN_LIBRARY_NAME`、AOT 源文件/链接项；
  - 对 CoreCLR 模板注入 AppContext 属性、host runtime contract、`System.Runtime.EnableWriteXorExecute=0`。
- `HmosConfigureSdkVersionsTask`
  - 读取 `sdk-pkg.json` 的 `platformVersion` / `apiVersion`；
  - 对齐 `build-profile.json5` 的 `targetSdkVersion`、`oh-package.json5` 的 `modelVersion`、`hvigor-config.json5` 的 `modelVersion`；
  - 要求 API >= 20。
- `Templates/entry/src/main/cpp/napi_init.cpp`
  - NAPI 导出 `startRuntime`、`setEnv`；
  - 校验 managed 目录；
  - 调用 `hmos_initialize_runtime` / `hmos_execute_entry_point`。
- `napi_init-mono.cpp`
  - Mono runtimeconfig、assembly preload hook、AOT data hook、AOT path、soft debugger、unhandled exception、log callback、`mono_jit_init_version`、`mono_jit_exec`。
- `napi_init-coreclr.cpp`
  - `coreclr_initialize`、`coreclr_execute_assembly`、external assembly probe、mmap 缓存、host runtime contract、AppContext 属性。
- `napi_init-nativeaot.cpp` / `napi_init-console.cpp`
  - 调用 `__managed__Main`；console 版在后台线程运行，输出 `EXIT_CODE` 供 XHarness 识别。
- `Templates/entry/src/main/ets/entryability/EntryAbility.ets`
  - 处理 `env:` 前缀启动参数、`DOTNET_ARGS`，调用 `runtimeHost.setEnv`。
- `Templates/entry/src/main/ets/pages/Index.ets`
  - 把 `rawfile/managed` 和 `rawfile/icu` 复制到 `filesDir`；
  - 设置 `HOME`、`TMPDIR`、`TEST_RESULTS_DIR`、`HMOS_FILES_DIR`；
  - 调用 `runtimeHost.startRuntime`。
- `src/tasks/MobileBuildTasks/Hmos/HmosProject.cs`
  - 用 HMOS clang + sysroot + lld 编译 native library；
  - target triple `armv7-linux-ohos` / `aarch64-linux-ohos`。

### 8.2 `src/mono/msbuild/hmos/HmosBuild.targets`

- 构建管线：
  - Mono：`_HmosAotCompile` → `_BuildNativeLibrary` → `_HmosGenerateAppBundle` → `_HmosConfigureSdkVersions` → `_HmosPrepareSigning` → `_HmosBuildHap`；
  - NativeAOT：`_HmosNativeAotCompile` → bundle → HAP；
  - CoreCLR：跳过 Mono AOT，直接 bundle → HAP。
- HAP 构建：
  - `ohpm install --all`；
  - `hvigor ... assembleHap`；
  - 检查 signed/unsigned HAP 是否真的生成；
  - 自动签名用 `devecocli signature generate --product default --team-id ...`；
  - 复制到 `HmosBundleDir`。
- `HmosBuild.InTree` 支持仓库内本地 Mono/NativeAOT runtime pack 和 ILCompiler pack。

## 9. 测试基础设施

runtime 仓也自带 HMOS 测试链路：

- `eng/testing/tests.hmos.targets`
  - 测试工程走 `HmosBuild`；
  - 生成 `xunit-excludes.txt`；
  - 主程序集为 `HmosTestRunner.dll`；
  - 设置 `XUNIT_SINGLE_THREADED`、`XUNIT_RANDOM_ORDER_SEED`；
  - 归档 HAP。
- `eng/testing/tests.mobile.targets` / `tests.singlefile.targets`
  - HMOS 测试 runner 注入；
  - NativeAOT 测试使用 `HmosNativeAotTestEntryPoint.cs`；
  - `OutputType=Exe`、`NativeLib=Shared`、`CustomNativeMain=true`。
- `dotnet-hmos-test/scripts/Run-HmosTests.py`
  - 扫描 `Bundle` 目录，构建 HAP；
  - 注入 `ohos.permission.INTERNET`；
  - 替换模板 bundleName；
  - 对齐 hvigor modelVersion；
  - 调用 hvigor 构建/签名；
  - 通过 `hdc install` 安装、`aa start` 启动；
  - 拉取 `testResults.xml`，解析并汇总。
- `src/libraries/Common/tests/HmosTestRunner`
  - `HmosTestRunner.cs`：基于 XHarness 的 xUnit runner，输出 `testResults.xml`；
  - `HmosNativeAotTestEntryPoint.cs`：NativeAOT 的 `__managed__Main` 入口，支持 `-class`、`-method`、`-namespace`、`-notrait`、`-xml`、`-parallel`，并把结果写到 `TEST_RESULTS_DIR`；
  - 设置 `APP_CONTEXT_BASE_DIRECTORY`、当前目录到 `HMOS_FILES_DIR`。

## 10. 移植策略总结

从 runtime 仓能看出，它的策略是：

1. **尽量复用 Linux/musl**：`hmos-musl-*` 直接 import `linux-musl-*`；NativeAOT/R2R 使用 Linux object model；CoreCLR/Mono 的大部分 Unix 代码直接复用。
2. **在边界处加 HMOS 适配**：
   - 工具链：OHOS clang/sysroot/lld；
   - RID：`hmos-musl-arm64/arm`；
   - 运行时：emulated TLS、SIGUSR1、显式空检查；
   - BCL：hilog、tzdata、ICU、OpenSSL、网络、文件属性；
   - 打包：HAP/HAR、hvigor/ohpm、签名、hdc。
3. **真正难的部分**不是“编译通过”，而是：
   - JIT 的显式空检查（HMOS 不能依赖 SIGSEGV→NRE）；
   - emulated TLS 导致 thread-static/TLS 优化关闭；
   - Mono 线程栈边界和 suspend 信号；
   - ICU 版本化符号和 `ICU_DATA` 路径；
   - OpenSSL 系统库路径和头文件补齐；
   - HarmonyOS 二进制 tzdata 解析；
   - HAP 构建/签名/安装/测试的工程化。

一句话：**runtime 仓已经把 .NET 10 的 CoreCLR、Mono、NativeAOT、native libs、BCL、runtime packs 和 HAP 构建/测试链路整体移植到了 HarmonyOS；`dotnet-harmonyos` workload 是在这些 runtime pack 之上做 SDK/HAR/应用模型封装。**

## 11. 复现与核对命令

```bash
cd /storage/Users/currentUser/Huawei\ Share/dotnet.zipdotnet/dotnet/src/runtime

# 1) 总量
rg -i -l 'hmos|ohos' . | wc -l
rg -i -l 'hmos|ohos' src | rg -v 'tests|/test/' | wc -l
find . -iname '*hmos*' -type f | xargs wc -l | tail -1

# 2) 专用目录
ls src/mono/msbuild/hmos src/mono/nuget/Microsoft.NET.Runtime.HarmonyOS.Sdk \
   src/tasks/HmosAppBuilder dotnet-hmos-test

# 3) CoreCLR/JIT
rg -n 'SCK_NULLREF|InsertHmosExplicitNullCheck|TARGET_HMOS' src/coreclr/jit | head

# 4) NativeAOT
rg -n 'TargetOS.Hmos|FEATURE_EMULATED_TLS|targetos:linux' \
   src/coreclr/nativeaot src/coreclr/tools | head

# 5) BCL
rg -n 'IsHMOS|Hmos|HMOS' src/libraries/System.Private.CoreLib/src/System/OperatingSystem.cs \
   src/libraries/System.Private.CoreLib/src/System/TimeZoneInfo.Unix.Hmos.cs \
   src/libraries/System.Net.Http/src/System/Net/Http/HttpClientHandler.AnyMobile.InvokeNativeHandler.cs
```

## 12. 相关文档

- `2026-10-21-ohos-hmos-vs-openharmony-runtime-comparison.md`：ZIP（.NET 10 HMOS）与 CURRENT（.NET 11 OpenHarmony）的对照。
- `2026-11-18-ohos-vmr-composition-and-port-inventory.md`：VMR 组成与本仓（CURRENT）runtime 移植盘点。
- `2026-10-14-...` 系列：本仓 CURRENT 的构建/测试/发布记录。
