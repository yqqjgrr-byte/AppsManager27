# AppsManager (iOS 27 Fork)

**应用名 / App name:** AppsManager（保持不变 / unchanged）  
**仓库名 / Repository:** AppsManager27  
**版本 / Version:** 1.8.4（iOS 27 修改版 / iOS 27 modified build）

> **中文：** 本仓库是 **Apps Manager** 的一个非官方分支/修改版，基于 Apps Manager 1.8.4，针对 iOS 27 进行适配和功能修复。应用名仍为 **AppsManager**，只有仓库名为 **AppsManager27**。
>
> **English:** This repository is an **unofficial fork/modified build of Apps Manager**, based on Apps Manager 1.8.4 with iOS 27 compatibility fixes. The app name remains **AppsManager**; only the repository is named **AppsManager27**.

## 下载 / Download

- IPA：[AppsManager_iOS27.ipa](AppsManager_iOS27.ipa)
- 校验文件 / Checksums：[SHA256SUMS.txt](SHA256SUMS.txt)
- 源码 / Source：[source/](source/)（iOS 27 Hook、内置文件浏览器集成与构建脚本 / iOS 27 hook, file-browser integration and build scripts）

```text
9ed9ffb7363c5231532b5f1c4687673d0362606b88d4c635907352daa53d1afd  AppsManager_iOS27.ipa
```

## 功能 / Features

- 应用列表显示真实应用名和真实数据大小。  
  The app list shows real app names and real data sizes.
- 下拉刷新会重新扫描全部应用的数据大小，不使用缓存值。  
  Pull-to-refresh rescans every app's data size instead of using cached values.
- 详情页显示唯一标识符、版本、最后更改时间、文稿与数据大小、程序包路径、用户数据路径和 App Group。  
  The detail page shows the bundle identifier, version, last modified date, Documents & Data size, bundle path, data path, and app groups.
- 备份 / 还原：备份保存在应用沙盒 `Documents/ADManager`，格式为 `.adbk`；还原失败时自动回退复制 `Documents` / `Library`。  
  Backup / restore: backups are stored in the app sandbox at `Documents/ADManager` as `.adbk`; if restore fails, it falls back to copying `Documents` / `Library`.
- 抹掉用户数据：优先通过 hotd0g 直接目录授权，回退时使用 `worse_query`；递归清理 `Documents`、`Library`、`tmp`、`SystemData` 等，保留 `StoreKit` 收据和容器元数据。  
  Wipe user data: uses hotd0g directory access first, with `worse_query` as a fallback; recursively clears `Documents`, `Library`, `tmp`, `SystemData`, etc., while preserving `StoreKit` receipts and container metadata.
- 应用列表通过 hotd0g 直接读取 `Data/Application` 目录，不再做全盘 inode 扫描；562 个应用的列表约 2 秒完成。  
  The app list reads `Data/Application` directly through hotd0g instead of a full inode sweep; 562 apps load in about two seconds.
- 设置中可选择漏洞利用方式：自动（优先 hotd0g，失败回退 worse_query）、仅 hotd0g、仅 worse_query；修改后重启生效。  
  Settings offers an exploit-method choice: Auto (hotd0g first, worse_query fallback), hotd0g only, or worse_query only; changes apply after a restart.
- 支持 iOS 15.0–27.3 RC（hotd0g 上游支持范围）。  
  Supports iOS 15.0–27.3 RC (the upstream hotd0g range).
- 备份、还原、抹掉完成后自动重新计算该 App 的数据大小，首页和详情页会刷新。  
  After backup, restore, or wipe, the app's data size is recalculated automatically and both the home list and detail page refresh.
- 内置文件浏览器：点击目录或路径直接打开，不再提示安装 Filza。  
  Built-in file browser: tapping a folder or path opens it directly instead of prompting to install Filza.
- 文件浏览器支持新建文件夹、导入文件/文件夹、复制路径、排序、选择、移动、复制、删除、重命名、ZIP 压缩/解压。  
  The file browser supports creating folders, importing files/folders, copying paths, sorting, selecting, moving, copying, deleting, renaming, and ZIP compression/extraction.
- 支持文本编辑、plist 查看/编辑、SQLite 查看、十六进制查看/编辑。  
  Text editing, plist viewing/editing, SQLite viewing, and hex viewing/editing are supported.
- 视频、音乐使用系统原生 `AVPlayerViewController` 播放。  
  Videos and music play through the native iOS `AVPlayerViewController`.
- 多语言：自动跟随系统语言。  
  Multi-language UI follows the system language automatically.
- 启动进度提示，避免数据准备完成前显示空白应用列表。  
  A launch progress indicator prevents a blank app list before data preparation finishes.

