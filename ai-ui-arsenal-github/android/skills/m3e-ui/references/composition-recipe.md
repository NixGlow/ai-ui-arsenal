# 构图配方：把"好看"拆成 6 个可执行步骤

> "让 UI 好看一点"这句话对模型是无效指令。它没有审美函数。
> 但这 6 步是可执行的，按顺序走，产出的下限会被抬到"像样"。
>
> **每次写新页面前，先在本文件对应的空位里填完 6 行答案，再去写代码。**
> 填不出来说明需求还没想清楚，此时写出来的必然是模板货。

---

## 填写区（先填，再写代码）

```
1. 焦点   ：用户打开这一屏，第一眼必须看到的那一样东西是 ______________
2. 轴     ：全页所有内容左缘对齐到 ______________________（默认 screenH = 16.dp）
3. 分层   ：Hero 区 = ______ ／ 主体 = ______ ／ 次要 = ______（三层，不许四层）
4. 密度   ：一屏放 ______ 个区块（上限 3），其余移到 __________________
5. 节奏   ：区块间距 ______，组内间距 ______（只允许 sectionGap / itemGap 两档）
6. 细节   ：一个形变 ______ ／ 一个色调层 ______ ／ 一个滚动联动 ______
```

---

## 第 1 步：定焦点

**一个屏幕只能有一个视觉主角。**

判定方法：把页面缩略到 200px 宽、模糊掉文字，还能不能指认出"这块最重要"。指不出 = 没有焦点。

常见焦点载体（选一）：

| 载体 | 手法 |
|---|---|
| 一个数字 | `displayLargeEmphasized` + 单位用 `titleMediumEmphasized` 基线对齐 |
| 一张主图/主卡 | 占屏高 30–40%，`large` 圆角，`surfaceContainerHigh` 底色 |
| 一个大标题 | `headlineLargeEmphasized` + 下方 `bodyMedium` 副标题 |
| 一个主操作 | FAB 或 `SplitButton`，其他操作降级 |

**反例**：三个统计卡片一样大并排 = 三个焦点 = 没有焦点。
改法：拉出一个做 Hero（占 2/3 宽或整行），另两个缩小成一行 inline 指标。

---

## 第 2 步：定轴

全页只允许一条左对齐轴：`x = screenH`。

测试方法：从屏幕左边缘往下拉一条线，所有文字的**左缘**都要落在 `16dp` 的整数倍上。

- 卡片内的文字：对齐到卡片 padding 后的位置，`16 + 16 = 32`
- 列表项文字：`ListItem` 自带，不要手动加 padding 破坏
- 不要出现"这一个居中、那一个左对齐"

**居中只允许三种情况**：空状态、纯提示文案、单按钮对话框。其他一律左对齐。

---

## 第 3 步：定分层

页面必须有三层信息密度，且**层与层之间差异要明显**（不能靠 2sp 的字号差区分）。

```
层 1  Hero     ：字号 display* / headline*，颜色 onSurface，留白 hero(48)
层 2  主体     ：字号 titleMedium / bodyLarge，颜色 onSurface
层 3  次要     ：字号 bodySmall / labelMedium，颜色 onSurfaceVariant
```

**层与层之间优先用 `Emphasized` 拉开，不靠放大字号。**
Expressive 的字阶比 MD3 紧凑（display 32.sp），层级靠**字重**（ExtraBold / Black），
字号一动就散。

| 层 | 槽位 |
|---|---|
| Hero 数字 | `displayLargeEmphasized` |
| Hero 单位 | `titleMediumEmphasized` |
| 屏幕标题 | `headlineLargeEmphasized` |
| 区块标题 | `titleLargeEmphasized` |
| 列表项标题 | `titleMediumEmphasized` |
| 正文 | `bodyMedium` |
| 辅助 | `bodySmall` / `labelSmall` |

关键：**第 3 层必须降饱和**（`onSurfaceVariant`），不要用 `onSurface` 加小字号——
那样看起来是"没排好"，而不是"故意弱化"。

一屏出现四个层级 = 层级失效，砍掉一个。

---

## 第 4 步：定密度

