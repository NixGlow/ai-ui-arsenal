# 可自动判定的反模式（跑脚本就有结论）

> **这一份是按需读的。**
> 下面每一条 `lint-ui.sh` 或 `ui-gate.sh` 都会直接报出来——
> **跑脚本比读文档快也更准**，所以正常流程不需要读这个文件。
> 只有在"脚本报了但不知道为什么"或"想改判定阈值"时才来查。
>
> 想知道**脚本判不了**的那些（构图、空状态、底座墙、iOS 味顶栏……），
> 看 `anti-slop.md`。

---

## 1. `lint-ui.sh` —— 代码层（写完就扫）

| 规则 ID | 判定什么 | 级别 |
|---|---|---|
| `API` | 用了不存在的 `MaterialExpressiveTheme` | ERROR |
| `MOTION` | 手写 `tween(...)` | ERROR |
| `MORPH` | `Morph` 用法 / `graphics-shapes` 依赖缺失 | ERROR |
| `STYLE` | 声明为 M3E 却没用任何 Expressive 组件 | ERROR |
| `TYPE` | `Typography` 槽位用法不对 | ERROR |
| `DP` | dp 字面量（应走 Token） | WARN |
| `SP` | sp 字面量（应走 Theme 字阶） | WARN |
| `COLOR` | `Color(0x...)` 硬编码颜色 | WARN |
| `SHAPE` | `RoundedCornerShape(数字.dp)` 写死圆角 | WARN |
| `ELEV` | `Modifier.shadow(`（应改用 tonalElevation） | WARN |
| `DIVIDER` | `HorizontalDivider` 过多（一屏 >3 条） | WARN |
| `SPACER` | `Spacer(Modifier.height/width)` 撑布局 | WARN |
| `CENTER` | `Column` 整体居中（主体应左对齐到 `screenH`） | WARN |
| `GRADIENT` | 渐变——工具类界面用渐变 = 廉价感 | WARN |
| `BLUR` | 模糊 / 毛玻璃——性能差、边缘发脏 | WARN |

> **Token 层豁免**：`ui/designsystem/` 下的文件不参与 `DP`/`SP`/`COLOR`/`SHAPE`/
> `GRADIENT`/`BLUR` 判定——那个目录存在的意义就是定义这些字面量。

---

## 2. `ui-gate.sh` —— 渲染层（跑完截图才扫）

| 指标 | 阈值 | 不合格长什么样 |
|---|---|---|
| 内容面积 | ≥ 0.8% | 空屏 / 渲染失败 |
| 文字像素 | 多块时 > 0 | 线框 / 占位图 |
| 焦点比 | 仅提示（按屏型） | 偏弱或一块独大 —— 以缩略图三问为准 |
| 孤立间隙档数 | ≤ 1 | 有只用一次的间距 |
| 左缘轴线档数 | ≤ 2 | 内容在漂 |
| 间隙离群比 | ≤ 3.0 | 中间空一个大洞 |
| 色相族数 | ≤ 3 | 彩虹页 |
| 文字对比度 | ≥ 4.5:1 | 正文读不清 |
| 画面彩色占比 | ≤ 15% | 中性阶被打散，不是"中性打底 + 强调点缀" |
| 强调色面积 | ≤ 10% | 强调色铺开，廉价 |
| 底部留白 | 三条件同时满足才算病灶 | 重心浮空 |

> **底部留白为什么要三个条件**：底部留白大有两种成因——
> 短滚动列表（内容本来就填不满屏，正常）与重心浮空（内容被硬挪到中段，病灶）。
> 只看底部留白会把前者也判失败，逼人每次用 `--skip-gate` 逃生，门禁就白设了。
> 所以只有**底部空 > 50% 且 内容高度 < 35% 屏高 且 顶部也空 > 8%** 三条同时成立才算病灶。

> **彩色占比 / 强调色面积默认只警告不阻塞**（v3.2 起）。
> 它们会改变所有存量项目的判定结果，直接阻塞会让老项目一夜之间交付不了。
> 想立刻收严：`./ui-gate.sh --strict-color`。

---

## 3. 「重心浮空」长什么样（`fillParentMaxHeight` 陷阱）

```kotlin
// ❌ 在 LazyColumn 里用这个来"把空状态往下推"
Box(Modifier.fillParentMaxHeight(0.72f)) { EmptyState() }
```

`fillParentMaxHeight` 在 `LazyColumn` 里的语义是「占掉列表可视区的 72%」，
于是空状态被**顶到屏幕中段**，下面留一大片空白。

这不是「空状态居中」，是「空状态往下挪了 72% 屏高」。
页面的重心因此浮在上面，用户第一眼看到的是标题而不是内容。

> **改法**：
> ```kotlin
> Box(Modifier.fillMaxWidth().heightIn(min = 320.dp), contentAlignment = Alignment.Center) {
>     EmptyState()
> }
> ```
> 剩下的交给滚动。测法：`ui-gate.sh` 看 `内容重心`，应该在 38%~62%。

---

## 4. 「声明 M3E 却没用 Expressive」

如果项目接了 `MotionScheme`（Expressive 动效），界面骨架却还是纯 MD3，
那只是「换了动效」。`lint-ui.sh` 会报：

```
WARN [STYLE] 声明为 M3E，但没有用任何 Expressive 组件——可能只是换了主题名
```

**这正是"说是 M3E，看着不像"的直接原因。**

> **改法**：至少用上一处真正属于 M3E 的表达：
> - 多选操作栏 → `HorizontalFloatingToolbar`
> - 传输进度 → `WavyLinearProgressIndicator`
> - 视图切换 → `SplitButton`
> - 底部导航 → `ShortNavigationBar`
> - 加载态 → `ContainedLoadingIndicator`
> - 状态形变 → `MaterialShapes` + `Morph`

---

## 5. 「间距失控」怎么量

```kotlin
// ❌ 16 / 16 / 12 / 16 / 8 / 16 —— 节奏是乱的
```

规则：
- **同一组内** 用 8.dp（`itemGap`）
- **组与组之间** 用 24.dp（`sectionGap`）
- **整个内容区** 首尾用 32.dp

只有三档。出现第四档间距就是错的。
`lint-ui.sh` 报 `DP`，`ui-gate.sh` 报「孤立间隙档数」。

---

## 6. 「Divider 分隔一切」

M3E 的列表靠**背景色调分层 + 圆角分段**，不靠横线。
一屏出现 3 条以上 `HorizontalDivider`，说明结构没做出来。

---

## 7. 「圆角随手写」

```kotlin
// ❌ 12.dp / 16.dp / 20.dp 混着来
```

只允许 `MaterialTheme.shapes.small/medium/large/extraLarge`。
工具类的实测刻度见 `designsystem/personality-api.md`。

---

## 8. 「颜色直接抄十六进制」

```kotlin
// ❌
Text("警告", color = Color(0xFFE53935))
```

```kotlin
// ✅
Text("警告", color = MaterialTheme.colorScheme.error)
```

需要"语义色"（成功/警告/信息）时，用 `semanticColors()` 派生，
而不是散落十六进制。
