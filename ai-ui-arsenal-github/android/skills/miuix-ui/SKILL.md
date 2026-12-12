---
name: miuix-ui
description: 项目用 Miuix（Compose Multiplatform 的 HyperOS/MIUI 风格组件库）时加载。约束 MiuixTheme、Scaffold/popup host、组件选型、Token 映射与实验性 API 风险。与 m3e-ui / md3-ui 互斥，一个项目只能选一个风格层。
metadata:
  stack: Miuix（实验性，API 可能变更）/ Compose Multiplatform / Android minSdk 26+
---


## 读取预算（别超 ≈4k tokens）

| 要什么 | 读哪 | 大概多大 |
|---|---|---|
| Miuix 怎么写 | 本文 | 本文 |
| M3 → Miuix 组件/Token 映射、依赖、坑 | `references/miuix-mapping.md` | ~2k |
| 抄一屏 | `references/golden-screen.kt` | ~1.5k |
| 质量门禁 | `references/miuix-quality.md` | ~1.5k |
| 反模式 | `references/miuix-anti-slop.md` | ~1.5k |
| API 对照（防凭记忆写） | `references/api-map.md` | ~1k |
| 间距/圆角 token | `references/MiuixTokens.kt` | ~0.5k |
| 状态/无障碍/性能/平台 | `compose-ui` 的 `quality-gates.md` | ~2k，按需 |

> ⚠️ Miuix 是**实验性库**，API 可能在小版本里改名。
> 抄之前先确认项目锁定的版本能编译；不要凭本文的 API 名直接上线。

# Miuix UI 规范（试点层）

> 你（AI）默认会写 Material 3。Miuix 不是 M3 的换皮——
> 它有自己的主题入口、弹层宿主、组件命名和 HyperOS 视觉语言。
> **一旦选 Miuix，整个项目不要再出现 `androidx.compose.material3.*`。**

## 0. 与另外两层的关系

```
compose-ui      工程底线：Scaffold / insets / 列表 / 状态 / 性能 / 无障碍
   ├── m3e-ui   Material 3 Expressive
   ├── md3-ui   经典 Material 3
   └── miuix-ui 本文件：HyperOS/MIUI 风格，非 Material
```

- **三选一。** 同一项目里同时出现 Miuix 和 `MaterialTheme` = 两层主题、两套弹层宿主，修起来比重写贵。
- 本文件不重复 `compose-ui` 的工程底线（edge-to-edge、Lazy 列表、状态提升）。
- `MiuixTheme` 不是 `MaterialTheme` 的别名；`MiuixTheme.colorScheme` 的角色名也不同。
- 不要用 `AppTheme` / `Personality` / `M3ETokens` / `Md3Tokens`——这些是 M3 层的东西。

## 1. 先做三件事，再写第一行

1. 读项目根的 `DESIGN.md` 和 `reference/` 参考图；没有就先跑 `android-design-direction`。
2. 确认依赖和版本：
   - Android：`top.yukonga.miuix.kmp:miuix-ui-android:<version>`
   - Compose Multiplatform：`top.yukonga.miuix.kmp:miuix-ui:<version>`
   - 扩展图标：`miuix-icons`；模糊：`miuix-blur`（Android minSdk 33）；平滑圆角：`miuix-squircle`
   - **锁精确版本**，不要用 `+`。Miuix 的实验性 API 会变。
3. 确认主题入口：

```kotlin
@Composable
fun AppTheme(content: @Composable () -> Unit) {
    val controller = remember { ThemeController(ColorSchemeMode.System) }
    MiuixTheme(controller = controller, content = content)
}
```

- 模式：`System` / `Light` / `Dark` / `MonetSystem` / `MonetLight` / `MonetDark`。
- `Monet*` 是动态取色；`keyColor` 是种子色，`paletteStyle` / `colorSpec` 控制生成风格。
- 想让人格色板生效就别用 `Monet*`；动态取色会接管配色。

## 2. 骨架：Miuix Scaffold 是弹层宿主

```kotlin
Scaffold(
    topBar = { SmallTopAppBar(title = "Title") },
    bottomBar = { NavigationBar { /* NavigationBarItem */ } },
) { padding ->
    LazyColumn(
        contentPadding = PaddingValues(
            start = MiuixTokens.Spacing.screenH,
            end = MiuixTokens.Spacing.screenH,
            top = padding.calculateTopPadding() + MiuixTokens.Spacing.itemGap,
            bottom = padding.calculateBottomPadding() + MiuixTokens.Spacing.sectionGap,
        ),
        verticalArrangement = Arrangement.spacedBy(MiuixTokens.Spacing.itemGap),
    ) { /* items */ }
}
```

