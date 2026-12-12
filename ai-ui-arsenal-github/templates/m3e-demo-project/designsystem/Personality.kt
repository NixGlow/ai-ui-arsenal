@file:OptIn(androidx.compose.material3.ExperimentalMaterial3ExpressiveApi::class)

package com.example.ui.designsystem

import androidx.compose.animation.core.Easing
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.FiniteAnimationSpec
import androidx.compose.animation.core.SpringSpec
import androidx.compose.animation.core.TweenSpec
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.material3.ColorScheme
import androidx.compose.material3.MaterialShapes
import androidx.compose.material3.Shapes
import androidx.compose.material3.toShape
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import androidx.graphics.shapes.RoundedPolygon

/**
 * 人格层（Personality）—— 一整套可整体切换的设计语言。
 *
 * 为什么需要这一层：
 * 一套固定 Token 只能产出"通用的正确"，也就是"说不上丑说不上乱但就是很难受"。
 * 人格层把 **色 / 形 / 字 / 动效** 绑成一份，
 * 换一份就是换一种视觉语言，组件层完全无感。
 *
 * ── v3.1 关键修复 ──────────────────────────────────────────────────────
 * v3.0 里 Personality 的**色 / 形 / 字三条全是空接线**：
 * AppTheme 只是把 personality 丢进 CompositionLocalProvider，
 * 颜色仍走 expressiveLightColorScheme()、形状仍走手写的 AppShapes、
 * 字阶仍走 AppTypography。结果是"改了色板和圆角，界面一点没变"。
 *
 * 现在四件套**全部真正接进 MaterialTheme**：
 *   colors     → toColorScheme()  → MaterialTheme.colorScheme
 *   shape      → toShapes()       → MaterialTheme.shapes
 *   typography → 直接给            → MaterialTheme.typography
 *   motion     → LocalPersonality  → 弹簧参数
 * 换一份 Personality，整个 App 的观感跟着换，组件层一行不用改。
 *
 * 用法：
 *   val personality = LocalPersonality.current
 *   Text(text = "标题", style = personality.type.display)
 *   Box(Modifier.background(personality.colors.surface, personality.shape.corner))
 */

// ---------------------------------------------------------------- 色

/**
 * 色板 —— M3 的全部颜色角色。
 *
 * 字段名与 M3 的角色名一一对应，`toColorScheme()` 直接把它们喂给
 * `lightColorScheme()` / `darkColorScheme()`，不会漏角色、不会串。
 *
 * 浅色/深色是**两套同结构的取值**（字段名相同、值不同），
 * 所以 `toColorScheme(dark)` 是一一映射，不需要分支补洞。
 */
@Immutable
data class PersonalityColors(
    val primary: Color,
    val onPrimary: Color,
    val primaryContainer: Color,
    val onPrimaryContainer: Color,
    val secondary: Color,
    val onSecondary: Color,
    val secondaryContainer: Color,
    val onSecondaryContainer: Color,
    val tertiary: Color,
    val onTertiary: Color,
    val tertiaryContainer: Color,
    val onTertiaryContainer: Color,
    val background: Color,
    val onBackground: Color,
    val surface: Color,
    val onSurface: Color,
    val surfaceVariant: Color,
    val onSurfaceVariant: Color,
    val surfaceContainerLowest: Color,
    val surfaceContainerLow: Color,
    val surfaceContainer: Color,
    val surfaceContainerHigh: Color,
    val surfaceContainerHighest: Color,
    val outline: Color,
    val outlineVariant: Color,
    val scrim: Color,
    val inverseSurface: Color,
    val inverseOnSurface: Color,
    val inversePrimary: Color,
    val error: Color,
    val onError: Color,
    val errorContainer: Color,
    val onErrorContainer: Color,
) {
    /** 状态层不透明度——状态色必须由主色派生，不能散落十六进制。 */
    val primaryTint: Color get() = primary.copy(alpha = 0.12f)
    val onPrimaryTint: Color get() = onPrimary.copy(alpha = 0.20f)
    val errorTint: Color get() = error.copy(alpha = 0.12f)
    val pressOverlay: Color get() = onSurface.copy(alpha = 0.10f)
    val disabledContent: Color get() = onSurface.copy(alpha = 0.38f)
    val disabledContainer: Color get() = onSurface.copy(alpha = 0.12f)
}

