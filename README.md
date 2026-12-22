# 闪念

[![License: MITNC-1.0](https://img.shields.io/badge/License-MITNC--1.0-red.svg)](LICENSE)

<p>
  <img src="Inkling/Assets.xcassets/AppIcon.appiconset/AppIcon.png" alt="闪念图标：暖色底上一滴白墨" width="128">
</p>

iPhone 原生点子收集器。打开就能记下一条闪念，再交给你自己配置的远程 agent 分类、总结，并给出下一步。到了你设定的时间，这台手机用本地通知送来今天的摘要。

界面是简体中文，暖色纸面，并跟随系统浅色 / 深色模式。主屏幕名称是「闪念」。

## 运行要求

- iPhone，最低系统 iOS 17。工程只包含 iPhone（`TARGETED_DEVICE_FAMILY = 1`），没有 iPad 或 Mac 目标，也不使用网页套壳或跨端框架。
- Xcode 27（iOS 27 SDK）。共享 scheme 的 `LastUpgradeVersion` 是 2720。
- Swift 5。只用系统框架：SwiftUI、SwiftData、Speech、UserNotifications、BackgroundTasks。没有 Swift Package 或其他第三方依赖。
- 模拟器可以打开、记下闪念和跑测试。语音请在 iPhone 真机上验证，模拟器的麦克风经常不可用。

## 打开和运行

1. 克隆这个仓库，用 Xcode 打开蓝色的 `Inkling.xcodeproj`。不要把里面那个也叫 `Inkling` 的源码文件夹当成工程打开。
2. 顶部选一台 iPhone 模拟器，或连上的 iPhone。
3. 按 Run（`⌘R`）。

模拟器不需要签名团队。真机运行时，到 Signing & Capabilities 里选择你自己的 Team。工程里的 `DEVELOPMENT_TEAM` 是空的，克隆之后在本机选择即可，不要把个人团队 id 写回仓库。

Xcode 左侧只列出会参与编译的源码：内层 `Inkling` 和 `InklingTests`。`README.md`、`Inkling-develop` 和 `.xcodeproj` 都在磁盘上，只是不属于编译目标。左侧的 Products 是编译产物的入口，不是磁盘上的文件夹。

## 界面

记下一条之后，原文立刻出现在列表里，状态是「进行中」。整理成功后补上分类、总结和下一步。失败时原文还在，列表里会显示原因，可以点「再试一次」。还没配置接口时也会先保存原文，并说明要去设置里补全。

底栏随系统版本变化：

- **iOS 17**：没有底栏。打开就是写下闪念的页面，列表里是已经记下的闪念，设置在右上角。
- **iOS 18 起**：底部是系统任务栏。「今天」用来写下闪念，并且只列出今天的；「全部」列出以往记下的，这一页没有输入框；「设置」里是接口、通知和语音；搜索是单独的入口。
- **iOS 26 起**：搜索是任务栏旁边的圆按钮。选中项的高亮，以及向下滚动时任务栏收起，都由系统任务栏完成。

搜索在系统搜索框里打字，按原文、分类、总结、下一步筛选。

## 填写 API

iOS 18 及以上在底栏「设置」里填写；iOS 17 在主界面右上角的「设置」。

- **接口 URL**：兼容 OpenAI Chat Completions 的地址，例如 `https://api.openai.com/v1`。只填到 `/v1` 时，闪念会请求 `/v1/chat/completions`。地址里已经包含 `chat/completions` 时原样使用，查询参数也会保留。必须是 `https`，空地址或无法识别的地址会被拒绝。
- **模型**：默认 `gpt-4o-mini`，按服务商要求修改。
- **API Key**：只写入本机钥匙串，不进源码、UserDefaults 或日志。服务返回的错误里如果带有密钥，会被换成 `••••`。

接口、模型和密钥缺任何一项，原文仍会保存，整理会失败，并提示去设置里补全。单次请求超时 45 秒。期望接口只返回一个 JSON 对象，字段是 `category`、`summary`、`nextStep`（也接受 `next_step`）。用 Markdown 代码块包住这段 JSON 也可以解析。

## 语音输入

长按输入框开始说话，松手结束。识别结果写回同一个输入框，可以修改后再点「记下」。用的是系统 Speech，识别语言是 `zh-CN`，也能收下夹在里面的英文，不是第三方语音服务。

第一次长按会请求麦克风和语音识别权限。允许之后需要再按住一次才开始录音。录音时输入框上方显示「正在听，松手即可。」，输入框下方的提示从「按住这里说话」变成「松手结束」。「记下」在录音时不可用。没听清或识别失败时，输入框下面会留下说明。权限被拒绝时，可以点「去系统设置」。

设置里可以关闭「语音输入」。关闭后长按会提示「语音已经关上了。要说话的话，先到设置里打开。」，不会开始录音。

若模拟器提示用不了麦克风，这是设备限制，换到 iPhone 上试。

## 通知

通知默认打开，频率是每天，时间是 21:00。可以改成「仅工作日」（周一到周五），并另选时间。打开通知开关时，如果系统还没问过，会请求通知权限。

验证步骤：

1. 在设置里把通知时间改到几分钟之后。
2. 提交至少一条闪念，确认它出现在列表中。
3. 回到主屏幕，等待到点。
4. 通知标题是「今日闪念」。正文里有今天的条数；整理成功的条目带分类、总结和下一步，还在整理或失败的条目会提示打开闪念查看或重试。当天超过三条时，正文只展开前三条。

当天一条闪念都没有时，不会安排通知。设定时间如果已经过去，当天也不会补发。

这是本地通知，不是服务器推送。正文在你使用 App、闪念有变化，或系统允许的后台刷新里就已经写好。通知一旦排上，到点由系统投递，即使当时没有打开闪念。后台刷新任务的标识是 `com.xiaopia.inkling.daily-refresh`，只负责到点前尽量用最新内容重排一次，iOS 不保证它准点运行。从多任务界面划掉闪念后，已经排上的通知仍会响；还没完成的整理请求可能会失败，重新打开后可以再试。

在 Xcode 调试器里，可以用下面的命令提前跑一次后台刷新，用来确认刷新任务已注册：

```
e -l objc -- (void)[[BGTaskScheduler sharedScheduler] _simulateLaunchForTaskWithIdentifier:@"com.xiaopia.inkling.daily-refresh"]
```

模拟器上后台刷新不稳定，以「把时间改到几分钟后，再回到主屏幕」为准。

## 数据放在哪里

- 闪念原文，以及 agent 返回的分类、总结、下一步和状态，用 SwiftData 存在本机 App 容器的默认存储里。没有账号，也没有 iCloud 同步。
- 接口 URL、模型、通知开关、频率、时间和语音开关写在 UserDefaults。
- API Key 在钥匙串，service 是 `com.xiaopia.inkling`，account 是 `apiKey`。把密钥清空时会从钥匙串删除。

Bundle ID 是 `com.xiaopia.inkling`。测试目标是 `com.xiaopia.inkling.tests`。

## 工程结构

| 路径 | 内容 |
| --- | --- |
| `Inkling.xcodeproj` | Xcode 工程。打开项目时双击它。 |
| `Inkling/InklingApp.swift` | 入口，挂上 SwiftData 和设置。 |
| `Inkling/AppDelegate.swift` | 启动时注册后台刷新。 |
| `Inkling/Info.plist` | 显示名、麦克风和语音识别用途说明、后台刷新标识。 |
| `Inkling/Views/RootView.swift` | 底部任务栏和搜索。 |
| `Inkling/Views/CaptureView.swift` | 写下闪念、列表和再试一次。 |
| `Inkling/Views/IdeaSearchView.swift` | 搜索。 |
| `Inkling/Views/SettingsView.swift` | 接口、通知、语音。 |
| `Inkling/Views/Ink.swift` | 暖色纸面和深色模式的颜色。 |
| `Inkling/Services/AgentClient.swift` | 调用 Chat Completions，并解析分类、总结、下一步。 |
| `Inkling/Services/KeychainStore.swift` | 保存 API Key。 |
| `Inkling/Services/SpeechCapture.swift` | 长按说话。 |
| `Inkling/Services/NotificationScheduler.swift` | 安排本地通知。 |
| `Inkling/Services/DailyDigest.swift` | 拼出「今日闪念」的正文。 |
| `Inkling/Services/BackgroundRefresh.swift` | 到点前尝试重排通知。 |
| `Inkling/Models/Idea.swift` | 一条闪念的本地数据。 |
| `InklingTests/` | 接口地址、返回解析、摘要、搜索和通知时间的测试。 |
| `Inkling-develop/` | 不参与编译。里面有交接说明、图标稿 `AppIcon.svg`，以及参考图 `IMG_6348.png`。这张参考图不是闪念自己的界面截图。 |
| `LICENSE` | MITNC-1.0（MIT + NO CLAUDE License）全文。 |

`Inkling-develop/闪念交接-2026-12-06.md` 写的时候，工程还只在一台 Mac 上。里面的 `/Users/xiaopia/Documents/Inkling` 是当时的本机路径。克隆本仓库之后，以仓库根目录为准。

## 测试

在 Xcode 里按 `⌘U`，或选 Product → Test。测试目标是 `InklingTests`，覆盖这些行为：接口地址如何拼成 `chat/completions`、拒绝 `http`、解析 JSON（含代码块和 `next_step`）、把密钥从错误文本里抹掉、当天没有闪念时不生成摘要、搜索匹配原文、仅工作日会跳过周六，以及通知时间只落在当天尚未过去的时刻。

`.gitignore` 已经排除 `.DS_Store`、`DerivedData/`、`build/`、`xcuserdata/`、`*.xcuserstate` 和 `.swiftpm/`。这些不要提交。

## 许可证

本仓库采用 `MITNC-1.0`（MIT + NO CLAUDE License）。完整条款见根目录的 [LICENSE](LICENSE)。
