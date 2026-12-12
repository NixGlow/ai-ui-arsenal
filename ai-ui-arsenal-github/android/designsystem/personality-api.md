# Personality / Token API 速查

> **这是查字段名用的，不是查实现用的。**
> 只有在需要读 `Personality.kt` / `M3ETokens.kt` **源码**时再去读那两个文件
> （本文件 ≈1.2k tokens，两个源码合计 ≈8.7k tokens）。
>
> 全部字段与 `designsystem/Personality.kt`、`designsystem/M3ETokens.kt` 一一对应。

---

## 1. 用起来只有三行

```kotlin
AppTheme(dynamicColor = false, profile = PersonalityProfile.Tool) {   // 工具类
AppTheme(dynamicColor = false, profile = PersonalityProfile.Classic) { // 消费类
AppTheme(dynamicColor = false, personality = myPersonality) {          // 自定义
```

- `dynamicColor` **必须 false**——开了壁纸接管配色，人格层就失效。
- `PersonalityProfile.Tool` 是默认档（工具类 App）。
- 人格名不要按颜色命名。

---

## 2. `PersonalityColors`（33 个颜色角色）

`personality.colors.<字段>`，或直接用 `MaterialTheme.colorScheme.<角色>`。

| 组 | 字段 |
|---|---|
| 主色 | `primary` `onPrimary` `primaryContainer` `onPrimaryContainer` |
| 次色 | `secondary` `onSecondary` `secondaryContainer` `onSecondaryContainer` |
| 第三色 | `tertiary` `onTertiary` `tertiaryContainer` `onTertiaryContainer` |
| 页面 | `background` `onBackground` `surface` `onSurface` |
| 表面 | `surfaceVariant` `onSurfaceVariant` |
| 表面层 | `surfaceContainerLowest` `surfaceContainerLow` `surfaceContainer` `surfaceContainerHigh` `surfaceContainerHighest` |
| 描边 | `outline` `outlineVariant` |
| 反色 | `inverseSurface` `inverseOnSurface` `inversePrimary` |
| 遮罩 | `scrim` |
| 错误 | `error` `onError` `errorContainer` `onErrorContainer` |

**派生属性**（不用自己算透明度）：
`primaryTint` `onPrimaryTint` `errorTint` `pressOverlay` `disabledContent` `disabledContainer`

> 换品牌色不要手写 33 个 hex：用 `android/scripts/palette.py --seed '#4D5C95' --mode light|dark --emit kotlin`
> 生成，再用 `--check` 验成对对比度（AA 4.5:1）。
> 深浅色 / 动态取色 / 四种调色板风格 / 纯黑 / 表面着色 / 60-30-10：见 `theme-system.md`。

> 工具类层级惯例：页面底 `background` → 卡片 `surfaceContainerLow` →
> 嵌套容器 `surfaceContainer` → 图标底座 `surfaceContainerHigh` → 浮层 `surfaceContainerHighest`。
> **每档只差一点点**（实测 ACSIDE：页面底与卡片只差 5/255），靠微差分层，不靠阴影。

---

## 3. `PersonalityShape`（8 档圆角 + 1 个焦点形状）

`personality.shape.<字段>`，单位 dp。

| 字段 | Tool 实测值 | 用在哪 |
|---|---|---|
| `corner` | 12 | 卡片 / 容器 |
| `cornerSmall` | 8 | 列表项 / 紧凑容器 |
| `cornerButton` | 10 | 按钮 |
| `cornerField` | 8 | 输入框 |
| `cornerDialog` | 16 | 对话框 |
| `cornerFab` | 12 | FAB |
| `cornerSheet` | 20 | 底部弹层 |
| `cornerTight` | 4 | 小标签 / chip |
| `focusShape` | `RoundedPolygon` | 焦点载体具名形状（`MaterialShapes.Circle` 等） |

焦点载体用法：
```kotlin
Box(Modifier.background(color, personality.shape.focusShapeAsShape()))  // toShape() 是 @Composable
```

> `MaterialShapes.X` 是 `RoundedPolygon`，**不是** `Shape`。
> 当 Shape 用必须 `.toShape()`，且它是 `@Composable`。

---

