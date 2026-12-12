# M3 → Miuix 映射与接入

> Miuix 是 Compose Multiplatform 的 HyperOS/MIUI 风格组件库，**不是 Material 3 的换皮**。
> 本文件只解决“原来写 M3 的代码，换成 Miuix 该怎么写”。

## 1. 依赖

### Android（纯 Compose）

```kotlin
dependencies {
    implementation("top.yukonga.miuix.kmp:miuix-ui-android:<version>")
    // 可选
    implementation("top.yukonga.miuix.kmp:miuix-icons-android:<version>")
    implementation("top.yukonga.miuix.kmp:miuix-preference-android:<version>")
    implementation("top.yukonga.miuix.kmp:miuix-squircle-android:<version>")
    implementation("top.yukonga.miuix.kmp:miuix-blur-android:<version>") // minSdk 33
}
```

### Compose Multiplatform

```kotlin
commonMain.dependencies {
    implementation("top.yukonga.miuix.kmp:miuix-ui:<version>")
    implementation("top.yukonga.miuix.kmp:miuix-icons:<version>")
    // 其他模块按需
}
```

- **锁精确版本**，不要用 `+`。Miuix 官方标注为 experimental，API 可能在小版本变更。
- 先确认 Miuix 版本与项目的 Kotlin / Compose Multiplatform 版本匹配；不匹配时先升/降 Miuix，不要改业务代码硬凑。
- `miuix-blur` 在 Android 上要求 minSdk 33；低端机先测帧率。

## 2. 主题

```kotlin
@Composable
fun AppTheme(content: @Composable () -> Unit) {
    val controller = remember { ThemeController(ColorSchemeMode.System) }
    MiuixTheme(controller = controller, content = content)
}
```

| 需求 | 写法 |
|---|---|
| 跟随系统深浅色 | `ThemeController(ColorSchemeMode.System)` |
| 强制浅 / 深 | `ColorSchemeMode.Light` / `Dark` |
| 动态取色（壁纸） | `ColorSchemeMode.MonetSystem`（或 `MonetLight` / `MonetDark`） |
| 动态取色 + 品牌种子 | `ThemeController(ColorSchemeMode.MonetSystem, keyColor = Color(0xFF3482FF))` |
| 调色板风格 | `paletteStyle = ThemePaletteStyle.Vibrant` 等 |
| 色彩规范 | `colorSpec = ThemeColorSpec.Spec2025`（仅部分风格支持） |
| 强制深色 | `isDark = true` |
| 完全自定义色板 | `ThemeController(..., lightColors = ..., darkColors = ...)` |

> `Monet*` 会接管配色。要用品牌色板 / `DESIGN.md` 的色板，就别开 `Monet*`。

## 3. 组件映射

| 原 M3 写法 | Miuix 写法 | 注意 |
|---|---|---|
| `MaterialTheme { }` | `MiuixTheme(controller = ...) { }` | 只能有一个主题根 |
| `Scaffold` | `top.yukonga.miuix.kmp.basic.Scaffold` | 同时是 popup host |
| `TopAppBar` | `SmallTopAppBar` / `TopAppBar` | 大标题用 `TopAppBar(largeTitle=...)` |
| `NavigationBar` | `NavigationBar` + `NavigationBarItem` | 2–5 项 |
| `NavigationRail` | `NavigationRail` | 大屏 |
| `Card` | `Card` | 默认 `insideMargin = 0.dp`，内容自己给 padding |
| `ListItem` | `BasicComponent` | `title` / `summary` / `startAction` / `endActions` |
| `Button` | `Button` | 主按钮用 `ButtonDefaults.buttonColorsPrimary()` |
| `TextButton` | `TextButton` | — |
| `OutlinedButton` | `Button` / `TextButton` | Miuix 没有同名 outlined |
| `TextField` | `TextField` | `label` 会上浮 |
| `SearchBar` | `SearchBar` | — |
| `Switch` | `Switch` | — |
| `Checkbox` / `RadioButton` | 同名 | — |
| `Slider` | `Slider` | — |
| `FilterChip` | `TabRow` | Miuix 没有 chip；筛选用 Tab |
| `AlertDialog` | `OverlayDialog` | **必须在 Miuix Scaffold 内** |
| `ModalBottomSheet` | `OverlayBottomSheet` | **必须在 Miuix Scaffold 内** |
| `Snackbar` | `Snackbar` + `SnackbarHost` | — |
| `FloatingActionButton` | `FloatingActionButton` | — |
| `Text` | `top.yukonga.miuix.kmp.basic.Text` | 注意和 Material 的 `Text` 重名 |
| `Icon` | `top.yukonga.miuix.kmp.basic.Icon` | 扩展图标要 `miuix-icons` |
| `Divider` | `Divider` | — |