/** 色板 → M3 ColorScheme。字段一一对应，不会漏角色。 */
fun PersonalityColors.toColorScheme(dark: Boolean): ColorScheme {
    // 注意：这里必须显式写两个分支，不能把 ::lightColorScheme / ::darkColorScheme
    // 存成函数类型再用命名参数调用——Kotlin 不允许对函数类型使用命名参数。
    return if (dark) {
        darkColorScheme(
        primary = primary,
        onPrimary = onPrimary,
        primaryContainer = primaryContainer,
        onPrimaryContainer = onPrimaryContainer,
        secondary = secondary,
        onSecondary = onSecondary,
        secondaryContainer = secondaryContainer,
        onSecondaryContainer = onSecondaryContainer,
        tertiary = tertiary,
        onTertiary = onTertiary,
        tertiaryContainer = tertiaryContainer,
        onTertiaryContainer = onTertiaryContainer,
        background = background,
        onBackground = onBackground,
        surface = surface,
        onSurface = onSurface,
        surfaceVariant = surfaceVariant,
        onSurfaceVariant = onSurfaceVariant,
        surfaceContainerLowest = surfaceContainerLowest,
        surfaceContainerLow = surfaceContainerLow,
        surfaceContainer = surfaceContainer,
        surfaceContainerHigh = surfaceContainerHigh,
        surfaceContainerHighest = surfaceContainerHighest,
        outline = outline,
        outlineVariant = outlineVariant,
        scrim = scrim,
        inverseSurface = inverseSurface,
        inverseOnSurface = inverseOnSurface,
        inversePrimary = inversePrimary,
        error = error,
        onError = onError,
        errorContainer = errorContainer,
        onErrorContainer = onErrorContainer,
        )
    } else {
        lightColorScheme(
        primary = primary,
        onPrimary = onPrimary,
        primaryContainer = primaryContainer,
        onPrimaryContainer = onPrimaryContainer,
        secondary = secondary,
        onSecondary = onSecondary,
        secondaryContainer = secondaryContainer,
        onSecondaryContainer = onSecondaryContainer,
        tertiary = tertiary,
        onTertiary = onTertiary,
        tertiaryContainer = tertiaryContainer,
        onTertiaryContainer = onTertiaryContainer,
        background = background,
        onBackground = onBackground,
        surface = surface,
        onSurface = onSurface,
        surfaceVariant = surfaceVariant,
        onSurfaceVariant = onSurfaceVariant,
        surfaceContainerLowest = surfaceContainerLowest,
        surfaceContainerLow = surfaceContainerLow,
        surfaceContainer = surfaceContainer,
        surfaceContainerHigh = surfaceContainerHigh,
        surfaceContainerHighest = surfaceContainerHighest,
        outline = outline,
        outlineVariant = outlineVariant,
        scrim = scrim,
        inverseSurface = inverseSurface,
        inverseOnSurface = inverseOnSurface,
        inversePrimary = inversePrimary,
        error = error,
        onError = onError,
        errorContainer = errorContainer,
        onErrorContainer = onErrorContainer,
        )
    }
}

// ---------------------------------------------------------------- 形

/**
 * 形状人格 —— 圆角刻度 + 焦点载体形状。
 *
 * [focusShape] 是**具名形状**（MaterialShapes 里的一个），
 * 用作一屏焦点的载体（图标底座、主按钮、空状态图标底座……）。
 * 全 App 贯穿同一个具名形状 = 这就是"形状层面的签名元素"。
 *
 * 它存的是 `RoundedPolygon` 而不是 `Shape`：
 * `MaterialShapes.X` 是 RoundedPolygon，要当 Shape 用必须 `.toShape()`（@Composable）。
 * 存原类型，转换留到调用点，避免在 data class 里藏 Composable。
 *
 * 全谱见 `m3e-ui/references/expressive-shapes.md`。
 */
@Immutable
data class PersonalityShape(
    /** 卡片 / 容器圆角 */
    val corner: Dp,
    /** 紧凑容器圆角（列表项） */
    val cornerSmall: Dp,
    /** 按钮圆角 */
    val cornerButton: Dp,
    /** 输入框圆角 */
    val cornerField: Dp,
    /** 对话框圆角 */
    val cornerDialog: Dp,
    /** FAB 圆角 */
    val cornerFab: Dp,
    /** 顶部圆角（底部弹层） */
    val cornerSheet: Dp,
    /** 极小圆角（chip / 标签） */
    val cornerTight: Dp,
    /** 焦点载体用的具名形状 */
    val focusShape: RoundedPolygon = MaterialShapes.Circle,
) {
    /** 焦点载体的 Shape 版本（`toShape()` 是 @Composable，所以放在这里用）。 */
    @Composable
    fun focusShapeAsShape(): androidx.compose.ui.graphics.Shape =
        focusShape.toShape()
}

