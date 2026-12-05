# POBR 开发环境总览

> 本文件是 `E:\POBR` 的**唯一入口文档**。新会话开始时先读这一份。
> 最后核实：2026-11-28（所有路径、版本、命令均实测过）

---

## 0. 三十秒速览

| 我要做什么           | 去哪                                                                     |
| -------------------- | ------------------------------------------------------------------------ |
| 写鸿蒙 App           | `E:\POBR\ohos_glass_test`，用 `flutter-ohos`                             |
| 写 iOS App（无 Mac） | `E:\POBR\ios_test`，用 `builder` + GitHub Actions                        |
| 写普通跨平台 App     | `E:\POBR\test_flutter`，用 `flutter`                                     |
| 起鸿蒙模拟器         | `Emulator.exe -start glass_phone`                                        |
| 查详细环境           | `ENVIRONMENT.md`（基础环境）、`README-iOS.md`（iOS）、`VMS.md`（虚拟机） |

---

## 1. 目录结构

### 1.1 顶层全貌

```
E:\POBR\
├─ flutter\               Flutter 3.50.1 (官方 stable)     3.20 GB
├─ flutter-ohos\          Flutter 3.44.9+ohos-1.0.0         0.98 GB
├─ jdk21\                 Temurin JDK 21.0.13.1             0.32 GB
├─ AndroidSdk\            Android SDK (API 36)              0.42 GB
├─ DevEco\                DevEco Studio 26.0.0.865         11.26 GB
├─ VS2022\                Visual Studio 2022 + C++          5.29 GB
│
├─ ohos_glass_test\       ★ 鸿蒙主工程（液态玻璃验证）       0.61 GB
├─ ios_test\              iOS 工程（已连 GitHub）            0.01 GB
├─ test_flutter\          Flutter 多平台验证工程             0.71 GB
│
├─ .pub-cache\            Flutter 官方 SDK 的 pub 缓存       0.16 GB
├─ .pub-cache-ohos\       flutter-ohos 专用的 pub 缓存       0.20 GB
│
├─ VMs\                   VirtualBox 虚拟机（Win11/Linux）  27.82 GB
├─ iso\                   系统镜像                           4.92 GB
├─ _downloads\            安装包缓存（可删）                 5.41 GB
├─ _shots\                截图和验证输出                     0.01 GB
│
├─ ios-builder\           builder CLI v0.11.0（iOS 云构建）  0.02 GB
├─ craft-anything\        Craft Anything CLI 0.6.1           0.14 GB
├─ plugins\               DSH 插件源码（dsh-craft-anything） 0.00 GB
│
├─ PRD.md                 开发需求
├─ README.md              ← 你正在读的这份
├─ ENVIRONMENT.md         基础环境安装记录
├─ README-iOS.md          iOS 开发完整指南
├─ VMS.md                 虚拟机说明
└─ 操作步骤.md            iOS 出包的分步操作
```

**总占用约 61 GB。**

### 1.2 两个 Flutter SDK 必须分清

这是本环境最容易踩的坑。

|           | `flutter\`                 | `flutter-ohos\`   |
| --------- | -------------------------- | ----------------- |
| 版本      | 3.50.1 stable              | 3.44.9+ohos-1.0.0 |
| Dart      | 3.14.0                     | 3.12.2            |
| 支持 ohos | ❌ **不支持**               | ✅ 支持            |
| pub 缓存  | `.pub-cache`               | `.pub-cache-ohos` |
| 用在哪    | `ios_test`、`test_flutter` | `ohos_glass_test` |

**PATH 里两个都在，`flutter` 会解析到官方版。** 写鸿蒙时必须用全路径：

```powershell
& "E:\POBR\flutter-ohos\bin\flutter.bat" build hap
```

两个 SDK 的 pub 缓存物理隔离，不要混用，否则依赖解析会出诡异问题。

### 1.3 鸿蒙工程结构

```
E:\POBR\ohos_glass_test\
├─ lib\main.dart                     Flutter UI 代码
├─ pubspec.yaml                      依赖（liquid_glass_widgets 1.22.0 等）
├─ _sign\                            签名材料（见 §4.3）
│  ├─ app.cer                        keytool 导出的证书
│  ├─ profile.json                   改过 bundleName 的模板
│  └─ profile.p7b                    已签名的 profile
└─ ohos\                             HarmonyOS 原生壳
   ├─ build-profile.json5            ★ SDK 版本 + 签名配置
   ├─ AppScope\app.json5             bundleName / versionName
   ├─ entry\
   │  ├─ src\main\module.json5       ★ deviceTypes（决定能装哪些形态）
   │  └─ build\default\outputs\default\
   │     └─ entry-default-unsigned.hap   ★ 构建产物
   └─ oh_modules\                    依赖（含 flutter 引擎 ETS 源码）
