# Expressive 形状：从「换个圆角」到「会呼吸的形状」

> 本文所有 API 名称经 **androidx.compose.material3:1.5.0** 真实 AAR 字节码核实。
> 依赖：`androidx.graphics:graphics-shapes`（提供 `Morph`，**不是 material3 自带**）。

---

## 0.5 版本对照（先看这个，不然代码编译不过）

| material3 | MaterialShapes | 30 槽 Emphasized | segmented 列表 | minCompileSdk | min AGP |
|---|---|---|---|---|---|
| 1.3.x | ❌ | ❌ | ❌ | 34 | 8.x |
| 1.4.0 | ❌ | ❌ | ❌ | 35 | 8.6.0 |
| **1.5.0-alpha15** | ✅ 35 个 | ✅ | ✅ | **35** | 8.6.0 |
| 1.5.0-alpha20+ | ✅ | ✅ | ✅ | 37 | 9.1.0 |
| **1.5.0 stable** | ✅ | ✅ | ✅ | **37** | **9.1.0** |

**想要完整 Expressive（stable），compileSdk 必须到 37、AGP 到 9.1.0。**
本地验证可以用 `1.5.0-alpha15`——API 面与 stable 一致，compileSdk 36 上实测可跑。

📋 完整版本矩阵与实测组合见 `references/version-matrix.md`（唯一事实源）。

> ⚠️ **material3 没有 `MaterialExpressiveTheme` 这个函数**（1.5.0 也没有）。
> 官方入口是带 `motionScheme` 参数的 `MaterialTheme` 重载。

---

## 0. 三层形状，不要混

Compose 里"形状"有三层，用错层是 AI 最常见的降质：

| 层 | 是什么 | 什么时候用 |
|---|---|---|
| **① 容器形状** | `MaterialTheme.shapes.*`（圆角刻度） | 卡片、Surface、输入框、对话框 |
| **② 表达形状** | `MaterialShapes.*`（40+ 具名形状） | 焦点载体、状态形变、签名元素 |
| **③ 形变** | `Morph(A, B)` + 自定义 `Shape` | 状态切换（按下/选中/加载） |

**你的 kit 原来只教第 ① 层，第 ② ③ 层只在禁令里出现过一次。**

---

## 1. 第 ① 层：容器形状刻度

`MaterialTheme.shapes` 有 **5 档基础 + 3 档 Increased**（1.5.0 实测）：

```
extraSmall   small   medium   large   extraLarge   extraExtraLarge
largeIncreased   extraLargeIncreased
```

> **Increased 是 Expressive 特有的。** 它们不是"更大的圆角"，
> 而是**形状语言变了**——曲线更饱满，整个 App 立刻"不一样"。
> M3E 项目默认应该用 Increased 档。

```kotlin
val AppShapes = Shapes(
    extraSmall  = RoundedCornerShape(4.dp),
    small       = RoundedCornerShape(8.dp),
    medium      = RoundedCornerShape(16.dp),
    large       = RoundedCornerShape(24.dp),
    extraLarge  = RoundedCornerShape(32.dp),
    // Expressive 的 Increased 档
    extraLargeIncreased = RoundedCornerShape(40.dp),
    largeIncreased      = RoundedCornerShape(32.dp),
)
```

**关键：不同容器用不同档，不要统一一个值。** ObtainX 的分层：

| 容器 | 圆角 |
|---|---|
| 卡片 / tile | 24 |
| 对话框 | 28 |
| 输入框 / 列表项 | 16 |
| 底部弹层 | 顶部 28 |
| 按钮 | 药丸（全圆角） |
| FAB | 20 |

> **一屏里超过 3 种圆角 = 视觉噪声**（这条旧规则仍然成立），
> 但"3 种以内"和"只有 1 种"是两回事——**分层才对，全统一才是平庸**。

---

## 2. 第 ② 层：MaterialShapes 全谱

`MaterialShapes` 提供 40+ 具名形状（1.5.0 实测，从字节码提取）：

