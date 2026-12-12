# Expressive 字阶：30 个 slot，不是 15 个

> 本文 API 经 **androidx.compose.material3:1.5.0** `Typography.class` 字节码核实。

---

## 0. 关键事实：每个 slot 都有 Emphasized 变体

`Typography` 在 1.5.0 里是 **30 个参数**，不是 15 个：

```
displayLarge      / displayLargeEmphasized
displayMedium     / displayMediumEmphasized
displaySmall      / displaySmallEmphasized
headlineLarge     / headlineLargeEmphasized
headlineMedium    / headlineMediumEmphasized
headlineSmall     / headlineSmallEmphasized
titleLarge        / titleLargeEmphasized
titleMedium       / titleMediumEmphasized
titleSmall        / titleSmallEmphasized
bodyLarge         / bodyLargeEmphasized
bodyMedium        / bodyMediumEmphasized
bodySmall         / bodySmallEmphasized
labelLarge        / labelLargeEmphasized
labelMedium       / labelMediumEmphasized
labelSmall        / labelSmallEmphasized
```

（字节码里 `getDisplayLargeEmphasized` / `getTitleMediumEmphasized` 等 30 组 getter 全部存在）

**Emphasized = 同一档位 + 更重的字重 + 更紧的字距。**
它是 M3 Expressive 里**唯一能"在同一字号下制造层级"的手段**。

---

## 1. 旧规则错在哪

你 kit 里写的是：

> "字号只能来自 `MaterialTheme.typography`。需要强调层级时用**字重 + 颜色**区分，
> 不是靠自定义字号。"

**前半句对，后半句把 Emphasized 漏掉了。**
正确说法是：

> 强调层级用 **Emphasized 字阶 + 颜色**，不是自定义字号。

Expressive 的设计意图正是：**同一 size，靠 weight 拉开层级**——
这样密度不变、视觉重量变了，比放大字号克制得多。

---

## 2. 语义角色：别让 AI 直接选 slot

AI 直接选 `titleMedium` 还是 `bodyMedium` 会随机。
**给它角色**，让它选角色 → 角色映射到 slot。

komi-store 的做法（`KomiTextRole`）值得抄——它有 **15 个语义角色**，
比 M3 的 15 个 slot 更贴近"内容怎么用"：

| 语义角色 | 映射到 | 用途 |
|---|---|---|
| `Display` | displayLarge | 全屏主角数字/标题 |
| `ScreenTitle` | headlineLarge | 屏幕标题 |
| `SectionTitle` | titleLarge | 区块标题 |
| `CardTitle` | titleMedium | 卡片标题 |
| `ItemTitle` | titleMedium | 列表项标题 |
| `Body` | bodyMedium | 正文 |
| `Reading` | bodyLarge | 长文阅读 |
| `Caption` | bodySmall | 辅助说明 |
| `Mono` | labelMedium | 数字/代码（等宽） |
| `LabelLarge` | labelLarge | 按钮文字 |
| `Label` | labelMedium | 标签 |
| `LabelSmall` | labelSmall | 小标签 |
| `Overline` | labelSmall + 大写字距 | 分组眉标 |
| `Stamp` | labelMedium | 印章式短字 |
| `Numeral` | displaySmall | 独立数字 |

### 2.1 可直接抄的角色组件

```kotlin
enum class TextRole(
    val style: (Typography) -> TextStyle,
    val upper: Boolean = false,
) {
    Display({ it.displayLarge }),
    ScreenTitle({ it.headlineLarge }),
    SectionTitle({ it.titleLarge }),
    CardTitle({ it.titleMedium }),
    ItemTitle({ it.titleMedium }),
    Body({ it.bodyMedium }),
    Reading({ it.bodyLarge }),
    Caption({ it.bodySmall }),
    Mono({ it.labelMedium }),
    LabelLarge({ it.labelLarge }),
    Label({ it.labelMedium }),
    LabelSmall({ it.labelSmall }),
    Overline({ it.labelSmall }, upper = true),
    Numeral({ it.displaySmall }),
}

@Composable
fun AppText(
    text: String,
    role: TextRole = TextRole.Body,
    modifier: Modifier = Modifier,
    color: Color = Color.Unspecified,
    maxLines: Int = Int.MAX_VALUE,
    overflow: TextOverflow = Text.Clip,
) {
    Text(
        text = if (role.upper) text.uppercase() else text,
        modifier = modifier,
        color = if (color != Color.Unspecified) color else MaterialTheme.colorScheme.onSurface,
        maxLines = maxLines,
        overflow = overflow,
        style = role.style(MaterialTheme.typography),
    )
}
```

**收益**：AI 只需要想"这是标题还是正文"，不用背 slot 表；
而且角色集中一处，改主题时全 App 跟着改。

---

## 3. Emphasized 怎么用

### 3.1 三种用法

| 用法 | 写法 | 效果 |
|---|---|---|
| **主标题** | `typography.displayLargeEmphasized` | 主角，比普通 display 更重 |
| **卡片标题** | `typography.titleMediumEmphasized` | 列表里每项都能有自己的重量 |
| **数值** | `typography.displaySmallEmphasized` | 数字更有分量 |

### 3.2 让 Emphasized 真正生效

