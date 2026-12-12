package com.example.ui.designsystem

import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp

/**
 * 经典 MD3（非 Expressive）的尺寸与语义色。
 *
 * 只用 MaterialTheme 的项目加载这个文件；
 * 用了 MotionScheme / MaterialShapes 的项目请用 M3ETokens.kt，两者不要同时引入。
 */
object Md3 {
    object Spacing {
        /** 屏幕左右留白。全页统一，形成一条对齐轴。 */
        val screenH = 16.dp
        val itemGap = 8.dp
        val sectionGap = 24.dp
        val block = 32.dp
        val hero = 48.dp
        val cardPad = 16.dp
        val minTouchTarget = 48.dp
    }

    object IconSize {
        val small = 20.dp
        val default = 24.dp
        val large = 32.dp
        val emptyState = 48.dp
    }
}

/**
 * MD3 只有 error 一个状态色，success / warning / info 需要自己派生。
 * 关键：从 colorScheme 派生，保证浅色 / 深色 / 动态取色三种情况都不崩。
 */
data class Md3SemanticColors(
    val success: Color,
    val onSuccess: Color,
    val successContainer: Color,
    val onSuccessContainer: Color,
    val warning: Color,
    val onWarning: Color,
    val warningContainer: Color,
    val onWarningContainer: Color,
)

@Composable
@ReadOnlyComposable
fun md3SemanticColors(): Md3SemanticColors {
    val cs = MaterialTheme.colorScheme
    val dark = cs.surface.luminanceIsDark()
    return if (dark) {
        Md3SemanticColors(
            success = Color(0xFF7BD88F), onSuccess = Color(0xFF003912),
            successContainer = Color(0xFF00531F), onSuccessContainer = Color(0xFF97F5A9),
            warning = Color(0xFFFFD27A), onWarning = Color(0xFF422C00),
            warningContainer = Color(0xFF5F4100), onWarningContainer = Color(0xFFFFE0A6),
        )
    } else {
        Md3SemanticColors(
            success = Color(0xFF2E7D32), onSuccess = Color.White,
            successContainer = Color(0xFFB7F0B8), onSuccessContainer = Color(0xFF00210A),
            warning = Color(0xFF8A5A00), onWarning = Color.White,
            warningContainer = Color(0xFFFFDFA0), onWarningContainer = Color(0xFF2B1A00),
        )
    }
}

private fun Color.luminanceIsDark(): Boolean =
    (0.299 * red + 0.587 * green + 0.114 * blue) < 0.5f