```

关键配置当前值：

```json5
// build-profile.json5
"signingConfigs": [],              // 模拟器不需要签名 → 保持空
"compatibleSdkVersion": "5.0.5(17)"   // 运行最低 API 17
"targetSdkVersion": "26.0.0"
"runtimeOS": "HarmonyOS"

// module.json5
"deviceTypes": ["phone", "tablet", "2in1"]   // 手机 + 平板 + PC

// AppScope/app.json5
"bundleName": "com.example.ohos_glass_test"
```

---

## 2. 环境变量（已写入 User 级，新 shell 自动生效）

```
JAVA_HOME                 = E:\POBR\jdk21
ANDROID_HOME              = E:\POBR\AndroidSdk
ANDROID_SDK_ROOT          = E:\POBR\AndroidSdk
PUB_CACHE                 = E:\POBR\.pub-cache
PUB_HOSTED_URL            = https://pub.flutter-io.cn
FLUTTER_STORAGE_BASE_URL  = https://storage.flutter-io.cn
DEVECO_SDK_HOME           = E:\POBR\DevEco\sdk
```

PATH 中与 POBR 相关的条目（顺序即优先级）：

```
E:\POBR\flutter-ohos\bin                 ← 在最前，但仅供参考
E:\POBR\DevEco\tools\node
E:\POBR\DevEco\tools\hvigor\bin
E:\POBR\DevEco\tools\ohpm\bin
E:\POBR\flutter\bin
E:\POBR\AndroidSdk\platform-tools
E:\POBR\AndroidSdk\cmdline-tools\latest\bin
E:\POBR\AndroidSdk\emulator
E:\POBR\jdk21\bin
E:\POBR\craft-anything\craft-anything-0.6.1-windows-x64-portable
E:\POBR\ios-builder
```

> 注意：`flutter-ohos\bin` 虽在 PATH 前部，但实际运行 `flutter` 命令时仍可能解析到官方版。**写鸿蒙一律用全路径。**

---

## 3. 开发流程：鸿蒙

### 3.1 一次性准备

```powershell
# 每次新开 shell，先固化这组环境变量（PATH 已配，这些是进程级的）
$env:PUB_CACHE                = 'E:\POBR\.pub-cache-ohos'
$env:DEVECO_SDK_HOME          = 'E:\POBR\DevEco\sdk'
$env:FLUTTER_STORAGE_BASE_URL = 'https://storage.flutter-io.cn'
$env:PUB_HOSTED_URL           = 'https://pub.flutter-io.cn'
$flutterOhos = 'E:\POBR\flutter-ohos\bin\flutter.bat'
```

### 3.2 模拟器管理

```powershell
$emu = 'E:\POBR\DevEco\tools\emulator\Emulator.exe'
$hdc = 'E:\POBR\DevEco\sdk\default\openharmony\toolchains\hdc.exe'

# 列出实例
& $emu -list

# 启动（glass_phone = 手机，glass_pc = 2in1 PC）
& $emu -start glass_phone
& $emu -start glass_pc

# 停止
& $emu -stop glass_phone

# 确认设备在线
& $hdc list targets        # 期望看到 127.0.0.1:5555
```

已创建的两个实例：

| 实例          | 形态  | 分辨率    | 系统                     |
| ------------- | ----- | --------- | ------------------------ |
| `glass_phone` | phone | 1320×2232 | HarmonyOS 7.0.0 (API 26) |
| `glass_pc`    | 2in1  | 3120×2080 | HarmonyOS 7.0.0 (API 26) |

已下载镜像：2in1、2in1 Foldable、phone、foldable、triplefold、widefold（均为 7.0.0/API 26），另有一个 phone 的 5.0.5(API 17) 镜像。

### 3.3 构建与安装

```powershell
cd E:\POBR\ohos_glass_test

# 模拟器（x86_64）—— 最常用
& $flutterOhos build hap --debug --target-platform ohos-x64

# 真机 / 云真机（arm64）
& $flutterOhos build hap --release --target-platform ohos-arm64

# 安装（模拟器免签名）
& $hdc install ohos\entry\build\default\outputs\default\entry-default-unsigned.hap

# 启动
& $hdc shell aa start -a EntryAbility -b com.example.ohos_glass_test

