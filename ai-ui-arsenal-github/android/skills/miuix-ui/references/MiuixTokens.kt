package com.example.ui.designsystem

import androidx.compose.ui.unit.dp

/**
 * Miuix 项目自带的间距 / 圆角 / 图标尺寸 token。
 *
 * Miuix 没有全局 spacing token，所以这套刻度必须由项目自己维护。
 * 放到 `ui/designsystem/MiuixTokens.kt`，业务代码只从这里取值。
 *
 * 规则：
 * - 刻度只用 4 / 8 / 12 / 16 / 24 / 32 / 48。
 * - 页面左右 16；组内 8；区块 24；大区块 32/48。
 * - 触控区 ≥ 48.dp。
 */
object MiuixTokens {

    object Spacing {
        val screenH = 16.dp
        val itemGap = 8.dp
        val cardPad = 16.dp
        val sectionGap = 24.dp
        val block = 32.dp
        val hero = 48.dp
    }

    object Radius {
        val card = 16.dp
        val button = 16.dp
        val field = 16.dp
        val sheet = 28.dp
        val dialog = 28.dp
    }

    object IconSize {
        val small = 20.dp
        val default = 24.dp
        val large = 32.dp
    }
}
