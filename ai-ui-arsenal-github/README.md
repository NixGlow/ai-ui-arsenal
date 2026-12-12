# AI UI 武器包 v3.9.13

面向 AI 编程的 UI 质量工具箱。**Android（APK）为主，Web 为辅。**

> 这份 README 只保留**当前版本、结构、工作流、安装**。
> 历史修复记录在 `CHANGELOG.md`，需要追溯时再搜，不要整份读。

---

## 快速开始

```bash
git clone https://github.com/NixGlow/ai-ui-arsenal.git && cd ai-ui-arsenal

# 全局：装到所有检测到的宿主
bash install.sh

# 装到某个 Android 项目（--style 决定 designsystem/ 装什么，装错层编译不过）
cd /path/to/your-android-app
bash /path/to/ai-ui-arsenal/install.sh --track android --project --style m3e

# 自查「装了没生效」：在项目根跑，看到 阻塞 0 才算装上
bash scripts/doctor.sh
```

验证武器包本身（在武器包目录里跑）：`bash scripts/verify-kit.sh` 应输出
`PASS: 421    FAIL: 0`。

---

## 一、v3.9 相对 v3.8 改了什么

> **主题：从「写了规则」到「能证明跑了」。**
> v3.8 补了产品 / 结构 / 运行时三层规则。真实项目里用下去，问题换了个形态：
> 规则躺在文件里，AI 的行为一点没变。一查，不是模型抗命 —— **是它根本没加载到**。

| # | 问题 | 怎么修 |
|---|---|---|
| 1 | 9 个 Android 技能的 frontmatter 缺闭合 `---`，宿主解析失败后**静默跳过**：装了 9 个、生效 0 个 | 修好 9 个文件；自检逐个查闭合 + `name` 与目录名一致 |
| 2 | 命令装到 `.skills/commands/`（技能目录），宿主不扫 → `/ui-screen` 从发布起没被调用过一次 | 改到项目根 `commands/`；覆盖前备份、**备份后真覆盖** |
| 3 | 门禁跑没跑没有任何记录，「我跑了 lint」无法核验 | 门禁跑完自动写 `.ui-evidence/*.json`（exit / git rev / 指标） |
| 4 | 交付报告可以随便写「4 张截图已看」「编译通过」「整体良好」 | `audit-claims.sh` 逐条对产物，对不上判失败 |
| 5 | 「装了但没生效」无法自查，用户只看到「AI 不听话」 | `doctor.sh` 查宿主目录 / frontmatter / 命令落点 / 项目侧文件 |

> 版本纪律：新增文件、规则或行为变化 → minor bump。v3.8 → v3.9。
> 自检 251 → **268 项**。

### v3.9.13 —— 重审 + 确定性构图：位置不是创作的（2026-12-12）

**重审**：按「本包标准 + 社区官方标准」复核全包。数值断言抽查全对上官方
（48dp / 4.5:1 / 16dp / 8-24 档 / Typography 30 slot / Linear 色值）；
§8 无用户偏好残留；样板无无源元素。修两处口径病：

- `decisions.md` 的 D1「≥2.5×」、D4「一处不对称」标注为**本包创作主张**，
  非官方规范——拍脑袋数值写成硬规则，与 v3.9.12 修掉的焦点比 3.0 同病
- m3e golden-screen 三处 `onClick = {}` 空回调接上 Snackbar 回音示范——
  §6.5 教了「点击必须有回音」，复制起点自己却静默