```
圆形系    Circle  Oval  Pill  SemiCircle  PointNRound  CornerRound100
多边形    Cookie4Sided  Cookie6Sided  Cookie7Sided  Cookie9Sided  Cookie12Sided
          Pentagon  Hexagon  Octagon  Diamond  Triangle  ClamShell
有机形    Heart  Flower  Clover4Leaf  Clover8Leaf  Ghostish  Puffy  PuffyDiamond
          PixelCircle  PixelTriangle  PuffyDiamond
爆发形    Burst  SoftBurst  Boom  Bun  Gem
方向形    Arch  Arrow  RotateNeg45  RotateNeg90  RotateNeg135  Slanted  Fan
其他      Distance  Gear  Pixels  Scene  Kiss  Tall  Slanted
```

### 2.1 选型决策表

| 场景 | 用这个 | 为什么 |
|---|---|---|
| **焦点载体**（一屏主角） | `Cookie9Sided` / `Cookie4Sided` / `SoftBurst` / `Flower` | 有辨识度的轮廓，一眼认得出 |
| **头像 / 图标底座** | `Circle` / `PixelCircle` | 圆形最稳，不抢戏 |
| **按钮** | `Pill` | 药丸 = 亲和；配按下形变最佳 |
| **卡片 / 容器** | 容器形状（① 层） | 卡片要稳，不要花 |
| **状态形变起点** | `Cookie9Sided` → `Circle` | 9 边形收成圆 = 明显但不夸张 |
| **加载 / 进度** | `SoftBurst` / `Burst` | 有"进行中"的意味 |
| **角标 / 徽章** | `Pill` / `Circle` | 小形状要克制 |

### 2.2 用法

```kotlin
// ✅ 正确
Modifier.clip(MaterialShapes.Cookie9Sided.toShape())
Modifier.background(color, MaterialShapes.SoftBurst.toShape())

// ❌ 错误：MaterialShapes.X 是 RoundedPolygon，不是 Shape
Modifier.clip(MaterialShapes.Cookie9Sided)   // 编译不过
```

> `toShape()` 定义在 `androidx.compose.material3` 包里（`MaterialShapesKt`），
> **import `androidx.compose.material3.toShape`**。
> material3 1.5.0 字节码确认：`MaterialShapesKt` 内含 `toPath` 与 `toShape`。
>
> ⚠️ **`toShape()` 是 `@Composable` 函数**（字节码里有 `Composer` 参数），
> 只能在 Composable 上下文里调。

---

## 3. 第 ③ 层：形变（Morph）

### 3.1 依赖

`Morph` **不在 material3 里**，是独立库：

```kotlin
// app/build.gradle.kts
dependencies {
    implementation("androidx.graphics:graphics-shapes:1.1.0")
}
```

### 3.2 MorphShape 实现（可直接抄）

`Morph` 不能直接当 `Shape` 用，需要自己包一层：

```kotlin
import androidx.compose.material3.toPath
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Matrix
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.graphics.shapes.Morph

/**
 * 一个 Morph 在某个进度上的形状。
 * 弹簧会过冲，所以轮廓自己夹在两端形状之间。
 */
class MorphShape(
    private val morph: Morph,
    private val progress: Float,
) : Shape {
    override fun createOutline(
        size: Size,
        layoutDirection: LayoutDirection,
        density: Density,
    ): Outline {
        val path = morph.toPath(progress = progress.coerceIn(0f, 1f))
        path.transform(Matrix().apply { scale(x = size.width, y = size.height) })
        return Outline.Generic(path)
    }
}
```

### 3.3 完整形变按钮（可直接抄）

**这是 Expressive 的核心手感**——形变不是装饰，是"我被按住了"的回答：

