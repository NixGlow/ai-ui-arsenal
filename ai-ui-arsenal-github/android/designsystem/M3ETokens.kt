package com.example.ui.designsystem

import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp

/**
 * 全局尺寸约束层。
 *
 * 存在的唯一目的：让 UI 代码里不再出现魔法数字。
 * 任何 Composable 里写 16.dp / 12.dp / 24.dp 字面量都视为错误，
 * 必须改成 M3E.Spacing.*（或用 Theme 语义）。
 *
 * ── 间距刻度的纪律 ───────────────────────────────────────────────────
 * **所有纵向间距都取 4 的倍数，且只有三档节奏**：
 *   itemGap(8) < sectionGap(24) < block(32/48)
 * 出现第四档间距 = 结构没想清楚。
 *
 * 为什么工具类尤其要守这条：工具类 App 的价值是"一屏看到更多"，
 * 间距一松，密度就垮，界面立刻显得业余。
 * 这也是 ACSIDE 那类界面看着舒服的原因——它的间距全是 8 的倍数，
 * 控件高度固定（44 / 64），所有元素落在同一套网格上。
 *
 * ⚠️ 注意：圆角与配色已经从人格层接管（`M3E.Shapes.*` 读的是
 * `MaterialTheme.shapes`，那已经来自 `Personality.shape`）。
 * 这里的 Spacing / Sizes 是**密度**层，与人格正交——换人格不影响密度。
 */
object M3E {

    object Spacing {
        /** 屏幕左右留白。全页面统一 16.dp，所有内容对齐到这条轴。 */
        val screenH = 16.dp

        /** 同组元素间距（图标与文字、标题与副标题、列表项之间）。 */
        val itemGap = 8.dp

        /** 组与组之间的间距。 */
        val sectionGap = 24.dp

        /** 大区块之间的呼吸带。 */
        val block = 32.dp

        /** 空状态 / Hero 区上方的留白。 */
        val hero = 48.dp

        /** 卡片 / Surface 内部 padding。 */
        val cardPad = 16.dp

        /** 紧凑卡片的内部 padding。 */
        val cardPadCompact = 12.dp

        /** 卡片内容再往里缩一层的留白（列表项套容器时用）。 */
        val cardInset = 12.dp

        /** 触控区最小边长（无障碍硬性要求）。 */
        val minTouchTarget = 48.dp
    }

    object IconSize {
        val small = 20.dp
        val default = 24.dp
        val large = 32.dp
        /** 空状态里的大图标。 */
        val emptyState = 40.dp
    }

    /** 结构性尺寸，避免每个屏幕各写一套。 */
    object Sizes {
        val avatarSmall = 32.dp
        val avatar = 40.dp
        val avatarLarge = 56.dp
        val thumbnail = 56.dp
        val heroCardHeight = 160.dp
        val pillHeight = 40.dp
        /** FAB / 主操作按钮的边长。 */
        val fab = 56.dp
        /** 空状态图标底座的直径。 */
        val emptyStateBadge = 88.dp
        /** 列表尾随数值的固定宽度——右对齐成一条竖列，轴线才不会散。 */
        val trailingValue = 56.dp

        /** 图标按钮边长。44dp——够点，又不像 48dp 那样占地方。 */
        val iconButton = 44.dp

        /** 一行操作（设置项 / 菜单行）的最小高度。 */
        val actionRowMinHeight = 64.dp

        /** 紧凑控件高度（次级按钮 / 输入框 / chip）。 */
        val controlHeight = 40.dp
    }

    /** 代码里不该出现的形状字面量，统一从这里取。 */
    object Shapes {
        val chip @Composable get() = MaterialTheme.shapes.small
        val card @Composable get() = MaterialTheme.shapes.large
        val sheet @Composable get() = MaterialTheme.shapes.extraLarge
        val pill @Composable get() = RoundedCornerShape(percent = 50)
    }
}

/**
 * 语义色扩展。
 *
 * M3 的 colorScheme 只有 error 一个"状态色"。业务里的成功/警告/信息
 * 不要散落 Color(0xFF...)，在这里基于 colorScheme 派生，
 * 保证浅色/深色/动态取色三种情况下都不崩。
 */
data class SemanticColors(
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
fun semanticColors(): SemanticColors {
    val cs = MaterialTheme.colorScheme
    val dark = cs.surface.luminanceIsDark()

    return if (dark) {
        SemanticColors(
            success = Color(0xFF7BD88F),
            onSuccess = Color(0xFF003912),
            successContainer = Color(0xFF00531F),
            onSuccessContainer = Color(0xFF97F5A9),
            warning = Color(0xFFFFD27A),
            onWarning = Color(0xFF422C00),
            warningContainer = Color(0xFF5F4100),
            onWarningContainer = Color(0xFFFFE0A6),
        )
    } else {
        SemanticColors(
            success = Color(0xFF2E7D32),
            onSuccess = Color.White,
            successContainer = Color(0xFFB7F0B8),
            onSuccessContainer = Color(0xFF00210A),
            warning = Color(0xFF8A5A00),
            onWarning = Color.White,
            warningContainer = Color(0xFFFFDFA0),
            onWarningContainer = Color(0xFF2B1A00),
        )
    }
}

private fun Color.luminanceIsDark(): Boolean =
    (0.299 * red + 0.587 * green + 0.114 * blue) < 0.5f
