# MD3 与 M3E：到底差在哪，怎么选

两者都是 Material 3，**M3E 是 MD3 的超集**（新增表情化组件、形变动效、弹簧物理）。差别不在配色，在"表达强度"。

## 一眼对照

| 维度 | MD3（经典） | M3E（Expressive） |
|---|---|---|
| 主题入口 | `MaterialTheme` | `MaterialTheme` + `motionScheme` 参数 |
| 动效模型 | 时长 + 缓动曲线 | `MotionScheme` 弹簧物理（spatial / effects 两种 spec） |
| 形状 | 5 档固定圆角 | 35 个 `MaterialShapes` 预设 + `Morph` 形变 |
| 字重 | 标准 5 档字阶 | 增加 emphasized 字重变体（同一字阶更重） |
| 主按钮 | `Button` | `Button` / `SplitButton` / `ButtonGroup` / `FloatingActionButtonMenu` |
| 悬浮操作 | `FloatingActionButton` | `HorizontalFloatingToolbar` / `VerticalFloatingToolbar` |
| 加载 | `CircularProgressIndicator` | `ContainedLoadingIndicator` / `WavyLinearProgressIndicator` |
| 底部导航 | `NavigationBar` | `NavigationBar` + `ShortNavigationBar`（高度更矮） |
| 顶栏 | `TopAppBar` 系列 | 同左 + 更大字号与滚动形变 |
| 调色板函数 | `lightColorScheme()` / `darkColorScheme()` | `expressiveLightColorScheme()`，**没有 dark 版本** |
| 最低 material3 | 1.2 | 1.5（多数 API 需 `@OptIn(ExperimentalMaterial3ExpressiveApi::class)`） |

## 选择建议

| 情况 | 选 |
|---|---|
| 工具类 / 效率类 App，信息密度高 | MD3。M3E 的大圆角和大间距会浪费屏幕 |
| 消费类 / 社交 / 内容型，要"有情绪" | M3E。形变和弹簧是它的价值所在 |
| 要兼容 Android 10 以下的老设备 | MD3。M3E 组件在低版本上降级表现不稳定 |
| 团队没有设计资源 | MD3。M3E 用不好会显得"过度活泼" |
| 已经从 M3E 起步 | 不要回退。混用两套主题入口会出双层 Surface |

## 迁移注意（MD3 → M3E）

1. 给 `MaterialTheme` 加 `motionScheme = MotionScheme.expressive()` 参数。
   **material3 没有 `MaterialExpressiveTheme` 这个函数**（1.5.0 也没有）——
   旧教程里"换主题入口"的说法照抄会编译不过。
2. 删掉所有手写 `tween(...)`：改用 `MaterialTheme.motionScheme.defaultSpatialSpec<Float>()`。
3. 深色分支必须改成 `darkColorScheme()`——`expressiveDarkColorScheme()` 不存在，这是社区技能里最常见的错误。
4. 形状从 `RoundedCornerShape(16.dp)` 换成 `MaterialTheme.shapes.large`，再考虑 `MaterialShapes`。
5. 逐个替换组件：`Button` 组 → `SplitButton` / `ButtonGroup`；FAB → `FloatingToolbar`。
6. **不要一次性全换**。一次改一个屏幕，每改完跑一次 lint + 截图。

## 反过来的坑（M3E → MD3）

如果你接手的是 M3E 项目但 material3 版本被降级，编译会报一堆 `Unresolved reference`。此时不要"手写一个假的 SplitButton"——直接用 MD3 的 `Button` + `OutlinedButton` 组合，并告知用户这是降级方案。