- **`OverlayDialog` / `OverlayBottomSheet` / `OverlayListPopup` 必须放在 Miuix `Scaffold` 的内容里。**
  它们依赖 Scaffold 的 `MiuixPopupHost`；放到 Scaffold 外 = 弹层不显示，而且不报编译错。
- `Scaffold` 的 `contentWindowInsets` 默认已含 systemBars + displayCutout；不要再叠一层 `.systemBarsPadding()`。
- 可滚动内容必须吃 `padding.calculateTopPadding()` / `calculateBottomPadding()`。
- 大标题用 `TopAppBar(largeTitle = ...)` + `MiuixScrollBehavior()`；`SmallTopAppBar` 只用于二级页。

## 3. 组件选型（按场景查）

| 场景 | 用 | 不要 |
|---|---|---|
| 页面顶栏 | `SmallTopAppBar` / `TopAppBar` | 自绘 Row |
| 底部 2–5 个主导航 | `NavigationBar` + `NavigationBarItem` | 自绘 Row |
| 悬浮底栏 | `FloatingNavigationBar` | 自绘浮层 |
| 侧边导航（大屏） | `NavigationRail` | 横排 Tab |
| 卡片 | `Card` | Box + background |
| 设置项 / 列表行 | `BasicComponent` | Row + Divider |
| 主操作 | `Button(colors = ButtonDefaults.buttonColorsPrimary())` | 一排同权重按钮 |
| 次级操作 | `Button` / `TextButton` | 给主按钮调淡色 |
| 输入 | `TextField` / `SearchBar` | 自绘 BasicTextField |
| 开关 | `Switch` | Checkbox 冒充 |
| 多选 / 单选 | `Checkbox` / `RadioButton` | 一排 Switch |
| 弹窗 | `OverlayDialog` | 自绘 Dialog |
| 底部弹层 | `OverlayBottomSheet` | 自绘 ModalBottomSheet |
| 加载 | `ProgressIndicator` / 骨架屏 | 居中转圈撑满全屏 |
| 空状态 | 图标 + `headline1` + `body2` + 一个主按钮 | 一行灰字 |
| 分段筛选 | `TabRow` | 带边框的 Button |

**先问“Miuix 有没有现成组件”，有就用。** 自己拼 `Row + Text` 冒充 `BasicComponent` 是最高频的降质行为。

## 4. Token：颜色、字阶、形状、间距

### 颜色

只用 `MiuixTheme.colorScheme.*`，业务代码不写 `Color(0xFF...)`：

| 角色 | 用在哪 |
|---|---|
| `surface` / `onSurface` | 页面底 / 主文字 |
| `background` / `onBackground` | 背景 / 反色文字 |
| `primary` / `onPrimary` | 唯一主操作、选中态 |
| `surfaceContainer` / `onSurfaceContainer` | 卡片、分组容器 |
| `onSurfaceContainerVariant` | 次要文字、说明 |
| `windowDimming` | 弹层遮罩，不自己写黑色半透明 |

语义色（success / warning）在 `ui/designsystem/MiuixTokens.kt` 里基于 `colorScheme` 派生，不要散落十六进制。

### 字阶

只用 `MiuixTheme.textStyles.*`，不写 `fontSize = 18.sp`：

| 用途 | 样式 |
|---|---|
| 页面大标题 | `headline1` |
| 区块标题 / 卡片标题 | `title1` / `title2` |
| 次级标题 | `subtitle` |
| 正文 | `main` |
| 说明 / 次要 | `body2` |
| 按钮 | `button` |

强调用**字重 + 颜色**，不是自定义字号。Miuix 的字阶比 M3 更紧凑，不要套 M3 的 display/headline 尺寸。

### 形状

用组件默认值，不自己发明：

| 元素 | 默认 |
|---|---|
| `Card` | `CardDefaults.CornerRadius`（16.dp） |
| `Button` | `ButtonDefaults.CornerRadius`（16.dp） |
| `OverlayBottomSheet` | `BottomSheetDefaults.cornerRadius`（28.dp） |
| 对话框 | `DialogDefaults.CornerRadius` |

需要统一改圆角时，改 `MiuixTokens.Radius` 并显式传给组件，不要在每个调用点写 `12.dp`。

### 间距

