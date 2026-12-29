# OrangeFox 云编译工程：realme X7 Pro / RMX2121CN

**[第 10 轮 R12.0_2](https://github.com/lbdslbds/orangefox-rmx2121cn/actions/runs/52511308151) 已通过手电筒实测。连接本次测试的 USB PD 电脑时，进入界面后可自动恢复受电，启动早期仍有短暂反向供电。**
上游版本为 R12.0，`_2` 是本机型的维护修订号。安装包为
`OrangeFox-R12.0_2_FBEv1-CN-Unofficial-RMX2121.zip`。镜像和安装包的 SHA256 见
[校验清单](reports/build-10/SHA256SUMS.txt)。[离线报告](reports/build-10/offline-check.json) 和 [实机记录](reports/build-10/device-check.json) 分别列出验证范围。

- 手电筒沿用原菜单，直接调用 MT6360 的 50 mA 常亮档。菜单和驱动记录的 8 次开关一致，最长一次亮了 8.39 秒，最后两路灯均关闭。用户确认灯光和图标同步。本次未等待两分钟超时关灯。
- USB-C 启动时不再强制开启 OTG。首次进入 recovery 和从 fastbootd 返回时，内核日志分别记录约 14.1 秒、13.1 秒的对外供电，随后自动切换到受电端。拔插同一条线时又记录到约 38 毫秒的对外供电。时间取自 VBUS 日志，未用外接电表测量电流。
- 测试只刷写独立 recovery 镜像，boot 哈希保持不变。全屏、触摸、ADB、自动解密、Windows MTP 双向传输、fastbootd 查询与返回、Android 启动均通过。未测试 OTG 外设、其他主机或充电器。
- 与第 8、9 轮相同，日志仍有时区 APEX、`my_company`、`my_preload` 挂载报错。本次测试的功能均可使用。

这一版采用 2026 年 12 月 26 日的 [OrangeFox 主程序](https://gitlab.com/OrangeFox/bootable/Recovery/-/commit/f90ffc27bbff67e4e9642bad16c74d9fba26aa0f)
和 [vendor](https://gitlab.com/OrangeFox/vendor/recovery/-/commit/b901ba936f5f6e10ed95c17c9c4ae549f92b49de)。
计算 Data 备份大小时会避开尚未解锁的用户目录，无法确认用户解锁状态时会停止备份并提示。
本次还包含 Linux 主机读取 MTP 日期时的兼容性修复和 CPU 温度读数修复。
设备树沿用第 8 轮的全宽显示、自动解密、fastbootd USB 描述符、电量和内置 Magisk 30.7 配置。

[第 9 轮实机记录](reports/build-9/device-check.json) 记录了持续反向供电和手电筒按钮失效的复现过程。
此前内置 Magisk 安装和恢复原 boot 的验证范围见 [第 8 轮记录](reports/build-8/device-check.json) 和 [Magisk 记录](MAGISK-DEVICE-TEST.md)。
历史测试包括[第 7 轮电量修复](BATTERY-DEVICE-TEST.md)和[第 6 轮核心功能](FINAL-DEVICE-TEST.md)。

适配目标是本机自制 ColorOS 移植 ROM：系统声明 Android 17 / API 37，vendor 为
Android 12 / API 31，内核 4.14.186+。设备为 A-only，独立 recovery 分区 128 MiB，
动态 super 分区，1080×2400 屏幕，FBE v1，Trustonic Keymaster 4.1。

## 使用 GitHub Actions

1. 将本目录的**全部内容**上传到 GitHub 仓库根目录，包含 `.github` 隐藏目录。
2. 打开仓库 **Actions → Build OrangeFox RMX2121CN → Run workflow**。
3. 等待工作流完成。下载本次运行底部的 **OrangeFox-RMX2121CN-运行编号** artifact。
4. artifact 是下载容器，需先解压。里面的 OrangeFox 安装 ZIP 才是 recovery 安装包。
   不要把整个 artifact ZIP 当作刷机包。
5. 若失败，查看 `sync.log`、`build.log`，保留第一处错误的上下文。

工作流手动触发，使用 `ubuntu-22.04` x64、4 并行任务、12 GiB swap，最长 350 分钟。
使用官方 `actions/checkout` v7.0.1 和 `actions/upload-artifact` v7.0.2，固定完整提交 SHA。
它会清理 GitHub 临时虚拟机上的无关 SDK，并检查空间。源同步采用随工程打包的
官方 OrangeFox sync 脚本，选择 12.1 分支，不会因为系统显示 API 37 就切换到更高
编译分支。实际 OrangeFox 发布版本由官方源码决定。

构建前校验原始内核和 blobs；构建后检查 boot header v2、2048 页大小、128 MiB
大小限制、内核/DTB/DTBO 哈希、OrangeFox 标记、安装包内镜像一致性及设备名标记。
这些是离线检查，不能证明触摸、挂载、fastbootd 或解密工作正常。

工作流仅有 `contents: read` 权限，不需要个人 token、SSH 密码或 GitHub secrets。
结果上传 Actions artifacts，不创建 GitHub Release。公开仓库的标准 runner 当前可
免费使用；保留 artifact 14 天。GitHub 的资源限制可能导致同步或构建失败。

参考：[GitHub runner 规格](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)、
[OrangeFox 编译说明](https://wiki.orangefox.tech/dev/building)。

## 设备树来源和改动

基础是 [zeng-github01 的 RMX2121 TWRP 设备树](https://github.com/zeng-github01/android_device_realme_RMX2121)，
分支 `twrp-12.1_cn`，提交 `f18bb09091104cdfc92417c111037110de924327`。
原始 README 保存在 `device/realme/RMX2121/UPSTREAM-README.md`。

其内核、DTB、DTBO 与本地 TWRP 镜像备份完全一致；93/94 个预编译二进制/固件
与备份一致。不同的是 fastboot HAL，采用公开设备树当前版本，需实机验证。
init、USB、VINTF 文本配置存在上游版本差异；这些配置采用公开设备树版本。
首次实机测试已确认当前 recovery 分区与备份相同，候选可启动且 ADB 正常，但用户
报告左黑右显示的半屏问题。解密在原 TWRP 和候选中均未确认成功；详见
[首次测试记录](FIRST-DEVICE-TEST.md)。首版候选不能作为稳定版本使用。

当前构建保留新版 atomic DRM，通过 `scripts/patch-mtk-drm.py` 为 MediaTek 驱动选择
支持当前屏幕 CRTC 的一个全宽主平面，由内核处理硬件 dual-pipe 分割，避免 SDE
默认两个用户态平面的半屏异常。补丁严格检查输入源码哈希，并保存输出哈希，
第 4 轮已实机确认完整显示与触摸。`vendor-tools/recovery-legacy-drm/` 的旧版 TeamWin 实现只保留
作对照，当前构建不使用。安装 ZIP 接受 RMX2121 和 RMX2121CN，产物检查会核对完整断言。

新增 `vendorsetup.sh`，导出 OrangeFox 所需配置，使用 vanilla 模式和 Keymaster 4.1。
移除 TWRP 的 Y/H 偏移，设置 OrangeFox 2400 屏幕高度。为本地移植 ROM 增加
system_ext、my_manifest、my_bigball 的 ext4/EROFS logical 挂载项。原始 fstab/flags 保留。运行时在 userdata DE 初始化前只读读取系统版本和 SPL，
配置内存属性并重启 Keymaster/keystore2；移除设备和通用 init 重复的 fastboot USB action。
第 5 轮已确认自动解密成功。fastboot 模式关闭不兼容的 Microsoft OS 描述符，
ADB/MTP 模式恢复该选项；第 6 轮已确认无需手动 USB 属性修改即可连接 fastbootd 并返回。
沿用 recovery 最小源码清单需要的 `ALLOW_MISSING_DEPENDENCIES=true`；实际编译目标
及镜像仍需通过构建和产物检查。移除了无源码、且预编译设备 blobs 未引用的
`ashmemd_aidl_interface-cpp` 和 `libashmemd_client` 两项历史依赖。

设备树来源和原始内核组件哈希保存在 `provenance.json`。
`vendor-tools/orangefox-sync/` 使用官方 [v038 同步脚本](https://gitlab.com/OrangeFox/sync/-/commit/d13bd8f021bb3c5223fc354e9e623dd01619f380)。
上游已经修正 vendor/twrp 的补丁路径。构建脚本在加载 AOSP
envsetup 时允许可选初始化脚本返回非零，然后核查 lunch/mka 函数并严格检查编译结果。
每次构建保存 `manifest.xml`。同步工具额外检出的 OrangeFox 主程序、vendor、vold、update_engine 和 zstd 的实际提交见
[本轮源码记录](reports/build-10/source-commits.txt)。上游分支会继续变化。

已有的版权声明保留。OrangeFox 源码按其原始许可证使用；对外发布修改后的成品时，
应同时保留并提供相应源码和修改，预编译内核的对应源码也需要由其原提供者确认。

## 本地 Linux 编译入口

在已经安装 Android recovery 编译依赖、`repo` 和 Java 11 的 **x86_64 Linux 普通用户**下：

```bash
bash scripts/sync-sources.sh "$HOME/fox_12.1"
bash scripts/build.sh "$HOME/fox_12.1"
```

`prepare-runner.sh` 只允许在 GitHub 托管临时 runner 上执行，不能用于个人电脑。
ARM 树莓派/OpenWrt 不适用于这条编译流程。

实机测试步骤和限制见 [TESTING.md](TESTING.md)。
