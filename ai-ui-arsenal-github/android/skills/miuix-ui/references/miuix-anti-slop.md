# Miuix 反模式清单

> Miuix 不是“Material 3 换皮”。下面这些写法会让项目变成两层主题、两层弹层宿主，或者看起来像“MIUI 主题包”。

## 主题

| ❌ 反模式 | 为什么错 | ✅ 改成 |
|---|---|---|
| `MiuixTheme` + `MaterialTheme` 同时存在 | 两层主题，颜色/弹层都不对 | 只留 `MiuixTheme` |
| 用 `AppTheme` / `Personality` / `M3ETokens` / `Md3Tokens` | 这些是 M3 层的 Token | `MiuixTheme.colorScheme` / `textStyles` / `MiuixTokens` |
| `Monet*` + 固定品牌 `primary` | 壁纸色会接管品牌色 | 二选一；品牌色用 `lightColors/darkColors` 或 `keyColor` |
| 主题根不在 App 最外层 | 局部页面拿不到主题 | `MiuixTheme` 包住整个 `Scaffold` |
| 用 `MaterialTheme.typography` | MD3 字阶，不是 HyperOS 字阶 | `MiuixTheme.textStyles` |

## 弹层与 Scaffold

| ❌ 反模式 | 为什么错 | ✅ 改成 |
|---|---|---|
| `OverlayDialog` 放在 `MiuixTheme` 下、`Scaffold` 外 | 弹层不显示，且不报编译错 | 移进 `Scaffold` content |
| `OverlayBottomSheet` 放在 `Box` 外、根布局下 | 同上 | 移进 `Scaffold` content |
| 自绘 `Dialog` / `ModalBottomSheet` | 丢失 Miuix 动效、圆角、宿主管理 | `OverlayDialog` / `OverlayBottomSheet` |
| `Scaffold` 外再叠 `.systemBarsPadding()` | insets 叠加，内容被顶两次 | 用 `Scaffold` 的 content padding |
| 弹层里再套 `Scaffold` | 双层宿主，返回/遮罩异常 | 弹层内容用 `Column`，不要再套 Scaffold |

## 组件

| ❌ 反模式 | 为什么错 | ✅ 改成 |
|---|---|---|
| `Row + Text` 冒充列表行 | 没有 Miuix 的按压/间距/无障碍 | `BasicComponent` |
| `BasicComponent` 可点但没标签 | TalkBack 只读“按钮” | `Modifier.semantics { onClick(label = "...") }` |
| `Card` 内容贴边 | Miuix `Card` 默认 `insideMargin = 0.dp` | `insideMargin = PaddingValues(MiuixTokens.Spacing.cardPad)` |
| 卡片套卡片套卡片 | 层级过重，HyperOS 观感变脏 | 最多两层；第三层用 `Divider` |
| 3 个以上主按钮 | 没有主次 | 1 个 `buttonColorsPrimary()`，其余 `Button` / `TextButton` |
| `NavigationBar` 超过 5 项 | 挤压、标签截断 | 拆“更多”或 `NavigationRail` |
| `FloatingNavigationBar` 硬塞文字 | 按版本可能挤压/截断 | 先按图标设计，标签在目标版本验证 |
| `Switch` 当 Checkbox 用 | 语义错误 | 多选用 `Checkbox` |
| 自绘 `TextField` | 丢失标签动画、清除按钮、错误态 | Miuix `TextField` |

## 颜色与字阶

| ❌ 反模式 | ✅ 改成 |
|---|---|
| `Color.White` / `Color.Black` / `Color.Gray` | `MiuixTheme.colorScheme.*` |
| `onSurface.copy(alpha = 0.6f)` | `onSurfaceContainerVariant` |
| `fontSize = 18.sp` | `MiuixTheme.textStyles.*` |
| 整屏 `primary` | 只有主操作/选中态用 `primary` |
| 自造 `Color(0xFF...)` | `MiuixTheme.colorScheme` 或 `MiuixTokens` 派生 |
| 用 M3 的 `displayLarge` 尺寸套 Miuix | HyperOS 字阶更紧凑，套 M3 会散 |

## 视觉

| ❌ 反模式 | ✅ 改成 |
|---|---|
| 全屏毛玻璃 / 每个卡片都 blur | 只给真正的浮层；低端机测帧率 |
| 每个卡片都加 `PressFeedbackType.Tilt` | 只有可点的 Hero/重点卡用；列表行用默认 |
| 渐变背景 + 玻璃 + 大圆角全上 | 选一个视觉重点，其他克制 |
| 图标底座墙 | 用 `BasicComponent` 的 `startAction` 或直接图标 |
| 一屏 4 种圆角 | 用 `CardDefaults` / `ButtonDefaults` / `MiuixTokens.Radius` 收敛 |

## 工程

| ❌ 反模式 | ✅ 改成 |
|---|---|
| Miuix 版本用 `+` | 锁精确版本，Miuix 是 experimental |
| 用 `MiuixIcons.Settings` 但没加 `miuix-icons` | 加 `miuix-icons`，或只用基础图标 |
| 同时 import Material 和 Miuix 的 `Text` | 显式 import Miuix `Text`，不要通配符混用 |
| 一次性全量迁移 | 先一屏试点，编译/深色/大字号/TalkBack/性能都过再扩 |