`Typography` 构造时不传 Emphasized 参数，它们会退化成普通 slot。
**必须显式设置**：

```kotlin
val AppTypography = Typography(
    displayLarge = TextStyle(fontFamily = AppFont, fontWeight = FontWeight.Bold),
    displayLargeEmphasized = TextStyle(
        fontFamily = AppFont,
        fontWeight = FontWeight.ExtraBold,       // ← 比普通档更重
        letterSpacing = (-0.02).em,              // ← 更紧
    ),
    // ...其余 28 个 slot
)
```

### 3.3 权重阶梯（自动往上加一档）

komi-store 的做法（`emphasized()`）——**不手写 30 个值**，写一个权重阶梯：

```kotlin
private val Weights = listOf(
    FontWeight.Medium,
    FontWeight.Bold,
    FontWeight.ExtraBold,
)

fun TextStyle.emphasized(): TextStyle {
    val step = Weights.indexOf(fontWeight)
    return if (step in 0 until Weights.lastIndex) {
        copy(fontWeight = Weights[step + 1])
    } else {
        this
    }
}
```

然后：

```kotlin
Typography(
    displayLarge = display,
    displayLargeEmphasized = display.emphasized(),
    headlineLarge = display,
    headlineLargeEmphasized = display.emphasized(),
    // ...
)
```

**一行定义整套 30 档**——这就是为什么它能维护得动。

---

## 4. 字重阶梯：Expressive 的真正杠杆

普通 M3 只有 Regular / Medium / Bold 三档。
Expressive 需要**更极端的两端**：

```
Normal → Medium → SemiBold → Bold → ExtraBold → Black
```

规则：
- **标题端重到底**（Bold / ExtraBold）
- **正文端轻到底**（Regular / Medium）
- **中间地带留给 UI 元素**（SemiBold）

```kotlin
private val AppTypography = Typography(
    displayLarge = TextStyle(fontWeight = FontWeight.ExtraBold, fontSize = 32.sp, lineHeight = 40.sp),
    displayLargeEmphasized = TextStyle(fontWeight = FontWeight.Black, fontSize = 32.sp, lineHeight = 40.sp, letterSpacing = (-0.02).em),
    headlineLarge = TextStyle(fontWeight = FontWeight.ExtraBold, fontSize = 24.sp, lineHeight = 32.sp),
    titleLarge = TextStyle(fontWeight = FontWeight.ExtraBold, fontSize = 20.sp, lineHeight = 28.sp),
    titleMedium = TextStyle(fontWeight = FontWeight.Bold, fontSize = 16.sp, lineHeight = 24.sp),
    bodyMedium = TextStyle(fontWeight = FontWeight.Medium, fontSize = 14.sp, lineHeight = 20.sp),
    bodySmall = TextStyle(fontWeight = FontWeight.Medium, fontSize = 12.sp, lineHeight = 16.sp),
    labelLarge = TextStyle(fontWeight = FontWeight.Bold, fontSize = 16.sp, lineHeight = 24.sp),
    labelMedium = TextStyle(fontWeight = FontWeight.Bold, fontSize = 12.sp, lineHeight = 16.sp),
)
```

> **注意这里的 size**：display 只有 32sp，不是 M3 默认的 57sp。
> **Expressive 的字阶比 MD3 紧凑**——它靠**重量**拉开层级，不靠尺寸。
> 这一点你的 kit 完全没提，是"照着做但看着不像"的重要原因之一。

---

## 5. 字体：Expressive 的默认是"有性格的"

你的 kit 说"不接受 `FontFamily.Default` 当设计选择"，但**没给替代方案**。

Expressive 项目通常这样选：

| 性格 | 字体 | 适合 |
|---|---|---|
| 圆润亲和 | Nunito / Quicksand / Poppins | 工具类、消费类 |
| 几何现代 | Outfit / Space Grotesk / Sora | 科技、内容类 |
| 编辑感 | Playfair Display / Fraunces | 阅读类 |
| 等宽点缀 | Geist Mono / JetBrains Mono | 开发者工具（只用于 Mono 角色） |

**规则：展示字体 + 正文字体，最多两族。**
第三族只给 `Mono` 角色用（且只用于数字/代码）。

```kotlin
val AppTypography = Typography(
    displayLarge = TextStyle(fontFamily = DisplayFont, fontWeight = FontWeight.ExtraBold, ...),
    bodyMedium = TextStyle(fontFamily = BodyFont, fontWeight = FontWeight.Medium, ...),
    labelMedium = TextStyle(fontFamily = MonoFont, fontWeight = FontWeight.Normal, ...),
)
```

---

## 6. 常见错误

| 错误 | 后果 | 改法 |
|---|---|---|
| 只用 15 个 slot | 丢掉一半表达力 | 显式设置 30 个 |
| Emphasized 不显式设置 | 退化成普通档 | `Typography(...)` 里全部给值 |
| 用默认 M3 字号（display 57sp） | 又大又散，不像 Expressive | 压到 32sp 上下，靠重量分层 |
| 字重只用 Regular/Medium/Bold | 层级拉不开 | 两端取极值（ExtraBold / Black） |
| AI 直接选 slot | 随机、不一致 | 给它语义角色 |
| 每个 slot 单独调字号 | 节奏乱 | 统一在 Theme 里定，业务代码只选角色 |