/** 形状人格 → M3 Shapes（8 档）。 */
fun PersonalityShape.toShapes(): Shapes = Shapes(
    extraSmall = androidx.compose.foundation.shape.RoundedCornerShape(cornerTight),
    small = androidx.compose.foundation.shape.RoundedCornerShape(cornerSmall),
    medium = androidx.compose.foundation.shape.RoundedCornerShape(corner),
    large = androidx.compose.foundation.shape.RoundedCornerShape(corner),
    extraLarge = androidx.compose.foundation.shape.RoundedCornerShape(cornerDialog),
    largeIncreased = androidx.compose.foundation.shape.RoundedCornerShape(cornerSheet),
    extraLargeIncreased = androidx.compose.foundation.shape.RoundedCornerShape(cornerSheet),
    extraExtraLarge = androidx.compose.foundation.shape.RoundedCornerShape(cornerSheet),
)

// ---------------------------------------------------------------- 字

/**
 * 字阶人格 —— 12 个**语义角色**，而不是 30 个 Material slot。
 *
 * 角色是"这套人格里，标题/正文/标签各长什么样"，
 * 业务代码用角色（`personality.type.display`），
 * MaterialTheme 里仍然是标准 30 slot（`MaterialTheme.typography.*`）。
 * 两边都在，谁方便用谁。
 */
@Immutable
data class PersonalityType(
    val display: TextStyle,
    val displayEmphasized: TextStyle,
    val screenTitle: TextStyle,
    val sectionTitle: TextStyle,
    val cardTitle: TextStyle,
    val body: TextStyle,
    val reading: TextStyle,
    val caption: TextStyle,
    val label: TextStyle,
    val labelSmall: TextStyle,
    val overline: TextStyle,
    val mono: TextStyle,
)

/**
 * 从 30 slot 字阶派生角色映射。
 *
 * 名字刻意不叫 `PersonalityType(...)`——那会和 data class 的构造器同名，
 * 虽然 Kotlin 允许，但读代码的人会分不清调的是哪个。
 */
fun personalityTypeOf(typography: Typography): PersonalityType = PersonalityType(
    display = typography.displayLarge,
    displayEmphasized = typography.displayLargeEmphasized,
    screenTitle = typography.headlineLarge,
    sectionTitle = typography.titleLarge,
    cardTitle = typography.titleMedium,
    body = typography.bodyMedium,
    reading = typography.bodyLarge,
    caption = typography.bodySmall,
    label = typography.labelLarge,
    labelSmall = typography.labelSmall,
    overline = typography.labelSmall.copy(
        fontWeight = FontWeight.Bold,
        letterSpacing = 0.08.em,
    ),
    mono = typography.labelMedium.copy(fontWeight = FontWeight.Normal),
)

// ---------------------------------------------------------------- 动效

/** 弹簧的两个参数。dampingRatio < 1 会过冲（回弹），= 1 不过冲。 */
@Immutable
data class AppSpring(
    val dampingRatio: Float,
    val stiffness: Float,
)