Miuix 没有全局 spacing token，**项目必须自带一套**：`install.sh --project --style miuix` 会把 `references/MiuixTokens.kt` 装到 `designsystem/`（手动安装时自己拷到 `ui/designsystem/`）。所有页面只从 `MiuixTokens.Spacing` 取。

- 刻度：4 / 8 / 12 / 16 / 24 / 32 / 48。
- 页面左右：16；组内：8；区块：24；大区块：32/48。
- 触控区 ≥ 48.dp。

## 5. 动效

Miuix 组件自带交互动效（Switch、Card 按压、Sheet、Dialog、NavigationBar 选中）。

- **不要**为了“更像 Miuix”手写 `tween(300)`；先看组件有没有 `pressFeedbackType` / `motion` 参数。
- `Card` 的按压反馈用 `PressFeedbackType.Sink` / `Tilt`，不要自己写 `graphicsLayer` 缩放。
- 自定义动画只在组件没有提供时使用；尊重系统“移除动画”（`ValueAnimator.areAnimatorsEnabled()`）。
- 不要引入 `MotionScheme` / `MaterialShapes`——那是 M3E 的 API，Miuix 项目里出现就是混搭。

## 6. 禁止清单

- ❌ `androidx.compose.material3.*`（Miuix 项目里出现 = 两层风格）
- ❌ `androidx.compose.material.*`（M2，已废弃）
- ❌ `MaterialTheme` / `AppTheme` / `Personality` / `M3ETokens` / `Md3Tokens`
- ❌ `OverlayDialog` / `OverlayBottomSheet` 放在 Miuix `Scaffold` 外
- ❌ 用 `MiuixIcons.*` 却没加 `miuix-icons` 依赖（扩展图标编译不过）
- ❌ `Color(0xFF...)` 出现在非 `designsystem/` 文件
- ❌ `fontSize = 18.sp` 这类中间值
- ❌ 一屏多个 filled Button
- ❌ 图标底座墙、卡片套卡片、渐变背景
- ❌ 在 Android 上盲目用 `miuix-blur`：Android 需要 minSdk 33，低端机先测帧率

## 7. 试点验收（先做一屏，再谈整包）

一屏必须覆盖：列表 + 详情 + 底部弹层 + 对话框 + 输入框 + 底部导航。

逐条验收：

1. 能编译（Miuix 版本与 Compose 版本匹配）。
2. `MiuixTheme` 在最外层，`Scaffold` 包住所有 `Overlay*`。
3. 浅色 / 深色 / `MonetSystem` 各看一遍。
4. 字体 1.3× / 2.0× 不截断关键操作。
5. TalkBack 走主路径，焦点顺序正确。
6. 返回手势、旋转、深链各试一次。
7. 列表滚动 60fps；`miuix-blur` 在低端机上单独测。
8. `./scripts/lint-ui.sh app/src/main/java --style miuix` ERROR = 0。
9. `./scripts/ui-gate.sh build/ui-shots` 退出码 = 0，并实际 Read 过渲染图。

**任何一条不过，不要推进到第二屏。** Miuix 是实验性依赖，试点就是用来暴露版本/性能问题的。

## 8. 交付自检

1. 项目里还有 `androidx.compose.material3` 吗？
2. `OverlayDialog` / `OverlayBottomSheet` 都在 `Scaffold` 内吗？
3. 颜色全部来自 `MiuixTheme.colorScheme`？
4. 字号全部来自 `MiuixTheme.textStyles`？
5. 间距全部来自 `MiuixTokens.Spacing`？
6. 扩展图标有 `miuix-icons` 依赖吗？
7. 深色 / 动态取色 / 1.3× 字体跑过吗？
8. 空 / 加载 / 错误三态都有吗？
9. 渲染图实际看过吗？`ui-gate` 过了吗？

## 9. 质量门禁与反模式

- 交付前逐条过 `references/miuix-quality.md`（主题、颜色、字阶、组件、动效、模糊、可访问性、工程）。
- 写之前扫一眼 `references/miuix-anti-slop.md`，尤其是：
  - `Card` 默认 `insideMargin = 0.dp`；
  - `BasicComponent` 可点但没无障碍标签；
  - `NavigationBar` 超过 5 项；
  - 全屏毛玻璃 / 每个卡片都 blur。
- **API 不确定就查 `references/api-map.md`**，不要凭记忆写 Miuix 函数名。
  表里标“待版本确认”的，先在项目锁定版本里编译验证。
