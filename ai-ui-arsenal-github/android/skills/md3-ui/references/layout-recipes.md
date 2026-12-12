# MD3 布局配方：从手机单列到平板 / 折叠屏

> 这份只管**布局**：断点、面板、网格、最大宽度、insets、折叠屏。
> 颜色/字阶/形状看 `theme-recipe.md`，构图看 `composition-recipe.md`。

## 1. 先按宽度选骨架

| 宽度 class | dp | 导航 | 面板 | 网格 |
|---|---|---|---|---|
| compact | < 600 | `NavigationBar` | 单栏 | 1 列 |
| medium | 600–839 | `NavigationRail` | 列表 + 详情双栏 | 2 列 |
| expanded | ≥ 840 | `NavigationRail` | 列表 + 详情 + 辅助三栏 | 2–3 列，正文最大 840dp |

判断用 `currentWindowAdaptiveInfo()`，不要用 `screenWidthDp` 硬算，也不要用 `LocalConfiguration.screenWidthDp`。

```kotlin
val adaptiveInfo = currentWindowAdaptiveInfo()
val windowSizeClass = adaptiveInfo.windowSizeClass
val isMedium = windowSizeClass.isWidthAtLeastBreakpoint(
    WindowSizeClass.WIDTH_DP_MEDIUM_LOWER_BOUND
)
val isExpanded = windowSizeClass.isWidthAtLeastBreakpoint(
    WindowSizeClass.WIDTH_DP_EXPANDED_LOWER_BOUND
)
```

依赖：`androidx.compose.material3.adaptive:adaptive` /
`adaptive-layout` / `adaptive-navigation`（版本与 material3 / BOM 对齐）。
`ListDetailPaneScaffold` / `SupportingPaneScaffold` 需要
`@OptIn(ExperimentalMaterial3AdaptiveApi::class)`。

## 2. 三种 canonical layout

### a. Feed：自适应网格

```kotlin
LazyVerticalGrid(
    columns = GridCells.Adaptive(minSize = 280.dp),
    contentPadding = PaddingValues(Md3.Spacing.screenH),
    horizontalArrangement = Arrangement.spacedBy(Md3.Spacing.itemGap),
    verticalArrangement = Arrangement.spacedBy(Md3.Spacing.itemGap),
) {
    item(span = { GridItemSpan(maxLineSpan) }) {
        HeroCard()
    }
    items(cards) { card ->
        FeedCard(card)
    }
}
```

- 手机 1 列、平板 2–3 列，不要写死 `columns = 2`。
- Hero 用 `GridItemSpan(maxLineSpan)` 跨满，不要塞进单列。
- `minSize` 用 280–320dp；小于 240dp 卡片里的标题会频繁折行。

### b. List-detail：列表 + 详情

```kotlin
@OptIn(ExperimentalMaterial3AdaptiveApi::class)
@Composable
fun ListDetailScreen() {
    val navigator = rememberListDetailPaneScaffoldNavigator<Long>()

    ListDetailPaneScaffold(
        directive = navigator.scaffoldDirective,
        value = navigator.scaffoldValue,
        listPane = {
            AnimatedPane {
                ItemList(
                    selectedId = navigator.currentDestination?.contentKey,
                    onSelect = { id ->
                        navigator.navigateTo(
                            ListDetailPaneScaffoldRole.Detail,
                            id
                        )
                    }
                )
            }
        },
        detailPane = {
            AnimatedPane {
                val id = navigator.currentDestination?.contentKey
                if (id == null) {
                    DetailPlaceholder()
                } else {
                    ItemDetail(id)
                }
            }
        }
    )

    BackHandler(enabled = navigator.canNavigateBack()) {
        navigator.navigateBack()
    }
}
```

- compact：只显示 list；点进详情后 detail 覆盖。
- medium/expanded：list 和 detail 并排。
- **不要在小屏硬做双栏**；宽度不够时两栏都难用。
- 返回键用 navigator 的 `canNavigateBack()`，不要自己维护 `selectedId == null`。
- 只想快速接 list-detail，可以用 `NavigableListDetailPaneScaffold`（它包装了 scaffold + navigator）；需要自定义 pane 时再用底层 `ListDetailPaneScaffold`。

### c. Supporting pane：主内容 + 辅助面板

```kotlin
@OptIn(ExperimentalMaterial3AdaptiveApi::class)
@Composable
fun SupportingPaneScreen() {
    val navigator = rememberSupportingPaneScaffoldNavigator()

    SupportingPaneScaffold(
        directive = navigator.scaffoldDirective,
        value = navigator.scaffoldValue,
        mainPane = {
            AnimatedPane { MainContent() }
        },
        supportingPane = {
            AnimatedPane { SupportingContent() }
        }
    )
}
```