**一屏最多 3 个区块。** 超过就把次要的移走。

区块计数方法：视觉上能被一条 24.dp 空白切开的部分，算一块。

| 页面类型 | 典型 3 块 |
|---|---|
| 首页 | Hero 指标 + 一组列表 + 一个引导卡 |
| 详情 | 标题区 + 主内容 + 相关推荐 |
| 设置 | 常用设置组 + 高级设置组 + 关于 |
| 空状态 | 图标文案 + 主按钮（只有 2 块，别硬凑） |

密度过高是"AI 味"最重的症状。宁少勿多——留白是设计的一部分，不是浪费。

---

## 第 5 步：定节奏

只允许两档纵向间距：

- `itemGap = 8.dp`：同一组内（标题与副标题、图标与文字、列表项之间）
- `sectionGap = 24.dp`：组与组之间

实现方式优先级：

```kotlin
// 1 最优：容器统一给
LazyColumn(verticalArrangement = Arrangement.spacedBy(M3E.Spacing.itemGap))

// 2 次优：组内 Column 给
Column(verticalArrangement = Arrangement.spacedBy(M3E.Spacing.itemGap))

// 3 最后：显式 Spacer（只用于段落内的固定间隔，且只能用 itemGap/sectionGap 两档）
Spacer(Modifier.height(M3E.Spacing.itemGap))
```

**禁止**：`padding(vertical = 12.dp)` 这种在元素上同时压上下留白的写法——
上下留白会叠加，实际间距变成 24，但你以为是 12。间距必须由容器统一管理。

---

## 第 6 步：定细节（至少三件，缺一就显得"平"）

M3E 的"高级感"全部来自这三件事，不是来自配色：

### a. 一个形变（shape morph）

用于状态切换：chip 选中、按钮按下、加载中、收藏。

```kotlin
// 用 MaterialShapes + Morph，而不是换一个 RoundedCornerShape
val morph = remember { Morph(MaterialShapes.Pill, MaterialShapes.Cookie9Sided) }
val shape = remember(morph, progress) { MorphShape(morph, progress) }
```

**形变要配齐四件套**，少一件都只是"能用"：

| 件 | 做法 |
|---|---|
| 形变 | `Morph(A, B)` + `MorphShape` 包装（`Morph` 不能直接当 Shape） |
| 缩放 | `graphicsLayer { scaleX = 1f - 0.2f * press }` |
| 旋转 | `graphicsLayer { rotationZ = 180f * press }` |
| 触感 | `haptics.performHapticFeedback(HapticFeedbackType.Confirm)` |

并且**必须 `indication = null`**——形变本身就是反馈，不要再叠涟漪。

### b. 一个色调层（tonal elevation）

用 `Surface(tonalElevation = 1.dp)` 而不是 `Modifier.shadow`。
不同层级的容器用 `surfaceContainerLowest / Low / Container / High / Highest` 区分，
不是用透明度或灰色硬堆。

### c. 一个滚动联动

页面顶部元素随滚动变化（`exitUntilCollapsedScrollBehavior`、背景渐显、
标题字号收缩）。**没有滚动联动的长页面，看起来就是静态的 PPT。**

### d.（加分）一个形状分层

容器圆角**按容器类型分层**：卡片 24 / 对话框 28 / 输入框 16 / 按钮药丸。
一屏里超过 3 种圆角 = 噪声；但"只有 1 种"= 没有性格。
分层才对，全统一才是平庸。

---

## 最后：三道验收

写完立刻做，不要等用户说难看：

1. **缩略图测试** —— 缩到 200px，还能看出主内容吗
2. **灰阶测试** —— 去色后层级还清晰吗（糊了说明靠彩色撑结构）
3. **对齐轴测试** —— 所有文字左缘在 16dp 倍数上吗

挂两条以上，回到第 1 步重来，不要微调。

---

## 附：给 AI 的调用模板

```
按 references/composition-recipe.md 的 6 步流程走。
先把填写区那 6 行答出来给我确认，不要直接写代码。
确认后再照着 references/golden-screen.kt 的骨架实现。
```
