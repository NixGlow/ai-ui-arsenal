package com.example.ui.designsystem

import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp

/**
 * Linear 层：近黑画布 + 单一靛蓝 + 发丝描边 + 零投影。
 *
 * 用这层的项目不要再引 M3ETokens / Md3Tokens / MiuixTokens——
 * 四层互斥，混着用会同时得到两套深度模型。
 *
 * 三条纪律（改这个文件前先读）：
 *   1. 深度只靠表面阶梯（canvas → panel → surface1 → surface2），不靠 elevation
 *   2. 强调色只有一个（indigo），只给交互，全屏占比 <3%
 *   3. 圆角只有 4 / 6 / 8 / 12；字重 510 而不是 Bold
 */
object Linear {
    // ---------------- 表面阶梯：越上越亮，不要发明第五层
    val canvas = Color(0xFF08090A)
    val panel = Color(0xFF0F1011)
    val surface1 = Color(0xFF191A1B)
    val surface2 = Color(0xFF1F2023)

    // ---------------- 描边：6% / 9% 白。超过 12% 就不再是"发丝"
    val hairline = Color.White.copy(alpha = 0.06f)
    val hairlineStrong = Color.White.copy(alpha = 0.09f)
    val hover = Color.White.copy(alpha = 0.03f)
    val selected = Color.White.copy(alpha = 0.055f)

    // ---------------- 文字四级
    val t1 = Color(0xFFF7F8F8)   // 标题 / 当前项
    val t2 = Color(0xFFD0D6E0)   // 正文 / 列表标题
    val t3 = Color(0xFF8A8F98)   // 说明 / 元数据 / 未选中导航
    val t4 = Color(0xFF62666D)   // 占位 / 禁用 / 编号（3.1:1，只许装饰）

    // ---------------- 强调与状态
    val indigo = Color(0xFF5E6AD2)
    val indigoHover = Color(0xFF828FFF)
    val indigoSoft = Color(0xFFA8B1FF)
    val working = Color(0xFFF2C94C)
    val danger = Color(0xFFE5484D)
    val success = Color(0xFF27A644)

    // ---------------- 形状：只有这四个值
    val rChip = androidx.compose.foundation.shape.RoundedCornerShape(4.dp)
    val rInline = androidx.compose.foundation.shape.RoundedCornerShape(6.dp)
    val rControl = androidx.compose.foundation.shape.RoundedCornerShape(8.dp)
    val rPanel = androidx.compose.foundation.shape.RoundedCornerShape(12.dp)

    // ---------------- 尺寸
    object Size {
        val topBar = 44.dp
        val row = 43.dp
        val rail = 220.dp
        val railCollapsed = 52.dp
        val screenH = 14.dp
        val sectionGap = 24.dp
        val hairlineWidth = 1.dp
    }

    // ---------------- 字阶：510 是这套风格的指纹
    val pageTitle = TextStyle(
        fontSize = 14.sp, fontWeight = FontWeight(510),
        letterSpacing = (-0.01).em, color = t1,
    )
    val rowTitle = TextStyle(
        fontSize = 13.sp, fontWeight = FontWeight(510),
        letterSpacing = (-0.01).em, color = t2,
    )
    val body = TextStyle(
        fontSize = 13.sp, fontWeight = FontWeight(400),
        letterSpacing = (-0.005).em, color = t2,
    )
    val meta = TextStyle(
        fontSize = 11.5.sp, fontWeight = FontWeight(400), color = t4,
    )
}

/**
 * 暗色是默认（不是"深色模式"），亮色是同一套 token 的完整映射。
 * 注意：Material 的 surfaceContainer 系列在这里被映射到表面阶梯，
 * 这样既有的 MaterialTheme 组件也能落在同一套深度模型上。
 */
val LinearDarkScheme = darkColorScheme(
    background = Linear.canvas,
    onBackground = Linear.t1,
    surface = Linear.panel,
    onSurface = Linear.t1,
    surfaceVariant = Linear.surface1,
    onSurfaceVariant = Linear.t3,
    surfaceContainerLowest = Linear.canvas,
    surfaceContainerLow = Linear.panel,
    surfaceContainer = Linear.surface1,
    surfaceContainerHigh = Linear.surface2,
    surfaceContainerHighest = Linear.surface2,
    primary = Linear.indigo,
    onPrimary = Color.White,
    primaryContainer = Linear.indigo,
    onPrimaryContainer = Color.White,
    secondary = Linear.t3,
    outline = Color.White.copy(alpha = 0.12f),
    outlineVariant = Linear.hairline,
    error = Linear.danger,
)

val LinearLightScheme = lightColorScheme(
    background = Color(0xFFF7F8F8),
    onBackground = Color(0xFF08090A),
    surface = Color(0xFFFFFFFF),
    onSurface = Color(0xFF08090A),
    surfaceVariant = Color(0xFFF0F1F2),
    onSurfaceVariant = Color(0xFF5A5F6B),
    surfaceContainerLowest = Color(0xFFFFFFFF),
    surfaceContainerLow = Color(0xFFF7F8F8),
    surfaceContainer = Color(0xFFF0F1F2),
    surfaceContainerHigh = Color(0xFFE8E9EB),
    surfaceContainerHighest = Color(0xFFE8E9EB),
    primary = Linear.indigo,
    onPrimary = Color.White,
    secondary = Color(0xFF5A5F6B),
    outline = Color.Black.copy(alpha = 0.10f),
    outlineVariant = Color.Black.copy(alpha = 0.06f),
    error = Linear.danger,
)
