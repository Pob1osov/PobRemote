# 虚拟机：Windows 11 LTSC 2024 + Ubuntu 26.04.1 LTS

生成时间：2026-11-26 14:49:20

## 安装结果
| VM | 系统 | 状态 | 磁盘 | 资源配置 |
| --- | --- | --- | --- | --- |
| Win11-Test | Windows 11 企业版 LTSC 2024 (10.0.26100.1742) | ✅ 已装完并进桌面（当前 saved）| 13.97 GB / 80 GB | 6 GB / 4 CPU / EFI+TPM2.0 |
| Linux-Test | Ubuntu 26.04.1 LTS "Resolute Raccoon" (kernel 7.0.0-44) | ✅ 已装完并到 GDM 登录界面（当前 poweroff）| 11.95 GB / 80 GB | 4 GB / 2 CPU / EFI |

## 登录凭据（两个系统相同）
```
用户名 : pobr
密码   : Pobr2026!
主机名 : pobr-win11.local / pobr-linux.local
时区   : Asia/Shanghai   语言: zh_CN
```

## 启动方式
```powershell
# GUI 方式（推荐，能看到桌面）
& "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" startvm "Win11-Test" --type gui
& "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" startvm "Linux-Test" --type gui

# 无界面后台
& "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" startvm "Win11-Test" --type headless
```

也可以直接用 VirtualBox 图形界面双击启动。

## 系统盘位置
```
E:\POBR\VMs\Win11-Test\Win11-Test.vdi   (80 GB 动态分配)
E:\POBR\VMs\Linux-Test\Linux-Test.vdi   (80 GB 动态分配)
```

## 实测验证记录

### Ubuntu 26.04.1（Guest Additions 全通）
```
hostnamectl -> Ubuntu 26.04.1 LTS / Kernel 7.0.0-44-generic / x86-64
Hardware Model: VirtualBox / Firmware: VirtualBox
id -> uid=1000(pobr) gid=1000(pobr) groups=...,27(sudo),...,974(vboxsf)
GDM 登录界面已确认（用户 pobr）
```

### Windows 11 LTSC 2024
```
桌面已进入（截图确认：任务栏、开始菜单、回收站、时钟 2026/11/26 14:05）
Guest Additions 7.2.22 已安装（7/7 服务启动，拖拽可用）
注：guestcontrol 需交互式登录会话，headless 下不可用，GUI 登录后可正常执行
```

## 踩过的坑（重要）

1. **TPM extradata 导致 VM 无法启动**
   上一轮用 `setextradata VBoxInternal/Devices/tpm/0/Config/Enabled 1` 设置 TPM，
   VBox 7.2 报 `Unknown configuration value 
   正确做法：`VBoxManage modifyvm "<vm>" --tpm-type 2.0`（官方参数，不要用 extradata）。

2. **`--hostname` 必须带域名**
   只写 `pobr-win11` 会报 `Incomplete hostname`，必须写 `pobr-win11.local`。

3. **Linux 无人值守必须给密码**
   不给 `--user-password` 报 `Empty user password is not allowed`（桌面版 Ubuntu 强制）。

4. **内存是硬约束**
   物理内存 15.7 GB，两个 VM 同时跑（6 GB + 4 GB）后可用内存只剩 0.5-1.2 GB。
   **建议一次只开一个 VM**。

5. **IDE 控制器不支持热插拔**
   VM 运行中无法 `storageattach ... --medium none` 弹出 ISO，必须先关机。

## ISO 来源（已复制到英文路径）
```
E:\POBR\iso\win11-ltsc-2024-x64.iso          (4.92 GB，原路径含中文，已复制)
D:\Downloads\ubuntu-26.04.1-desktop-amd64.iso (6.04 GB，原路径可直接用)
```

## 下一步可做的事
- 在 Win11 里装 iOS 相关工具（如果要在 Windows VM 内做 iOS 开发）
- 在 Ubuntu 里装 Flutter / Android SDK（如果要 Linux 构建链）
- 给 VM 配共享文件夹（VirtualBox 设备 → 共享文件夹，或 vboxsf 挂载）