@Immutable
data class PersonalityMotion(
    val fastSpatialSpring: AppSpring,
    val defaultSpatialSpring: AppSpring,
    val bouncySpatialSpring: AppSpring,
    val fastEffectsSpring: AppSpring,
    val defaultEffectsSpring: AppSpring,
    val slowEffectsSpring: AppSpring,
    val shortMs: Int,
    val mediumMs: Int,
    val longMs: Int,
) {
    // ── 类型化取用入口 ────────────────────────────────────────────────
    // 只定义参数、不提供入口，等于 token 是死的：业务代码只能去碰
    // dampingRatio / stiffness 字面量，而 lint 又禁止手写 tween。
    // 下面这些 helper 让"用哪档弹簧 / 用多长时长"变成一个语义选择。
    fun <T> fastSpatial(): FiniteAnimationSpec<T> = fastSpatialSpring.spec()
    fun <T> defaultSpatial(): FiniteAnimationSpec<T> = defaultSpatialSpring.spec()
    fun <T> bouncySpatial(): FiniteAnimationSpec<T> = bouncySpatialSpring.spec()
    fun <T> fastEffects(): FiniteAnimationSpec<T> = fastEffectsSpring.spec()
    fun <T> defaultEffects(): FiniteAnimationSpec<T> = defaultEffectsSpring.spec()
    fun <T> slowEffects(): FiniteAnimationSpec<T> = slowEffectsSpring.spec()

    /** 即时反馈（按下、勾选）。只在弹簧不合适的场景用。 */
    fun <T> short(delayMillis: Int = 0, easing: Easing = FastOutSlowInEasing): TweenSpec<T> =
        tween(shortMs, delayMillis, easing)

    /** 状态转换（展开、弹层、切页签）。 */
    fun <T> medium(delayMillis: Int = 0, easing: Easing = FastOutSlowInEasing): TweenSpec<T> =
        tween(mediumMs, delayMillis, easing)

    /** 编排时刻（首屏入场、关键流程完成）。 */
    fun <T> long(delayMillis: Int = 0, easing: Easing = FastOutSlowInEasing): TweenSpec<T> =
        tween(longMs, delayMillis, easing)
}

private fun <T> AppSpring.spec(): SpringSpec<T> =
    spring(dampingRatio = dampingRatio, stiffness = stiffness)

// ---------------------------------------------------------------- 人格

/**
 * 一套完整的视觉语言。
 *
 * 四个轴：**色 / 形 / 字 / 动效**。
 * 换一份 = 换一种观感，组件层无感。
 */
@Immutable
data class Personality(
    val name: String,
    val colors: PersonalityColors,
    val shape: PersonalityShape,
    /** 30 个 Material slot —— 直接给 MaterialTheme.typography */
    val typography: Typography,
    /** 12 个语义角色 —— 业务代码 convenient 用法 */
    val type: PersonalityType,
    val motion: PersonalityMotion,
)

/**
 * 当前人格。在 Theme 里提供。
 *
 * 用 `staticCompositionLocalOf` 而不是 `compositionLocalOf`：
 * 人格是**整屏级别**的决策，变化时整个子树都要重组；
 * 而 `compositionLocalOf` 只让用到它的部分重组，会导致半屏旧值半屏新值。
 */
val LocalPersonality = staticCompositionLocalOf {
    classicPersonality(base = expressiveTypography(), dark = false)
}

/**
 * Classic —— 圆润亲和的工具类风格（保留的默认人格）。
 *
 * 取值参考 komi-store 的 Classic personality（Apache-2.0），
 * 但**色板是本 kit 自己定的**，不照抄任何项目的品牌色。
 */
fun classicPersonality(
    base: Typography = expressiveTypography(),
    dark: Boolean = false,
): Personality {
    val colors = if (dark) classicDarkColors() else classicLightColors()
    val shape = PersonalityShape(
        corner = 24.dp,
        cornerSmall = 16.dp,
        cornerButton = 20.dp,
        cornerField = 16.dp,
        cornerDialog = 28.dp,
        cornerFab = 20.dp,
        cornerSheet = 32.dp,
        cornerTight = 8.dp,
    )
    val motion = classicMotion()
    return Personality(
        name = "Classic",
        colors = colors,
        shape = shape,
        typography = base,
        type = personalityTypeOf(base),
        motion = motion,
    )
}

/**
 * Tool —— 工具类 App 的人格（信息密度优先，秩序感强）。
 *
 * 调性来源（不是抄配色，是抄**方法论**）：
 *   · 中性阶用**冷调微紫**而不是纯灰 —— 冷调更"安静"，纯灰偏脏
 *   · 背景与表面的差极小（实测只差 5/255），靠**微差**分层，
 *     不用边框也不用阴影
 *   · 单一强调色，饱和度压到 S≈38%（实测），面积控制在极小
 *   · 圆角更收敛（实测列表项 6~8dp / 卡片 10~12dp），
 *     不追 Expressive 的夸张异形
 *   · 字重比 Classic 轻一档（Bold/ExtraBold 封顶，不上 Black）
 *
 * 工具类的"好看" = 整齐 + 清楚 + 稳，不 = 夸张 + 情绪。
 *
 * ── 形状刻度的实测依据 ─────────────────────────────────────────
 * 从 ACSIDE 真机截图量出来的：
 *   页面左右外边距     23.6dp   → 用 24dp
 *   列表项之间间隙      4.9~6.5dp → 用 6dp
 *   列表项高度         58~71dp  （图标 + 双行文字）
 *   列表项圆角         6~8dp    → cornerSmall = 8dp
 *   卡片/空状态圆角   10~12dp   → corner = 12dp
 */
