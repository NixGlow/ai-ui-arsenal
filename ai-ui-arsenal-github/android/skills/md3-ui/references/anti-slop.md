# MD3 反模式清单

> 这些是“看起来像 MD3、实际是模板货”的高频写法。
> 每条都给替代方案；不确定时回到 `golden-screen.kt`。

## 颜色

| ❌ 反模式 | 为什么错 | ✅ 改成 |
|---|---|---|
| `Color.White` / `Color.Black` / `Color.Gray` | 深色模式直接翻车 | `MaterialTheme.colorScheme.*` |
| `onSurface.copy(alpha = 0.6f)` 当次要文字 | 对比度不可控，深色下发灰 | `onSurfaceVariant` |
| 所有文字都用 `primary` | 强调失效，整屏发蓝 | 只有主操作/选中态用 `primary` |
| 自造 `Color(0xFF...)` | 破坏主题/动态取色 | `colorScheme` 或 `designsystem/` 派生 |
| 用 `surfaceContainerHighest` 当页面底 | 层级过重，卡片浮不起来 | 页面 `surface`，卡片 `surfaceContainer` |
| 动态取色 + 固定品牌 `primary` 并存 | 壁纸色覆盖品牌色 | 二选一：动态取色或固定色板 |

## 层级

| ❌ 反模式 | ✅ 改成 |
|---|---|
| `Modifier.shadow()` 做常规卡片 | `Card` + `surfaceContainer` |
| 卡片套卡片套卡片 | 最多两层；第三层用 `HorizontalDivider` 分组 |
| 用透明度堆层级 | `surfaceContainerLowest…Highest` |
| 一屏 4 种以上圆角 | 收敛到 2–3 种 shape |
| 每个区块都加 `tonalElevation` | 只有需要分离的容器加 |

## 组件

| ❌ 反模式 | ✅ 改成 |
|---|---|
| 自绘 `Row + Text` 冒充列表项 | `ListItem` |
| 3 个以上 filled `Button` | 1 个 `Button` + 其余 `TextButton` / `OutlinedButton` |
| `FilterChip` 当普通按钮 | 只用于筛选；操作用 `Button` |
| `SegmentedButton` 当底部导航 | 导航用 `NavigationBar` |
| `NavigationBar` 超过 5 项 | 拆成“更多”或改 `NavigationRail` |
| `NavigationBar` 隐藏 label | 除非图标语义绝对明确，否则保留 label |
| 每个页面都用 `CenterAlignedTopAppBar` | 二级页用 `TopAppBar`，首页再考虑居中 |
| 自绘 `AlertDialog` | 先用 `AlertDialog` / `BasicAlertDialog` |
| `TextField` 没有 label | 加 `label` 或 `placeholder` + `contentDescription` |

## 排版

| ❌ 反模式 | ✅ 改成 |
|---|---|
| `fontSize = 18.sp` | `MaterialTheme.typography.*` |
| 一屏 4 个字号层级 | 3 层：Hero / 主体 / 次要 |
| 正文用 `titleLarge` | 正文 `bodyMedium` / `bodyLarge` |
| 全大写英文当标题 | 用字重和字阶，不靠大小写 |

## 布局

| ❌ 反模式 | ✅ 改成 |
|---|---|
| 每个元素单独 `padding(vertical = 12.dp)` | 容器统一 `Arrangement.spacedBy` |
| 页面左右 padding 不统一 | 统一 `Md3.Spacing.screenH` |
| 内容被底部导航遮住 | 吃 `Scaffold` 的 `padding.calculateBottomPadding()` |
| 状态栏/导航栏再叠一层 padding | `Scaffold` 已处理 `contentWindowInsets` |
| 空状态一行灰字 | 图标 + 标题 + 说明 + 一个主操作 |

## 动效

| ❌ 反模式 | ✅ 改成 |
|---|---|
| 每个元素都加 `animateContentSize()` | 只给真正会变的容器 |
| 500ms 以上的常规过渡 | 150–300ms；大范围转场才更长 |
| 用 `LinearEasing` 做所有动画 | 进入 `FastOutSlowInEasing`，退出 `LinearOutSlowInEasing` |
| 忽略“移除动画”设置 | 尊重系统 animator scale / reduced motion |
| 在 MD3 项目里用 `MotionScheme` / `Morph` | 这是 M3E API；要么升级并切层，要么删掉 |
