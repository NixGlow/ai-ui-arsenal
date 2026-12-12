---
description: 把现有应用改成指定设计语言（m3e / md3 / miuix / linear）—— 先拍基线，写组件级清单，逐屏改，用像素证明改过
argument-hint: m3e|md3|miuix|linear [屏幕范围]
---

# ui-restyle $ARGUMENTS

**改造 = 可测量的差异。** 「换了主题色」「加了个悬浮导航栏」不算改造，算换了个说法。

改造任务和新建任务的区别：新建是从零写，改造是**在旧界面上留下可验证的位移**。
所以本流程的核心不是写代码，是**先拍基线、后交差异**。

## 步骤 0 · 拍基线（此时一行代码都不改）

```bash
./scripts/ui-render.sh --out build/ui-baseline
```

每屏每个状态都要有：首屏、列表、详情、设置、空态、加载态、错误态、多选态。

> 少拍一个状态，就等于允许这个状态偷偷不改。
> 只拍一张最漂亮的空列表页，是上一版翻车的直接原因。

## 步骤 1 · 写改造清单（组件级，禁止形容词）

四列表格，贴给用户确认后再动手：

| 页面 | 现在是什么 | 改成什么 | 依据 |
|---|---|---|---|
| 文件列表 | 24sp 标题、56dp 行、线性图标 | 32sp Emphasized 标题、72dp 行、Symbols 填充态 | 字阶 / 密度 |
| 底部导航 | 80dp 通栏、32dp 指示器 | 64dp 胶囊、56×32 指示器、无阴影 | 导航栏规格 |

「配色更活泼」「更有呼吸感」这类行，删掉重写。写不出具体数值，说明还没想清楚。

## 步骤 2 · M3E 必须动到的六层

只改 colorScheme 是最常见的假改造。逐层对照，缺一层补一行。

### ① 导航栏（最高频翻车点）

| 项 | 规格 |
|---|---|
| 高度 | **64dp**（80dp 基线在 M3E 已不推荐） |
| 指示器 | **56 × 32dp**，全圆角；横排布局时高 40dp |
| 容器色 | `surface-container`，不是纯白 |
| 指示器色 | `secondary-container` |
| 阴影 | **不画**（M3E 明确无阴影） |
| 图标 | 24dp，线性/填充二选一，不许混 |
| 标签 | `label-medium`，在图标**下方**；要么全有要么全无 |
| 数量 | 3–5 项 |

反例（实测交付）：容器 56dp、指示器 85×46dp（占容器高 82%）、距底 11dp、带阴影、
指示器边缘呈波浪形、标签塞进指示器里且只有选中项有。**六项全错。**

### ② 形状

- 卡片 / 面板圆角 28dp 起（`extraLarge`），按钮全圆角
- 至少一处 `MaterialShapes` 具名形状 + `Morph` 形变
- `MaterialShapes.X` 当 Shape 用必须 `.toShape()`

### ③ 组件替换（不是改样式，是换组件）

| 旧 | 新 |
|---|---|
| `SegmentedButton` | `ButtonGroup` + `ToggleButton` |
| `CircularProgressIndicator` | `LoadingIndicator` |
| `BottomAppBar` | `FlexibleBottomAppBar` |
| Speed dial | `FloatingActionButtonMenu` |
| 大标题顶栏 | flexible / large app bar（滚动折叠） |

### ④ 字阶

用 `*Emphasized` 系列（`headlineLargeEmphasized` 等，共 15 个），标题明显放大。
不是把 24sp 改成 25sp。

### ⑤ 动效

`MaterialTheme.motionScheme` + 弹簧。禁止 `tween` / `durationMillis` / `FastOutSlowInEasing`。

### ⑥ 密度与留白

行高、区块间距、页面边距一起放大。只放大字号不放大行高，会挤成一团。

## 步骤 3 · 一屏样板，确认后再铺开

先改**首屏**（或用户最在意的那屏）：

1. 改完立刻 `ui-render.sh`
2. 与基线并排贴给用户看
3. 用户点头 → 把这屏的组件冻结成可复用件 → 再铺其余屏

一上来改 20 屏 = 每屏 60 分，而且方向错了要全部返工。

## 步骤 4 · 用像素证明（这一步不能省）

```bash
./scripts/style-check.sh \
  --before build/ui-baseline \
  --after  build/ui-shots \
  --style m3e --md build/restyle-report.md
```

`--style` 要和这次改造的目标一致（m3e / linear），它决定统计哪五类签名：

| 层 | 五类签名 |
|---|---|
| m3e | 主题 / 形状 / 组件 / 字阶 / 圆角 |
| linear | 画布 / 强调 / 描边 / 字阶 / 圆角（另有**反签名**：投影 / 渐变 / 大圆角，出现直接判失败） |

两类都必须 ≥3 类，同时每屏像素要真的变。少传参数不会放松判定 —— 源码目录会自动探测。

确实只是换品牌色、不动设计语言，才显式加 `--allow-color-only`：

```bash
./scripts/style-check.sh --before build/ui-baseline --after build/ui-shots --allow-color-only
```

（证据里会留 `color_only=true`，审核的人一眼能看到这次没动设计语言。）

怎么读结果：

| 判定 | 含义 | 怎么办 |
|---|---|---|
| `IDENTICAL` 0.0% | 与改造前逐像素相同 | 这屏根本没改，退回重做 |
| `NEGLIGIBLE` <1% | 肉眼不可辨 | 同上，别写「已改造」 |
| `LOCAL` | 只改了一小块 | 检查是不是只动了导航栏/状态栏 |
| `OK` | 有实质改动 | 进入人工看图 |

- 退出码 3：有页面没改，或签名不足 3 类。**报告里不许写「已完成」**。
- 退出码 1：只改局部，或只比对 1 屏（覆盖不足）。整屏改造不该只有一条在动。
- 签名 <3 类也是 **exit 3**：只是换了套色，界面层仍是 MD3。

`--md` 生成的表格直接贴进交付报告，比「已按要求改造」有用得多。

## 步骤 5 · 人工三看（机器判不了的部分）

看**截图**，不看代码：

1. **首屏**：有没有一个明确的视觉主角？还是所有东西一样重？
2. **列表**：行高、图标、字号是否成体系？还是每行都靠肉眼对齐？
3. **设置**：分组是否清楚？有没有把功能入口塞进设置？

## 交付报告模板

```markdown
## 改造范围
m3e，共 N 屏（列出）

## 改了什么（组件级）
| 页面 | 改动 | 依据 |

## 证据
- 基线：build/ui-baseline/
- 改造后：build/ui-shots/
- 像素比对：build/restyle-report.md（style-check 退出码 0）
- 签名覆盖：5/5 类
- lint-ui：.ui-evidence/lint-ui-*.json（ERROR 0）
- 风格签名不足或某屏 IDENTICAL 时，如实写「未完成」，不要写「已优化」
```

## 假改造黑名单

出现任意一条，这次改造就不成立：

- 只改 `colorScheme` / 主题色
- 只加一个悬浮导航栏，其余页面原样
- 只把圆角从 12dp 改成 16dp
- 只把字号动 1–2sp
- 复用旧截图，或只截一屏
- 报告写「已按要求改造」，但拿不出 `style-check` 的 0 退出码

> 记住：用户能并排打开两个版本。你说改了多少，他一眼就能看出来。
