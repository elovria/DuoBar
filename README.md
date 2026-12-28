<p align="center">
  <strong>简体中文</strong> · <a href="README.en.md">English</a> · <a href="README.zh-Hant.md">繁體中文</a> · <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <img src="docs/preview/duobar-zh-Hans.png" width="840" alt="DuoBar 菜单栏面板示例，电量 82%，正在充电，已连接 Wi-Fi、蓝牙音频和 VPN">
</p>

<p align="center">
  <strong><a href="https://github.com/elovria/DuoBar/releases/latest">下载 Mac 版</a></strong>　·　<a href="https://elovria.com/apps/duobar?lang=zh">试用交互演示</a>　·　<a href="https://github.com/elovria/DuoBar/releases">更新记录</a>
  <br>
  <sub>macOS 14 及以上　·　Apple 芯片和 Intel 通用版　·　MIT 开源</sub>
</p>

DuoBar 把电量、网络和你关心的系统状态放进 Mac 菜单栏的一个图标里。点一下，图标就拆成三行，每一行都能展开。

## 读懂一个图标

| 位置 | 「日常」场景里能看到什么 | 点开以后 |
| --- | --- | --- |
| **外圈** | 圆环表示剩余电量。闪电表示正在充电，插头表示已接电源 | 查看剩余时间、最大容量和循环次数 |
| **中心** | 当前使用 Wi-Fi、网线还是个人热点 | 看信号强度，切换 Wi-Fi 网络 |
| **底部四点** | 从左到右是静音、蓝牙音频、VPN 和内存压力 | 指向任意一项，菜单栏上对应的圆点会高亮 |

**1.7.2 源码版**的「设置 → 图标」可以切换浅色和深色预览。把指针移到布局行或圆点上，放大的图标会标出对应位置。点图标可预览面板拆分。拖动行或圆点可以交换位置，四个点也能合起来显示 CPU 占用或网速。

## 开会、写代码，或只看一眼

- **开会时**，切到「会议」，看看麦克风是否在用、声音是否静音。想让 DuoBar 自动切换，可以在「设置 → 场景」开启麦克风触发。
- **写代码时**，切到「开发」，让 CPU 占用、网速和信号强度常驻。也可以设为接上外接显示器时自动切换。
- **临时查看**，把指针移到图标上，按住 <kbd>⌥ Option</kbd> 查看 CPU、网速和内存，松开就回到原来的布局。

<details>
<summary>场景保存、最近变化和接电动画</summary>

- 修改自动保存在当前场景。想保留旧布局，先在「场景」里另存一份。各场景共用图标大小和配色。
- 两种自动切换默认都关闭。同时触发时会议优先，面板和设置关闭后才切换。手动选择会保持到触发条件变化。
- 「最近变化」只在本次运行中保留最近三条记录，不记录网络名或设备名。可清空或关闭。
- 外圈显示电量时，接通电源会播放一次动画。可在「图标 → 颜色与动画」预览或关闭。低电量模式和「减弱动态效果」会跳过动画。
- 外接屏菜单栏较矮时，图标会自动缩小，断开后恢复。按住 <kbd>⌘</kbd> 拖动图标可以调整菜单栏位置。

</details>

## 安装

1. 在[最新发布页](https://github.com/elovria/DuoBar/releases/latest)下载文件名以 `-universal.dmg` 结尾的安装包。两种架构共用一个文件。
2. 打开镜像，将 **DuoBar** 拖到「应用程序」，双击启动。首次打开前请核对下载来源。应用使用自签名证书，尚未经过 Apple 公证。若 macOS 拦截，请在确认来源可信后前往「系统设置 → 隐私与安全性」选择「仍要打开」。
3. 语言默认跟随系统。在「设置 → 通用 → 语言」可随时切换简体中文、繁體中文、English 和日本語。

通用版包含 `arm64` 和 `x86_64`。AMD 处理器的机器需已有可运行的 x86-64 版 macOS，尚未在 AMD 实机验证。

## 权限与反馈

显示 Wi-Fi 名称需要定位权限。展开 Wi-Fi 详情才会扫描附近网络。只有勾选「记住密码」才会将密码存入本机钥匙串，可在「通用」里清除。企业网络请在系统设置中加入。蓝牙指示灯只读取开关状态。

在「设置 → 意见反馈」填写草稿，或[查看已有问题](https://github.com/elovria/DuoBar/issues)。点击「在 GitHub 上继续」后，草稿会通过网址传给 GitHub，由你确认发布。**Issue 公开可见**，请勿填写密码、网络名或个人信息。

<details>
<summary>从源码构建</summary>

**1.7.1 源码版**在面板中用蓝色 ↓ 显示下载速度，橙色 ↑ 显示上传速度。展开网络或网速，沿曲线移动指针查看最近 60 秒内的读数。网速合计 Wi-Fi、以太网和 USB 共享网络的流量，采样停止时清空曲线。点 Wi-Fi 开关旁的刷新按钮可以重新搜索附近的网络。

安装完整的 Xcode，使用支持两种架构的工具链。

```bash
git clone https://github.com/elovria/DuoBar.git
cd DuoBar
swift test
scripts/build.sh
```

应用生成在 `build/app.noindex/DuoBar.app`。运行 `scripts/package.sh` 可生成通用 DMG。

</details>

[MIT License](LICENSE) · DuoBar 是独立项目，与 Apple Inc. 无关联。
