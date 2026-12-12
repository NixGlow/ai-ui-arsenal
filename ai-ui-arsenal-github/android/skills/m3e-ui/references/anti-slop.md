# 反模式清单（AI 高频产出，逐条对照修改）

> **这一份只放「脚本判不了、必须看图/看代码才知道」的条目。**
> 能自动判的（间距档数、渐变、硬编码颜色、圆角字面量、重心浮空……）
> 已经写进 `lint-ui.sh` 和 `ui-gate.sh`，**跑一次就有结论，不用读文档**。
> 完整可判定规则表见 `anti-slop-automated.md`（按需读）。
>
> 每条都是"AI 觉得没问题、人一眼看出廉价"的写法。

---

## 1. 标题区：大字号 + 加粗 + 下面垫一条 Divider

```kotlin
// ❌
Text("今日概览", fontSize = 28.sp, fontWeight = FontWeight.Bold)
HorizontalDivider(Modifier.padding(vertical = 12.dp))
```

```kotlin
// ✅ 用 AppBar 的语义层级，滚动时收起
MediumTopAppBar(
    title = { Text("今日概览") },
    scrollBehavior = TopAppBarDefaults.exitUntilCollapsedScrollBehavior(),
)
```

**为什么**：手写标题没有滚动行为、没有状态栏 inset 处理、字重与系统不一致。
Expressive 的层级靠 `headlineMedium`/`titleLarge` 的**语义**，不是靠 28.sp 这个数字。

---

## 2. 卡片内容：图标在左上角小方块里，标题在右，副标题在下一行

```kotlin
// ❌ AI 的默认构图
Card {
    Row(Modifier.padding(16.dp)) {
        Box(Modifier.size(40.dp).background(color, CircleShape)) { Icon(...) }
        Spacer(Modifier.width(12.dp))
        Column {
            Text(title, fontWeight = FontWeight.SemiBold)
            Text(subtitle, style = MaterialTheme.typography.bodySmall, color = onSurfaceVariant)
        }
    }
}
```

```kotlin
// ✅ 有语义的 ListItem，自带正确的间距与对齐
ListItem(
    headlineContent = { Text(title) },
    supportingContent = { Text(subtitle) },
    leadingContent = { Icon(icon, null) },
    trailingContent = { Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null) },
    tonalElevation = 1.dp,
)
```

**为什么**：`40.dp` 图标容器是 Material 2 的遗留审美；M3E 用 `ListItem` 的
segment 容器，不同 item 之间有微妙的分段感，而不是每张卡都是一座孤岛。

---

## 3. 空状态：一行灰字居中

```kotlin
// ❌
Box(Modifier.fillMaxSize(), Alignment.Center) {
    Text("暂无数据", color = Color.Gray)
}
```

```kotlin
// ✅
Column(
    Modifier.fillMaxWidth().padding(top = M3E.Spacing.hero),
    horizontalAlignment = Alignment.CenterHorizontally,
) {
    Icon(Icons.Outlined.Inbox, null, Modifier.size(48.dp),
        tint = MaterialTheme.colorScheme.onSurfaceVariant)
    Spacer(Modifier.height(M3E.Spacing.itemGap))
    Text("还没有内容", style = MaterialTheme.typography.titleMedium)
    Spacer(Modifier.height(4.dp))
    Text("创建第一个项目试试", style = MaterialTheme.typography.bodyMedium,
        color = MaterialTheme.colorScheme.onSurfaceVariant)
    Spacer(Modifier.height(M3E.Spacing.sectionGap))
    Button(onClick = {}) { Text("新建") }
}
```

空状态必须有：**图标 + 主文案 + 副文案 + 一个出口动作**。缺一不可。
（脚本只能判"底部留白太多"，判不了"有没有出口动作"——这条必须人看。）

---

## 4. 按钮堆砌

```kotlin
// ❌ 三个同权重按钮并排，用户不知道点哪个
Row { Button("保存"); OutlinedButton("取消"); TextButton("更多") }
```

只有一个主操作时：`Button`（filled）+ `TextButton`。
有主 + 相关次级操作时：`SplitButton`。
三个以上并列动作：`ButtonGroup` 或收进 `DropdownMenu`。

**一屏最多一个 filled Button。**

---

## 5. 动效缺失

症状：点击 chip 直接变色、展开直接出现、切换页面硬切。

```kotlin
// ✅ chip 选中要有形变
val shape by animateValueAsState(
    targetValue = if (selected) MaterialShapes.Cookie9Sided else MaterialShapes.Pill,
    // 用 Morph + motionScheme 的 spatial spec 驱动
)
```

至少保证三处有动效：**按压反馈、状态切换、页面/内容切换**。
全部走 `MaterialTheme.motionScheme`。

> "动效乱来"（手写 `tween`/easing）脚本会拦；**"动效缺失"脚本判不了**，只能自己保证。

