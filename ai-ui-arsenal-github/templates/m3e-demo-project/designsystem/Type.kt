package com.example.ui.designsystem

import androidx.compose.material3.Typography
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp

/**
 * 字阶工厂 —— Expressive 的 30 个 slot。
 *
 * **为什么单独成文件**：字阶是人格层（Personality）的三根轴之一，
 * 但它是纯数据，没有状态、没有上下文。放在这里，`Personality` 只负责"选哪一套"，
 * 不负责"每档多大多重"。
 *
 * 为什么 Expressive 的字阶比 MD3 **紧凑**：MD3 默认 displayLarge 是 57sp，
 * 在真实 App 里又大又散。这里压到 32sp（displaySize 可调），
 * 靠**重量**（Medium → Bold → ExtraBold → Black）分层，不靠尺寸。
 *
 * 30 个 slot = 15 个常规 + 15 个 `Emphasized`。
 * 构造参数序：displayLarge…labelSmall，然后 displayLargeEmphasized…labelSmallEmphasized。
 *
 * @param mediumWeight    正文字重
 * @param boldWeight      标题字重
 * @param strongWeight    强调标题字重
 * @param heaviestWeight  最强调字重（display 级别）
 * @param displaySize     display 档的字号。工具类可以传 28.sp 更克制
 */