**吸收 [m3e-canvas](https://github.com/lnkiai/m3e-canvas)（11.2k★）**：
它的自动布局器全部规则是**确定性**的（*Nothing here is guessed by a model*）。
新增 `references/tidy-layout.md`：四个确定位置（栏贴边 / FAB 角 / 弹窗居中 /
设置行 label 左控件右）、两档行距（同族 8dp / 区块 16–24）、同族合并判据
（≤24dp 连成 run）、圆角统一（众数差 ≤4）、布局不变性（只改位置不改内容）、
brief 三写法（默认不写只写偏离 / 结构 spelled out / 交互一跳一句）。

**一句话**：栏贴边、FAB 贴角、弹窗居中——这四个位置没有创作空间；
没钉死的自由度，模型只会拿训练语料的常态来填。

登记 `COMMUNITY.md` 条目 08（采纳六条、拒绝三条，都写明理由）。
自检 413 → **421 项**。

### v3.9.12 —— 门禁别再判反：焦点从硬判改为提示（2026-12-11）

**问题**：拿本包自己的 §10 样本跑自己的门禁，判反了。

| 样本（411×915） | 人工判定 | 焦点比 | 旧结论 |
|---|---|---|---|
| 够用版（状态卡 + 主按钮 + 设置行） | 好 | **2.7** | 判失败 |
| 堆料版（日期 / 版本 / LIVE） | 差 | **4.0** | 焦点通过 |

差 0.3 就判「没有主角」，但那屏有一个 44sp 的「已签到」。
焦点比量的是**显著量占比**，不是层级；阈值 3.0 是拍的。

**改法（四个动作）**：

| 位置 | 改动 |
|---|---|
| `ui-gate.sh` | 焦点比 → **只提示**；按屏型给区间 + 上限；新增 `--profile` |
| `ui-gate.sh` | 新增硬判据：**≥2 块却零文字 = 线框**（接住软判后的漏网） |
| `thumb.py`（新） | 200px 缩略 / 灰度 / 九宫格；`ui-render.sh` 自动生成 |
| `android-ui-visual` §2.2 | 「想象成灰度」→ **缩略图三问** + 成对比较 |
| `target-check.sh`（新） | 开工前查靶子：参照物 ≥2、无占位符、参考图 ≥2 |
| `decisions.md`（新） | D1 跳档 / D2 密度选一端 / D3 签名 / D4 一处不对称 / D5 删一个 |

**一句话判据**：

```
先看缩略图：第一眼落在哪？灰度还剩几层？哪块最碍眼？
数字只告诉你哪里可能不对，图才告诉你为什么难受。
```

**顺带修掉**：`android-ui-visual` 还在教「纵向间隙档数 ≤3」（v3.9.8 已删）、
`CLAUDE.md` 还写「焦点比 ≥3」硬规则、`DESIGN.md.template` 默认色板仍是紫 + 黑
（正是它自己批评的 AI 配色）。

自检 391 → **413 项**。诚实边界：焦点比仍是代理指标，软判不等于它准；
缩略图三问**必须真的看图**，不看图等于把这一版关掉了。

### v3.9.11 —— 无源元素：修「凭空多出来的日期」（2026-12-05）

**问题**：签到工具首页莫名其妙多了一行日期。
**关键约束**：后端 API 只能捕捉今天的签到状态（字段只有 `checkedInToday`、`points`），
**没有日期字段**。那行日期不是设计出来的，是模型按训练语料里「这类 App 长什么样」补的。

它不是装饰（所以 §9 抓不到），也不是 bug（所以能过全部门禁）——
它是**一段没有来源的信息**。

**社区对这类东西已有共识**（本次调研的主要依据）：

| 叫法 | 出处 |
|---|---|
| **fake chrome**（nobody asked for 的元数据） | [20 slop signals](https://github.com/Jsolee/jsolee-kit/blob/main/skills/jsolee-kit/references/slop.md) 信号 #5 |
| **best practice trap**（按惯例加，后端没这功能） | [Trinetix](https://www.trinetix.com/insights/ai-design-hallucination) |
| **wrong design pattern** | [NN/g 8 款工具实测](https://www.nngroup.com/articles/ai-prototyping/)（2025-10） |
| **prompt underspecification**（推断准确率仅 41.1%） | [designmybit（引 CMU @ACL）](https://designmybit.com/ai-keeps-adding-things-nobody-asked-for) |

**根因决定了修法**：模型补全的是**训练语料里的统计常态**，不是你的接口返回了什么。
所以光说「少做点」没用——**把缺项补上，它就没得补**。

**核心判据（§10 三问漏斗）**：

```
① 有源吗？  值从哪来？接口字段 / 状态变量 / 用户输入 … 没有 → 接真数据，否则删
② 会变吗？  变的是用户关心的那个维度吗？不变（永远是今天）→ 常量，走 §9
③ 有用吗？  用户看到它会改变下一步操作吗？不会 → 删
```

三问是**串行闸**不是三个评分：「有用」但「无源」照样删——它是假的，
用户会照着假信息做决定。

| 位置 | 内容 |
|---|---|
| `ui-patterns` §10 | 三问漏斗 + §9/§10 分工 + 提示词侧写法 |
| `references/no-origin.md` | 12 类清单、社区出处、日期专题、四个补充删除测试 |
| `references/no-origin.html` | 堆料版 vs 够用版对照（可离线运行） |
| `lint-ui.sh` NOORIGIN | 界面层自己取当前时间 → WARN |
| `lint-ui.sh` FAKEDATA | 硬编码的伪状态/伪统计字面量 → WARN |

**诚实边界**：两条规则是文件级粗粒度启发式，
**查不出**「这个数字该不该出现」；最终仍需逐屏真机确认。

自检 372 → **380 项**，红队 21 → **24 项**。

### v3.9.10 —— 动作必须有回音：修「有动画没提示」（2026-12-05）

### 一句话

上一版治「做得多」，这一版治**「做了但没说」**。
一个真实 App 的录屏证明：**转圈动画有、数字也变了，但全程没有任何成功/失败提示**。

### 起因：真实案例的录屏逐帧分析

用户用 **v3.6 + 「Linear 风格，控件能用图标代替就不要用文字」** 生成了一个签到工具，
反馈「动画很有问题」「按钮点击后没有任何提示」。
对 17.5 秒、512 帧录屏做逐帧差分：

| 帧区间 | 时长 | 现象 |
|---|---|---|
| 40→41 | 0.03s | **整页横向拖影**（单帧内跳 185px） |
| 41→42 | 0.03s | 内容已是「设置」页，底部导航仍高亮「账号」 |
| 46→49 | 0.10s | 选中态胶囊继续滑 26px（两段动画叠加不同步） |
| 84→511 | **14.6s** | **完全静止**：无 spinner、无提示、数字不变 |

第 4 行是核心证据：**按下按钮后 14.6 秒，屏幕上什么都没发生**。
动画是有的（按钮在转），但**没有「有结果」这一段**——用户无法判断成败。

### 旧版 v3.6 的三个结构性缺口

| 缺口 | 后果 |
|---|---|
| **没有 `linear-ui` 风格层**（v3.9.5 才加） | 提示词说「Linear 风格」→ 无技能可加载 → AI 凭印象瞎做 |
| **动效规则只在 `m3e` 分支生效** | md3 / compose 分支无任何动效约束 |
| **没有「操作必须有反馈」的规则** | `Snackbar` 在整个 v3.6 只出现在一句技术说明里 |

### 加了什么

| 位置 | 内容 |
|---|---|
| `ui-patterns` §6.5 | **动作反馈三段式**：按下 100–160ms / 进行中 ≤3s / 有结果 2–4s |
| `ui-patterns` §9.3 | 下限清单新增「动作的成功/失败提示」 |
| `linear-ui` §5.5 | Linear 形态的反馈长什么样（顶部状态行，不是 Snackbar） |
| `references/action-feedback.md` | Compose 实现、常见失败写法、录屏实测数据 |
| `references/action-feedback.html` | 静默版 vs 完整三段式对照（可离线运行） |
| `lint-ui.sh` NOFEEDBACK | 有 onClick 的文件没有结果提示 → WARN |
| `lint-ui.sh` NOSTATE | 有 onClick 但找不到加载状态字段 → WARN |

### 核心判据

> **任何一个可点的元素，点下去之后必须有一处可见变化。**

「有结果」这一段最常被漏掉：

```
成功 → 「已签到，+120 积分」
失败 → 「签到失败：网络超时」+ 重试
```

- 成功也要提示（只在失败时提示，用户会一直怀疑成没成）
- 失败文案写**原因**，不是「操作失败」
- **不要用 Toast 承载可交互动作**——Toast 点不了「重试」
- 局部操作只让那个元素转圈，别全屏遮挡
- **状态必须同步**：底部导航高亮、标题、选中项，一次操作后同时更新

### 诚实边界

- 门禁**查不出**这一类问题——它看渲染结果，不看交互逻辑。
  一屏静止不动，像素上是「规整的」；数字从 2629 变 2630，像素上是「有变化的」。
- `NOFEEDBACK` / `NOSTATE` 都按**文件**粒度判，是粗粒度启发式：
  一个文件里放多个界面时会漏。**真机点一遍**才是唯一可靠验证。
- 「什么该提示、什么不值得打断」是语境判断，规则只兜住「完全没提示」这个极端。

### 自检

- verify-kit.sh：360 → **372 项**（新增 12 项）
- token-audit：`ui-patterns/SKILL.md` 5,033 ≤ 5,500 ✅
- 红队 attack-suite.sh：21/21 全过

### v3.9.9 —— 「够用就好」：给「做得多」一条出路（2026-12-05）

v3.9.8 承认了一个边界：**门禁量不出「好看」，也量不出「多」**。
典型 AI 页（紫渐变 + emoji + 等距卡片堆）修完判据**依然通过**——
它的问题是「做得多」，不是「做得错」。

这一版处理这件事：**不试图让门禁判出「多」（那需要语义），
而是给出一份可执行的减法清单 + 两条机械可查的 lint 规则。**

#### 新增 `ui-patterns` §9「够用就好」

前面八节都在说「该怎么做」，§9 说**该停在哪**。核心是一句话判据：

> **删掉它，用户完成这件事的路径变了吗？**
> 没变 → 删。变了 → 留，做到「不出错」就停，不必「出彩」。

配两张清单：**该省的**（10 类装饰，各带「为什么是装饰 / 换成什么」）和
**不能省的**（10 条下限，各带「省了会发生什么」）。
外加三个删除测试（遮盖 / 删 30% / 并排）和三个问题（承载信息吗 / 用户会少做什么吗 / 能更简单吗）。

> **「够用」的完整含义 = 下限不欠 + 上限不超 + 有一个明确的焦点。**
> 三者缺一，这一屏都不成立。

#### 两条新的 lint 规则

| 规则 | 查什么 | 级别 |
|---|---|---|
| `EMOJI` | 代码里出现 emoji 当图标（字形不一致、不能着色、**缺字形时变豆腐块 □**） | WARN |
| `DECOR` | 同一文件里 ≥3 处装饰 API（渐变 / 阴影 / 模糊） | WARN |

**都是 WARN 不是 ERROR**：多不等于错——大促页就该热闹。
规则的作用是**逼你说出理由**，不是拦住你。

emoji 那条是实测踩出来的：没有 emoji 字形的系统（Linux / 定制 ROM / 旧 WebView）
会把 📄 直接渲染成空方块。判据用 canvas 像素比对（把 emoji 和私用区码位比，
长得一样就是缺字形）——**只比宽度不可靠**，不同平台的 emoji 字形宽度本来就不同。

#### 可运行样本 `references/enough.html`

同一份数据的两屏并排对照，附「删掉 30%」开关和门禁实测表。实测数据：

| 指标 | 堆料版 | 够用版 | 门禁要求 |
|---|---|---|---|
| 焦点比 Top1/Top2 | 3.64 | 8.05 | ≥ 3.0 |
| 左缘轴线档数 | 1 | 1 | ≤ 2 |
| 画面彩色占比 | 0.6% | 5.2% | ≤ 15% |
| 文字对比度 | 9.57:1 | 10.51:1 | ≥ 4.5 |
| **内容面积占比** | **43.0%** | **15.5%** | **无上限** |
| **可删的装饰类别** | **9 类** | **0 类** | **无判据** |

**两屏都过门禁。** 技术原因就写在加粗那两行：`measure.py` 的 `content_area_pct`
**只有下限（0.8% 判空屏）没有上限**，装饰也没有对应的判据——
渲染结果里「装饰」和「内容」是同一种像素。

删掉装饰后：内容面积 43% → 13%、可见元素 27 → 9，而承载的信息几乎没变。
**删掉的是噪声，不是内容。**

样本支持 `?solo=heap` / `?solo=lean`：把某一屏拉成 411×915 真机尺寸，
让「教学页的纵向节奏不适用门禁」这个问题绕过去（文档页天然多栏多档）。

#### 一个反直觉的实测：删干净了反而 FAIL

把堆料版的装饰全删掉再跑门禁，得到 `FAIL：焦点比 1.02`。
原因是 v3.9.8 的等重列表豁免条件是「块数 ≥5 且 Top1 < 20%」，
删完之后的屏 Top1 = 23.6%，差 3.6 个点没够上。

> 门禁判「等重列表」时，判的其实不是「等重」，是「这块占屏多少」。
> 内容越少，每块占比越大，越容易掉出豁免线。

所以**列表页被误判不能靠调阈值解决**，只能靠让这一屏有明确的焦点。
存储页的正确做法（iOS 设置 / Google Photos 都是这个形态）：把用量卡做成主角，
实测焦点比立刻从 1.55 升到 8.05。

#### 顺手解决的一个老问题：token 预算

`ui-patterns/SKILL.md` 加完 §9 后涨到 6,495 tokens，**超过硬预算 5,500**——
按包里自己写的规矩「再胖就该拆文件了」，正文只留判据和两张表，
完整清单 + 实测数据 + emoji 探测 + 样本用法拆到 `references/enough.md`（1,728 tokens）。
现回到 5,500（硬预算 5,500，恰好压线）。

自检 346 → **360 项**（新增 14 项：§9 存在性 4 / 样本 4 / lint 规则 2 / 行为回归 4）。

### v3.9.8 —— 判据方向修正：门禁曾把「克制」判成「散」（2026-12-05）

起因是一个质疑：**「这个包的作用不太大，AI 做出来的页面和平时差不多」**。
我造了两屏对照实测，结果门禁的结论和直觉完全相反：

| | 典型 AI 产出 | 认真设计的一屏 |
|---|---|---|
| 构成 | 紫渐变头图 + emoji + 三张等重统计卡 + 四张同质卡片 + 渐变按钮 | 黑白、单色、大数字主角、进度条、列表分组 |
| 旧门禁判定 | **全部通过 ✅**（exit 0） | **FAIL ❌**（exit 1） |

门禁给要消灭的东西（均质卡片堆）打了高分，把它要保护的东西（语义分层）判成病灶。

#### 三个缺陷

**1. `gap_effective_tiers ≤ 3` 在奖励均质**

满屏 `margin-bottom:12px` 拿到 1~2 档（满分）；组内 8 / 行间 13 / 组间 24 的分层拿到 4 档，
被判「节奏不统一，看着散」。

试过三种替代判据，只有一种在五页对照上全部正确：

| 候选 | 结果 |
|---|---|
| 档数多少 | ✗ 分层和散都可能 3~4 档 |
| 档位单调递增 | ✗ 分组列表天然回落（组标题 27dp → 组内行 14dp），认真设计页有 3 次回落被误判 |
| **单例档**（去首尾后只出现 1 次的档） | ✓ 五页全对 |

```
bad-random  6 档 / 单例 5  → FAIL ✅    good-layered 3 档 / 单例 0 → PASS ✅
bad-hole    离群 15.83     → FAIL ✅    good-two     2 档 / 单例 0 → PASS ✅
                                        good-uniform 1 档 / 单例 0 → PASS ✅
```

必须**排除首尾两个间隙**——顶部留白和 CTA 前留白天然孤立，但那是边界不是节奏。
认真设计页去首尾后从「4 档单例 2」变成「2 档单例 0」。

**2. 底部固定 CTA 前的留白被当成「中间的大洞」**

认真设计页末间隙 291dp / 中位 17dp → 离群比 17.1 → FAIL。
判据分不出「大洞在中间」和「留白在末尾」。现在度量层识别末尾固定操作区
（大间隙是最后一个 + 下面那块贴底 + 那块宽而矮），剔除后重算：

```
认真设计页  含 CTA 留白 17.12 → 中段 1.88 → PASS ✅
真病灶页    中间大洞 15.83   → 仍然 FAIL ✅
```

**3. 缩略图切段阈值写死 `gap=6`，分辨率耦合**

200px 缩略图上 6px ≈ 12.3dp —— 而 12dp 正是最常见的卡片间距，
于是**卡片堆的间隙在缩略图上被吞掉**：原图 6 段 → 缩略图 3 段。
同一张设计稿，1080px 截图和 411px 截图会算出不同的 `focus_blocks`。
改成按 dp 换算。

顺带修了一个连带 bug：「通栏一律跳过焦点比较」把 214dp 高的头图也跳了
（它宽 96.8%，显著量是卡片的 12 倍），剩下四张等重卡片算出焦点比 1.12，
误判「没有主角」。现在只有**矮**通栏（≤96dp，AppBar / Divider）才跳过。

#### 诚实边界：修了方向，但门禁仍然量不出「好看」

修完之后，typical-ai **依然通过**——它有明确的 Hero、间距规整、对齐良好，
在可量化层面确实没毛病。两页的全指标对比几乎同分：

```
焦点比 12.19 / 12.7    孤立档 0 / 0      中段离群 2.14 / 1.88
轴线档 1 / 1           色相族 1 / 0      对比度 6.72 / 19.64
```

它的问题在**渐变、emoji、装饰阴影、过度装饰**——这些门禁量不出来，
因为它们不是「像素的规整度」问题，而是「做得多」的问题。

所以这一版的结论是：**门禁只能保证「没有明显病灶」，不能保证「好看」。**
任何能写成阈值的「好」都会退化成规整度测量——因为「好用」依赖任务语境
（这一屏用户要干什么），而门禁拿不到这个语境。

#### 修判据时自己踩的两个坑

改完第一版后，包自己的两张 golden 靶子**都不过门禁了**——这是必须修的，
不能为了修一个方向引入另一个反向错误：

| 靶子 | 失败项 | 真因 | 修法 |
|---|---|---|---|
| `golden-empty.png` | 孤立档 2 | 空状态页只有 3 个间隙，「复用」不成立 | 间隙样本 <6 时返回 `None`，门禁走 optional |
| `golden-filled.png` | 焦点比 1.01 | 6 行记录列表，天然等重 | 块数 ≥5 且 Top1 <20% 判为等重列表，只提示 |

`golden-filled` 还试过用「块高变异系数」区分等重列表和碎块，失败了：
它 CV 0.92（190dp 的列表容器是一个整体），typical-ai 反而 CV 0.51 更均匀。
**像素上分不开「等重列表」和「无主角碎块」——这需要语义。**

自检 329 → **346 项**（度量自测 35 → 50 项，新增 15 项覆盖三个缺陷）。

### v3.9.7 —— 把「克制」变成可核对的账（2026-12-04）

这一版不加风格层，改一件事：**判据从「有没有做」往「为什么这么做」挪一格。**
第一刀切在颜色上。

参照物是 [UI Moments](https://github.com/guanmo-ai/ui-moments)（观默维护，144 个精选交互、
36 个手写控件）。它的规矩很硬：36 个控件默认全单色，只有 `Color` 那一页允许彩色，
理由是「这几个控件没有颜色就不成立」。它靠人守，我们把它变成一张可核对的账。

| 新增 | 内容 |
|---|---|
| `lint-ui.sh` COLOR-BUDGET | `DESIGN.md` 写一张「## 色彩预算」表；源码里 `Color(0x...)` 表里没有 = 这笔彩色没有理由 |
| `--strict-color` | 未举证的彩色从 WARN 升为 ERROR（默认不阻塞存量项目） |
| `DESIGN.md.template` | 新增「色彩预算」节 + 三条填表判据（没有它控件就不成立 / 能用角色色代替吗 / 占屏多少） |
| `ui-patterns` §8 | caption 范式（名词在左、动词短语在右）、「什么时候必须给可见文字」四场景 |
| `references/caption-card.html` | 可离线打开的教学样本：三正两反，自己也要过门禁 |
| `reference/CASEBOOK.md` | 外部正样本库，首条收录 UI Moments：地址 / 许可 / 能看什么 / **不能搬什么** |

为什么不能用旧的 `COLOR` WARN 代替：那条是**无条件**建议「应改用 colorScheme」，
AI 的应对方式很稳定——把颜色挪进 `designsystem/`（那里被排除），检查就过了，
彩色照旧，还顺手得到一堆「Token」。举证制问的是另一个问题：**这个颜色为什么非有不可。**

顺手修了一个度量精度问题：文字抗锯齿的彩边（淡蓝、`sat=41`、相对饱和度 0.16）
以前被算成「彩色像素」，一张桌面页能伪造出一个色族，偷走「色相族 ≤ 3」的配额。
现在加相对饱和度门槛，彩边不算数。

> 诚实边界：色彩预算只管**界面层**的硬编码。把颜色塞进 `designsystem/`
> 洗成 Token 这条路它拦不住——那属于 Token 语义审查，目前只能人工看。

自检 315 → **329 项**（新增 14 项：正样本在位 6 / 样本可离线 2 / 判据三态 6）。

### v3.9.1 —— 交付卫生补丁（2026-11-28）

v3.9 的 `.ui-evidence/` 是新机制，但**打包脚本没跟上**：在包目录里手工跑过门禁，
证据就落在源码树里，`package.sh` 的排除列表还停在 v3.6 那版，于是 v3.9 的 zip
里混进了 **61 个运行产物**（60 条证据 + `index.tsv`），带本机时间戳、cwd、git rev。

| 问题 | 修法 |
|---|---|
| 打包不排 `.ui-evidence/` | `package.sh` 打包前删除 + `-x` 排除 + 打包后自检（混入即 exit 1） |
| 自检实跑门禁会写源码树 | `verify-kit.sh` 顶部 `export EVIDENCE_ROOT="$TMP/evidence-sink"`，自检对外零写入 |
| `.gitignore` 只管 build 产物 | 补 `.ui-evidence/` |
| 没人检查包是否干净 | 自检加「kit 根目录不许有 `.ui-evidence/`」，268 → **269 项** |

> 没有规则变化，只是"交付出去的东西不该带开发机痕迹"。

### v3.9.6 —— 第四种风格层：Linear（2026-12-04）

前三层都是「组件体系」——M3E / MD3 / Miuix 各有官方组件库。
Linear 没有组件库，只有**布局纪律**。所以这一层是第一次把「风格」写成**可证伪的判据**。

| 新增 | 内容 |
|---|---|
| `designsystem/LinearTokens.kt` | 表面阶梯 4 级 / 文字 4 级 / 一个靛蓝 / 圆角 4·6·8·12 / 字重 510 |
| `android/skills/linear-ui/` | `SKILL.md` + `references/golden-screen.kt`（一屏可抄的完整实现） |
| `style_check.py --style linear` | 五类签名：画布 / 强调 / 描边 / 字阶 / 圆角 |
| **反签名**（首次引入） | 投影 / 渐变 / 大圆角，出现即证伪，不参与「覆盖率」投票 |
| `lint-ui.sh --style linear` | `ELEV` / `GRADIENT` / `RADIUS` 直接 ERROR；Bold、靛蓝铺底记 WARN |
| `install.sh --style linear` | 只装 `LinearTokens.kt`，与其它三层互斥 |

为什么要有反签名：前三层的判据都是「有没有 A」，于是「凑够 3 类」可以被糊过去。
Linear 的辨识度在**否定**上——没有投影、没有渐变、没有大圆角。
这三条一出现，页面就不是这层，再多的签名也救不回来。

自检 308 → **315 项**，红队 19 → **20 类**（新增：M3E 代码换个 `--style linear` 标签）。

顺手补了一个洞：`style-check` 的证据原本只校验截图 mtime，不校验源码 mtime——
跑完 style-check 再改代码，旧证据照样有效。现在纳入同一套校验。

### v3.9.5 —— 空屏拿满分（2026-12-04）

`ui-gate` 的每条判据都是「越界才失败」，于是**什么都没画的屏没有任何指标越界**：

```
纯空白截图 → 结论：全部通过 ✅
```

三个「零样本」被当成了「零问题」：焦点比 `None` 被跳过、间隙 `0 档` 满足 `≤3`、
轴线 `0 档` 满足 `≤2`。门禁要消灭「没内容、没主角」，结果给「彻底没内容」打了最高分。

| 改动 | 内容 |
|---|---|
| `measure.py` 新增 `content_area_pct` | 内容像素占全屏面积，判空的可靠依据 |
| `ui-gate` 新增第 0 关 | 内容面积 < 0.8% → 直接 FAIL，不进入其他判据 |
| 「无样本」不再等于「通过」 | 关键指标为 `None` → 判「不能算通过」，不再静默跳过 |
| 底部留白豁免收紧 | 空屏不再被解释成「短列表」 |

同一类错误还查出两处，一起修了：

| 脚本 | 原来 | 现在 |
|---|---|---|
| `lint-ui.sh` | 扫到 0 个 `.kt` → 「结论：干净」exit 0 | exit 2「这不是干净，是没扫到东西」 |
| `lint-ia.sh` | 扫到 0 个 `.kt` → 「跳过结构判定」exit 0 | 区分「没有 NavHost」（合法）与「0 个文件」（路径错了）→ 后者 exit 2 |

三条门禁，三条都是「空集判真」——问题不在某个阈值，在判定式的默认方向：
都在问「有没有越界」，没有一条先问「有没有东西可判」。

自检 305 → **308 项**，红队 17 → **19 类**。等重列表页不误伤（只记备注）。

### v3.9.4 —— 门禁自己能被绕过（2026-12-04）

v3.9.3 补了「改没改」的证明，但那套证明**可以被骗过**。
这一版站在「想偷懒的 AI」角度，逐条攻击自己的门禁，实测出 17 个洞（v3.9.5 又补了两个：空白截图、空目录）：

| # | 攻击方式 | 实测结果 | 修法 |
|---|---|---|---|
| 1 | 报告一行写「三道门禁全绿：lint-ui 0，lint-ia 0，ui-gate 0」，实际只跑 lint-ui | 旧版只核验第一个 `lint-ui`，判「所有通过都能对上产物」 | `audit-claims` 改为**逐分句、逐门禁**核验，一行里的每个声称都要各自兑现 |
| 2 | `ui-gate.sh --skip-gate` 跑一遍（逃生舱），再声称退出码 0 | exit=0，证据 exit=0，判通过 | 证据里 `skip_gate=1` 一律判失败：「门禁自己说了这些问题是真的」 |
| 3 | `style-check.sh --before A --after B`（不传 `--style`），把浅色换成深色 | 像素 100% 变、签名 0 类，仍 exit 0；证据 `categories=` 为空，audit 的「<3 类」判据整条跳过 | 签名统计改成**无条件执行**；`m3e` 默认要求 ≥3 类；确属只换配色必须显式 `--allow-color-only`，证据留 `color_only=true` |
| 4 | 报告写「lint-ui 通过（其余未验证）」 | 旧版见「未验证」整行豁免，假声称直接放行 | 诚实词只豁免**它所在的分句**，同一行其他声称照查 |
| 5 | 只拍 1 屏改动就宣称全应用改造 | 只打印警告，exit 0 | 覆盖不足默认 exit 1；单页应用须显式 `--allow-single` |
| 6 | 一张截图复制 4 份，报告写「已看 4 张」 | 只数文件数，6 ≥ 4 判通过 | 加感知哈希去重，按**内容不同**的张数算 |
| 7 | 报告写「编译通过」 | 永远判失败——没有任何脚本写 build 留痕，诚实的人反被冤枉 | 新增 `build-check.sh`，实跑 gradlew 并留痕；没有 gradlew 记 exit=2，不能声称通过 |
| 8 | `--require-style` 但不传 `--style` | 静默失效，exit 0（CLAUDE.md 的示例就是这么写的） | 签名无条件统计；`--require-style` 保留兼容，不再是开关 |
| 9 | 跑完门禁再改代码，报告仍引用旧证据 | 判「留痕对得上」 | 证据须晚于被检源码/截图的最新 mtime，否则判「证据之后又改过」 |
| 10 | `composable("detail/{id}")` + `navigate("detail/$id")` | 带参路由永远被判死路由（最常用写法 100% 误报） | 路由按**段**匹配，参数位通配 |
| 11 | `composable("x", arguments = listOf(navArgument("id") { … })) { Detail() }` | `{` 定位到 `navArgument` 的 lambda，route→Screen 解析失败，IA-1 漏报 | 先跳过参数表括号，再找函数体 |
| 12 | `fontSize = MaterialTheme.typography.bodyLarge.fontSize` | 判 ERROR「fontSize 字面量」 | 只抓 `fontSize = 18.sp` 这类字面量 |
| 13 | 照 CLAUDE.md §6 第一条命令跑 style-check | 就是第 3 条那个缺参数的写法 | 文档命令统一；`--require-style` 从示例里去掉 |
| 14 | README 说「四道关」，CLAUDE.md 说「三个门禁」 | 第四道 `runtime-verify` 只是清单，没有脚本，容易被当成"跑了" | 统一口径：**三道脚本门禁 + 一道人工清单**，并标注留痕文件 |
| 15 | 报告不提某道门禁 | 不声称就不用证明 | 新增 `gate-all.sh` 一次跑完并留汇总；「门禁全过」这句话本身要被单独核验 |
| 16 | 把别的项目/旧版本的 `.ui-evidence` 拷过来 | root / kit_version 完全不校验 | 两者都校验，不一致直接判失败 |
| 17 | 升级武器包后，项目里的旧门禁脚本不更新 | `install.sh` 只补缺失文件，修好的门禁进不去项目 | 按 `EVIDENCE_KIT_VERSION` 检测版本，旧版备份到 `scripts/.bak-vX/` 后整体覆盖 |

> 结论没变，变的是**能不能证明**：门禁从「跑过就行」变成「跑的那次、那份代码、那个版本，都能对上」。

### v3.9.3 —— 改造必须留下改造的证据（2026-11-29）

一份真实交付：应用声称「从 MD3 改成 M3E」。把两版截图并排一量——

| 页面 | 像素变化 | 判定 |
|---|---|---|
| 文件列表 | **0.0%**（裁图 PNG 的 md5 相同） | 没改 |
| 多选 | **0.6%** | 肉眼不可辨 |
| 设置 | **7.4%** | 只重排了存储分组，不是风格改造 |

三张可比对页面里的实际改动只有两处：四张存储卡片合并成一张、加了一个悬浮导航栏。
而 `lint-ui` 与 `ui-gate` 当时**全绿**——因为它们一个查 API 写法，一个查像素构图，
没有一道在问「这一屏到底变了没有」。

| # | 问题 | 修法 |
|---|---|---|
| 69 | 「改造」= 换主题色 + 加个底栏 | 新增 `style-check.sh` + `style_check.py`：逐像素比对，0% 判 `IDENTICAL`（exit 3） |
| 70 | 只改一处也算整屏改造 | <1% 判 `NEGLIGIBLE`；变化只覆盖 <30% 纵向范围判 `LOCAL`（exit 1） |
| 71 | 复用旧截图 / 少拍几屏 | 缺改造后截图直接判失败：没重拍 = 没改 |
| 72 | 风格签名只落在主题层 | `--style/--src` 统计 5 类签名（主题/形状/组件/字阶/圆角），<3 类判「换套色」 |
| 73 | 改造任务没有专属流程 | 新增 `/ui-restyle`：拍基线 → 组件级清单 → 一屏样板 → 逐屏改 → 像素证明 |
| 74 | 导航栏规格只有「64dp / 16dp」 | `ui-patterns` 补：指示器 56×32、无阴影、`surface-container`、标签在下方；附三个实测错法 |
| 75 | 报告写「改造完成」没人核 | `audit-claims` 新增 style-check gate：无留痕 / 签名不足一律打回 |

导航栏实测与规格的差距（同一份交付）：

| 项 | 实测 | 规格 |
|---|---|---|
| 容器高度 | 56dp | 64dp |
| 指示器 | 85 × 46dp（占容器 82%） | 56 × 32dp（50%） |
| 距底 | 11dp | 16dp + 手势 inset |
| 阴影 | 有，且被屏幕边缘切断 | 无 |
| 指示器形状 | 边缘起伏的 blob | 全圆角 stadium |
| 标签 | 塞进指示器，且只有选中项有 | 图标下方，全有或全无 |

自检 286 → **303 项**（v3.9.5 累计 308 项），其中 13 项专测改造证明：同图必判失败、整屏必放行、
只改底部判 LOCAL、缺图判失败、主题层签名判换色、留痕带类别、报告核验闭环。

### v3.9.2 —— 把结构规则变成检查（2026-11-28）

v3.8 写了 `product-ia`：功能准入三问、一能力一入口、层级 ≤2、单击 ≠ 下载。
十二条真实反馈里有 4 条是结构问题（页面重复、嵌套入口、重构没改、单击就下载），
而这四条**一条都拦不住**——`lint-ui` 管 API、`ui-gate` 管像素，中间那层没人管。

这一版补上机器判据。新增 `lint-ia.sh` + `ia_check.py`，纯静态解析，不编译不跑真机：

| 编号 | 判据 | 对应 product-ia 的哪条 | 级别 |
|---|---|---|---|
| `IA-1` | 同一个 Screen 被挂到 ≥2 个 route | 一能力一入口 | **ERROR** |
| `IA-2` | 设置屏里出现 `navigate(...)`，目标不是 about/license/privacy/help | 设置页只放配置 | WARN |
| `IA-3` | `Modifier.clickable{}` / `ListItem(onClick={})` 里直接 `download/delete/upload` | 单击 ≠ 重操作 | WARN |
| `IA-4` | 定义了却没有任何 `navigate` 指向的路由 | 重构遗留 | WARN |
| `IA-5` | 从一级页 BFS，深度 ≥3 | 层级 ≤2 | WARN |

设计上的三个取舍：

1. **没有 NavHost 就跳过**（exit 0），不误伤单页工程和不用 Navigation 的项目。
2. **显式按钮不算 IA-3**。`Button(onClick = { download() })` 是正当的下载入口，
   只有列表项整体被点才算语义越界。误报一次，用户就会永久加 `--skip-gate`。
3. **注释和字符串不算调用**。词法器出两份等长文本：一份只去注释（读路由名），
   一份连字符串一起去（配对括号、判调用）。

自检 269 → **286 项**，其中 14 项专测这个脚本：五类问题各一个夹具必须全抓到，
干净项目必须零误报，无 NavHost 必须跳过，留痕必须落盘。

### 新增命令

| 命令 | 回答什么问题 |
|---|---|
| `bash scripts/gate-all.sh` | 三道脚本门禁一次跑完，留一条汇总；漏跑会被 `audit-claims` 抓出来 |
| `bash scripts/doctor.sh` | 这套包对你现在用的 AI 是不是**隐形**的（装错位置 = 没装） |
| `bash scripts/audit-claims.sh 报告.md` | 报告里的「通过」有几条真跑过、几条是编的 |
| `ls .ui-evidence/` | 门禁跑过几次、什么时候、什么结果 |
| `bash scripts/lint-ia.sh` | 结构有没有硬伤：页面重复 / 嵌套入口 / 死路由 / 三级跳 |
| `bash scripts/style-check.sh --before A --after B` | 这次改造到底改了几屏：0% 就是没改，签名不足 3 类就是只换套色 |
| `bash scripts/build-check.sh` | 编译真的过了吗（不跑就不能在报告里写「编译通过」） |
| `/ui-restyle m3e` | 改造该走的流程（拍基线 → 组件级清单 → 逐屏改 → 像素证明） |

---

## 一·补·历史

- **v3.8** 补三层：`product-ia`（该不该有）、`ui-patterns`（密度与转场）、`runtime-verify`（跑起来对不对）+ `smoke.sh`
- **v3.7** 按风格层装 designsystem（`--style m3e\|md3\|miuix`）；lint 排除点目录
- **v3.6 及更早** 逐条修复、度量数字、API 踩坑记录在 `CHANGELOG.md`

## 二、结构

```
ai-ui-arsenal-v3.9.13/
├── core/                       两条线共用
│   └── skills/
│       ├── ctx-frugal/         输入侧：怎么少读还读准
│       └── brief-output/       输出侧：怎么少写还给够
│
├── android/
│   ├── CLAUDE.md               项目约定（功能清单 / 入口表 / 点击语义 / 风格层）
│   ├── designsystem/           M3ETokens / AppTheme / Md3Tokens / LinearTokens / Personality / **Type**
│   │                           ↑ 装进项目时按 --style 取子集：
│   │                             m3e 全套 / md3 仅 Md3Tokens / miuix 仅 MiuixTokens
│   │                             linear 仅 LinearTokens（四层互斥）
│   │                           + personality-api.md ★ 字段速查（1.2k，省 6.9k）
│   │                           + theme-system.md ★ 深浅色 / 四种风格 / 纯黑 / 60-30-10
│   ├── scripts/
│   │   ├── gate-all.sh         ★★ 三道脚本门禁一次跑完 + 汇总留痕（v3.9.4）
│   │   ├── lint-ia.sh          ★★ 结构：入口重复 / 死路由 / 层级（v3.9.2）→ 留痕
│   │   ├── ia_check.py         ★★ 结构解析器（NavHost + navigate 图，纯标准库）
│   │   ├── style-check.sh      ★★ 改造证明：逐像素 + 风格签名（v3.9.4 默认按 M3E 严判）
│   │   ├── style_check.py      ★★ 差异判定 + 风格签名 / 反签名（M3E · Linear）
│   │   ├── lint-ui.sh          写法合规（风格感知）→ 留痕
│   │   ├── ui-render.sh        ★ 渲染 PNG（Roborazzi / Paparazzi 自动探测）
│   │   ├── ui-gate.sh          ★ 渲染门禁（退出码非 0 = 阻塞）→ 留痕
│   │   ├── build-check.sh      ★ 编译留痕（v3.9.4；不跑就不能声称「编译通过」）
│   │   ├── smoke.sh            ★ HTTP 端点冒烟：405 / 404 / 连不上 → 留痕
│   │   ├── doctor.sh           ★★ 安装体检：这套包真的被加载了吗（v3.9）
│   │   ├── audit-claims.sh     ★★ 交付报告核验：声称的"通过"有产物吗（v3.9.4 重写）
│   │   ├── _evidence.sh        ★★ 留痕库（被上面几个 source，写 .ui-evidence/）
│   │   ├── measure.py          ★ 像素度量
│   │   ├── palette.py          ★ seed → 33 角色色板 + 成对 WCAG 校验
│   │   └── test_measure.py     ★ 度量自测（50 项断言，v3.9.8 补 15 项）
│   ├── commands/
│   │   ├── android-ui-check.md 自检：产品 → 写法 → 视觉 → 运行时 → 动效
│   │   ├── ui-restyle.md       ★★ 改造流程：基线 → 清单 → 样板 → 像素证明（v3.9.3）
│   │   └── ui-screen.md        ★ 一屏一闭环（三张表起步，真机收尾）
│   └── skills/
│       ├── product-ia/         ★★ 前置：功能准入 / 入口表 / 点击语义（v3.8）
│       ├── ui-patterns/        ★★ 结构：密度 / 网格 / 导航 / 转场（v3.8）
│       │   └── references/
│       │       ├── action-feedback.md   ★ 动作反馈实现 + 录屏实测（v3.9.10）
│       │       ├── action-feedback.html ★ 静默版 vs 三段式对照（v3.9.10）
│       │       ├── caption-card.html  ★ 图标/文字三正两反（可离线打开，v3.9.7）
│       │       ├── enough.md         ★ 够用就好的完整清单 + 实测数据（v3.9.9）
│       │       └── enough.html       ★ 堆料版/够用版对照 + 门禁实测表（v3.9.9）
│       ├── runtime-verify/     ★★ 验收：冷启动 / HTTP / 四态 / 取色 / 录屏（v3.8）
│       ├── compose-ui/         工程底线 + 风格路由（必读）
│       │   └── references/
│       │       └── quality-gates.md  ★ 状态/无障碍/性能/平台/内容（非视觉门禁）
│       ├── m3e-ui/             Material 3 Expressive
│       │   └── references/
│       │       ├── golden-screen.kt      ★ 真·Expressive 骨架（v3 重写）
│       │       ├── expressive-shapes.md  ★ 35 个具名形状 + Morph 形变
│       │       ├── expressive-type.md    ★ 30 槽 Emphasized 字阶 + 语义角色
│       │       ├── expressive-motion.md  ★ 参数化弹簧 + 动效叙事
│       │       ├── version-matrix.md     ★★ 版本唯一事实源（v3.1 新增）
│       │       ├── anti-slop.md          ★ 只含脚本判不了的（必读）
│       │       ├── anti-slop-automated.md ★ 可自动判的（按需）
│       │       └── composition-recipe.md
│       ├── md3-ui/             经典 MD3
│       │   └── references/
│       │       ├── golden-screen.kt      ★ 经典 MD3 骨架（非 Expressive）
│       │       ├── composition-recipe.md ★ 6 步构图（MD3 版）
│       │       ├── layout-recipes.md     ★ 断点/双栏/平板/折叠屏
│       │       ├── anti-slop.md          ★ MD3 反模式
│       │       ├── theme-recipe.md       ★ 主题/动态色/字阶/形状/动效
│       │       ├── color-roles.md        ★ 颜色角色
│       │       └── md3-vs-m3e.md         ★ 选层对照
│       ├── miuix-ui/           Miuix / HyperOS 风格（试点，实验性）
│       │   └── references/
│       │       ├── golden-screen.kt      ★ Miuix 骨架（主题/弹层宿主/列表）
│       │       ├── miuix-mapping.md      ★ M3 → Miuix 组件与 Token 映射
│       │       ├── miuix-quality.md      ★ 质量门禁
│       │       ├── miuix-anti-slop.md    ★ 反模式
│       │       ├── api-map.md            ★ API 对照（防凭记忆写）
│       │       └── MiuixTokens.kt        ★ 间距/圆角/图标尺寸骨架
│       ├── linear-ui/          Linear 暗色工具风（v3.9.6）
│       │   └── references/
│       │       └── golden-screen.kt      ★ 表面阶梯 / 发丝描边 / 零投影的一屏
│       ├── android-design-direction/  ★ 靶子：视觉方向
│       │   └── references/
│       │       ├── DESIGN.md.template    ★ 人格五件套模板（与 Personality 字段一一对应）
│       │       ├── mobile-principles.md ★★ 导航/内容/手势/触控/反馈（v3.1 新增）
│       │       └── samples/             ★★ 主靶子 3 张 + extra/ 6 张 + SAMPLES.md
│       └── android-ui-visual/         ★ 回路：看渲染图
│
├── web/                        不适用于 Android / Compose
│   ├── CLAUDE.md
│   ├── .mcp.json
│   ├── commands/               /ui-audit  /ui-variants
│   └── skills/                 ui-design-direction / ui-component-reuse
│                               ui-visual-review / ui-motion
│
├── templates/
│   ├── DESIGN.md.template      ★ 视觉方向模板（含人格五件套）
│   ├── reference/              ★ 主靶子 3 张 + extra/ 6 张 + SOURCES.md 许可
│   │                           + CASEBOOK.md 外部正样本库（v3.9.7）
│   └── m3e-demo-project/       新建 M3E 项目的起步脚手架
│
├── scripts/verify-kit.sh       自检（372 项，含回归用例）
├── scripts/attack-suite.sh     ★ 门禁红队：20 类绕过攻击，必须全被挡住（v3.9.4）
├── scripts/token-audit.py      读取成本体检（v3.6）
└── scripts/package.sh          打包（自带排除规则 + 打包自检）
```

---

## 二·补、人格层：v3.1 起，它是**真的**了

v3.0 里人格层是个空壳——色/形/字三根轴都没接上，改了等于没改。
v3.1 四件套全部接进 `MaterialTheme`：

| 轴 | 来源 | 接到哪 |
|---|---|---|
| 色 | `Personality.colors`（33 个 M3 角色） | `MaterialTheme.colorScheme` |
| 形 | `Personality.shape`（圆角刻度 + 焦点具名形状） | `MaterialTheme.shapes` |
| 字 | `Personality.typography`（30 slot） | `MaterialTheme.typography` |
| 动效 | `Personality.motion`（参数化弹簧） | `LocalPersonality` |

### 内置两套人格

| 人格 | 调性 | 适合 |
|---|---|---|
| **Tool**（默认） | 冷灰蓝中性阶 + 单一强调色 + 收敛圆角 + 轻一档字重 | 工具类 App：IDE、面板、调试器、设置、效率工具 |
| **Classic** | 圆润亲和、对比更张扬 | 消费类风格 |

```kotlin
AppTheme(profile = PersonalityProfile.Tool) { /* ... */ }          // 默认
AppTheme(personality = toolPersonality(dark = true)) { /* ... */ }  // 自定义
```

### 换人格 = 换观感，组件层无感

```kotlin
val personality = LocalPersonality.current

Text("标题", style = personality.type.displayEmphasized)   // 角色写法
IconBadge(shape = personality.shape.focusShapeAsShape())     // 焦点形状
animateFloatAsState(target, springSpec(personality.motion.bouncySpatialSpring))
```

⚠️ **动态取色会接管配色。** `dynamicColor = true` 时壁纸说了算，人格层的色板不生效——
这不是 bug，是取舍。要人格层生效就保持 `dynamicColor = false`。

---

## 三、核心工作流

### 一次一屏的完整闭环

```
⓪ 体检        bash scripts/doctor.sh        → 确认规则真的被加载了
① 三张表     功能清单 / 入口表 / 点击语义（product-ia）← 不写代码
② 选形态     密度 56 / 单列 / 胶囊 / fade through（ui-patterns）
③ 读靶子     DESIGN.md + reference/ 参考图
④ 填构图     6 行（焦点/轴/分层/密度/节奏/细节）
⑤ 实现       从 golden-screen.kt 变形，不从零写
⑥ 渲染       ./scripts/ui-render.sh        → build/ui-shots/*.png
⑦ 看图       【Read 那张 PNG】+ 遮挡/裁切/换行/重复/出口 五查
⑧ 度量       ./scripts/ui-gate.sh          → 退出码必须 0
⑨ 修         按看到的改，不是按"我觉得"改
⑩ 冻结       抽出可复用组件 → ui/kit/Components.kt
⑪ 真机跑     runtime-verify：冷启动 / 点击 / 刷新 / 三态 / 录屏
⑫ 核验       bash scripts/audit-claims.sh 报告.md  → 每个"通过"对得上产物
```

用 `/ui-screen <屏幕名>` 走这个流程。

**⓪①② 是前置。** 跳过 ⓪，后面十二步都可能在跑一份没加载的规则；
跳过 ①②，后面九步都在给一个错误的产品刷漆。

### 换品牌色：seed → 33 个角色

```bash
python3 android/scripts/palette.py --seed '#4D5C95' --mode light --emit kotlin
python3 android/scripts/palette.py --seed '#4D5C95' --mode dark  --emit kotlin
python3 android/scripts/palette.py --check android/designsystem/Personality.kt
```

生成器按 OKLCH 的 tone 思路产出整套角色，并把 `on*` 自动推到 WCAG AA 4.5:1；
`--check` 对现有 4 套色板做成对校验（当前全部达标）。不再手写 33 个 hex。

**为什么一次一屏**：一次改 20 屏 = 每屏 60 分（注意力摊薄 + 没有深度迭代机会）。
改一屏 → 冻结成组件 → 后面 19 屏套用。

### 三道脚本门禁 + 一道人工清单

| | `lint-ia.sh` | `lint-ui.sh` | `ui-gate.sh` | `runtime-verify`（清单，无脚本） |
|---|---|---|---|---|
| 查什么 | **结构对不对** | 写法合规吗 | 画出来对不对 | **跑起来能不能用** |
| 怎么查 | 解析 NavHost 与 navigate 图 | grep 代码 | 渲染 + 度量 + **看图** | 真机点一遍 + HTTP 实测 + 录屏 |
| 回答 | 这个页面该不该存在、这个入口该不该在这 | 有没有犯法 | 有没有主角、有没有对齐、有没有飘 | 点了有反应吗、连得上吗、转场闪不闪 |
| 留痕 | `.ui-evidence/lint-ia-*.json` | `lint-ui-*.json` | `ui-gate-*.json` | 无（人工项，`audit-claims` 只标「人工」） |

**三道脚本门禁缺一不可**，`gate-all.sh` 一次跑完并留一条汇总：

```bash
./scripts/gate-all.sh --src app/src/main/java --shots build/ui-shots
```

**只有后两道 = 合规、好看、但结构是烂的**（页面重复、入口嵌套、三级跳）。
结构错了返工最贵：视觉不对改一天，结构不对要重做。

第四道 `runtime-verify` 是**清单**不是脚本：真机冷启动、每个 tab、每个二级页、
HTTP 端点、录屏看转场。脚本替不了你的眼睛，`audit-claims` 会把它标成「人工」。

> **改造任务再加一道**：`style-check.sh` 逐像素比对改造前后，`IDENTICAL` 的页面一律视为没改。
> 它不属于日常门禁（新建页面没有「之前」），但改风格 / 重构视觉时必须跑。
> v3.9.4 起默认按 M3E 校验签名覆盖 —— 只换一套深色主题也会被判失败。

> v3.8 补第三道（运行时），v3.9.2 补第一道（结构），v3.9.3 补「改没改」的证明，
> v3.9.4 修「门禁能不能被绕过」。
> `lint-ia` 最好在**动手前**先跑一次，把历史遗留的死路由和重复入口清掉。

### 度量指标与阈值

| 指标 | 阈值 | 症状 |
|---|---|---|
| **内容面积**（第 0 关） | ≥ 0.8% | **这一屏几乎没画东西**（空屏 / 渲染失败 / 白底白字） |
| 焦点比 Top1/Top2 | ≥ 3 | 一屏没有主角，所有块一样重 |
| 纵向间隙档数 | ≤ 3 | 节奏不统一，看着「散」 |
| **间隙离群比** | ≤ 3.0 | 中间空出一个大洞（Lattice 实测 104.5dp） |
| 左缘轴线档数 | ≤ 2 | 没对齐，内容在漂 |
| **底部留白 + 内容高度 + 顶部留白** | 三条件同时满足才算病灶 | 内容被硬挪到中段，重心浮在上面 |
| 色相族数 | ≤ 3 | 彩虹页 |
| **画面彩色占比** | ≤ 15% | 中性阶被打散，不是"中性打底 + 强调点缀" |
| 文字对比度 | ≥ 4.5:1 | 正文读不清 |

**第 0 关先问「有没有东西」，再问「东西好不好」。**

v3.9.4 及以前所有判据都是「越界才失败」，于是**零内容的屏没有任何指标越界**：
一张纯 #FAFAFA 的空白 PNG 拿到「全部通过 ✅」。焦点比 `None` 被跳过、
间隙 `0 档` 满足 `≤3`、轴线 `0 档` 满足 `≤2` —— 空集判真。
现在 `content_area_pct < 0.8%` 直接判空屏失败，且关键指标为 `None` 时判「不能算通过」，
不再静默跳过。

> 等重列表页是例外：12 行卡片在缩略图上会并成一段，`focus_blocks=0`。
> 列表本来就不该有主角，所以 `focus_ratio` 允许无样本（只记备注）。

**焦点比是这套指标里最致命的。** 比值 ≈1 就是"说不上丑说不上乱但很难受"的技术定义。

---

## 四、安装

```bash
unzip ai-ui-arsenal-v3.9.13.zip && cd ai-ui-arsenal-v3.9.13

# 全局：装到所有检测到的宿主
bash install.sh

# 只装 MCode（落工作区 .skills/，MCode 的 skill 同步器读这里）
bash install.sh --target mcode

# 只装 Claude Code
bash install.sh --target claude

# 装到当前项目（含 designsystem / 脚本 / .agent 软链）
cd /path/to/your-android-app
bash /path/to/ai-ui-arsenal-v3.9.13/install.sh --track android --project

# 项目选的是经典 MD3 / Miuix，必须显式指定风格层
bash /path/to/ai-ui-arsenal-v3.9.13/install.sh --track android --project --style md3
bash /path/to/ai-ui-arsenal-v3.9.13/install.sh --track android --project --style miuix
bash /path/to/ai-ui-arsenal-v3.9.13/install.sh --track android --project --style linear
```

**`--style` 决定 `designsystem/` 里装什么**，装错层会直接编译不过：

| `--style` | 装进项目 | 主题入口 |
|---|---|---|
| `m3e`（默认） | `AppTheme` / `Personality` / `Type` / `M3ETokens` | 带 `motionScheme` 的 `MaterialTheme` |
| `md3` | 只有 `Md3Tokens.kt` | 项目自己的 `MaterialTheme`（material3 1.2–1.4） |
| `miuix` | 只有 `MiuixTokens.kt` | `MiuixTheme` |

装完先做三件事：

1. **填 `CLAUDE.md` §0.2 的三张表**（功能清单 / 入口表 / 点击语义）。
   **不填的后果是 AI 自己编功能**——v3.8 反馈里「最近访问」「设置页管理存储」都是这么来的。
2. **改 `CLAUDE.md` 的风格层那行**：删到只剩一个 +
   确认视觉方向入口；`--style` 装的文件要和它一致
3. **项目根要有 `DESIGN.md` 和 `reference/`** —— 这是 v2 新增的"靶子"层，
   用 `android-design-direction` 生成，或照 `templates/DESIGN.md.template` 手写

装完**必须在项目里跑一次体检**（v3.9 新增，这是"装了没生效"的唯一自查手段）：

```bash
cd /path/to/your-app
bash scripts/doctor.sh
```

看到 `通过 N   提醒 N   阻塞 0` 才算装上。`阻塞` 不为 0 时不要开始写代码 ——
那意味着你后面所有的「AI 怎么不听规则」都是白问。

验证武器包本身（在武器包目录里跑）：`bash scripts/verify-kit.sh` 应输出
`PASS: 421    FAIL: 0`。

---

## 五、渲染后端

Android 截图用离屏渲染，**不需要真机、不需要模拟器**。

| 后端 | 任务 | 说明 |
|---|---|---|
| **Roborazzi**（推荐） | `:app:recordRoborazziDebug` | 走 Robolectric，不顶 Kotlin 插件版本 |
| Paparazzi | `:app:recordPaparazziDebug` | 2.x 需要 **Java 21**；1.3.5 会把 kotlin-gradle-plugin 顶到 2.0.21 |

`ui-render.sh` 自动探测（Roborazzi 优先），渲染完**归一化**到
`build/ui-shots/`——下游度量层完全不感知后端差异。

两者都没装时，脚本会给出明确的配置指引。

---

## 六、三条实话

1. **skill 不给模型新能力**。它压住的是"分布收敛"——模型本来会设计，
   只是默认采样到最平庸那一档。
2. **回路给的是反馈，不是品味。** 度量能告诉你"焦点比 1.05"，
   但"该长什么样"必须由 `DESIGN.md` 和参考图来定——**那部分你拍板，AI 执行。**
3. **装了不审查等于引狼入室**。hooks 与 MCP 会在你机器上执行命令，
   装之前至少看一眼它干什么。

---

## 七、附：版本对应关系

| v1 | v2 | v3 | v3.1 | v3.2 | v3.3 |
|---|---|---|---|---|---|
| `ai-ui-arsenal` + `m3e-ui-kit`（两份） | `ai-ui-arsenal-v2`（一份， arsenal 为超集） | `ai-ui-arsenal-v3`（M3E 从名词升级成语法） | `…-v3.1`（人格层真接线） | `…-v3.2`（实测色板 + 真实靶子） | `…-v3.3`（产品路由 + 非视觉门禁） |
| `~/.claude` 硬编码 | 双宿主，`MAVIS_SKILLS_DIR` 可覆盖 | 同 v2 | 同 v2 | 同 v2 | 同 v2 |
| 静默跳过同名 skill | 报错并列出两份路径 | 同 v2 | 同 v2 | 同 v2 | 同 v2 |
| `lint-ui.sh`（风格感知） | 保留（arsenal 版） | 加严 11 条 Expressive 真实性检查 | 排除整行注释 + 风格判定扫全工程 | Token 层字面量豁免 | A11Y 规则 + 动效时长/无限动效 |
| — | `ui-render.sh` / `ui-gate.sh` / `measure.py` / `test_measure.py` | 度量层剔除右侧悬浮件 | 底部留白改复合判据 | 修 WCAG 量纲 + 色相归并丢像素 | `palette.py` 成对对比度校验 |
| — | `android-design-direction` / `android-ui-visual` | — | `SAMPLES.md` + `mobile-principles.md` | 改成可执行准入 + 重写 | `quality-gates.md`（状态/无障碍/内容） |
| — | `/ui-screen` 命令 | — | — | — | 状态矩阵 + 六张验收截图 |
| `code-UI-screenshot.zip` 里的 `measure.py`（孤立） | 修好并入 kit，成为门禁的执行者 | — | — | — | — |
| — | `golden-screen.kt`（**不是 Expressive**） | 重写为真·Expressive | — | 调色板迁移到 Tool 实测色板 | — |
| — | — | `Personality.kt` 人格层 + 3 份 Expressive 参考 | 四件套真接进 `MaterialTheme` | Tool 色板换实测值 + 3 张真实靶子 | — |

### v3.4 增量

| 层 | 变化 |
|---|---|
| MD3 | 新增经典 MD3 golden screen、6 步构图、主题配方、反模式；lint 拦 `Emphasized` / Miuix 混入 / `Color.White` |
| Miuix | 新增质量门禁、反模式、API 对照；lint 增加 `miuix-blur` minSdk 检查 |
| 自检 | 176 → **205 项** |

### v3.5 增量

| 层 | 变化 |
|---|---|
| MD3 布局 | 新增 `layout-recipes.md`：compact/medium/expanded、`ListDetailPaneScaffold`、`SupportingPaneScaffold`、`GridCells.Adaptive`、最大宽度、IME、折叠屏 |
| compose-ui | 自适应从 4 条扩成 8 条，补最大宽度、网格、折叠屏、IME |
| 自检 | 205 → **216 项** |

### v3.6 增量

| 层 | 变化 |
|---|---|
| 读取成本 | README 从 20k 字符压到 9.7k；`CLAUDE.md` 规定读取顺序；`ctx-frugal` 加按任务读取表与 12k 上限 |
| 工具 | 新增 `scripts/token-audit.py`，按 SKILL / reference / golden 分档检查 |
| 自检 | 216 → **218 项** |

### v3.7 增量

| 层 | 变化 |
|---|---|
| 安装 | `--style m3e\|md3\|miuix` 按层装 designsystem；`CLAUDE.md` 落项目根；命令文件覆盖前备份；`.agent/skills` 指向真实 skills 目录 |
| lint | 工程级检查排除点目录（`.skills` / `.agent` / `.claude` / `.git`），技能包参考代码不再被当项目源码 |
| 门禁 | `ui-gate` 修正底部留白病灶报告的文案方向；自检直接造图触发该路径 |
| 工具 | `token-audit` 预算判定覆盖全部文件，新增 `--root` 与 13 文件夹具 |
| 自检 | 218 → **232 项** |

### v3.8 增量

| 层 | 变化 |
|---|---|
| 产品 | 新增 `product-ia`：功能准入三问、默认不加清单、一能力一入口、点击语义表、重构差异清单 |
| 结构 | 新增 `ui-patterns`：三档密度（72/56/44）、单列/双列判据、胶囊导航与滚动隐藏、转场选型 |
| 运行时 | 新增 `runtime-verify`：冷启动链路、HTTP 端点实测、四态与反馈、动态取色量化、录屏看转场 |
| 工具 | 新增 `scripts/smoke.sh`（405/404/连不上分别判）；`--project` 会补装到老项目 |
| 流程 | `/ui-screen` 8 步 → 11 步（三张表起步、真机收尾）；`/android-ui-check` 6 节 → 8 节（产品入口排 P0） |
| 门禁 | 从「两道关」变「三道关」：写法 → 画得对 → **能用** |
| 自检 | 232 → **251 项** |

> **版本号只看目录名**（`ai-ui-arsenal-v3.9`），zip 包名与之一致。
> `verify-kit.sh` 会检查目录名 / README 标题 / CHANGELOG 最新版本三处是否一致，
> 并检查 README 结构树顶层目录是否等于目录名。
