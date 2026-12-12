# Miuix 质量门禁（试点层）

> 这是 `quality-gates.md` 的 Miuix 补充，不替代它。
> 通用状态、无障碍、性能、平台行为仍然按 `quality-gates.md` 跑。

## 1. 主题与宿主

- [ ] `MiuixTheme` 在 App 根，且只有一个。
- [ ] 没有 `MaterialTheme` / `AppTheme` / `M3ETokens` / `Md3Tokens`。
- [ ] `Scaffold` 包住所有 `OverlayDialog` / `OverlayBottomSheet` / `OverlayListPopup`。
- [ ] `Scaffold` 的 content padding 被消费；可滚动内容吃 `calculateTopPadding()` / `calculateBottomPadding()`。
- [ ] 没有在 `Scaffold` 外再叠 `.systemBarsPadding()`。

## 2. 颜色

- [ ] 所有颜色来自 `MiuixTheme.colorScheme.*`。
- [ ] 次要文字用 `onSurfaceContainerVariant`，不是 `onSurface.copy(alpha = 0.6f)`。
- [ ] 主操作只用 `primary` / `onPrimary`；没有整屏发蓝。
- [ ] 开 `Monet*` 时，验证过品牌色不会被壁纸色覆盖；不能用“壁纸色 + 固定品牌色”两头都要。
- [ ] 深色 / 浅色 / `MonetSystem` 三种都看过。

## 3. 字阶与间距

- [ ] 字号来自 `MiuixTheme.textStyles.*`；没有 `fontSize = 18.sp`。
- [ ] 间距来自 `MiuixTokens.Spacing`；没有 `padding(vertical = 12.dp)` 这类中间值。
- [ ] 一屏最多 3 层字阶；正文不用 `headline1`。
- [ ] 1.3× / 2.0× 字体下，主操作和列表标题不截断。

## 4. 组件

- [ ] 列表行用 `BasicComponent`，不是 `Row + Text`。
- [ ] 可点行有可读的无障碍标签；`BasicComponent` 没有现成参数时，用 `Modifier.semantics { onClick(label = "...") { true } }` 补。
- [ ] `NavigationBar` 2–5 项；超过 5 项拆“更多”或改 `NavigationRail`。
- [ ] `FloatingNavigationBar` 按文档以图标为主；加文字标签前先在目标版本验证布局。
- [ ] 一屏最多一个 `Button(colors = ButtonDefaults.buttonColorsPrimary())`；其他降级 `Button` / `TextButton`。
- [ ] `Card` 内容有 padding（默认 `insideMargin = 0.dp`）。
- [ ] `TextField` 有 `label`；错误态有说明，不只变色。
- [ ] `OverlayDialog` 内容不超过一屏；长表单用 `OverlayBottomSheet` 或独立页面。

## 5. 动效

- [ ] 没有手写 `tween` 冒充 Miuix 动效；先看组件是否自带 `pressFeedbackType` / motion 参数。
- [ ] `Card` 按压用 `PressFeedbackType.Sink` / `Tilt`，不是自写 `graphicsLayer` 缩放。
- [ ] 尊重系统“移除动画”。
- [ ] 没有 `MotionScheme` / `MaterialShapes`（M3E API）。

## 6. 模糊 / Glass

- [ ] 用了 `miuix-blur` 时，Android `minSdk >= 33`；否则做降级。
- [ ] 低端机实测滚动帧率；模糊层不是全屏常驻。
- [ ] 模糊层上有足够对比度的文字/图标；不靠“看起来高级”牺牲可读性。
- [ ] `miuix-glass` 是可选模块；没有设计需求不要默认加。

## 7. 平台与可访问性

- [ ] 返回手势、旋转、深链各试一次。
- [ ] TalkBack 主路径可走，焦点顺序正确。
- [ ] 触控区 ≥ 48.dp。
- [ ] RTL 先在目标版本验证（Miuix 的镜像行为按版本可能不同），不要假设和 M3 一致。
- [ ] 大字号下 `BasicComponent` 的 `summary` 不挤压 `title`。

## 8. 工程

- [ ] Miuix 依赖锁精确版本，没有 `+`。
- [ ] `miuix-icons` 已加（如果用了扩展图标）。
- [ ] `lint-ui.sh --style miuix` ERROR = 0。
- [ ] `ui-gate.sh` 退出码 0，渲染图实际 Read 过。
- [ ] 试点屏通过后再扩第二屏；没有“一次全量迁移”。
