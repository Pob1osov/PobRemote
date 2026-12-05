# E:\POBR 环境安装报告

生成时间：2026-11-26 12:57:28

## 0. 环境预检
| 检查项 | 结果 |
| --- | --- |
| E:\POBR | 已创建 |
| USERPROFILE | C:\Users\POBLOSOV（无中文）|
| TEMP | C:\Users\POBLOSOV\AppData\Local\Temp（无中文）|
| LOCALAPPDATA | C:\Users\POBLOSOV\AppData\Local（无中文）|
| BIOS 虚拟化 | True |
| VBS/DeviceGuard | 0（未启用，VirtualBox 兼容）|

## 环境变量（User 级）
```
JAVA_HOME = E:\POBR\jdk21
ANDROID_HOME = E:\POBR\AndroidSdk
ANDROID_SDK_ROOT = E:\POBR\AndroidSdk
PUB_CACHE = E:\POBR\.pub-cache
PUB_HOSTED_URL = https://pub.flutter-io.cn
FLUTTER_STORAGE_BASE_URL = https://storage.flutter-io.cn
```
PATH 追加：E:\POBR\flutter\bin ; E:\POBR\AndroidSdk\platform-tools ; E:\POBR\AndroidSdk\cmdline-tools\latest\bin ; E:\POBR\AndroidSdk\emulator ; E:\POBR\jdk21\bin ; E:\POBR\craft-anything\craft-anything-0.6.1-windows-x64-portable

## 1-2. 复用项（未重装）
| 软件 | 版本 | 路径 |
| --- | --- | --- |
| Git | 2.56.1.windows.1 | C:\Program Files\Git\cmd\git.exe |
| VS Code | 1.140.0 | C:\Users\POBLOSOV\AppData\Local\Programs\Microsoft VS Code |

## 3-10. 新装项
| 软件 | 版本 | 路径 | 大小 |
| --- | --- | --- | --- |
| Flutter SDK | 3.50.1 stable | E:\POBR\flutter | 3.2 GB |
| Dart | 3.14.0 | （随 Flutter）| - |
| Temurin JDK | 21.0.13.1 LTS | E:\POBR\jdk21 | 0.32 GB |
| Android SDK | platform-tools 37.0.3 / android-36 / build-tools 36.1.0 | E:\POBR\AndroidSdk | 0.42 GB |
| Visual Studio 2022 Community | 17.14.45（含 C++ 桌面工作负载）| E:\POBR\VS2022 | 5.29 GB |
| Google Chrome | 158.0.8127.89 | C:\Program Files\Google\Chrome | - |
| VirtualBox | 7.2.22 r175245 + 扩展包 | C:\Program Files\Oracle\VirtualBox | - |
| Craft Anything CLI | 0.6.1（SHA256 已校验）| E:\POBR\craft-anything | 0.14 GB |
| DevEco Studio | 26.0.0.865 (DS-261.23567.138.36.2600865) | E:\POBR\DevEco | 11.26 GB |
| MuMu 模拟器 | 已有，Android 15 | E:\Program Files\Netease\MuMu | - |

## 7. 液态玻璃验证（E:\POBR\test_flutter）
```
liquid_glass_widgets 1.21.0 / cue 0.4.0 / motor 1.1.0
flutter analyze      -> 仅 1 条 material.dart 弃用提示，无 error
flutter build windows --debug -> Built build\windows\x64\runner\Debug\test_flutter.exe
运行 exe -> 进程存活，玻璃面板与文字正常渲染，无崩溃
```

## 8. VirtualBox 虚拟机
| VM | 配置 | 目录 |
| --- | --- | --- |
| Win11-Test | EFI / TPM 2.0 / 4GB / 2CPU / vboxsvga+3D | E:\POBR\VMs |
| Linux-Test | EFI / 4GB / 2CPU | E:\POBR\VMs |
扩展包：Oracle VirtualBox Extension Pack 7.2.22 已安装

## 9. MuMu 连接
```
实例 0：Android 15.0，x86_64，adb 端口 16384
adb connect 127.0.0.1:16384 -> device
flutter devices -> 23117RK66C (mobile) android-x64 Android 15 (API 35)
```

## 11. Craft Anything 插件
```
CLI：E:\POBR\craft-anything（0.6.1，SHA256 = bd370fbaa2b44dbc13581db5ffd2bf66924ed40e433c7902212aa17ca781de54）
插件：E:\POBR\plugins\dsh-craft-anything（v0.7.3）
profile link：C:\Users\POBLOSOV\.dsh\profiles\web（dependencies + bundles 均已写入）
CLI 副本：C:\Users\POBLOSOV\.dsh\plugins-data\craft-anything\bin\craft-anything-cli.exe
注意：需重启 DSH Web 后 mcp__craft__* 工具才会出现
```

## 关键限制
1. Flutter 鸿蒙产物仅支持 arm64-v8a，Windows 上 x86 鸿蒙模拟器无法运行 Flutter 应用 —— 鸿蒙侧需真机/云调试。
2. DevEco 首启窗口在本机未见渲染（进程/日志正常，索引已建）。首次打开需在桌面双击 E:\POBR\DevEco\bin\devecostudio64.exe 完成 SDK 向导。
3. DevEco SDK 默认路径为 E:\POBR\DevEco\sdk（英文，合规）。

