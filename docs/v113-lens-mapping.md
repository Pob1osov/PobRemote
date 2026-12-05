# v0.0.113 · lens 部件映射（页面重绘依据）

来源：E:\POBR\_src\design-systems\design-systems-main\lens\lens-showcase.html 的 componentCatalog。
18 个可复用部件 + 4 个数据展示，英文名即组件名；Flutter 侧对应 LensButton / LensSwitch / …（见 packages/pobr_ui/lib/src/lens/kit/）。

## 统一规则
- 每个「卡片/区块」一律用 panel（弹性面板，圆角 34、padding 24）。
- 底部三键导航一律用 dock；顶部返回用 icon-button；主行动键用 button（min-height 44、全圆角）。
- 分组切换（常规/安全/键盘/网络；在线/离线）用 tabs；互斥数值单选（720p/1080p/1440p、60/120fps）用 choices。
- 开关行用 toggle-tile（带副标题）或 switch（纯开关）。
- 表格型数据（端口映射规则、串流统计）用 records-table；瞬时指标（fps/码率曲线）用 line-chart 或 bar-chart。
- 传输/连接进度用 progress；结果与错误用 notification。
- 字体全部走系统栈（G16），不引入自定义字体。

## 移动端（PobRemote_M + pobr_ui/mobile）
| 页面 | 现有元素 | 换成 |
| --- | --- | --- |
| mobile_home_page / mobile_devices_view | 标题「可控设备」+ 副标题 | 保留排版，字体 token 化 |
| 同上 | 右上「全部设备」胶囊 | button（icon 变体，图标+文字） |
| 同上 | 每台设备卡（缩略图+名称+地址+chevron） | panel（内含 icon-button 缩略图 + 文字块 + 状态 tag） |
| 同上 | 「在线设备 N / 离线设备 N」分组 | tabs 或 collapse 标题（保持现有折叠交互） |
| 同上 | 底部三键 Dock | dock（保留现有 60% 圆角与弹性缩放，外观按 lens dock） |
| mobile_device_detail_page | 预览卡 | panel（内嵌画面占位/首帧） |
| 同上 | 功能条 5 项（文件传输/观看模式/终端/远程开机/更多） | panel 内 5×icon-button |
| 同上 | 快速启动虚线区 | panel + button |
| pages/add_device_page | 两个输入框 | 输入容器按 search 的规格（高 48、圆角 pill），文字仍用字段标签 |
| 同上 | 确认键 | button |
| 同上 | PIN 弹窗 | panel + 大字 PIN + button（取消） |
| 同上 | 配对审批卡 + 错误 | panel；错误用 notification（不得再出现「HTTP 444」原文） |
| pages/mobile_settings_page | 分组卡（本机/串流/关于） | panel |
| 同上 | 画面/声音/深色 开关 | toggle-tile |
| 同上 | 720p/1080p/1440p、60/120fps | choices |
| 同上 | 语言 中文/English | tabs |
| 同上 | WOL、允许共享屏幕 | switch |
| mobile_files_page | 三个圆形入口 | icon-button ×3（圆形 48） |
| 同上 | 连接状态行 | notification（info 态） |
| 同上 | 传输中/已接收/已发送列表 | card-list；单条进度用 progress |
| mobile_terminal_page | 输出区（黑底等宽） | panel（深色玻璃内嵌终端底） |
| 同上 | 命令输入 + 发送 | search 规格输入 + button |
| mobile_more_page | 工具列表（文件传输/观看模式/终端/远程开机/重启/关机） | card-list 或 menu（行 = 图标+标题+副标题+chevron） |
| mobile_mine_page | 头像/账号区 | panel |
| 同上 | 已接收文件/消息中心/帮助/设置 | menu |

## 电脑端（PobRemote_C + pobr_ui/desktop）
| 页面 | 现有元素 | 换成 |
| --- | --- | --- |
| desktop_sidebar | 左侧导航（我的设备/PobR 设备/全部设备/收藏设备/设置） | panel（窄栏）+ 行式 nav（active 用 accent 底）；底部「设置」固定 |
| desktop_devices_view | 被控端状态卡（版本/端口/已配对/刷新） | panel + icon-button（刷新） |
| 同上 | 设备卡（PobR 设备） | panel（卡片列表，见下 device detail） |
| desktop_device_detail_view | 预览卡 + 功能条 5 项 | panel + panel 内 icon-button ×5 |
| 同上 | 快速启动虚线 + 添加 | panel + button |
| desktop_all_devices_view | 电脑 / 手机平板 分组 | tabs + card-list |
| desktop_favorites_view | 空态插画 + 添加按钮 | panel（空态）+ button |
| desktop_file_transfer_page | 连接卡、本机文件、下载目录、发送 | panel ×3 + button + progress |
| desktop_terminal_page | 连接卡 + 终端输出 | panel + panel(dark) + search 输入 + button |
| desktop_port_mapping_page | 规则列表 | **records-table**（光学记录表）+ button + notification |
| pages/desktop_settings_page | 四个 tab（常规/安全/键盘/网络） | **tabs** + panel |
| 同上 | 分辨率/帧率 | choices |
| 同上 | 开关项 | toggle-tile / switch |
| 同上 | 网络页 IP 列表、端口列表 | **records-table** |
| sunshine_settings_panel | 门户表单 + 配置项 | panel + search 规格输入 + button + drop-select（枚举项） |
| pages/stream_page | 顶部控制层（断开/旋转屏幕/统计） | panel + icon-button |
| 同上 | 连接中/等待首帧 | progress + notification |
| 同上 | 串流统计（fps/码率/丢帧） | records-table 或 line-chart |

## 电脑端液态玻璃（G15）
不改主体结构：sidebar / 卡片 / 控制层 / 弹窗的背景由不透明色改为 LiquidGlass（BackdropFilter blur+saturate、inset 高光、60% 平滑圆角），页面底色改为 lens page 渐变（#f7f8fa → 青绿雾面）。