fun expressiveTypography(
    fontFamily: FontFamily = FontFamily.Default,
    mediumWeight: FontWeight = FontWeight.Medium,
    boldWeight: FontWeight = FontWeight.Bold,
    strongWeight: FontWeight = FontWeight.ExtraBold,
    heaviestWeight: FontWeight = FontWeight.Black,
    displaySize: TextUnit = 32.sp,
): Typography {
    val disp = displaySize
    val dispLh = displaySize.value.times(1.25f).sp
    val dispMd = (displaySize.value * 0.81f).sp
    val dispMdLh = (dispMd.value * 1.25f).sp
    val dispSm = (displaySize.value * 0.69f).sp
    val dispSmLh = (dispSm.value * 1.27f).sp

    return Typography(
        // ---- display：全屏唯一的焦点，一屏最多一处 ----
        displayLarge = TextStyle(
            fontFamily = fontFamily, fontSize = disp, lineHeight = dispLh,
            fontWeight = strongWeight,
        ),
        displayLargeEmphasized = TextStyle(
            fontFamily = fontFamily, fontSize = disp, lineHeight = dispLh,
            fontWeight = heaviestWeight, letterSpacing = (-0.02).em,
        ),
        displayMedium = TextStyle(
            fontFamily = fontFamily, fontSize = dispMd, lineHeight = dispMdLh,
            fontWeight = strongWeight,
        ),
        displayMediumEmphasized = TextStyle(
            fontFamily = fontFamily, fontSize = dispMd, lineHeight = dispMdLh,
            fontWeight = heaviestWeight, letterSpacing = (-0.015).em,
        ),
        displaySmall = TextStyle(
            fontFamily = fontFamily, fontSize = dispSm, lineHeight = dispSmLh,
            fontWeight = strongWeight,
        ),
        displaySmallEmphasized = TextStyle(
            fontFamily = fontFamily, fontSize = dispSm, lineHeight = dispSmLh,
            fontWeight = heaviestWeight,
        ),

        // ---- headline：页面级标题 ----
        headlineLarge = TextStyle(
            fontFamily = fontFamily, fontSize = 24.sp, lineHeight = 32.sp,
            fontWeight = strongWeight,
        ),
        headlineLargeEmphasized = TextStyle(
            fontFamily = fontFamily, fontSize = 24.sp, lineHeight = 32.sp,
            fontWeight = heaviestWeight, letterSpacing = (-0.01).em,
        ),
        headlineMedium = TextStyle(
            fontFamily = fontFamily, fontSize = 20.sp, lineHeight = 28.sp,
            fontWeight = boldWeight,
        ),
        headlineMediumEmphasized = TextStyle(
            fontFamily = fontFamily, fontSize = 20.sp, lineHeight = 28.sp,
            fontWeight = strongWeight,
        ),
        headlineSmall = TextStyle(
            fontFamily = fontFamily, fontSize = 18.sp, lineHeight = 24.sp,
            fontWeight = boldWeight,
        ),
        headlineSmallEmphasized = TextStyle(
            fontFamily = fontFamily, fontSize = 18.sp, lineHeight = 24.sp,
            fontWeight = strongWeight,
        ),

        // ---- title：区块标题、卡片标题、AppBar 标题 ----
        titleLarge = TextStyle(
            fontFamily = fontFamily, fontSize = 20.sp, lineHeight = 28.sp,
            fontWeight = strongWeight,
        ),
        titleLargeEmphasized = TextStyle(
            fontFamily = fontFamily, fontSize = 20.sp, lineHeight = 28.sp,
            fontWeight = heaviestWeight,
        ),
        titleMedium = TextStyle(
            fontFamily = fontFamily, fontSize = 16.sp, lineHeight = 24.sp,
            fontWeight = boldWeight,
        ),
        titleMediumEmphasized = TextStyle(
            fontFamily = fontFamily, fontSize = 16.sp, lineHeight = 24.sp,
            fontWeight = strongWeight,
        ),
        titleSmall = TextStyle(
            fontFamily = fontFamily, fontSize = 14.sp, lineHeight = 20.sp,
            fontWeight = boldWeight,
        ),
        titleSmallEmphasized = TextStyle(
            fontFamily = fontFamily, fontSize = 14.sp, lineHeight = 20.sp,
            fontWeight = strongWeight,
        ),

        // ---- body：正文 ----
        bodyLarge = TextStyle(
            fontFamily = fontFamily, fontSize = 15.sp, lineHeight = 22.sp,
            fontWeight = mediumWeight,
        ),
        bodyLargeEmphasized = TextStyle(
            fontFamily = fontFamily, fontSize = 15.sp, lineHeight = 22.sp,
            fontWeight = boldWeight,
        ),
        bodyMedium = TextStyle(
            fontFamily = fontFamily, fontSize = 14.sp, lineHeight = 20.sp,
            fontWeight = mediumWeight,
        ),
        bodyMediumEmphasized = TextStyle(
            fontFamily = fontFamily, fontSize = 14.sp, lineHeight = 20.sp,
            fontWeight = boldWeight,
        ),
        bodySmall = TextStyle(
            fontFamily = fontFamily, fontSize = 12.sp, lineHeight = 16.sp,
            fontWeight = mediumWeight,
        ),
        bodySmallEmphasized = TextStyle(
            fontFamily = fontFamily, fontSize = 12.sp, lineHeight = 16.sp,
            fontWeight = boldWeight,
        ),

        // ---- label：按钮、标签、导航文字 ----
        labelLarge = TextStyle(
            fontFamily = fontFamily, fontSize = 16.sp, lineHeight = 24.sp,
            fontWeight = boldWeight,
        ),
        labelLargeEmphasized = TextStyle(
            fontFamily = fontFamily, fontSize = 16.sp, lineHeight = 24.sp,
            fontWeight = strongWeight,
        ),
        labelMedium = TextStyle(
            fontFamily = fontFamily, fontSize = 12.sp, lineHeight = 16.sp,
            fontWeight = boldWeight,
        ),
        labelMediumEmphasized = TextStyle(
            fontFamily = fontFamily, fontSize = 12.sp, lineHeight = 16.sp,
            fontWeight = strongWeight,
        ),
        labelSmall = TextStyle(
            fontFamily = fontFamily, fontSize = 11.sp, lineHeight = 16.sp,
            fontWeight = boldWeight,
        ),
        labelSmallEmphasized = TextStyle(
            fontFamily = fontFamily, fontSize = 11.sp, lineHeight = 16.sp,
            fontWeight = strongWeight,
        ),
    )
}