- 主内容 ≥ 60% 宽；辅助面板用 `surfaceContainerLow`。
- 中间用 `VerticalDivider`，不要用阴影分隔。
- compact 下辅助面板改为底部弹层或独立页面，不要挤成两半。

## 3. 最大宽度：别让文字横跨平板

```kotlin
Box(
    modifier = Modifier.fillMaxSize(),
    contentAlignment = Alignment.TopCenter,
) {
    Column(
        modifier = Modifier
            .widthIn(max = 840.dp)
            .fillMaxWidth()
    ) {
        // 正文
    }
}
```

- 阅读型正文：最大 680–840dp。
- 表单：最大 640dp。
- 设置页：最大 720dp。
- 列表：可以不限宽，但列表项内部文字仍要限制行宽。
- 不要用 `fillMaxWidth()` 让一行文字横跨 1200dp。

## 4. Insets 与 IME

```kotlin
Scaffold(
    contentWindowInsets = WindowInsets.safeDrawing,
) { padding ->
    Column(
        modifier = Modifier
            .padding(padding)
            .imePadding()
    ) {
        // 表单
    }
}
```

- `safeDrawing` 只在最外层用；内层再叠 `.systemBarsPadding()` = 双倍留白。
- 表单页必须 `imePadding()`，否则键盘遮住输入框。
- 可滚动内容吃 `padding.calculateTopPadding()` / `calculateBottomPadding()`。
- 底部导航页面：`contentPadding.bottom = padding.calculateBottomPadding() + sectionGap`。
- 透明状态栏下，图片可以画到状态栏后面，但文字必须避开。

## 5. 折叠屏 / 多窗口

- 不要把关键内容放在铰链上；用 `WindowInfoTracker` + `FoldingFeature` 判断，或直接用 adaptive scaffold。
- 分屏 / 自由窗口下，宽度可能落在任何 class；布局必须能连续降级，不能只写三档。
- 横屏单独看一眼：手机横屏常常是 compact 高度 + expanded 宽度，底部导航会挤。
- 折叠态/展开态切换时，`rememberSaveable` 保住选中项；不要因为重组丢详情。

## 6. 常见屏幕配方

| 屏幕 | compact | medium / expanded |
|---|---|---|
| 设置 | 单列 `ListItem` 分组 | 左导航 + 右内容，内容最大 720dp |
| 表单 | 单列，`imePadding()` | 两列字段或单列最大 640dp |
| 仪表盘 | 1 列，Hero 卡 + 指标 | 2–3 列网格，Hero 跨满 |
| 列表 | 单列 | 双栏 list-detail，或 2 列网格 |
| 空状态 | 图标 + 标题 + 说明 + 一个主操作 | 同样内容，最大 480dp，居中 |

## 7. 布局反模式

| ❌ | ✅ |
|---|---|
| 手机上也写 `columns = 2` | `GridCells.Adaptive(minSize = 280.dp)` |
| 平板上正文 `fillMaxWidth()` | `widthIn(max = 840.dp)` |
| 平板底部放 `NavigationBar` | `NavigationRail` |
| 小屏硬做 list-detail 双栏 | compact 单栏 push |
| 用 `screenWidthDp` 判断断点 | `currentWindowAdaptiveInfo()` |
| 折叠屏内容跨铰链 | 避开铰链 / 用 adaptive scaffold |
| 表单没有 `imePadding()` | 加 `imePadding()` |
| 根布局 + 内层都加 `systemBarsPadding()` | 只在最外层用 `safeDrawing` |
| 固定高度卡片装可变文字 | `heightIn(min = ...)` + 内容自适应 |
| 横屏不测 | 横屏、分屏、折叠态各跑一次 |

## 8. 布局验收

1. compact / medium / expanded 各截一张图。
2. 竖屏 + 横屏各看一遍。
3. 1.3× / 2.0× 字体下，标题、按钮、列表项不截断。
4. 分屏 / 自由窗口拖到 500dp、700dp、900dp 各看一次。
5. 折叠屏展开/折叠，选中项不丢。
6. 表单弹键盘，输入框不被遮。
7. 底部内容不被导航栏/手势条遮。
8. 正文行宽不超过 840dp。
9. TalkBack 焦点顺序跟视觉顺序一致。
10. 没有内容钻到状态栏/导航栏下面。