fun toolPersonality(
    base: Typography = expressiveTypography(
        mediumWeight = FontWeight.Medium,
        boldWeight = FontWeight.SemiBold,
        strongWeight = FontWeight.Bold,
        heaviestWeight = FontWeight.ExtraBold,
        displaySize = 28.sp,
    ),
    dark: Boolean = false,
): Personality {
    val colors = if (dark) toolDarkColors() else toolLightColors()
    val shape = PersonalityShape(
        corner = 12.dp,        // 实测卡片/空状态 10~12dp
        cornerSmall = 8.dp,    // 实测列表项 6~8dp
        cornerButton = 10.dp,
        cornerField = 8.dp,
        cornerDialog = 16.dp,
        cornerFab = 12.dp,
        cornerSheet = 20.dp,
        cornerTight = 4.dp,
    )
    return Personality(
        name = "Tool",
        colors = colors,
        shape = shape,
        typography = base,
        type = personalityTypeOf(base),
        motion = toolMotion(),
    )
}

// ---------------------------------------------------------------- 取值

private fun classicLightColors() = PersonalityColors(
    primary = Color(0xFF2F5FD0),
    onPrimary = Color.White,
    primaryContainer = Color(0xFFD9E2FF),
    onPrimaryContainer = Color(0xFF00174B),
    secondary = Color(0xFF5A5D72),
    onSecondary = Color.White,
    secondaryContainer = Color(0xFFE1E1F0),
    onSecondaryContainer = Color(0xFF191C2C),
    tertiary = Color(0xFF75546F),
    onTertiary = Color.White,
    tertiaryContainer = Color(0xFFFFD7F4),
    onTertiaryContainer = Color(0xFF2C1229),
    background = Color(0xFFFDFCFF),
    onBackground = Color(0xFF1A1B20),
    surface = Color(0xFFF3F3F7),
    onSurface = Color(0xFF1A1B20),
    surfaceVariant = Color(0xFFE2E1EC),
    onSurfaceVariant = Color(0xFF45464F),
    surfaceContainerLowest = Color(0xFFFFFFFF),
    surfaceContainerLow = Color(0xFFF7F7FB),
    surfaceContainer = Color(0xFFECECF4),
    surfaceContainerHigh = Color(0xFFE4E4EE),
    surfaceContainerHighest = Color(0xFFDDDDE7),
    outline = Color(0xFF757680),
    outlineVariant = Color(0xFFC5C6D0),
    scrim = Color(0xFF000000),
    inverseSurface = Color(0xFF2F3036),
    inverseOnSurface = Color(0xFFF1F0F7),
    inversePrimary = Color(0xFFAAC7FF),
    error = Color(0xFFBA1A1A),
    onError = Color.White,
    errorContainer = Color(0xFFFFDAD6),
    onErrorContainer = Color(0xFF410002),
)

private fun classicDarkColors() = PersonalityColors(
    primary = Color(0xFFB2C6FF),
    onPrimary = Color(0xFF002B75),
    primaryContainer = Color(0xFF0B4297),
    onPrimaryContainer = Color(0xFFD9E2FF),
    secondary = Color(0xFFC4C3D9),
    onSecondary = Color(0xFF2D2F42),
    secondaryContainer = Color(0xFF434659),
    onSecondaryContainer = Color(0xFFE1E1F0),
    tertiary = Color(0xFFE5BAD8),
    onTertiary = Color(0xFF44263F),
    tertiaryContainer = Color(0xFF5D3C57),
    onTertiaryContainer = Color(0xFFFFD7F4),
    background = Color(0xFF121318),
    onBackground = Color(0xFFE3E1E9),
    surface = Color(0xFF1A1B21),
    onSurface = Color(0xFFE3E1E9),
    surfaceVariant = Color(0xFF45464F),
    onSurfaceVariant = Color(0xFFC5C6D0),
    surfaceContainerLowest = Color(0xFF0D0E13),
    surfaceContainerLow = Color(0xFF1A1B21),
    surfaceContainer = Color(0xFF1E1F25),
    surfaceContainerHigh = Color(0xFF282A30),
    surfaceContainerHighest = Color(0xFF33343A),
    outline = Color(0xFF8F909A),
    outlineVariant = Color(0xFF45464F),
    scrim = Color(0xFF000000),
    inverseSurface = Color(0xFFE3E1E9),
    inverseOnSurface = Color(0xFF2F3036),
    inversePrimary = Color(0xFF2F5FD0),
    error = Color(0xFFFFB4AB),
    onError = Color(0xFF690005),
    errorContainer = Color(0xFF93000A),
    onErrorContainer = Color(0xFFFFDAD6),
)

