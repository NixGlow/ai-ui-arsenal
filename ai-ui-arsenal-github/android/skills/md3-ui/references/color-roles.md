# MD3 色彩角色分配表

> 规则只有一句：**组件里不出现色值，只出现角色。**
> 下面解决的是第二层问题——"该用哪个角色"。

## 一、背景与容器（最容易用错的一组）

| 层级 | 角色 | 典型用途 |
|---|---|---|
| 0 | `surfaceContainerLowest` | 页面最底背景（列表页） |
| 1 | `surfaceContainerLow` | 次级容器、侧边面板 |
| 2 | `surfaceContainer` | 默认卡片 |
| 3 | `surfaceContainerHigh` | 悬浮卡片、选中行 |
| 4 | `surfaceContainerHighest` | 最上层、hover/按下态 |

判定：**同一屏里相邻两层必须差 ≥1 级**，否则看不出层级。

```kotlin
// ✅ 页面 → 卡片 → 卡片内选中行
Surface(color = colorScheme.surfaceContainerLowest) {
    Surface(color = colorScheme.surfaceContainer, shape = shapes.medium) {
        Surface(color = colorScheme.surfaceContainerHigh) { /* 选中行 */ }
    }
}

// ❌ 三层全用 surface，靠 shadow 硬撑
```

## 二、文字

| 内容 | 角色 | 字阶 |
|---|---|---|
| 页面标题 | `onSurface` | `headlineSmall` ~ `headlineMedium` |
| 区块标题 | `onSurface` | `titleMedium` |
| 正文 | `onSurface` | `bodyLarge` / `bodyMedium` |
| 次要说明、时间戳 | `onSurfaceVariant` | `bodySmall` |
| 弱提示、占位符 | `onSurfaceVariant` | `bodyMedium` |
| 错误文案 | `error` | `bodySmall` |
| 主按钮文字 | `onPrimary` | `labelLarge` |
| 容器上的文字 | `onXxxContainer` | 对应字阶 |

**降级只用 `onSurfaceVariant`，不要用 `onSurface.copy(alpha = 0.6f)`**——透明度在深色模式下对比度会不达标。

## 三、强调与操作

| 用途 | 角色 |
|---|---|
| 唯一主操作（filled 按钮） | `primary` / `onPrimary` |
| 选中态背景 | `primaryContainer` / `onPrimaryContainer` |
| 次要强调、链接 | `primary`（文字色） |
| 与主色形成对比的第二强调 | `tertiary` |
| 破坏性操作 | `error` / `onError` |
| 禁用态 | `onSurface.copy(alpha = 0.38f)`（这是唯一允许的透明度用法） |

## 四、边框与分隔

| 用途 | 角色 |
|---|---|
| 输入框边框（静息） | `outline` |
| 输入框边框（聚焦） | `primary` |
| 分隔线 | `outlineVariant` |
| 弱边框（卡片轮廓） | `outlineVariant` |

`outlineVariant` 的对比度不足以表达"可交互边界"，只能用于装饰性分隔线。

## 五、状态层（state layer）

MD3 的 hover / focus / pressed 是在**内容色上叠一层**，不是换色：

| 状态 | 叠加透明度 |
|---|---|
| hover | 0.08 |
| focus | 0.10 |
| pressed | 0.10 |
| dragged | 0.16 |

```kotlin
Modifier.clickable(...)  // 组件库已内置，不要自己写 indication
```

自己实现时：`contentColor.copy(alpha = 0.10f)` 叠在背景上，**不要**去改 `primary` 的色值。

## 六、动态取色

Android 12+ 默认开启动态取色，用户壁纸会改变全局色相。因此：

- 不要假设"主色是蓝色"。
- 需要固定品牌色的场景（如支付、会员），用 `primaryContainer` 而不是 `primary`，或关掉 `dynamicColor` 并显式传 `lightColorScheme(primary = ...)`。
- 任何依赖具体色相的图片、插画，都要在动态取色下再看一眼。

## 七、检查

1. 全文件搜 `Color(0x` / `Color.White` / `Color.Gray`：应为 0 命中（designsystem 除外）。
2. 全文件搜 `.copy(alpha`：只应出现在禁用态。
3. 数一数一屏用了几种 `surfaceContainer*`：应为 2–3 种，1 种说明层级没做，4 种以上过度。
