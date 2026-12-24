# 刷题 App 的公开题库

仓库根目录放 catalog.json、banks/、build_catalog.py 和 .gitattributes。目录和题库采用 UTF-8 JSON。只发布允许公开的资料，不放个人记录、密钥或原始扫描件。

## 修改一道题

1. 复制 banks/english3-v5.json 为 banks/english3-v6.json，文件内的 version 改为 6。保留旧文件。
2. 编辑题目，不变更原有题目的 id。改正确答案、实质性修改题意时，将该题 revision 加 1。只改错别字或补解析无需增加 revision。
3. 在仓库根目录执行 `python3 build_catalog.py`。脚本只依赖 Python 3 标准库，会选取各科最新版本，检查题目引用并生成 catalog.json。请用 LF 换行保存文件。
4. 确认检查通过，将新文件和 catalog.json 一起提交到 main 分支。若要撤回内容，将正确的旧内容作为更高版本重新发布。
5. App 读取目录后只会下载版本有变化的科目。若只上传新版题库文件，未更新目录，App 将继续使用旧版。

## 增加一科

复制 banks/c-v1.json 为 banks/math-v1.json，将 id 改为 math，修改 title，替换 questions，并重建目录。科目 ID 使用小写英文、数字和连字符。只要沿用现有题型，App 无需改代码。

## 题目约定

| 字段 | 含义 |
| --- | --- |
| id | 科目内永久唯一，不能在重新排序时重排，也不能回收旧 ID |
| revision | 从 1 开始。用于区分影响判分的题目修订 |
| topic、prompt、source | 专项名称、题干、出处 |
| kind = choice | options 是带 id 和 text 的数组，answerId 指向正确选项。屏幕上的 A/B/C 由展示顺序产生 |
| kind = judge | answer 是布尔值 true 或 false |
| kind = selfCheck | reference 是参考答案，学习者看后自评 |
| passageId | 关联 passages 中的一篇原文。没有原文时省略 |
| passages[].sentences | 英语阅读按原文顺序排列的中英对照，每项含 text 和 translation。英文各句用单个空格拼接后须与合并空白的原文一致 |
| explanation | 必填，解释本题依据或演算过程 |
| tip、pitfall | 适合本题时补充速记技巧、易错提醒 |
| translation、evidence、evidenceTranslation | 英语客观题的完整中文译文、阅读小题在原文中的依据及其译文。翻译自评题使用 reference |
| glossary | 英语题包内的离线词表，按小写词形提供常用中文释义 |
| phonetics | 英语单词的美式 IPA，按原大小写优先匹配，找不到时再匹配小写词形。无需在数据中添加斜杠。相邻词能确定读音时优先匹配短语，方括号标出目标单词，如 be [read] 或 [used] to |
| phoneticsLicense | 题包随附的发音词典版权和许可全文 |
| code、frequency | 可选的代码块和出现套数 |
| collections | 有序题目 ID 列表。高频题和模拟卷都可以用同一机制组织 |

## 本版内容

- 英语 v5 为 10 篇阅读的 50 道小题补充了 193 组中英对照，含对话和分项标题。保留完整原文、题目、答案和 revision。
- 理工英语 3 包含 170 道单选、25 道判断、20 道翻译。50 道阅读小题已计入单选与判断。高频 100 题是其中一个集合。第 5、110、111、142 题缺少已核实答案，暂不收录。第 6、91 题合并了文字相同的选项。英语沿用原始判分。部分题目有多种合理表达或题面笔误，见对应解析。阅读题按所给文章作答。
- C 语言程序设计共 214 道不同题目，含 86 道单选和 128 道判断。期末练习 133 题，两份模拟卷各 41 题。期末判断第 24 题和模拟卷一判断第 19 题共用同一题。存在歧义的表述已补充前提，模拟卷二判断第 13 题按浮点后缀 f 的含义订正。
- 脚本检查数据结构、关联关系、解析非空、英语译文、原文引用和词表覆盖，不能判定知识内容是否正确。

## 英语音标

英语 v4 修正了 electronic、electronics 和 investigation 的次重音标记。题目、答案和 revision 保持不变。

英语 v3 保留 v2 的题目、答案、版本号 revision 和中文释义，补充美式 IPA。离线音标基于卡内基梅隆大学的 [CMUdict](https://github.com/cmusphinx/cmudict) 转写，另补复合词、缩写和专有名词。完整版权与许可随 JSON 文件分发，见 phoneticsLicense 和 [原始许可](https://github.com/cmusphinx/cmudict/blob/master/LICENSE)。多音词一般采用一个常用读音，专名读法可能不同。更新时为每个新增词形提供读音，并运行发布脚本检查覆盖情况。
