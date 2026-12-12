# Miuix API 对照表（golden screen 用到的符号）

> 用途：把每个 API 对到官方文档，避免“凭记忆写 Miuix”。
> 状态说明：
> - **文档确认**：官方文档里有 import + 用法；未在真实工程编译。
> - **待版本确认**：文档有，但不同 Miuix 版本可能改名/改参数。
> - **未验证**：本文没有给出证据，不要在业务里直接用。

| 符号 | 官方文档 | 状态 |
|---|---|---|
| `MiuixTheme` | https://compose-miuix-ui.github.io/miuix/guide/theme | 文档确认 |
| `ThemeController` | https://compose-miuix-ui.github.io/miuix/guide/theme | 文档确认 |
| `ColorSchemeMode` | https://compose-miuix-ui.github.io/miuix/guide/theme | 文档确认 |
| `ThemePaletteStyle` / `ThemeColorSpec` | https://compose-miuix-ui.github.io/miuix/guide/theme | 文档确认 |
| `Scaffold` | https://compose-miuix-ui.github.io/miuix/components/basic/scaffold | 文档确认 |
| `SmallTopAppBar` / `TopAppBar` | https://compose-miuix-ui.github.io/miuix/components/basic/topappbar | 文档确认 |
| `NavigationBar` / `NavigationBarItem` | https://compose-miuix-ui.github.io/miuix/components/basic/navigationbar | 文档确认 |
| `NavigationRail` | https://compose-miuix-ui.github.io/miuix/components/basic/navigationrail | 文档确认 |
| `Card` / `CardDefaults` | https://compose-miuix-ui.github.io/miuix/components/basic/card | 文档确认 |
| `BasicComponent` | https://compose-miuix-ui.github.io/miuix/components/basic/basiccomponent | 文档确认 |
| `Button` / `ButtonDefaults` | https://compose-miuix-ui.github.io/miuix/components/basic/button | 文档确认 |
| `TextButton` | https://compose-miuix-ui.github.io/miuix/components/basic/button | 文档确认 |
| `TextField` | https://compose-miuix-ui.github.io/miuix/components/basic/textfield | 文档确认 |
| `Switch` | https://compose-miuix-ui.github.io/miuix/components/basic/switch | 文档确认 |
| `Text` | https://compose-miuix-ui.github.io/miuix/components/basic/text | 文档确认 |
| `Icon` | https://compose-miuix-ui.github.io/miuix/components/basic/icon | 文档确认 |
| `MiuixIcons` | https://compose-miuix-ui.github.io/miuix/guide/icons | 文档确认 |
| `OverlayDialog` | https://compose-miuix-ui.github.io/miuix/components/basic/overlaydialog | 文档确认 |
| `OverlayBottomSheet` | https://compose-miuix-ui.github.io/miuix/components/basic/overlaybottomsheet | 文档确认 |
| `OverlayListPopup` | https://compose-miuix-ui.github.io/miuix/components/basic/ | 待版本确认 |
| `Snackbar` / `SnackbarHost` | https://compose-miuix-ui.github.io/miuix/components/basic/snackbar | 待版本确认 |
| `PullToRefresh` | https://compose-miuix-ui.github.io/miuix/components/basic/ | 待版本确认 |
| `FloatingNavigationBar` | https://compose-miuix-ui.github.io/miuix/components/basic/navigationbar | 文档确认 |
| `miuix-blur` | https://compose-miuix-ui.github.io/miuix/guide/getting-started | 文档确认，minSdk 33 |
| `miuix-glass` | https://github.com/compose-miuix-ui/miuix | 新模块，待版本确认 |

## 怎么用这张表

1. 先看项目锁定的 Miuix 版本。
2. 对每个要用的符号，点开文档确认 **import 路径 + 参数名**。
3. 文档和项目版本不一致时，以项目依赖的源码/Dokka 为准。
4. 不要在业务代码里“猜一个像 M3 的函数名”。

## 已知的 M3 差异

- `MiuixTheme` 不是 `MaterialTheme` 的别名。
- `Scaffold` 同时是 popup host；`Overlay*` 必须放在它里面。
- `BasicComponent` 对应 M3 的 `ListItem`，但参数是 `title` / `summary` / `startAction` / `endActions`。
- `MiuixIcons` 的扩展图标需要 `miuix-icons` 依赖；基础图标在 `miuix-ui` 里。
- Miuix 没有 M3 的 `MotionScheme` / `MaterialShapes`；不要混用。
