@file:OptIn(androidx.compose.material3.ExperimentalMaterial3ExpressiveApi::class)

package com.example.ui.designsystem

import android.os.Build
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.MotionScheme
import androidx.compose.material3.dynamicDarkColorScheme
import androidx.compose.material3.dynamicLightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight

/**
 * 应用主题入口。
 *
 * 依赖：Compose BOM 2026.11.01（material3 1.5.0+）、Kotlin 2.3.x、compileSdk 36+
 * 详见 m3e-ui/references/version-matrix.md（唯一事实源）
 *
 * ── v3.1 关键修复：人格层真正接上线 ──────────────────────────────────
 * v3.0 的 AppTheme 写死了颜色（expressiveLightColorScheme / darkColorScheme）、
 * 写死了形状（AppShapes）、写死了字阶（AppTypography），
 * 只是把 personality 丢进 CompositionLocalProvider 就完事了。
 * 结果：**改了 Personality 的色板 / 圆角，界面一点不变**。
 *
 * 现在四件套全部由 Personality 提供：
 *   colorScheme ← personality.colors.toColorScheme()
 *   shapes      ← personality.shape.toShapes()
 *   typography  ← personality.typography
 *   motion      ← personality.motion（LocalPersonality）
 *
 * 换一份 Personality，整个 App 的观感跟着换，组件层一行不用改。
 *
 * ⚠️ **动态取色会接管配色**。
 * `dynamicColor = true` 时壁纸说了算，人格层的色板不生效——
 * 这不是 bug，是取舍。想要人格层生效，就保持 `dynamicColor = false`。
 */

/**
 * 人格档案。
 *
 * - [Tool] —— 工具类 App（IDE、面板、调试器、设置、效率工具）。信息密度优先、秩序感强。
 * - [Classic] —— 圆润亲和的消费类风格。
 */
enum class PersonalityProfile {
    Tool,
    Classic,
}

/**
 * 应用主题。
 *
 * @param darkTheme     跟随系统还是强制深色
 * @param dynamicColor  跟随壁纸取色（Android 12+）。**开启后人格层配色不生效**
 * @param personality   指定人格；null = 按 [profile] + [darkTheme] 取默认人格
 * @param profile       人格档案（只在 personality 为 null 时用）
 */
@Composable
fun AppTheme(
    darkTheme: Boolean = isSystemInDarkTheme(),
    dynamicColor: Boolean = false,
    personality: Personality? = null,
    profile: PersonalityProfile = PersonalityProfile.Tool,
    content: @Composable () -> Unit,
) {
    val context = LocalContext.current

    // 人格是整屏级决策，变化时要整个子树重组 → remember 缓存，别每次重组都新建。
    val p = personality ?: remember(darkTheme, profile) {
        when (profile) {
            PersonalityProfile.Tool ->
                if (darkTheme) toolPersonality(dark = true) else toolPersonality(dark = false)

            PersonalityProfile.Classic ->
                if (darkTheme) classicPersonality(dark = true) else classicPersonality(dark = false)
        }
    }

    val colorScheme = when {
        // 动态取色优先：Android 12+ 跟随壁纸。
        // 注意：这条分支下人格层的色板不生效（壁纸说了算）。
        dynamicColor && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S ->
            if (darkTheme) dynamicDarkColorScheme(context) else dynamicLightColorScheme(context)

        else -> p.colors.toColorScheme(dark = darkTheme)
    }

    MaterialTheme(
        colorScheme = colorScheme,
        // Expressive 的动效是弹簧物理，不是曲线缓动。
        // 全应用统一走这个，组件内部动画会自动继承。
        //
        // 注意：material3 没有 `MaterialExpressiveTheme` 这个函数——
        // 传 motionScheme 的重载就是官方 Expressive 主题入口。
        motionScheme = MotionScheme.expressive(),
        shapes = p.shape.toShapes(),
        typography = p.typography,
    ) {
        CompositionLocalProvider(LocalPersonality provides p) {
            content()
        }
    }
}

/**
 * M3E 的层级主要靠字重，不靠把字号调大。
 * 用这些扩展代替 `fontSize = 28.sp` 这类硬写。
 */
val androidx.compose.material3.Typography.emphasized: EmphasizedTypography
    get() = EmphasizedTypography(this)

class EmphasizedTypography(private val base: androidx.compose.material3.Typography) {
    val display get() = base.displayLarge.copy(fontWeight = FontWeight.Black)
    val headline get() = base.headlineMedium.copy(fontWeight = FontWeight.ExtraBold)
    val headlineSoft get() = base.headlineSmall.copy(fontWeight = FontWeight.Bold)
    val title get() = base.titleLarge.copy(fontWeight = FontWeight.Black)
    val titleSoft get() = base.titleMedium.copy(fontWeight = FontWeight.Bold)
}

/**
 * 统一动效取值。禁止在业务代码里写 tween(durationMillis = 300, easing = ...)。
 *
 * 这三档是 M3 Expressive 提供的；需要更细的档位（按压回弹等）
 * 用 `LocalPersonality.current.motion` 里的参数化弹簧。
 */
@Composable
fun motionSpatial() = MaterialTheme.motionScheme.defaultSpatialSpec<Float>()

@Composable
fun motionSpatialFast() = MaterialTheme.motionScheme.fastSpatialSpec<Float>()

@Composable
fun motionEffects() = MaterialTheme.motionScheme.defaultEffectsSpec<Float>()

/**
 * 把人格层的参数化弹簧变成 Compose 的 spring spec。
 *
 * 用法：`animateFloatAsState(targetValue = x, animationSpec = springSpec(personality.motion.bouncySpatialSpring))`
 */
@Composable
fun springSpec(spring: AppSpring): androidx.compose.animation.core.SpringSpec<Float> =
    androidx.compose.animation.core.spring<Float>(
        dampingRatio = spring.dampingRatio,
        stiffness = spring.stiffness,
    )

