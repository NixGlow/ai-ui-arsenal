# 主题系统：深浅色、动态取色与调色板风格

> 这份回答三个问题：
> 1. 正式产品到底做"跟随系统深浅色"还是"自定义配色"？——**都做，但分工不同。**
> 2. 别人说的"黄金三分法"在配色里指什么？——**60-30-10 面积法则**（三分法是构图，不是配色）。
> 3. ObtainX 那种主题设置页怎么落地？——**模式 / 色源 / 风格 / 表面着色 / 视觉效果** 五层拆开。

---

## 1. 先纠正一个名词

配色里的"黄金三分法"通常指 **60-30-10**：

| 面积 | 角色 | 在本 kit 里对应 |
|---|---|---|
| 60% | 主背景 / 大面积中性色 | `background` `surface` `surfaceContainerLow` `surfaceContainer` |
| 30% | 支撑层 / 次级容器 | `surfaceContainerHigh` `surfaceContainerHighest` `surfaceVariant` `secondaryContainer` `tertiaryContainer` |
| 10% | 强调 / 状态 | `primary` `primaryContainer` `error` `errorContainer` |

它不是精确的像素比例，而是**视觉重量预算**。`ui-gate.sh` 只硬卡"强调色面积 ≤10%"；
60/30 的分配靠界面判断，不靠脚本。

> 构图里的"三分法"是九宫格交点，和配色不是一回事。别把两个词混着用。

---

## 2. 主题决策树

```
① 跟随系统深浅色？        默认是。产品应该同时有 light / dark 两套。
② 深色用纯黑？            可选项。OLED 省电/对比更强，但层级更难做。
③ 色源跟壁纸还是品牌色？  品牌优先 → 关动态取色；系统感优先 → 开动态取色。
④ 选哪种 palette style？  tonal / neutral / vibrant / expressive（见 §3）。
⑤ 表面着色强度？          0 = 中性；30~60 = 有品牌气息；100 = 强着色。
⑥ 减少视觉效果？          跟随系统"移除动画"；装饰性渐变/模糊可关。
```

**"深浅色"不是和"自定义配色"二选一。** 正确做法是：

- 自定义配色提供 **light + dark 两套**；
- 动态取色是**可选的第三态**，开启后壁纸接管；
- 纯黑、表面着色、减少视觉效果是**同一套配色上的开关**，不是四套主题。

这也是 ObtainX 设置页的结构：上面选模式和色源，下面调风格与强度。

---

## 3. 四种调色板风格

| 风格 | chroma | 适合 | 风险 |
|---|---|---|---|
| `tonal`（色调斑点） | 中 | 大多数产品，默认 | 无 |
| `neutral`（中性） | 低 | 内容/阅读/工具，信息优先 | 容易显得没性格 |
| `vibrant`（鲜艳） | 高 | 消费/营销/年轻产品 | 大面积使用会疲劳 |
| `expressive`（表现力） | 高 + 次色/第三色错开色相 | 品牌强、记忆点 | 必须控制强调色面积 |

> 本 kit 的 `palette.py` 用 OKLCH 近似 Material 的 HCT 风格，**不是逐位复刻**；
> 角色结构与 tone 骨架一致，适合做设计评审和 fallback。要严格 HCT 需接
> `material-color-utilities`。

生成命令：

```bash
# 四种风格 × 浅/深，输出可直接粘贴的 PersonalityColors
python3 android/scripts/palette.py --preset blue --style tonal  --mode light --emit kotlin
python3 android/scripts/palette.py --preset blue --style neutral --mode dark  --emit kotlin
python3 android/scripts/palette.py --preset orange --style vibrant --mode dark --pure-black --emit kotlin
python3 android/scripts/palette.py --preset purple --style expressive --surface-tint 60 --report
```

---

## 4. ObtainX 设置项怎么拆