/**
 * Tool 浅色 —— **实测值**，不是拍脑袋。
 *
 * ── v3.1 数据来源 ────────────────────────────────────────────────
 * 逐像素采样 ACSIDE（用户自有的工具类 App）真机截图 1080×2388，
 * 用 `measure.py` 的 chroma 口径（max−min > 40）取主色，
 * 再对每个元素做定点取样。原始数据：
 *
 *   页面底色        #F8F7FF   占屏 53.1%
 *   卡片/列表项底   #F3F1FC   占屏 32.4%
 *   图标按钮底      #DEDDE5   占屏  1.1%
 *   大标题第一行    #1B1A22
 *   大标题第二行    #4D5C95   ← 强调色，S≈38%、H≈228°
 *   卡片副标题      #525574
 *
 * 这套实测值推翻了一个想当然的假设：
 * **工具类 App 的强调色不该是 S=100% 的艳蓝。**
 * 旧版 Tool 的 primary 是 #2563EB（S=100%），
 * 换成实测的 #4D5C95（S=38%）之后，
 * 同一套版面立刻从"通用蓝"变成"安静的专业感"。
 *
 * 取值规律（这一套是"方法"，不是"风格"）：
 *   · 中性阶微微偏紫（页面底 #F8F7FF / 卡片 #F3F1FC），只差 5/255，
 *     靠**微差**分层，不靠边框也不靠阴影
 *   · 表面层级 5 档，每档只差一点点 → 层级是"微差"不是"色块"
 *   · 强调色只出现在主按钮/选中/焦点/标题第二行
 *   · 次要文字 #525574 而不是浅灰 → 冷调，可读性更稳
 *   · 全屏彩色占比实测 0.9%，远低于 15% 的准入线
 */
private fun toolLightColors() = PersonalityColors(
    primary = Color(0xFF4D5C95),
    onPrimary = Color(0xFFFFFFFF),
    primaryContainer = Color(0xFFE3E6F5),
    onPrimaryContainer = Color(0xFF191E3B),
    secondary = Color(0xFF4E5370),
    onSecondary = Color(0xFFFFFFFF),
    secondaryContainer = Color(0xFFE6E6F0),
    onSecondaryContainer = Color(0xFF1D2038),
    tertiary = Color(0xFF5A7392),
    onTertiary = Color(0xFFFFFFFF),
    tertiaryContainer = Color(0xFFDCE6F2),
    onTertiaryContainer = Color(0xFF152436),
    background = Color(0xFFF8F7FF),
    onBackground = Color(0xFF1B1A22),
    surface = Color(0xFFF8F7FF),
    onSurface = Color(0xFF1B1A22),
    surfaceVariant = Color(0xFFEDEBF6),
    onSurfaceVariant = Color(0xFF525574),
    surfaceContainerLowest = Color(0xFFFFFFFF),
    surfaceContainerLow = Color(0xFFF3F1FC),
    surfaceContainer = Color(0xFFEDEBF6),
    surfaceContainerHigh = Color(0xFFE4E3EC),
    surfaceContainerHighest = Color(0xFFDEDDE5),
    outline = Color(0xFF8A8AA2),
    outlineVariant = Color(0xFFC7C6D3),
    scrim = Color(0xFF000000),
    inverseSurface = Color(0xFF1B1A22),
    inverseOnSurface = Color(0xFFF3F1FC),
    inversePrimary = Color(0xFFB6C6FF),
    error = Color(0xFFDC2626),
    onError = Color.White,
    errorContainer = Color(0xFFFEE2E2),
    onErrorContainer = Color(0xFF991B1B),
)

