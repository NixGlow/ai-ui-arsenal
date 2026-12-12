# Expressive 动效：参数化的弹簧，不是几档时长

> 本文 API 经 **androidx.compose.material3:1.5.0** `MotionScheme.class` 字节码核实。

---

## 0. 旧规则错在哪

你 kit 里写的是：

> "所有 `animate*AsState`、`AnimatedVisibility`、`animateContentSize` 都要传 motionScheme 的 spec。"

**这条只说"别手写曲线"，没说"怎么用这套弹簧"。**

结果 AI 会写出这种代码：

```kotlin
// ❌ 合规，但没有一个弹簧参数被真正思考过
val scale by animateFloatAsState(
    targetValue = if (selected) 1f else 0.8f,
    animationSpec = MaterialTheme.motionScheme.defaultSpatialSpec(),
)
```

`defaultSpatialSpec()` 给了所有场景同一个弹簧。
**结果是"动起来了"，但不是"活起来了"。**

---

## 1. MotionScheme 实际提供什么

1.5.0 的 `MotionScheme` 只有三档（字节码核实）：

```
defaultSpatialSpec   空间（位移/缩放/旋转）—— 会过冲
fastSpatialSpec      空间·快速（小元件）
defaultEffectsSpec   效果（淡入/变色）—— 不过冲
```

**只有三档不够用。** Expressive 项目需要更多档，
而且需要**能调参数**（damping / stiffness）。

---

## 2. 参数化的弹簧：SpringSpec

komi-store 的做法——把弹簧参数做成**设计决策的一部分**：

```kotlin
@Immutable
data class KomiSpring(
    val dampingRatio: Float,
    val stiffness: Float,
)

@Immutable
data class AppMotion(
    val fastSpatialSpring: KomiSpring,
    val defaultSpatialSpring: KomiSpring,
    val bouncySpatialSpring: KomiSpring,
    val fastEffectsSpring: KomiSpring,
    val defaultEffectsSpring: KomiSpring,
    val slowEffectsSpring: KomiSpring,
    val shortMs: Int,
    val mediumMs: Int,
    val longMs: Int,
) {
    fun <T> fastSpatial(): FiniteAnimationSpec<T> =
        fastSpatialSpring.spec()

    fun <T> defaultSpatial(): FiniteAnimationSpec<T> =
        defaultSpatialSpring.spec()

    /** 按压、切换这类"应该显得活"的反馈 */
    fun <T> bouncySpatial(): FiniteAnimationSpec<T> =
        bouncySpatialSpring.spec()

    fun <T> fastEffects(): FiniteAnimationSpec<T> = fastEffectsSpring.spec()
    fun <T> defaultEffects(): FiniteAnimationSpec<T> = defaultEffectsSpring.spec()
    fun <T> slowEffects(): FiniteAnimationSpec<T> = slowEffectsSpring.spec()

    fun <T> short(delayMillis: Int = 0, easing: Easing = FastOutSlowInEasing): TweenSpec<T> =
        tween(shortMs, delayMillis, easing)
    fun <T> medium(...): TweenSpec<T> = tween(mediumMs, delayMillis, easing)
    fun <T> long(...): TweenSpec<T> = tween(longMs, delayMillis, easing)
}

private fun <T> KomiSpring.spec(): FiniteAnimationSpec<T> =
    spring(dampingRatio = dampingRatio, stiffness = stiffness)
```

### 2.1 参数表（komi-store Classic 的实测值，可直接抄）

| 用途 | dampingRatio | stiffness | 手感 |
|---|---|---|---|
| `fastSpatial`（按钮、chip 等小元件） | 0.6 | 800 | 快、稍有弹性 |
| `defaultSpatial`（面板、卡片） | 0.8 | 380 | 稳，几乎不过冲 |
| `bouncySpatial`（**按压反馈**） | 0.5 | 200 | 明显回弹，"活" |
| `fastEffects`（快速淡入淡出） | 1.0 | 3800 | 干脆，不过冲 |
| `defaultEffects`（常规淡入淡出） | 1.0 | 1600 | 稳 |
| `slowEffects`（缓慢过渡） | 1.0 | 800 | 慢但不拖沓 |

时长档：`shortMs = 150` / `mediumMs = 300` / `longMs = 500`

### 2.2 为什么 dampingRatio 要分三档

- **dampingRatio < 1** → 会过冲（回弹）。空间动效用。
- **dampingRatio = 1** → 临界阻尼，不过冲。效果动效用。

**空间和效果的区分不是形式主义**：
位移过冲是"活泼"，透明度过冲是"闪烁"——后者很难看。

```kotlin
// ❌ 错：淡入也用会过冲的弹簧
val alpha by animateFloatAsState(target, animationSpec = bouncySpatial())

// ✅ 对：淡入用过冲的会闪
val alpha by animateFloatAsState(target, animationSpec = defaultEffects())
```

---

## 3. 三种动效叙事（Expressive 的核心）

Expressive 的动效不是"加个动画"，是**一段有头有尾的叙事**。

### 范式 A · 按压回应

> 用户按下 → 界面**回答**了 → 松开回弹

```kotlin
val pressed by interaction.collectIsPressedAsState()
val press by animateFloatAsState(
    targetValue = if (pressed) 1f else 0f,
    animationSpec = motion.bouncySpatial(),   // ← 回弹弹簧
    label = "press",
)

// 下沉 + 形变 + 旋转 + 触感，四件事同时
Modifier
    .graphicsLayer { scaleX = 1f - 0.2f * press; scaleY = 1f - 0.2f * press }
    .clip(MorphShape(morph, press))
    .clickable(
        interactionSource = interaction,
        indication = null,                     // ← 关掉涟漪
        onClick = { haptics.performHapticFeedback(HapticFeedbackType.Confirm); onClick() },
    )
```

