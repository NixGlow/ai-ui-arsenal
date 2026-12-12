# 经典 MD3 主题配方

> 给 material3 1.2–1.4 的项目用。M3E（1.5+、`MotionScheme`）不要读这份，去 `m3e-ui`。

## 1. 主题入口

```kotlin
@Composable
fun AppTheme(
    darkTheme: Boolean = isSystemInDarkTheme(),
    dynamicColor: Boolean = true,
    content: @Composable () -> Unit,
) {
    val context = LocalContext.current
    val colorScheme = when {
        dynamicColor && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S -> {
            if (darkTheme) dynamicDarkColorScheme(context)
            else dynamicLightColorScheme(context)
        }
        darkTheme -> darkColorScheme()
        else -> lightColorScheme()
    }

    MaterialTheme(
        colorScheme = colorScheme,
        typography = Typography(),
        shapes = Shapes(),
        content = content,
    )
}
```

- **不要**写 `expressiveLightColorScheme()` / `expressiveDarkColorScheme()`——这是 M3E 的 API，MD3 项目里不存在。
- **不要**写 `MaterialExpressiveTheme`——不存在。
- 动态取色只在 Android 12+ 生效；低版本自动回落到 `light/darkColorScheme()`。

## 2. 动态取色 vs 品牌色板

| 情况 | 建议 |
|---|---|
| 工具类、系统级、想让用户“属于自己” | 开 `dynamicColor = true` |
| 品牌色必须准确（金融、电商、强品牌） | `dynamicColor = false`，用 `light/darkColorScheme(primary = ...)` |
| 两者都想要 | 动态取色只用于表面，品牌色用于主操作——但对比度要重新验 |

> 动态取色会**接管** `primary` / `secondary` / `surface`。
> 如果你在 `DESIGN.md` 里指定了品牌主色，又开了动态取色，两者会打架。

## 3. 颜色角色

MD3 的层级不靠阴影，靠 `surfaceContainer*`：

| 角色 | 用在哪 |
|---|---|
| `surface` | 页面底 |
| `surfaceContainerLowest` | 最底层容器 |
| `surfaceContainerLow` | 次级分组 |
| `surfaceContainer` | 卡片、列表容器 |
| `surfaceContainerHigh` | 浮起的分组 |
| `surfaceContainerHighest` | 最高层容器（少用） |
| `onSurface` | 主文字 |
| `onSurfaceVariant` | 次要文字、图标 |
| `outline` / `outlineVariant` | 边框、分割线 |
| `primary` | 主操作、选中态 |
| `error` | 错误；success/warning 需自己派生 |

细节见 `color-roles.md`。

## 4. 字阶

MD3 默认 15 个 slot：

```
displayLarge / Medium / Small
headlineLarge / Medium / Small
titleLarge / Medium / Small
bodyLarge / Medium / Small
labelLarge / Medium / Small
```

规则：

- 一屏最多 3 层字阶（Hero / 主体 / 次要）。
- 正文用 `bodyMedium` / `bodyLarge`，不要用 `titleLarge`。
- 不写 `fontSize = 18.sp`；需要微调时改 `Typography` 的 slot，不在调用点改。
- 只有 M3E 才有 `*Emphasized`；MD3 项目里出现就是混搭。

## 5. 形状

MD3 只有 5 档：

| slot | 典型用途 |
|---|---|
| `extraSmall` | 输入框、小标签 |
| `small` | 小卡片、Chip |
| `medium` | 常规卡片 |
| `large` | 大容器、底部弹层 |
| `extraLarge` | 对话框、全屏 Sheet |

一屏超过 3 种圆角 = 噪声。不要在每个调用点写 `RoundedCornerShape(12.dp)`。

## 6. 动效

MD3 没有 `MotionScheme`，用时长 + 缓动：

| 场景 | 时长 | 曲线 |
|---|---|---|
| 小元素出现/消失 | 150ms | `LinearOutSlowInEasing` |
| 常规进入 | 250–300ms | `FastOutSlowInEasing` |
| 大范围转场 | 300–400ms | `FastOutSlowInEasing` |
| 列表增删 | 默认 `animateItem()` | 不要手写 |

```kotlin
AnimatedVisibility(
    visible = visible,
    enter = fadeIn(tween(250, easing = FastOutSlowInEasing)),
    exit = fadeOut(tween(150, easing = LinearOutSlowInEasing)),
) { /* ... */ }
```

- 只给真正会变的容器加动画。
- 尊重系统“移除动画”（animator duration scale = 0）。
- 不要为了“高级感”给每个元素加 `animateContentSize()`。

## 7. 组件可用性（按版本确认）

MD3 的组件在不同 material3 版本里可用性不同。用之前先在 IDE 里确认项目锁定的版本有没有：

| 组件 | 备注 |
|---|---|
| `SearchBar` / `DockedSearchBar` | 1.2+，部分版本需 `@OptIn(ExperimentalMaterial3Api::class)` |
| `DatePicker` / `TimePicker` | 1.2+，实验性 API 标注随版本变化 |
| `Tooltip` | 1.2+ |
| `PullToRefresh` | 1.3+ |
| `Carousel` | 1.4+，实验性 |
| `LoadingIndicator` | 1.4+，实验性 |

**不要凭记忆写 API。** 先看 `gradle/libs.versions.toml` 里的 material3 版本，再决定用不用。

## 8. Edge-to-edge 与 insets

```kotlin
// Activity
enableEdgeToEdge()
```

```kotlin
Scaffold(
    contentWindowInsets = WindowInsets.safeDrawing,
) { padding ->
    LazyColumn(
        contentPadding = PaddingValues(
            top = padding.calculateTopPadding(),
            bottom = padding.calculateBottomPadding(),
        )
    ) { /* ... */ }
}
```

- 不要再给根布局叠 `.systemBarsPadding()`。
- 可滚动内容必须吃 `Scaffold` 的 padding。
- 底部导航、输入框页面要单独检查 IME insets。

## 9. 主题自检

1. 深色 / 浅色 / 动态取色各看一遍。
2. 1.3× / 2.0× 字体不截断。
3. 所有颜色来自 `colorScheme`？
4. 所有字号来自 `typography`？
5. 所有圆角来自 `shapes`？
6. 页面里没有 `Emphasized` / `Morph` / `MotionScheme`？
7. 底部内容没有被导航栏遮住？
8. `lint-ui.sh --style md3` ERROR = 0？