```kotlin
@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
fun MorphButton(
    icon: ImageVector,
    contentDescription: String,
    onClick: () -> Unit,
    containerColor: Color,
    contentColor: Color,
    modifier: Modifier = Modifier,
) {
    val haptics = LocalHapticFeedback.current
    val interaction = remember { MutableInteractionSource() }
    val pressed by interaction.collectIsPressedAsState()
    val press by animateFloatAsState(
        targetValue = if (pressed) 1f else 0f,
        animationSpec = MaterialTheme.motionScheme.defaultSpatialSpec(),
        label = "press",
    )
    val morph = remember { Morph(MaterialShapes.Cookie9Sided, MaterialShapes.Circle) }
    val shape = remember(morph, press) { MorphShape(morph, press) }

    Box(
        modifier = modifier
            .size(56.dp)
            .graphicsLayer {
                scaleX = 1f - 0.2f * press      // 整体下沉 20%
                scaleY = 1f - 0.2f * press
            }
            .shadow(6.dp, shape)
            .clip(shape)
            .background(containerColor)
            .clickable(
                interactionSource = interaction,
                indication = null,              // ← 关掉涟漪，用形变代替
                role = Role.Button,
                onClick = {
                    haptics.performHapticFeedback(HapticFeedbackType.Confirm)  // ← 触感
                    onClick()
                },
            ),
        contentAlignment = Alignment.Center,
    ) {
        Icon(
            imageVector = icon,
            contentDescription = contentDescription,
            tint = contentColor,
            modifier = Modifier.graphicsLayer { rotationZ = 180f * press },  // 图标转半圈
        )
    }
}
```

### 3.4 四要素（少了就不像 Expressive）

| 要素 | 做法 | 少了会怎样 |
|---|---|---|
| **形变** | `Morph(A, B)` + 自定义 `Shape` | 只是"换了个形状"，没有过程 |
| **缩放** | `graphicsLayer { scaleX = 1f - 0.2f * press }` | 形状变了但身体没参与 |
| **旋转** | `graphicsLayer { rotationZ = 180f * press }` | 少一点活泼，多一点呆板 |
| **触感** | `HapticFeedbackType.Confirm` | 手机上"没反馈"的感觉 |

**`indication = null` 是关键**：不要涟漪。形变本身就是反馈。
两个反馈叠加 = 脏。

---

## 3.5 列表的形状：`SegmentedListItem`

分段列表**不是** `ListItem` + 手写 Divider。

```kotlin
SegmentedListItem(
    onClick = { onClick(item.id) },
    shapes = ListItemDefaults.segmentedShapes(index = index, count = items.size),
    content = { Text(item.title) },          // ← 主内容槽叫 content
    leadingContent = { ... },
    supportingContent = { ... },
    trailingContent = { ... },
    colors = ListItemDefaults.segmentedColors(containerColor = surfaceContainer),
)
```

两个容易踩的坑：

1. **`ListItem` 没有 `shapes` 参数** —— 只有 clickable / selected / checked 三个重载有，
   而且那个重载的主内容槽叫 `content`，不叫 `headlineContent`。
2. **不要在外面再套一层同色 Surface** —— 套了之后项与项之间的细缝和首尾圆角
   跟容器同色，segmented 的几何全被吃掉，等于白用。

---

## 4. 形变该用在哪

| 场景 | 形变路径 | 备注 |
|---|---|---|
| 按钮按下 | `Cookie9Sided → Circle` | 经典的"按下就化" |
| chip 选中 | `Pill → Cookie9Sided` | 选中是个"事件"，值得变形 |
| 收藏 / 加星 | `Circle → Heart` | 有语义的方向性 |
| 加载中 | `Circle → SoftBurst` | 持续形变表示进行中 |
| 图片 → 进度环 | `Cookie4Sided → Circle` | 配缩放，图缩进环里 |

**不该形变的**：列表项、卡片、输入框、导航栏。
形变是给"状态突变"用的，滥用就成动画噪音。

---

## 5. 常见错误

| 错误 | 后果 | 改法 |
|---|---|---|
| `MaterialShapes.Cookie9Sided` 直接当 Shape | 编译失败 | 加 `.toShape()`，import `toShape` |
| 用了 `Morph` 但没引 `graphics-shapes` | 编译失败 | 加 `androidx.graphics:graphics-shapes:1.1.0` |
| `Morph` 直接传给 `Modifier.clip` | 编译失败 | 用 `MorphShape` 包一层 |
| 形变 + 涟漪同时开 | 视觉脏 | `indication = null` |
| 每屏都形变 | 像加载中 | 形变留给状态突变 |
| 容器形状全统一一个值 | 平庸 | 按容器类型分层（24/28/16/药丸） |