---

## 6. 顶部"返回箭头 + 居中标题"的 iOS 味

Android 16 / M3E 下，页面内导航用 `TopAppBar` 的 `navigationIcon`（Material Symbols
的 `ArrowBack`，不是细 chevron），标题左对齐跟随 `titleLarge`。
居中标题只在 `CenterAlignedTopAppBar` 且确有设计理由时使用。

---

## 7. 一屏塞满：没有呼吸感

判定标准：把屏幕缩略成 200px 宽，还能不能一眼看出「主内容是什么」。

做不到就是信息密度过高。手法：
- 每屏保留至少一个 32.dp 以上的留白带（顶部或区块之间）
- 次要信息折叠进 `supportingContent` 或二级页面
- 数字/指标用 `displaySmall` 单独成块，不要和说明文字挤一行

---

## 8. 忘了深色模式与动态取色

```kotlin
// ✅ 必须
val colorScheme = when {
    dynamicColor && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S -> {
        val ctx = LocalContext.current
        if (dark) dynamicDarkColorScheme(ctx) else dynamicLightColorScheme(ctx)
    }
    dark -> darkColorScheme()
    else -> expressiveLightColorScheme()   // 注意：没有 expressiveDarkColorScheme()
}
```

Preview 里至少放 `@Preview(uiMode = UI_MODE_NIGHT_YES)` 一份。

> ⚠️ **但人格层要用的时候 `dynamicColor` 必须关**——
> 动态取色会接管配色，人格层的色板就不生效了。
> 用 `AppTheme(dynamicColor = false, profile = PersonalityProfile.Tool)`。

---

## 9. 图标底座墙

```kotlin
// ❌ 每一行都独立成卡，每行左边还套一个灰色圆角方块底座
Row {
    Box(Modifier.size(40.dp).background(color, CircleShape)) { Icon(...) }
    Column { Text(title); Text(subtitle) }
}
```

八行排下来是一堵灰墙。它干两件坏事：

1. **每一行都被抬到同样的重量**——真正的内容（标题后面的当前值）
   被挤到跟底座一样的视觉层级，于是焦点比掉到 ≈1。
2. **它把这一屏变成「模板设置页」**——Android 设置、微信设置、
   几乎所有国产 App 的设置页都是这个长相。

底座本身没有信息量：图标已经是灰的，底座只是再套一层灰。

> **改法**：**先合并容器**，让整组共享一个 Surface / segmented 容器；
> 底座本身**保留**。
>
> - 组共享一个容器 + 圆形 tonal 底座（`surfaceContainerHigh`）→ **对**
>   - komi-store 的设置页就是这个样子，它不是模板设置页。
> - 每行一张独立卡 + 灰方块底座 + 主色描边 → **错**
>   - 这才是"底座墙"，问题在**卡片化**和**底座权重**，不是底座本身。

**判定标准**（三条同时成立才是问题）：

| 条件 | 说明 |
|---|---|
| 底座颜色 == 文字颜色/同族 | 底座只是重复了一遍已有信息 |
| 底座是方角 + 高饱和描边 | 抢了内容的层级 |
| 每行独立成卡 | 容器不共享，层级全靠卡片撑 |

三条只中一条 → 正常设计，不必改。

**一行里唯一该被强调的是「标题 + 右侧当前值」，不是图标。**

---

## 10. 树形引导线太淡

```kotlin
// ❌ alpha 0.10 —— 基本看不见，等于没有
HorizontalDivider(color = onSurfaceVariant.copy(alpha = 0.10f))
```

树的层级关系是**靠引导线读出来的**。线淡到看不见，
用户就只能靠猜哪行属于哪行。

> **改法**：alpha ≥ 0.22。宁可深一点，不要没有。

---

## 11. 找参考图时的禁学清单

界面丑的根源往往不是写法，而是**参照物选错了**。

`android-design-direction/references/samples/SAMPLES.md` 里有：
- 参考图**准入的 4 条硬条件**（中性阶为主 / 单一强调色 / 网格对齐 / 有具体取舍）
- **明确禁入选**的样式清单（含所谓「新粗广主义」：超大粗黑标题 + 极粗描边 + 大面积高饱和色块 + 圆角拉到极端）
- 工具类 App 的**额外三条**（信息密度优先 / 形状收敛 / 层级靠中性色阶 + 边框而非阴影）

⚠️ **最危险的污染源是"Material 3 Expressive 展示 App"。**
网上搜这个词出来的几乎全是浮夸作品。别用它们当靶子。

---

## 附：还有哪些能自动判？

间距档数、Divider 滥用、圆角字面量、硬编码颜色、渐变、模糊、
重心浮空、"声明 M3E 却没用 Expressive"——**这些跑 `lint-ui.sh` / `ui-gate.sh` 就有结论**，
完整表格在 `anti-slop-automated.md`。
