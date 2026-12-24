<img src="ios/QuizBank/Assets.xcassets/AppIcon.appiconset/AppIcon.png" width="96" alt="轻题的纸燕图标">

# 轻题

轻题是一个离线优先的刷题客户端。打开就能选科练习，每次作答自动保存。题目由独立的[公开题库](https://github.com/wygkzqa/quiz-bank)提供，无需登录。当前提供 iPhone 版，支持 iOS 17 及以上。

## 从一轮练习开始

- 「练习」可选题集、知识点、随机 10 题或收藏。各科题集、全部题目和专项分别保存本轮进度，点对应行续做。首页继续最近未完成的练习。随机、收藏和错题共用一个临时练习位置，不影响固定题集。
- 单选和判断题作答后显示正误、出处和解题思路，部分题提供速记技巧和易错提醒。未作答时也可直接点「查看答案」。查看后本题结束，计入本轮进度，单独列出，不影响正确率、错题或掌握状态。翻译题先看参考译文再自评，单独统计。
- 阅读原文默认逐句显示中英对照，答题前也能看译文。可上下滑动或点「展开」查看更多，同一篇内切题保留阅读位置。旧练习的原文与新版一致时也会显示译文。
- 轻点英语题干或阅读原文中的单词可查看本地释义，当前单词会高亮到弹层关闭。释义中附美式音标，点右侧喇叭由系统美式英语语音朗读，可反复听。答题前长按英文选项可查词，轻点选项作答。直接查看或作答后显示整句翻译，阅读小题附原文依据。词表提供常用义，具体语境参考译文。
- 「错题」按科目、知识点和掌握状态筛选。在不同轮次连续答对两次后标为已掌握，可以手动恢复。
- 「题库」显示版本和上次成功检查时间。默认在启动或回到前台时检查，成功后六小时内跳过自动检查。可关闭自动更新，或点击右上角的「检查并更新」手动刷新。

| 内置科目 | 内容 |
| --- | --- |
| 理工英语 3 | 215 题，含 10 篇阅读、20 道翻译和高频 100 题集合 |
| C 语言程序设计 | 214 题，含期末练习和两份模拟卷，共用 1 道重复题 |

学习记录仅保存在本机。卸载应用会清除本地记录。题目沿用提供的资料，尚未逐题做学科审校。

美式音标基于 [CMUdict](https://github.com/cmusphinx/cmudict) 转写并补充，许可全文随英语题包分发。普通单词由系统整词朗读，优先使用设备上已有的高质量美式英语语音，无需上传查词内容。仅对 read、use 等少数单音节多音词指定读音。多音词通常展示一个常用读音。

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

应用从 GitHub 下载目录和有变化的科目。原始文件地址连接失败时尝试同一仓库的 GitHub API。通过 SHA-256、格式、题数、答案和原文引用校验后原子替换本地缓存。失败时仍可使用本机版本。已开始的练习保留快照中的顺序和判分。同一题目 ID 和 revision 的译文与解析可随新版更新。新练习使用新版。只改本仓库的 docs 不会发布在线更新。

首版验证范围和已知限制见[验收记录](docs/验收记录.md)。