/**
 * Tool 深色 —— 同样来自 ACSIDE 深色首页的实测。
 *
 *   页面底色        #10131A   占屏 53.3%
 *   卡片/列表项底   #181B22   占屏 32.7%
 *   图标按钮底      #292C33   占屏  1.6%
 *   大标题第一行    #E3E1EC
 *   大标题第二行    #B6C6FF   ← 强调色，H≈225°
 *
 * 深色不是"浅色反过来"，是另一套节奏：
 * 底色压到 L≈8%，卡片 L≈11%，层级差同样只有 3 个点。
 * 强调色在深色下要**提亮**（#B6C6FF 而不是 #4D5C95），
 * 否则 6.2:1 的对比度会掉到 3:1 以下，文字就读不清了。
 */
private fun toolDarkColors() = PersonalityColors(
    primary = Color(0xFFB6C6FF),
    onPrimary = Color(0xFF14264D),
    primaryContainer = Color(0xFF2B3C6E),
    onPrimaryContainer = Color(0xFFD8E1FF),
    secondary = Color(0xFFA8AEC5),
    onSecondary = Color(0xFF23283A),
    secondaryContainer = Color(0xFF2A2F42),
    onSecondaryContainer = Color(0xFFC4C9DC),
    tertiary = Color(0xFF9FC4E8),
    onTertiary = Color(0xFF0E2739),
    tertiaryContainer = Color(0xFF23405A),
    onTertiaryContainer = Color(0xFFCFE4F8),
    background = Color(0xFF10131A),
    onBackground = Color(0xFFE3E1EC),
    surface = Color(0xFF10131A),
    onSurface = Color(0xFFE3E1EC),
    surfaceVariant = Color(0xFF1C212C),
    onSurfaceVariant = Color(0xFFA0A8BC),
    surfaceContainerLowest = Color(0xFF0A0D13),
    surfaceContainerLow = Color(0xFF181B22),
    surfaceContainer = Color(0xFF1D2029),
    surfaceContainerHigh = Color(0xFF292C33),
    surfaceContainerHighest = Color(0xFF333742),
    outline = Color(0xFF616979),
    outlineVariant = Color(0xFF2B313D),
    scrim = Color(0xFF000000),
    inverseSurface = Color(0xFFE3E1EC),
    inverseOnSurface = Color(0xFF181B22),
    inversePrimary = Color(0xFF4D5C95),
    error = Color(0xFFFFB4AB),
    onError = Color(0xFF690005),
    errorContainer = Color(0xFF93000A),
    onErrorContainer = Color(0xFFFFDAD6),
)

private fun classicMotion() = PersonalityMotion(
    // 空间动效：dampingRatio < 1 会回弹
    fastSpatialSpring = AppSpring(dampingRatio = 0.6f, stiffness = 800f),
    defaultSpatialSpring = AppSpring(dampingRatio = 0.8f, stiffness = 380f),
    bouncySpatialSpring = AppSpring(dampingRatio = 0.5f, stiffness = 200f),
    // 效果动效：dampingRatio = 1，不过冲（过冲的淡入淡出会闪）
    fastEffectsSpring = AppSpring(dampingRatio = 1f, stiffness = 3800f),
    defaultEffectsSpring = AppSpring(dampingRatio = 1f, stiffness = 1600f),
    slowEffectsSpring = AppSpring(dampingRatio = 1f, stiffness = 800f),
    shortMs = 150,
    mediumMs = 300,
    longMs = 500,
)

/** 工具类：回弹更弱、整体更快——工具要的是"立刻回应"，不是"表演"。 */
private fun toolMotion() = PersonalityMotion(
    fastSpatialSpring = AppSpring(dampingRatio = 0.75f, stiffness = 900f),
    defaultSpatialSpring = AppSpring(dampingRatio = 0.9f, stiffness = 500f),
    bouncySpatialSpring = AppSpring(dampingRatio = 0.7f, stiffness = 320f),
    fastEffectsSpring = AppSpring(dampingRatio = 1f, stiffness = 3800f),
    defaultEffectsSpring = AppSpring(dampingRatio = 1f, stiffness = 1600f),
    slowEffectsSpring = AppSpring(dampingRatio = 1f, stiffness = 800f),
    shortMs = 120,
    mediumMs = 220,
    longMs = 400,
)
