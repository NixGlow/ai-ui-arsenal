# 新建 M3E 项目：起步模板

> 这不是"又一个 skill"，是一份**起步脚手架**。
> v1 里 `m3e-ui-kit` 和 `ai-ui-arsenal` 装同名 skill 会静默冲突，
> v2 把它的价值保留下来但去掉了 skill 身份，v3 补上了**人格层**。

## 用法

```bash
# 1. 建项目骨架（用 Android Studio 新建 Empty Activity 也可以）
# 2. 把 designsystem/ 拷到你的包路径下
cp -r templates/m3e-demo-project/designsystem \
      app/src/main/java/<你的包名>/ui/designsystem

# 3. 改 package
#    designsystem/AppTheme.kt 与 M3ETokens.kt 第一行的 package

# 4. 拷一份 DESIGN.md 模板到项目根
cp templates/DESIGN.md.template <项目根>/DESIGN.md

# 5. 建 reference/ 目录，把参考图放进去
mkdir -p <项目根>/reference

# 6. 装工具链
bash install.sh --track android --project
```

## 这个模板已经包含什么

| 文件 | 作用 |
|---|---|
| `designsystem/AppTheme.kt` | 主题入口（Expressive 调色板 + MotionScheme + **30 槽字阶** + Expressive 形状档） |
| `designsystem/Personality.kt` | **人格层**：色/形/字/动效四件套 + `LocalPersonality` |
| `designsystem/M3ETokens.kt` | 间距/图标/尺寸 Token + 语义色派生 |

### ⚠️ 版本要求（选错编译不过）

| material3 | MaterialShapes | 30 槽 Emphasized | segmented 列表 | minCompileSdk | min AGP |
|---|---|---|---|---|---|
| 1.4.0 | ❌ | ❌ | ❌ | 35 | 8.6.0 |
| **1.5.0-alpha15** | ✅ | ✅ | ✅ | **35** | 8.6.0 |
| **1.5.0 stable** | ✅ | ✅ | ✅ | **37** | **9.1.0** |

```kotlin
// app/build.gradle.kts
android { compileSdk = 37 }                       // 完整 Expressive 需要 37
dependencies {
    implementation("androidx.compose.material3:material3:1.5.0")
    implementation("androidx.graphics:graphics-shapes:1.0.1")  // Morph 依赖，不是 material3 自带
}
```

## 还需要你补的

### 1. 字体与人格

`AppTheme.kt` 默认用 `FontFamily.Default`（系统 Roboto）。
**这是"每个 App 都一样"的原因之一。** 换掉它：

```kotlin
private val AppTypography = Typography(
    displayLarge = TextStyle(fontFamily = FontFamily.SansSerif),  // ← 换成你的字体
    displayLargeEmphasized = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Black,
        letterSpacing = (-0.02).em,
    ),
    bodyLarge = TextStyle(fontFamily = FontFamily.SansSerif, lineHeight = 24.sp),
)
```

> ⚠️ **Emphasized 的 15 个 slot 必须显式给值**，不写就退化成普通档。
> 用 `DESIGN.md` 第 3 节「人格五件套」里定的字体和字重。

然后改 `Personality.kt` 的 `classicPersonality()`——色板、圆角刻度、字阶、弹簧参数
都在那一份里，改完整个 App 跟着变，组件层不用动。

### 2. 渲染后端（重要）

**没有渲染后端 = 没有回路 = 界面会一直是平庸的。**

Roborazzi（推荐，走 Robolectric，不顶 Kotlin 插件版本）：

```kotlin
// app/build.gradle.kts
plugins {
    id("io.github.takahirom.roborazzi") version "1.32.2"
}

dependencies {
    testImplementation("io.github.takahirom.roborazzi:roborazzi:1.32.2")
    testImplementation("io.github.takahirom.roborazzi:roborazzi-compose:1.32.2")
}
```

Paparazzi（1.3.5 会顶 kotlin-gradle-plugin 到 2.0.21；2.x 需要 **Java 21**）：

```kotlin
plugins { id("app.cash.paparazzi") version "2.0.0-alpha05.1" }   // 需要 Java 21 + Kotlin 2.3.x
```

然后写一个渲染入口（见 `android-ui-visual` skill 第 2.1 节）。

### 3. 渲染入口示例

```kotlin
// app/src/test/java/<pkg>/ScreenSnapshotTest.kt
@RunWith(AndroidJUnit4::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class ScreenSnapshotTest {

    @get:Rule val composeRule = createComposeRule()

    @Test fun home_light() {
        composeRule.setContent {
            AppTheme(dynamicColor = false) {
                HomeScreen(state = HomeUiState())
            }
        }
        composeRule.onRoot().captureRoboImage("build/ui-shots/home_light.png")
    }

    @Test fun home_dark() {
        composeRule.setContent {
            AppTheme(darkTheme = true, dynamicColor = false) {
                HomeScreen(state = HomeUiState())
            }
        }
        composeRule.onRoot().captureRoboImage("build/ui-shots/home_dark.png")
    }
}
```

### 4. 验收命令

```bash
./scripts/ui-render.sh          # 渲染 → build/ui-shots/
./scripts/ui-gate.sh build/ui-shots   # 度量门禁（退出码 0 = 达标）
```

然后**用 Read 工具看图**。度量只报异常点，图才给"为什么难受"。

## 目录清单

```
<项目根>/
├── DESIGN.md                    ← 视觉方向（必须有，含人格五件套）
├── reference/                   ← 参考图（人提供）
├── scripts/
│   ├── lint-ui.sh               ← 写法合规
│   ├── ui-render.sh             ← 渲染
│   ├── ui-gate.sh               ← 渲染门禁
│   ├── measure.py               ← 像素度量
│   └── test_measure.py          ← 度量自测
└── app/src/main/java/<pkg>/
    └── ui/
        ├── designsystem/        ← 从本模板拷贝
        ├── kit/                 ← 跨屏复用组件（每屏验收后冻结到这里）
        └── <feature>/           ← 屏级 Composable
```
