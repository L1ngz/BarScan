<p align="center">
  <img src="docs/icon.png" alt="BarScan" width="96" height="96">
</p>

# BarScan

[English](README.md) · **简体中文**

BarScan 是一款原生 macOS 扫码应用。你可以拖入图片、粘贴截图，或用摄像头读取条形码和二维码。用 iPhone 对准一整页标签，慢慢移动镜头，识别到的新码会逐个加入列表。所有识别都在 Mac 上完成。

## 构建和运行

需要 **macOS 14 或更高版本**，以及 Xcode 或 Xcode 命令行工具提供的 **Swift 5.9 或更高版本**。BarScan 使用苹果自带的框架，无需安装第三方依赖。

克隆本仓库或下载源码 ZIP。在终端进入项目目录后运行：

```sh
./scripts/build.sh
open .build/BarScan.app
```

构建脚本会编译应用、打包图标和本地化资源，并在本机签名。如果想用 Spotlight 打开应用，在 Finder 中按 **⌘⇧G** 进入项目里的隐藏目录 `.build`，把 `BarScan.app` 复制到「应用程序」文件夹。

应用默认使用英文，支持简体中文。要切换语言，可以在「系统设置 → 通用 → 语言与地区 → 应用程序」中添加 BarScan 并选择语言，然后重新打开应用。

## 扫码

| 输入方式 | 操作 |
| --- | --- |
| 图片 | 把图片拖进窗口，或按 **⌘O** 打开文件。BarScan 会在图上标出每个识别到的码。 |
| 截图 | 按 **⌃⇧⌘4** 将截图复制到剪贴板，再回到 BarScan 按 **⌘V** 粘贴。 |
| 摄像头 | 选择摄像头后按 **⌘回车** 开始扫描，再按一次结束。 |

BarScan 支持 QR、Code 128 和 EAN-13 等常见格式。点击结果旁的「复制」即可将文本复制到剪贴板。

### 一次扫描多个码

摄像头会持续扫描，直到你点击「完成扫描」。同一次扫描中，格式和内容都相同的码只显示一次。结果页会展示识别到最多不同码的那一帧，其他画面里识别到的码会单独列在下方。

如果希望自动结束，勾选「自动完成」。发现第一个码后开始计时，连续 2 秒没有新码就会结束。BarScan 会记住这个设置和上次选用的摄像头。

## 用 iPhone 当摄像头

1. 使用运行 iOS 16 或更高版本的 iPhone XR 或更新机型。让两台设备登录同一 Apple 账户，并开启双重认证。
2. 在 iPhone 上打开「设置 → 通用 → 隔空播放与连续互通 → 连续互通相机」。两台设备都要开启 Wi-Fi 和蓝牙。
3. 锁定 iPhone，把它放在 Mac 附近，后置摄像头对准标签。也可以用 USB 连接，在手机提示时选择信任这台 Mac。
4. 在 BarScan 的摄像头菜单里选择 iPhone。若列表里没有，点击「刷新摄像头列表」。换手机后，重新选择一次新手机即可。

首次使用时请允许访问摄像头。如果之前拒绝了权限，可以在「系统设置 → 隐私与安全 → 摄像头」中开启。[Apple 连续互通相机指南](https://support.apple.com/zh-cn/102546)

## 开发

运行 `swift test` 检查单图多码、跨帧去重、空白图片和无效图片的处理。测试会在本机生成样例，无需连接摄像头。

- [App.swift](Sources/BarScan/App.swift) 提供 SwiftUI 窗口、快捷键和结果展示。
- [Model.swift](Sources/BarScan/Model.swift) 管理扫码流程、摄像头列表和偏好设置。
- [Camera.swift](Sources/BarScan/Camera.swift) 通过 AVFoundation 获取视频帧。
- [Scanner.swift](Sources/BarScan/Scanner.swift) 通过 Vision 解码并合并多帧结果。
- [Resources](Resources) 存放应用信息、图标和中文翻译。

BarScan 通过 macOS 的用户偏好设置保存摄像头选择和自动完成选项。图片和视频帧在内存中处理，扫码数据留在本机。
