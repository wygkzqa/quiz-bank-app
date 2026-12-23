<img src="ios/QuizBank/Assets.xcassets/AppIcon.appiconset/AppIcon.png" width="96" alt="轻题的纸燕图标">

# 轻题

轻题是一个离线优先的刷题客户端。打开就能选科练习，每次作答自动保存。题目由独立的[公开题库](https://github.com/wygkzqa/quiz-bank)提供，无需登录。当前提供 iPhone 版，支持 iOS 17 及以上。

## 从一轮练习开始

- 「练习」可选题集、知识点、随机 10 题或收藏。首页可续做最近一轮。开始新的一轮后，上一轮的历史、错题和收藏仍保留。
- 单选和判断题作答后显示正误、出处和已有解析。未作答时也可直接点「查看答案」。查看后本题结束，计入本轮进度，单独列出，不影响正确率、错题或掌握状态。翻译题先看参考译文再自评，单独统计。阅读原文可展开，同篇小题共享原文。
- 「错题」按科目、知识点和掌握状态筛选。在不同轮次连续答对两次后标为已掌握，可以手动恢复。
- 「题库」显示版本和上次成功检查时间。默认在启动或回到前台时检查，成功后六小时内跳过自动检查。可关闭自动更新，或点击右上角的「检查并更新」手动刷新。

| 内置科目 | 内容 |
| --- | --- |
| 理工英语 3 | 215 题，含 10 篇阅读、20 道翻译和高频 100 题集合 |
| C 语言程序设计 | 10 道样题，含单选、判断、代码及解析 |

学习记录仅保存在本机。卸载应用会清除本地记录。题目沿用提供的资料，尚未逐题做学科审校。

## 开发和运行

使用 Xcode 打开 [ios/QuizBank.xcodeproj](ios/QuizBank.xcodeproj)，选择 QuizBank 方案。在模拟器上直接运行。真机开发需在 Signing & Capabilities 选择自己的开发团队，并按需换用唯一的 Bundle Identifier。无第三方依赖。

| 路径 | 用途 |
| --- | --- |
| [ios/QuizBank](ios/QuizBank) | SwiftUI 界面、SwiftData 学习记录、题库更新与资源 |
| [docs/设计规范.md](docs/设计规范.md) | 配色、排版、控件与图标 |
| [docs/设计方案.md](docs/设计方案.md) | 原始方案与界面示意 |
| [docs/题库仓库](docs/题库仓库) | 用于离线首启的题库快照，与原始示例压缩包一同保留 |
| [ios/Tests](ios/Tests) · [ios/QuizBankUITests](ios/QuizBankUITests) | 本地逻辑测试和真机界面测试 |

在项目根目录运行以下命令验证题包、抽题、下载容错和学习记录。

```sh
xcrun swiftc ios/QuizBank/Bank.swift ios/QuizBank/Study.swift ios/Tests/StudyChecks.swift -o /tmp/quiz-checks
/tmp/quiz-checks
```

在 Xcode 选择设备后按 ⌘U 运行界面测试。测试使用独立的学习数据库，在线更新用例需要能够访问 GitHub。

## 发布题库更新

在[内容仓库](https://github.com/wygkzqa/quiz-bank)新增版本，按[维护说明](https://github.com/wygkzqa/quiz-bank#readme)运行 `python3 build_catalog.py`，提交题包和目录到 main。客户端从 [Info.plist](ios/QuizBank/Info.plist) 的 QuizRepository 读取仓库路径。

应用从 GitHub 下载目录和有变化的科目，通过 SHA-256、格式、题数、答案和原文引用校验后原子替换本地缓存。失败时仍可使用本机版本。已开始的练习持有一份快照，新练习使用新版。只改本仓库的 docs 不会发布在线更新。

首版验证范围和已知限制见[验收记录](docs/验收记录.md)。
