# Windows 端 iOS 开发调用指南（无 Mac / 无 iPhone 真机）

> 本文所有命令与路径均为本机**实测**结果，非照搬文档。
> 生成时间：2026-11-26

---

## 0. 环境定位

| 角色 | 实现 |
| --- | --- |
| 主力编码 | Windows 11 + VS Code + Flutter SDK `E:\POBR\flutter`（3.50.1 stable / Dart 3.14.0）|
| iOS 构建 | 云端 macOS runner（GitHub Actions / Codemagic / Bitrise 三选一）|
| 测试分发 | IPA → 朋友在自己电脑用爱思助手 + **他自己的 Apple ID** 签名安装 |
| 构建触发器 | `builder` CLI v0.11.0（`E:\POBR\ios-builder\builder.exe`，已在 PATH）|

---

## 1. 已配置完成的东西

```
E:\POBR\ios-builder\builder.exe      builder CLI v0.11.0（SHA256 已校验）
E:\POBR\ios_test\                    Flutter iOS 测试工程（含 ios/Runner.xcworkspace）
E:\POBR\ios_test\builder.json        构建配置（bundleId / flutter 版本 / provider）
E:\POBR\ios_test\.github\workflows\  ios-build.yml (67 KB) + ios-share.yml (30 KB)
C:\...\Code\User\settings.json       dart.flutterSdkPath -> E:\POBR\flutter
VS Code 扩展                          dart-code.flutter 3.146.0 + dart-code.dart-code 3.146.0
```

`builder --version` → `builder version v0.11.0`
`builder auth status` → 四个 provider 均 `not logged in`（**待你登录**）

---

## 2. 核心命令速查

### 2.1 登录（三选一，看你用哪个 CI）

```powershell
builder auth github       # 默认通道，用 GitHub Actions 的 macOS runner
builder auth codemagic    # 500 分钟/月 macOS M2 免费额度
builder auth bitrise      # 备选
builder auth apple        # 如需上传 TestFlight，用 App Store Connect API Key
builder auth status       # 随时查看登录状态
```

### 2.2 初始化一个新项目的 iOS 构建

```powershell
cd <你的Flutter项目>
git init
git remote add origin https://github.com/<你>/<仓库>.git
builder init --project <项目名> --ios-path ios
```

`builder init` 是**交互式向导**，会依次询问：
1. `Flutter version for builds`（直接回车 = 用本地检测到的版本）
2. `Commit and push workflow? [y/N]`
3. `Run build now? [y/N]`

> ⚠️ 本机 `ios_test` 工程已停在「仅生成文件」这一步，**没有 push、没有触发构建**（按指示执行）。

### 2.3 出包

```powershell
builder ios build                  # 触发远程构建，IPA 落到 ./dist/
builder ios build --unsigned       # 不加签名的 IPA
builder ios build --profile release --timeout 2h
builder ios build --submit         # 构建 + 上传 App Store Connect + TestFlight
builder ios cancel                 # 取消 Codemagic/Bitrise 运行
```

### 2.4 签名（不需要 Mac）

```powershell
builder signing csr                # 生成证书签名请求
builder signing p12                # 用私钥 + Apple 证书拼出 .p12
builder signing setup              # 交互式配好整套签名
```

---

## 3. 三种 CI 通道对比（按本机实测的 builder 支持情况）

| 通道 | 免费额度 | 需要 | 适合 |
| --- | --- | --- | --- |
| **GitHub Actions**（默认）| 公开仓库 macOS 免费；私有仓库消耗分钟数 | GitHub 账号 + 仓库 | 已把代码放 GitHub，最省事 |
| **Codemagic** | 500 分钟/月 macOS M2，个人账号免绑卡 | Codemagic 账号 + 连仓库 | 不想折腾 YAML，网页点按钮出包 |
| **Bitrise** | 有免费层 | Bitrise 账号 | 团队已有 Bitrise |

命令层面只需换 `--provider`：`builder ios build --provider codemagic`

---

## 4. IPA 分发与安装的硬性约束（必须转达给朋友）

1. **不要你替他签**。免费 Apple ID 自签名与设备 UDID 绑定，你签的包他装不上。
   正确做法：你把 IPA 发给他，他在**自己的电脑**上用爱思助手「工具箱 → IPA 签名」，用**他自己的 Apple ID** 签完再装。
2. **免费签名有效期 7 天**，到期需重新签名。
3. **同一 Apple ID 同时最多 3 个**自签应用。
4. **自签应用不支持推送通知**，部分系统权限受限。
5. 长期/多设备用，考虑付费开发者账号（$99/年，签名有效期 1 年，不受 UDID 绑定限制）。

---

## 5. 在新会话中如何调用（给 AI 的交接提示词）

> 直接复制下面这段作为新会话的开场，Agent 就知道该干什么：

```
我的 iOS 开发环境在 E:\POBR：
- Flutter: E:\POBR\flutter（PATH 已配）
- builder CLI: E:\POBR\ios-builder\builder.exe（PATH 已配，v0.11.0）
- 测试工程: E:\POBR\ios_test（含 ios/ 和 .github/workflows/ios-build.yml）
- VS Code: dart.flutterSdkPath 已指向 E:\POBR\flutter

请帮我：<这里写具体要做的事，例如「在我这个项目上跑 builder init」或「查 builder ios build 的产物」>
注意：不要自动执行 git push，也不要自动触发云端构建，等我说。
```

**环境自检一条命令**（新会话开场先跑这个确认现状）：

```powershell
builder --version; builder auth status; flutter --version
```

---