## 截图 / Screenshots

| 应用列表 / App list | 详情页 / Detail | 内置文件浏览器 / File browser |
| --- | --- | --- |
| <img src="screenshots/home.png" width="260"> | <img src="screenshots/detail.png" width="260"> | <img src="screenshots/file-browser.png" width="260"> |

## 安装 / Installation

**中文：**

1. 使用 AltStore、SideStore 或其他签名工具安装 `AppsManager_iOS27.ipa`。
2. 当前 IPA 使用自用证书签名。其他设备请使用自己的证书和描述文件重签；签名工具需要递归签名 `Frameworks`。hotd0g 路径不要求 App Group；如果 hotd0g 不可用并回退到 worse_query，则需要包含 **App Group** 的描述文件。
3. 首次启动会执行数据准备，等待进度完成后再进入应用列表。

**English:**

1. Install `AppsManager_iOS27.ipa` with AltStore, SideStore, or another signing tool.
2. This IPA is signed with a personal certificate. Re-sign it with your own certificate and provisioning profile; the tool must sign `Frameworks` recursively. The hotd0g path does not require an App Group; the worse_query fallback does.
3. The first launch prepares app data; wait for the progress to finish before using the app list.

## 更新说明 / Updates

- 集成 hotd0g 沙盒逃逸：直接获得 `/private/var/mobile/Containers/Data`、`Shared` 和 `Media` 的读写目录授权。  
  Integrated the hotd0g sandbox escape: direct read/write grants for `/private/var/mobile/Containers/Data`, `Shared`, and `Media`.
- 应用列表改为直接目录读取，不再做全盘 inode 扫描；首次/后续启动都明显更快。  
  The app list now uses a direct directory listing instead of a full inode sweep, making both first and later launches much faster.
- 应用列表仍保留 worse_query 路径遍历作为 hotd0g 不可用时的回退。  
  The worse_query path traversal remains as a fallback when hotd0g is unavailable.
- App 名称依次从原生 LaunchServices API、App bundle 的 `Info.plist`、LaunchServices 显示名获取，最后回退到 bundle ID。  
  App names come from the native LaunchServices API, the app bundle's `Info.plist`, then LaunchServices display names, with the bundle ID as the final fallback.
- 修复首次启动空白、一次性「开发者提示」遮挡列表的问题。  
  Fixed the blank first launch and the one-time developer alert covering the list.
- iOS 27 Hook 已移入 `Frameworks/AppsManagerHook.framework`，标准签名工具重签时会把它作为嵌套代码一并签名。  
  The iOS 27 hook now lives in `Frameworks/AppsManagerHook.framework`, so standard signing tools re-sign it as nested code.
- 备份、还原、抹掉后会重新计算对应 App 的数据大小。  
  The affected app's data size is recalculated after backup, restore, and wipe.
- hotd0g 路径不要求 App Group；只有回退到 worse_query 时才需要包含 App Group 的描述文件。  
  The hotd0g path does not require an App Group; only the worse_query fallback needs a profile with the App Group entitlement.

## 说明与限制 / Notes & Limitations

- 已在 iPhone 18 Pro Max（iPhone19,7）、iOS 27.0.1（24A446）上测试。  
  Tested on iPhone 18 Pro Max (iPhone19,7), iOS 27.0.1 (24A446).
- 授权状态仍为「试用」，未做激活破解。  
  The app remains in trial mode; no activation bypass is included.
- Keychain 受系统沙盒和权限限制，无法清除；如果目标 App 把登录令牌放在 Keychain，抹掉容器数据后仍可能保留登录状态。  
  Keychain data cannot be cleared due to sandbox and permission restrictions. If a target app stores its login token in Keychain, it may remain signed in after its container data is wiped.
- 部分第三方 App 的 bundle 无法读取时，版本号或图标可能显示为 `null` / 占位图标，不影响备份、还原和文件浏览。  
  When a third-party app bundle cannot be read, its version or icon may show `null` / a placeholder; this does not affect backup, restore, or file browsing.
- 本仓库仅用于自用测试与数据迁移，请遵守目标 App 的许可协议和当地法律法规。  
  This repository is intended for personal testing and data migration only. Respect the target apps' licenses and applicable laws.
- 源码中的 WQ Files 相关部分遵循 GPL-3.0-or-later，详见 [source/LICENSE](source/LICENSE)。  
  WQ Files-derived source is licensed under GPL-3.0-or-later; see [source/LICENSE](source/LICENSE).

## 校验 / Checksum

```text
9ed9ffb7363c5231532b5f1c4687673d0362606b88d4c635907352daa53d1afd  AppsManager_iOS27.ipa
```