## 4. Token 映射

| M3 | Miuix |
|---|---|
| `MaterialTheme.colorScheme.primary` | `MiuixTheme.colorScheme.primary` |
| `MaterialTheme.colorScheme.surface` | `MiuixTheme.colorScheme.surface` |
| `MaterialTheme.colorScheme.surfaceContainer` | `MiuixTheme.colorScheme.surfaceContainer` |
| `MaterialTheme.colorScheme.onSurfaceVariant` | `MiuixTheme.colorScheme.onSurfaceContainerVariant` |
| `MaterialTheme.typography.headlineLarge` | `MiuixTheme.textStyles.headline1` |
| `MaterialTheme.typography.titleMedium` | `MiuixTheme.textStyles.title2` |
| `MaterialTheme.typography.bodyMedium` | `MiuixTheme.textStyles.body2` |
| `MaterialTheme.typography.labelLarge` | `MiuixTheme.textStyles.button` |
| `MaterialTheme.shapes.medium` | `CardDefaults.CornerRadius` / `ButtonDefaults.CornerRadius` |
| `M3E.Spacing.screenH` / `Md3.Spacing.screenH` | `MiuixTokens.Spacing.screenH`（项目自带） |

`references/MiuixTokens.kt` 是一份可直接拷到 `ui/designsystem/` 的间距/圆角/图标尺寸骨架。

## 5. 迁移步骤

1. 先加依赖，**不要删 M3 依赖**；保留回滚能力。
2. 新建 `MiuixTheme` 根，包住一个试点屏；不要一上来换整个 App。
3. 试点屏只换 imports 和组件，不换业务状态。
4. 跑 `lint-ui.sh --style miuix`，确认没有 `material3` 残留。
5. 渲染、看图、`ui-gate`、真机手势 / TalkBack / 深色 / 大字号。
6. 试点通过后，再逐屏迁移；每迁一屏删掉该屏的 M3 imports。
7. 全部迁完再移除 M3 依赖。

## 6. 高频坑

| 坑 | 后果 | 修法 |
|---|---|---|
| `OverlayDialog` / `OverlayBottomSheet` 放在 `Scaffold` 外 | 弹层不显示，且不报编译错 | 移进 `Scaffold` 的 content |
| 用 `MiuixIcons.Settings` 但没加 `miuix-icons` | 扩展图标编译不过 | 加 `miuix-icons`，或只用基础图标 |
| 同时 import Material 的 `Text` 和 Miuix 的 `Text` | 解析到错误组件，样式全乱 | 显式 import Miuix 的 `Text`，不要用通配符 |
| `MiuixTheme` 里又套 `MaterialTheme` | 两层主题，弹层/颜色都不对 | 只保留一个主题根 |
| 开 `Monet*` 又想用 `DESIGN.md` 的品牌色 | 壁纸色覆盖品牌色 | 关 `Monet*`，用 `lightColors/darkColors` 或 `keyColor` |
| `Card` 内容贴边 | Miuix `Card` 默认 `insideMargin = 0.dp` | 传 `insideMargin = PaddingValues(16.dp)` |
| `BasicComponent` 没传 `onClick` | 看起来可点，实际不可点 | 可点行必须传 `onClick` |
| `miuix-blur` 在 minSdk < 33 的机器上 | 模糊不生效或崩溃 | 升 minSdk，或做降级 |
| 抄了旧版 API | 编译不过 | 以项目锁定版本的 Dokka / 源码为准 |

## 7. 试点验收

一屏：列表 + 详情 + 底部弹层 + 对话框 + 输入框 + 底部导航。

- 编译通过；`lint-ui.sh --style miuix` ERROR = 0。
- 浅色 / 深色 / `MonetSystem` 各看一遍。
- 1.3× / 2.0× 字体不截断。
- TalkBack 主路径可走。
- 返回手势、旋转、深链各一次。
- 列表 60fps；blur 在低端机单独测。
- `ui-gate.sh` 退出码 0，并实际 Read 过渲染图。