## 4. `PersonalityType`（12 个字阶角色）

`personality.type.<角色>`，比直接写 `fontSize = 28.sp` 好（字重跟着人格走）。

| 角色 | 用途 |
|---|---|
| `display` / `displayEmphasized` | 展示 / 主数字（Emphasized 版字重更重） |
| `screenTitle` | 屏幕主标题 |
| `sectionTitle` | 分区标题 |
| `cardTitle` | 卡片标题 |
| `body` / `reading` | 正文 / 长文阅读 |
| `caption` | 辅助说明 |
| `label` / `labelSmall` | 按钮文字 / 极小标签 |
| `overline` | 眉标（字重 + 字距已设好） |
| `mono` | 等宽（数字、代码、路径） |

---

## 5. `M3E` 令牌（工具类密度）

```kotlin
M3E.Spacing.screenH        // 16  屏幕左右留白（全 App 统一这条轴）
M3E.Spacing.itemGap        // 8   同组元素间距
M3E.Spacing.sectionGap     // 24  组与组
M3E.Spacing.block          // 32  大区块呼吸带
M3E.Spacing.hero           // 48  空状态/Hero 上方
M3E.Spacing.cardPad        // 16  卡片内 padding
M3E.Spacing.cardPadCompact // 12  紧凑卡片
M3E.Spacing.cardInset      // 12  容器再往里缩一层
M3E.Spacing.minTouchTarget // 48  触控区下限（硬性）

M3E.IconSize.small / .default / .large / .emptyState   // 20 / 24 / 32 / 40
M3E.Sizes.avatar / .thumbnail / .heroCardHeight / .pillHeight / .fab
M3E.Sizes.iconButton / .actionRowMinHeight / .controlHeight   // 44 / 64 / 40
M3E.Sizes.avatarSmall / .avatarLarge / .emptyStateBadge / .trailingValue

M3E.Shapes.chip / .card / .sheet / .pill     // @Composable
```

**间距纪律**：只有三档节奏——`screenH`（轴）/ `itemGap`（组内）/ `sectionGap`（组间）。
出现第四档就是节奏乱了，`ui-gate.sh` 的「孤立间隙档数」会报。

---

## 6. 语义色

```kotlin
val sc = semanticColors()   // @Composable
sc.success / sc.onSuccess / sc.successContainer / sc.onSuccessContainer
sc.warning / sc.onWarning / sc.warningContainer / sc.onWarningContainer
```

**不要在业务代码里散落十六进制**。语义色统一从这里派生。

---

## 7. 动效

```kotlin
val p = LocalPersonality.current

// 推荐：直接取类型化 spec（不用自己拼 spring/tween）
p.motion.fastSpatial()      // 小元件位移
p.motion.defaultSpatial()   // 面板 / 卡片
p.motion.bouncySpatial()    // 按压回弹
p.motion.fastEffects()      // 快速淡入淡出
p.motion.defaultEffects()   // 常规淡入淡出
p.motion.slowEffects()      // 缓慢过渡
p.motion.short() / .medium() / .long()   // 时长档（150/300/500 或人格值）

// 仍然可以拿原始参数自己组合
p.motion.bouncySpatialSpring / .shortMs / .mediumMs / .longMs
springSpec(p.motion.bouncySpatialSpring)   // → SpringSpec<Float>
motionSpatial() / motionSpatialFast() / motionEffects()   // MaterialTheme.motionScheme
```

> **禁止**在业务代码手写 `tween(300, FastOutSlowInEasing)` 或 `durationMillis = 300`——
> `lint-ui.sh` 会判 ERROR。用 `motion.*()` helper 或 `motionScheme`。

---

## 8. 什么时候必须去读源码

| 情况 | 去读 |
|---|---|
| 只是查字段名 / 取值 | **本文件够了** |
| 要改配色、改圆角、改字阶 | `Personality.kt` |
| 要加新令牌 | `M3ETokens.kt` |
| 要抄一屏的完整写法 | `m3e-ui/references/golden-screen.kt`（**用文件头的行号索引定位**，别全读） |
| 要知道"什么算丑" | `m3e-ui/references/anti-slop.md`（只含脚本判不了的） |