# 截图
& $hdc shell snapshot_display -f /data/local/tmp/s.jpeg
& $hdc file recv /data/local/tmp/s.jpeg E:\POBR\_shots\shot.jpg

# 看渲染后端（关键调试命令）
& $hdc shell "hilog -x | grep -i impeller"
```

### 3.4 ★ 四个必须知道的坑

**坑 1：ABI 必须匹配**
模拟器是 `x86_64`，默认构建是 `arm64`。不指定 `--target-platform ohos-x64` 会报：

```
error: install parse native so failed ... Abi type supported by the device does not match
```

**坑 2：模拟器不需要签名**
`flutter build hap` 会提示"请配置调试签名"，**这是误导**。未签名 HAP 直接 `hdc install` 就能装上（实测 `install bundle successfully`）。

**坑 3：Impeller 在模拟器上被硬禁**
引擎源码 `FlutterLoader.ets:342`：

```typescript
if (this.isEnableImpeller == true && deviceInfo.productModel != "emulator") {
    shellArgs.push("--enable-impeller");
```

模拟器 `productModel = emulator`，**永远走 Skia**。想验证 premium 液态玻璃效果必须用真机 / 云真机。

**坑 4：`build hap` 没有 `--debug` 之外的常规参数**
用 `flutter build hap --help` 查，不要照搬 Android 的习惯。

---

## 4. 开发流程：iOS（无 Mac）

详细版见 `README-iOS.md`，这里是速查。

### 4.1 出包三步

```powershell
cd E:\POBR\ios_test
git add -A; git commit -m "改了什么"; git push origin master
git tag ios-build/build-001; git push origin ios-build/build-001
```

等 4~6 分钟 → 到 [Actions](https://github.com/Pob1osov/ios_test/actions) 下载 artifact 里的 `ipa`。

### 4.2 关键事实

- 仓库：`Pob1osov/ios_test`（public，macOS runner 完全免费）
- Release 构建约 **4.2 分钟**，产物 **5.84 MB**
- **不要用 Debug 包**（37.97 MB，iOS 真机跑不起来）
- `builder.json` 已设 `configuration: Release` + `distribution: ad-hoc`

### 4.3 builder CLI（可选）

```powershell
builder auth github        # 只能本人做，OAuth Device Flow
builder ios build          # IPA 自动落到 .\dist\
builder --version          # v0.11.0
```

> builder **不接受 PAT**，只走 OAuth + 系统 keyring。

---

## 5. 架构支持矩阵

| 目标架构                  | 构建参数                       | 状态                                |
| ------------------------- | ------------------------------ | ----------------------------------- |
| ARM64（麒麟 9050 等真机） | `--target-platform ohos-arm64` | ✅ 默认，已验证产出                  |
| ARM32（低端设备）         | `--target-platform ohos-arm`   | ✅ 支持                              |
| x86_64（模拟器）          | `--target-platform ohos-x64`   | ✅ 已验证运行                        |
| RISC-V 64                 | BiSheng 编译器支持             | ⚠️ `build hap` 尚未提供 riscv64 选项 |

**关于"华为自研架构"**：麒麟全系基于 ARMv8/v9 指令集，泰山核是自研微架构而非独立指令集。用 `ohos-arm64` 直接编译即可，无需特殊配置。真正非 ARM 的是 RISC-V（仅开发板）和达芬奇 NPU（非 App 层）。

---

## 6. 系统版本下限

| 形态           | 最低版本        | API    | 依据                                                 |
| -------------- | --------------- | ------ | ---------------------------------------------------- |
| 鸿蒙手机       | HarmonyOS 5.0.5 | **17** | flutter_flutter 官方声明"应用运行最低 SDK 5.0.5(17)" |
| 鸿蒙 PC (2in1) | HarmonyOS 5.0.5 | **17** | `2in1` 设备类型从 API 17 起才有                      |

工程当前 `compatibleSdkVersion` 已是 `5.0.5(17)`，双端通吃。

---

## 7. 其他工具

### 7.1 虚拟机

```powershell
$vb = 'C:\Program Files\Oracle\VirtualBox\VBoxManage.exe'
& $vb list vms
& $vb startvm "Win11-Test" --type gui
& $vb startvm "Linux-Test" --type gui
```

凭据均为 `pobr` / `Pobr2026!`。详见 `VMS.md`。

> ⚠️ 已启用 Hyper-V（为跑鸿蒙模拟器），VirtualBox 性能会下降 30-50%。

### 7.2 系统级工具

```powershell
flutter --version                    # 3.50.1（官方版）
& "E:\POBR\flutter-ohos\bin\flutter.bat" --version   # 3.44.9+ohos
java -version                        # 21.0.13.1
adb version                          # Android 1.0.41
ohpm --version                       # 26.0.0.630
```

### 7.3 Craft Anything

```powershell
& "E:\POBR\craft-anything\craft-anything-0.6.1-windows-x64-portable\craft-anything-cli.exe" --version
```

插件已接入 DSH web profile，重启 DSH 后 `mcp__craft__*` 工具可用。

---

## 8. 新会话交接提示词

直接复制下面这段，Agent 就能接上：

```
我的开发环境在 E:\POBR，请先读 E:\POBR\README.md 了解结构。

关键约束：
- 鸿蒙开发必须用 E:\POBR\flutter-ohos\bin\flutter.bat（官方 flutter 不支持 ohos）
- 鸿蒙构建要先设 $env:PUB_CACHE='E:\POBR\.pub-cache-ohos'
  和 $env:DEVECO_SDK_HOME='E:\POBR\DevEco\sdk'
- 模拟器构建必须加 --target-platform ohos-x64
- 模拟器不需要签名，未签名 HAP 可直接 hdc install
- iOS 出包用 git tag ios-build/xxx 触发 GitHub Actions，不要用 Debug 包

当前主工程：E:\POBR\ohos_glass_test（Flutter + 液态玻璃，已跑通手机和 PC 模拟器）

我的需求：<这里写具体要做什么>
```

---

## 9. 环境自检（新会话开场跑一遍）

```powershell
$checks = @{
  'Flutter 官方' = { & 'E:\POBR\flutter\bin\flutter.bat' --version | Select-Object -First 1 }
  'Flutter ohos' = { & 'E:\POBR\flutter-ohos\bin\flutter.bat' --version | Select-Object -First 1 }
  'JDK'          = { & 'E:\POBR\jdk21\bin\java.exe' -version 2>&1 | Select-Object -First 1 }
  '鸿蒙模拟器'   = { & 'E:\POBR\DevEco\tools\emulator\Emulator.exe' -list }
  '在线设备'     = { & 'E:\POBR\DevEco\sdk\default\openharmony\toolchains\hdc.exe' list targets }
}
foreach ($k in $checks.Keys) {
  Write-Host "=== $k ===" -ForegroundColor Cyan
  & $checks[$k]
}
```

---

## 10. 当前状态（2026-11-28）

### 已完成并验证

- ✅ 鸿蒙 Flutter 环境（3.44.9+ohos），`flutter doctor` 的 HarmonyOS toolchain 项通过
- ✅ 液态玻璃在鸿蒙手机模拟器上渲染正常
- ✅ 液态玻璃在鸿蒙 PC（2in1）模拟器上以窗口化运行
- ✅ 6 个自定义 shader 全部编译成功（IPLR/SPIR-V 格式）
- ✅ iOS 云构建链路跑通，出包 4 次全部成功
- ✅ Android / Windows / Web 构建验证

### 待办（需要你操作）

| 项                    | 卡在哪                                                |
| --------------------- | ----------------------------------------------------- |
| 鸿蒙真机验证          | 签名需设备 UDID。可走**云真机**（你提到 360 分钟/天） |
| Impeller premium 效果 | 模拟器被硬禁，**必须真机/云真机**                     |
| `builder auth github` | OAuth 授权只能本人操作                                |
| DevEco 调试签名       | 需连接真实鸿蒙设备才能自动生成                        |

### 云真机待确认

你提到华为开发者有 **360 分钟/天免费云真机**。这是解决"真机验证"和"Impeller 效果"的关键，但需要确认入口（AGC 云测试 / DevEco Testing 云侧 / 其他），以及是否支持上传 HAP。

### 确认结果：

 **我的华为账号不具备免费云真机的试用资格，所以鸿蒙端不进行基于Impeller premium 的页面显示效果测试，仅测试核心功能是否正常。如果后续可行会另行通知。此外，鸿蒙虚拟机强制开启Impeller支持会导致系统崩溃，请勿尝试这么做。**

---

## 11. 危险操作提醒

- **不要删** `E:\POBR\.pub-cache` 和 `.pub-cache-ohos`（重装依赖要重新下载几 GB）
- **不要改** `flutter-ohos` 的 branch（是 `3.44.9+ohos-1.0.0` tag 的浅克隆）
- **不要混用**两个 Flutter SDK 的 pub 缓存
- `_downloads`（5.41 GB）可安全删除，但删了重装要重新下载
- `_sign` 里的证书仅用于测试，不要提交到公开仓库
