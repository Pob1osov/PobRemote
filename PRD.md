# **基于开源Sunshine + Moonlight的“UU远程”逆向“计划**

## ***一、设计目的***

由于网易UU远程的VIP化和并不稳定的UDP/P2P服务器中转连接，现拟设计一款免费、开源（不商用）的远控APP，软件包含移动端和电脑端版本，覆盖*iOS、Android、HarmonyOS（phone/tablet）*（以上为移动端）、（以下为电脑端）*Windows、MacOS、Linux*操作系统，其中电脑端继承“主控（Moonlight）”与“被控（Sunshine）”功能，移动端仅配置“主控（Moonlight）”功能。连接方式上，使用Moonlight/Sunshine自带的IP（v4&v6）连接功能，使用体验上尽量复刻UU远程原版。源代码在Github上开放。

## ***二、工具/材料***

- 开发工具和环境的部署情况和使用方法详见README.md
- `E:\POBR\AgentFiles`下的所有文件（包括Sunshine&Moonlight各端的源代码和UU远程apk以供拆包）
- UU远程PC端本地文件（安装包：`E:\POBR\AgentFiles\uuyc_4.29.0.exe`；本地已安装路径：`D:\GameViewer`；请勿再次安装，请使用craft-anything和dsh-craft-anything插件逆向开发）
- Github Token: `[已移除，见 E:\POBR\_secrets\github_token.txt（本文件不入库）]`
- 安卓端软件测试：Mumu模拟器，启动路径为"E:\Program Files\Netease\MuMu\nx_device\15.0\shell\MuMuNxDevice.exe，启动后须等待20秒开机后使用ADB连接端口16384（如模拟器开启可直连）

## ***三、前置说明***

- 软件基础信息如下：

  - 软件名（安装后桌面显示的名称：`PobR`; Github README.md和链接内显示全名：`PobRemote`）
  - 安卓端应用包名：`psn.pob.remote`
  - 图标：根据版本号ALPHA/BETA/RELEASE选择`E:\POBR\AgentFiles\POBR-iconALPHA.png`/`E:\POBR\AgentFiles\POBR-iconBETA.png`/`E:\POBR\AgentFiles\POBR-iconRELEASE.png`
  - 版本号（用户规定版本号，如果存在内容更改但版本号未变，需要询问用户是否更改版本号）：`Alpha v0.0.100`（MAX: `Alpha v0.0.199`）；`Beta v0.0.200`（MAX: `Beta v0.0.999`）；`Release v0.1.100`（Release版本无上限版本号）

- 软件每次修改（更新版本号）都需要在（新建）changelog.md中分行列出修改内容；此外，请新建AGENT.md，并在其中说明每次更新的实现方式以供在新建会话/切换模型时可无缝衔接任务

- 软件内图标暂定使用UU远程apk内的原版贴图，请新建icons.md并使用表格列出仓库内每个图标文件名对应的图标图片及其在APP中的用处（显示位置）

- 在Beta v0.0.200版本前，仅开发Windows端和Android端，在此之后需要基于Android端编写iOS/iPadOS & 鸿蒙（phone/tablet）端，基于Windows端编写MacOS & Linux端。