## 6. 常见坑（本机已踩过）

| 现象 | 原因 | 处理 |
| --- | --- | --- |
| `builder init` 报 `EOF` | 它是交互式向导，管道喂 EOF 会退出 | 用真终端交互，或 `echo \`n\`n\`n | builder init` |
| `builder init` 报 `not a git repository or no 'origin' remote` | 工程没 init git 或没配 origin | 先 `git init` + `git remote add origin <url>` |
| npm 上的 `ios-builder` 包 | **不是同一个东西**（devfd/ios-builder，v0.1.0，无 bin）| 用 GitHub Release 的 `builder-windows-amd64.exe` |
| `builder ios build` 报未登录 | 没跑 `builder auth` | 先 `builder auth github`（或 codemagic/bitrise）|

---

## 7. 尚未完成 / 需要你操作的部分

| 项 | 状态 | 说明 |
| --- | --- | --- |
| `builder auth <provider>` | ⬜ 待办 | 需要你的 GitHub / Codemagic / Bitrise 账号授权 |
| 把 `ios_test` 推到真实 GitHub 仓库 | ⬜ 待办 | 当前 origin 是占位 `POBR-PLACEHOLDER/ios_test` |
| 真机 / 模拟器肉眼验收 | ⬜ 待办 | `builder ios share` 可在 MobAI App 里用模拟器看 |
| 签名材料 | ⬜ 待办 | `builder signing setup` 走一遍，或仅在 GitHub Secrets 里配 |

---

## 8. 参考

- [ios-builder (MobAI-App)](https://github.com/MobAI-App/ios-builder) — 1246 stars，Go 编写
- [Codemagic](https://codemagic.io/) — 500 分钟/月免费 macOS M2
- [爱思助手](https://www.i4.cn/) — IPA 签名与安装

---

## 9. 【本轮更新】GitHub 仓库已接通，首个 IPA 已产出

### 9.1 仓库

```
https://github.com/Pob1osov/ios_test   （public，macOS runner 完全免费）
```

`builder.json` 的 `github.owner` 已从占位 `POBR-PLACEHOLDER` 改为 `Pob1osov`。
`origin` 已指向真实仓库，`master` 分支已推送。

### 9.2 实测构建结果

| 项 | 值 |
| --- | --- |
| Run ID | 45777750805 |
| 触发方式 | workflow_dispatch（手动） |
| 状态 | **success** |
| 耗时 | **4.2 分钟** |
| Runner | macos-latest（GitHub 托管） |
| 产物 | `ipa` artifact，**37.97 MB** |
| 下载到本地 | `E:\POBR\ios_test\dist\ios_test.ipa`（38.41 MB） |
| 链接 | https://github.com/Pob1osov/ios_test/actions/runs/45777750805 |

IPA 结构已验证：`Payload/Runner.app/Runner`、`Runner.debug.dylib`、
`Base.lproj/Main.storyboardc` —— 是合法的 iOS 应用包。

### 9.3 【重要】找到并修复了一个隐藏 bug

`builder init` 生成的 workflow 里这一行（`${` `{` 之间无空格，下同）：

```yaml
run-name: iOS Build ${`{ inputs.build_id || github.ref_name }`}
```

**问题**：`inputs.*` 只在 `workflow_dispatch` 下存在。这个 workflow 同时挂了
`on: push: tags`，push 触发时 `inputs` 不存在，**GitHub 解析器判定整个 workflow 无效，
静默拒收**（`actions/workflows` 返回 0，页面上只显示 “No workflows found”，不给任何报错）。

**修复**：

```yaml
run-name: iOS Build ${`{ github.event.inputs.build_id || github.ref_name || github.run_number }`}
```

`ios-build.yml` 和 `ios-share.yml` 两个文件都改了。修复后立即注册成功（state: active）。

**排查过程记录**（供以后参考）：

1. 先排除文件编码问题 → 无 BOM、全 LF、仅 3 个非 ASCII 字节
2. 再排除 YAML 语法 → pyyaml 解析通过
3. 再排除 action 版本问题 → 逐个核对 `actions/checkout@v7`、`actions/cache@v6`、
   `actions/upload-artifact@v7` 以及子路径 `actions/cache/restore@v6`、
   `gradle/actions/setup-gradle@v6` 等全部真实存在（`subosito/flutter-action` 用的是
   `action.yaml` 而非 `.yml`，也是合法的）
4. 用最小 workflow 对比 → 能注册，说明仓库和 Actions 配置正常
5. **用同一文件的 `on:` 段 + 最小 job → 能注册**，锁定问题在文件头或 `jobs:` 之后
6. **原文件删掉 `run-name` 一行 → 立刻注册成功**，根因确认

### 9.4 现在怎么出包

```powershell
cd E:\POBR\ios_test

# 方式一：builder CLI（需要先 builder auth github 走 OAuth）
builder ios build --unsigned
# IPA 落到 .\dist\

# 方式二：直接用 git tag 触发（不需要 builder 登录）
git tag ios-build/my-build-001
git push origin ios-build/my-build-001
# 跑完自动删 tag，产物在 Actions 的 Artifacts 里
```

### 9.5 仍未完成

| 项 | 原因 |
| --- | --- |
| `builder auth github` | builder 只支持 OAuth Device Flow + 系统 keyring，**不接受 PAT**。需要你在终端跑一次 `builder auth github` 并完成浏览器授权 |
| 签名 IPA | 需要 Apple Developer 证书 + provisioning profile，配到 GitHub Secrets |
| TestFlight 上传 | 需要 App Store Connect API Key（`builder auth apple`）|

