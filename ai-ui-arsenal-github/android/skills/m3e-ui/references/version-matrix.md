# material3 版本矩阵（唯一事实源）

> 本文件是整个 kit 关于 material3 版本要求的**唯一出处**。
> 其它文档（SKILL.md / CLAUDE.md / golden-screen.kt）只引用这里，不要各写各的。
>
> 改版本要求时，**只改这个文件**，然后同步下面「引用点」清单。

## 一、本 kit 实测通过的组合

这是 v3.1 的验证结论——**真实 Compose 工程 BUILD SUCCESSFUL + Paparazzi 真像素渲染**：

| 项 | 值 |
|---|---|
| material3 | **1.5.0-alpha15** |
| compose（ui） | 1.11.4 |
| Kotlin | **2.3.21** |
| AGP | 8.6.0 |
| Gradle | 8.7 |
| compileSdk | **36** |
| JDK | **21** |
| Paparazzi | 2.0.0-alpha05.1 |

三条容易踩的坑（都是实测踩出来的）：

1. **Paparazzi 2.0.0-alpha05.1 是用 Kotlin 2.3.0 编译的** → 项目 Kotlin 必须是 **2.3.x**，
   用 2.2.x 会报插件不兼容。alpha01 版本不支持 compileSdk 36。
2. **Kotlin 2.3 不能再用 `kotlinOptions.jvmTarget`** →
   要写成 `kotlin { compilerOptions { jvmTarget.set(...) } }`，否则直接报错。
3. **material3 1.5.0-alpha15 的 POM 指向不存在的 activity-compose 1.11.0-alpha06** →
   要加 `resolutionStrategy.force("androidx.activity:activity-compose:1.10.1")`。

## 二、各版本门槛

| material3 | MaterialShapes | 30 槽 Emphasized | segmented | minCompileSdk | min AGP |
|---|---|---|---|---|---|
| 1.3.x | ❌ | ❌ | ❌ | 34 | 8.x |
| 1.4.0 | ❌ | ❌ | ❌ | 35 | 8.6.0 |
| **1.5.0-alpha15** | ✅ 35 个 | ✅ | ✅ | **35** | 8.6.0 |
| **1.5.0 stable** | ✅ | ✅ | ✅ | **37** | **9.1.0** |

## 三、怎么给用户选

| 用户的情况 | 建议 |
|---|---|
| 已有项目，compileSdk 35 / AGP 8.x | 用 **1.5.0-alpha15**。API 面与 stable 一致，门槛低，实测可跑 |
| 新项目，能升工具链 | 用 **1.5.0 stable**，compileSdk 37 + AGP 9.1.0 |
| compileSdk 34 及以下 | 用不了 Expressive。要么升 compileSdk，要么退到 `md3-ui` |

⚠️ **不要张口就要 AGP 9.1.0**。
很多项目升不动 AGP 大版本，而 alpha15 的 API 面和 stable 一致——
把 alpha15 铺给用户，比让用户为了一个 UI 库升构建工具现实得多。

⚠️ **也不要说"material3 1.5.0 需要 Kotlin 2.2+"**——
实测用的是 2.3.21，而且 Paparazzi 这条链要求 2.3.x。

## 四、引用点（改动时同步这几处）

| 文件 | 写的是什么 |
|---|---|
| `m3e-ui/SKILL.md` 的 `metadata.stack` | 门槛（stable 37 / AGP 9.1.0）+ 实测组合 |
| `compose-ui/SKILL.md` 的 `metadata.stack` | Kotlin / BOM 版本 |
| `android/CLAUDE.md` §2 技术栈 | 项目实际用的版本 |
| `m3e-ui/references/golden-screen.kt` 文件头 | 版本要求注释 |
| `m3e-ui/references/expressive-shapes.md` 的版本表 | 门槛表 |
| `templates/m3e-demo-project/README.md` 的版本表 | 门槛表 |

## 五、API 事实（material3 1.5.0 字节码反查得出，不是凭记忆）

1. **`MaterialExpressiveTheme` 不存在**（1.5.0 也没有）。
   官方入口是带 `motionScheme` 参数的 `MaterialTheme` 重载。
2. **`MaterialShapes.X` 是 `RoundedPolygon` 不是 `Shape`** → 当 Shape 用必须 `.toShape()`，
   且 `toShape()` 是 `@Composable`（有 Composer 参数）。
3. **`ListItem` 没有 `shapes` 参数** → 分段列表用 **`SegmentedListItem`**，
   参数序 `(onClick, shapes, modifier, enabled, leadingContent, …, content)`，
   主内容槽叫 `content` 不叫 `headlineContent`。
4. `MaterialShapes` 具名形状**共 35 个**（Companion 上的 getter）。
5. `Typography` 在 1.5.0 是 **30 个 slot**（15 常规 + 15 `Emphasized`），
   构造参数序：displayLarge…labelSmall，然后 displayLargeEmphasized…labelSmallEmphasized。
6. `Shapes` 8 参数：`extraSmall, small, medium, large, extraLarge, largeIncreased,
   extraLargeIncreased, extraExtraLarge`。
7. `MotionScheme` 6 个 spec（default/fast/slow × spatial/effects），
   工厂 `MotionScheme.expressive()`。
8. `Morph` 来自 `androidx.graphics:graphics-shapes`（**material3 不自带**），
   构造 `Morph(RoundedPolygon, RoundedPolygon)`。
