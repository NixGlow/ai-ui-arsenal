# 构图配方（经典 MD3 版）

> 这是给 MD3（非 Expressive）用的 6 步流程。
> 不要套 M3E 的 `Emphasized` / `Morph` / 弹簧配方——MD3 没有那些 API，硬套会编译不过。

## 填写区（先填，再写代码）

```
1. 焦点   ：这一屏第一眼必须看到的是 ______________
2. 轴     ：所有内容左缘对齐到 ______________________（默认 Md3.Spacing.screenH = 16.dp）
3. 分层   ：Hero = ______ ／ 主体 = ______ ／ 次要 = ______（三层，不许四层）
4. 密度   ：一屏 ______ 个区块（上限 3），其余移到 __________________
5. 节奏   ：区块间距 ______，组内间距 ______（只允许 sectionGap / itemGap）
6. 细节   ：一个色调层 ______ ／ 一个滚动联动 ______ ／ 一个状态过渡 ______
```

## 第 1 步：定焦点

**一屏只能有一个视觉主角。** 把页面缩到 200px、糊掉文字，还能指认出最重要的一块吗？

经典 MD3 的焦点载体（选一）：

| 载体 | 写法 |
|---|---|
| 一个主卡 | `Card` + `surfaceContainer` + `titleLarge`，占屏高 30–40% |
| 一个大标题 | `headlineMedium` + `bodyMedium` 副标题 |
| 一个数字 | `displaySmall` + `titleMedium` 单位 |
| 一个主操作 | 一个 `Button`，其他操作降级为 `TextButton` |

**反例**：三张一样大的统计卡并排 = 三个焦点 = 没有焦点。

## 第 2 步：定轴

全页只允许一条左对齐轴：`x = Md3.Spacing.screenH`。

- 卡片内文字：`screenH + cardPad`
- 列表项文字：`ListItem` 自带，不要手动加 padding
- 居中只允许：空状态、纯提示、单按钮对话框

## 第 3 步：定分层

MD3 没有 `Emphasized` 字重，层级靠**字阶 + 色调**，不靠自定义字号。

| 层 | 字阶 | 颜色 |
|---|---|---|
| Hero | `headlineMedium` / `titleLarge` | `onSurface` |
| 主体 | `bodyLarge` / `titleMedium` | `onSurface` |
| 次要 | `bodySmall` / `labelMedium` | `onSurfaceVariant` |

容器层级用 `surfaceContainerLowest / Low / Container / High / Highest`，
**不要用 `onSurface.copy(alpha = 0.6f)` 假装次要文字**——用 `onSurfaceVariant`。

一屏出现四个层级 = 层级失效，砍掉一个。

## 第 4 步：定密度

**一屏最多 3 个区块。** 能被一条 24.dp 空白切开的部分，算一块。

| 页面 | 典型 3 块 |
|---|---|
| 首页 | Hero + 一组列表 + 一个引导卡 |
| 详情 | 标题区 + 主内容 + 相关推荐 |
| 设置 | 常用组 + 高级组 + 关于 |
| 空状态 | 图标文案 + 主按钮（2 块，别硬凑） |

## 第 5 步：定节奏

只允许两档纵向间距：

- `Md3.Spacing.itemGap = 8.dp`：组内
- `Md3.Spacing.sectionGap = 24.dp`：组间

优先让容器统一给：

```kotlin
LazyColumn(verticalArrangement = Arrangement.spacedBy(Md3.Spacing.itemGap))
Column(verticalArrangement = Arrangement.spacedBy(Md3.Spacing.itemGap))
```

不要用 `padding(vertical = 12.dp)` 同时压上下留白——上下会叠加，你以为 12，实际 24。

## 第 6 步：定细节（至少三件）

经典 MD3 的“高级感”来自克制，不来自堆效果：

### a. 一个色调层

```kotlin
Card(
    colors = CardDefaults.cardColors(
        containerColor = MaterialTheme.colorScheme.surfaceContainer
    )
) { /* ... */ }
```

不要用 `Modifier.shadow()` 做常规层级。阴影只给真正的浮层（FAB、Dialog）。

### b. 一个滚动联动

长页面用 `TopAppBarDefaults.pinnedScrollBehavior()` 或 `exitUntilCollapsedScrollBehavior()`，
并把它接到 `Scaffold` / `LazyColumn` 的 `nestedScroll`。

### c. 一个状态过渡

列表增删用 `Modifier.animateItem()`；内容切换用 `Crossfade` / `AnimatedContent`；
展开收起用 `animateContentSize()`。**不要给每个元素都加动画。**

### d. 一个形状节奏

MD3 只有 5 档 shape：`extraSmall` / `small` / `medium` / `large` / `extraLarge`。
卡片 `medium`、对话框 `extraLarge`、输入框 `extraSmall`、按钮默认。
一屏超过 3 种圆角 = 噪声；只有 1 种 = 没有性格。

## 三道验收

1. **缩略图**：缩到 200px 还能看出主内容吗？
2. **灰阶**：去色后层级还清晰吗？糊了说明靠颜色撑结构。
3. **对齐轴**：所有文字左缘在 16dp 倍数上吗？

挂两条以上，回到第 1 步重来，不要微调。

## 给 AI 的调用模板

```
按 md3-ui/references/composition-recipe.md 的 6 步走。
先把填写区 6 行答出来给我确认，不要直接写代码。
确认后照 md3-ui/references/golden-screen.kt 的骨架实现。
不要引入 Emphasized / Morph / MotionScheme。
```