| 设置项 | 含义 | 本 kit 的落点 |
|---|---|---|
| 跟随系统 / 浅色 / 深色 | 模式三态 | `AppTheme(darkTheme = ...)`；"跟随系统"用 `isSystemInDarkTheme()` |
| 使用纯黑深色主题 | 深色底变 `#000000` | `palette.py --pure-black` 生成纯黑深色板 |
| 强调色与动态颜色来源 | 壁纸取色 / 品牌色 / 预设色 | `dynamicColor` 开关；预设用 `--preset` |
| 调色板风格 | tonal / neutral / vibrant / expressive | `palette.py --style`；运行时可切换预生成色板 |
| 表面着色强度 | 主色对卡片的着色 | `palette.py --surface-tint 0-100` |
| 渐变背景 | 背景装饰 | 默认关；开启时只能做低对比渐变，不能压过内容 |
| 渐进模糊 | 滚动边缘模糊 | 默认关；低端机/减少视觉效果时关 |
| 应用页面匹配图标颜色 | 图标主题色跟随 | 用 `primary` 派生，不要另造一套色 |
| 减少视觉效果 | 降级装饰 | 跟随系统"移除动画"；关渐变/模糊/无限动效 |

### 4.1 不要做的

- 不要给用户一个**任意取色器**：对比度会失控，`on*` 角色无法保证 AA。
- 不要把"纯黑"做成第三套完整配色：它只是深色板的表面替换。
- 不要让"表面着色强度"改变文字色：只动着色，不动 `on*` 的对比骨架。
- 不要同时开"渐变背景 + 渐进模糊 + 高饱和强调色"：三件事叠加会把层级吃掉。

---

## 5. 推荐默认值

| 产品类型 | 默认风格 | 表面着色 | 动态取色 | 装饰 |
|---|---|---:|---|---|
| 工具 / 后台 | `tonal` | 0~20 | 关 | 无渐变、无模糊 |
| 消费 / 内容 | `tonal` 或 `vibrant` | 30~60 | 可选 | 一屏一个记忆点 |
| 品牌 / 营销 | `expressive` | 40~80 | 关 | 允许渐变，但只做背景 |
| 系统 / 设置 / 金融 | `neutral` | 0 | 关 | 几乎无装饰 |

Tool 人格就是"工具类"的默认：`tonal` + 低着色 + 无渐变。
Classic 可以放宽到 `vibrant` + 40 左右，但仍然只保留一个强调色相。

---

## 6. 与 Personality / AppTheme 的接线

`palette.py` 产出的是**静态色板**，运行时不需要 HCT 库：

1. 为每个 `style × mode` 预生成一份 `PersonalityColors`；
2. 用 `enum class PaletteStyle` + `ThemeConfig` 选择；
3. `AppTheme` 仍然走 `personality.colors.toColorScheme(dark = ...)`；
4. 纯黑/着色强度在生成阶段解决，运行时不 blend。

```kotlin
enum class PaletteStyle { Tonal, Neutral, Vibrant, Expressive }

data class ThemeConfig(
    val style: PaletteStyle = PaletteStyle.Tonal,
    val dark: Boolean = false,          // 在 Composable 里传 isSystemInDarkTheme()
    val pureBlack: Boolean = false,
    val dynamicColor: Boolean = false,
)

// 预生成的四套 × 两模式，按 config 取
val colors = when (config.style) {
    PaletteStyle.Tonal -> if (config.dark) toolDarkColors() else toolLightColors()
    // ... 其余三套由 palette.py 生成后放进来
}
```

> 动态取色开启时，`dynamicLight/DarkColorScheme(context)` 优先，
> 人格色板不生效——这和现有 `AppTheme` 的取舍一致。

---

## 7. 验收

- `palette.py --check`：现有四套色板成对对比度全部 ≥ AA。
- 四种 style × 两种 mode：各 33 角色、成对校验通过。
- 纯黑深色：`background == #000000`，容器仍有 5~22 的微差。
- 表面着色：100% 时表面 chroma 明显高于 0%，但文字对比度不降。
- 60-30-10：强调色面积 ≤10%，一屏不超过一个强调色相。
- 减少视觉效果：系统移除动画时，装饰动效与模糊全部降级。