**完整形态**：形变 + 缩放 + 旋转 + 触感。少了任何一项都能用，但**四项齐了才叫 Expressive**。

### 范式 B · 状态形变

> 选中/收藏/加载 → **形状本身变了**

```kotlin
val morph = remember { Morph(MaterialShapes.Pill, MaterialShapes.Cookie9Sided) }
val shape = remember(morph, progress) { MorphShape(morph, progress) }
```

配 `defaultSpatialSpec()`（稳），不要用 bouncy——状态切换要"确定"。

### 范式 C · 页面转场

> 新页面进来 → **从哪来、到哪去**要说得清

```kotlin
// 前进：内容从下方推入 + 轻微淡入
AnimatedContent(
    targetState = state,
    transitionSpec = {
        (slideInVertically { it / 4 } + fadeIn()) togetherWith
            (slideOutVertically { -it / 4 } + fadeOut())
    },
) { it /* ... */ }
```

后进：反过来。前进用 `slideInVertically`，后退用 `slideOutVertically`——
**方向必须和导航方向一致**，否则用户会觉得"错位了"。

---

### 范式 D · 列表编排

> 列表的动效只做两件事：**增删/移动时别瞬移**、**首屏入场别像 PPT**。

```kotlin
LazyColumn {
    itemsIndexed(items, key = { _, it -> it.id }) { _, item ->
        MessageRow(item, Modifier.animateItem())   // Compose 1.7+：位置变化/增删自动过渡
    }
}
```

首屏编排只对**前 3~5 项**做错峰入场，后面的直接出现：

```kotlin
AnimatedVisibility(
    visible = appeared,
    enter = fadeIn(motion.defaultEffects()) +
            slideInVertically(motion.defaultSpatial()) { it / 6 },
) { MessageRow(item) }
```

**不要**给每一行都加 delay——那是 PPT，不是编排。

### 范式 E · 容器变换（展开 / 收起 / 换内容）

```kotlin
// 高度变化：卡片展开、错误提示出现
Modifier.animateContentSize(animationSpec = motion.defaultSpatial())

// 同一区域换内容：页签、步骤
AnimatedContent(
    targetState = tab,
    transitionSpec = {
        (fadeIn(motion.fastEffects()) + slideInVertically(motion.defaultSpatial()) { it / 8 })
            .togetherWith(fadeOut(motion.fastEffects()))
    },
) { it -> TabContent(it) }
```

> 优先用 `PersonalityMotion` 的类型化 helper（`defaultSpatial()` / `bouncySpatial()` / `defaultEffects()` …），
> 不要在业务代码里拼 `spring(dampingRatio = …)` 或 `tween(…)`。
> `lint-ui.sh` 会把 `durationMillis =` 和裸 `tween(` 判成 ERROR。

---

## 3.5 动效预算（可自动判的部分）

| 规则 | 判法 |
|---|---|
| 一屏同时动的东西 ≤ 2 | 人工看 |
| 超过 800ms 的装饰性动画砍掉 | `durationMillis` / `long()` 人工复核 |
| 禁止无限循环装饰动效 | lint WARN：`rememberInfiniteTransition` / `infiniteRepeatable` |
| `animate*AsState` 必须显式给 spec | lint WARN：同一文件没有 `animationSpec =` |
| 系统「移除动画」时要降级 | 见下方 `areAnimatorsEnabled()` |

```kotlin
// API 26+；minSdk 26，可直接用
val animationsEnabled = ValueAnimator.areAnimatorsEnabled()

// 降级策略：关闭装饰性动效，只保留状态切换的"立即到位"
val spec = if (animationsEnabled) motion.bouncySpatial<Float>() else snap()
```

> 无限动效只在"内容真的在加载"时允许，且用官方 `CircularProgressIndicator` 等组件；
> 不要自己写 `rememberInfiniteTransition` 做呼吸灯/流光/渐变扫过。

---

## 4. 落点：三处必须有动效

| 落点 | 范式 | 弹簧 |
|---|---|---|
| **按压反馈** | A | `bouncySpatial` |
| **状态切换** | B | `defaultSpatial` |
| **页面/内容切换** | C | `defaultSpatial` + 效果淡入 |
| **列表增删/移动** | D | `defaultSpatial`（`Modifier.animateItem()`） |
| **容器展开/收起** | E | `defaultSpatial`（`animateContentSize`） |

**低于这个数 = 界面是死的。**
即使只做这三处，也比"到处都动"高级。

---

## 5. 时长

| 类型 | 时长 | 用途 |
|---|---|---|
| 即时反馈 | 100–160ms | 按下、勾选、开关 |
| 状态转换 | 180–260ms | 展开、弹层、切页签 |
| 编排时刻 | 400–500ms | 首屏入场、关键流程完成 |

超过 800ms 的装饰性动画一律砍掉。

---

## 6. 常见错误

| 错误 | 后果 | 改法 |
|---|---|---|
| 所有动画用同一个 spec | 动起来了但没层次 | 至少分 fast/default/bouncy 三档空间弹簧 |
| 透明度用会过冲的弹簧 | 闪烁，难看 | 效果动效 `dampingRatio = 1` |
| 形变配 `defaultSpatialSpec` | 形变过程发死 | 形变用 `bouncySpatial` |
| 按压反馈用涟漪 + 形变 | 视觉脏 | `indication = null` |
| 形变配 `tween` | 机械 | 形变必须弹簧 |
| 页面转场方向和导航反 | 用户觉得错位 | 前进 slideIn / 后退 slideOut |
| 每个元素入场都动 | 像 PPT | 只在编排时刻动 |
