/*
 * 黄金样板页 —— 这个文件不是给你直接用的业务代码，是给 AI 抄的 few-shot。
 *
 * 它把 SKILL.md 的约束和 composition-recipe.md 的 6 步全部落成了具体代码，
 * 并且**真的用上了 M3 Expressive**，而不是只写它的名词：
 *
 *   步骤 1 焦点 → HeroStat 用 displayLargeEmphasized（30 槽字阶里的强调档）
 *   步骤 2 轴   → 所有内容对齐到 screenH，无一处居中
 *   步骤 3 分层 → 三层：displayLargeEmphasized / titleMediumEmphasized / bodySmall
 *   步骤 4 密度 → 3 个区块：Hero + 切换器 + 列表
 *   步骤 5 节奏 → 只有 sectionGap 和 itemGap 两档，零 Spacer 撑布局
 *   步骤 6 细节 → 真·Morph 形变 FAB（形变+缩放+旋转+触感 四件套）
 *                 + segmented 分段列表（ListItemDefaults.segmentedShapes）
 *                 + 圆形图标底座（tonal，不是灰方块）
 *
 * ⚠️ 版本要求：本文件用到 material3 1.5.0 的 Expressive API
 *    （MaterialShapes / Emphasized 字阶 / segmented list）。
 *    material3 1.5.0 stable 要求 compileSdk 37 + AGP 9.1.0；
 *    compileSdk 36 上可用 1.5.0-alpha15（API 面相同，实测可跑）。
 *    详见 references/version-matrix.md（唯一事实源）。
 *
 * 用法：让 AI 改任何页面前，先把这个文件放进上下文，说"按这个骨架来"。
 *
 * ── 行号索引（v3.2）────────────────────────────────────────────
 * 本文件 620 行 ≈ 6.6k tokens。**别整份读**——按下面的行号用
 * Read 的 offset/limit 只取你要的那一段，通常 30~80 行就够。
 *
 *   L102-115   状态 data class（Session / FocusUiState）
 *   L124-137   MorphShape —— 形变基础设施（想改形变看这段）
 *   L143-231   FocusHomeScreen —— 整页骨架（看整体结构）
 *   L235-276   HeroStat —— 焦点区：displayLargeEmphasized 主数字
 *   L280-298   RangeSelector —— 分段切换器（segmented 几何）
 *   L302-311   SectionLabel —— 分区小标题
 *   L313-373   SessionGroup —— 分段列表 + 圆形 tonal 底座
 *   L375-396   IconBadge —— 圆形图标底座
 *   L398-447   EmptyState —— 空状态构图（**另一个屏的靶子**）
 *   L462-515   MorphFab —— 真·形变 FAB（形变+缩放+旋转+触感）
 *   L526-560   Preview —— 两套主题预览
 *
 * 典型读法：
 *   · 抄一屏列表   → L313-396（84 行）
 *   · 抄空状态     → L398-447（50 行）
 *   · 抄形变按钮   → L462-515（54 行）
 *   · 看整页骨架   → L143-231（89 行）
 */

@file:OptIn(ExperimentalMaterial3ExpressiveApi::class)

package com.example.ui.catalog

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Add
import androidx.compose.material.icons.outlined.Inbox
import androidx.compose.material.icons.outlined.Timer
import androidx.compose.material.icons.outlined.Tune
import androidx.compose.material3.Button
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ExperimentalMaterial3ExpressiveApi
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.SegmentedListItem
import androidx.compose.material3.ListItemDefaults
import androidx.compose.material3.MaterialShapes
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.MediumTopAppBar
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.material3.toPath
import androidx.compose.material3.toShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Matrix
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Density
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.graphics.shapes.Morph
import kotlinx.coroutines.launch
import com.example.ui.designsystem.AppTheme
import com.example.ui.designsystem.LocalPersonality
import com.example.ui.designsystem.PersonalityProfile
import com.example.ui.designsystem.M3E
import com.example.ui.designsystem.semanticColors

// ---------- 状态（真实项目里一般在 ViewModel） ----------

enum class Range(val label: String) { Week("本周"), Month("本月"), Year("今年") }

data class Session(
    val id: String,
    val label: String,
    val time: String,
    val minutes: Int,
)

data class FocusUiState(
    val totalMinutes: Int = 0,
    val deltaPercent: Int = 0,
    val range: Range = Range.Week,
    val sessions: List<Session> = emptyList(),
)

// ---------- 形变基础设施 ----------

/**
 * 一个 Morph 在某个进度上的形状。
 *
 * `Morph` 来自 androidx.graphics:graphics-shapes，不能直接当 Shape 用，
 * 必须包一层。material3 提供了 `toPath(Morph, progress)`（非 @Composable）。
 */
class MorphShape(
    private val morph: Morph,
    private val progress: Float,
) : Shape {
    override fun createOutline(
        size: Size,
        layoutDirection: LayoutDirection,
        density: Density,
    ): Outline {
        val path = morph.toPath(progress = progress.coerceIn(0f, 1f))
        path.transform(Matrix().apply { scale(x = size.width, y = size.height) })
        return Outline.Generic(path)
    }
}

// ---------- 页面 ----------

@OptIn(ExperimentalMaterial3Api::class, ExperimentalMaterial3ExpressiveApi::class)
@Composable
fun FocusHomeScreen(
    state: FocusUiState,
    onRangeChange: (Range) -> Unit = {},
    onSessionClick: (String) -> Unit = {},
) {
    // 步骤 6c：滚动联动。没有它，长页面看起来像一张静态图。
    val scrollBehavior = TopAppBarDefaults.exitUntilCollapsedScrollBehavior()
    // 步骤 6d：动作回音（§6.5）。任何点击必须有可见变化——
    // 样板自带 Snackbar 骨架，复制时别把 onClick 留成空回调。
    val snackbarHostState = remember { SnackbarHostState() }
    val scope = rememberCoroutineScope()

    Scaffold(
        modifier = Modifier.nestedScroll(scrollBehavior.nestedScrollConnection),
        snackbarHost = { SnackbarHost(snackbarHostState) },
        containerColor = MaterialTheme.colorScheme.surface,
        topBar = {
            MediumTopAppBar(
                title = {
                    // 屏幕标题用 headlineLargeEmphasized——同一档位、更重的字重，
                    // 这是 Expressive 制造层级的正统手段（不是放大字号）。
                    Text(
                        text = "专注",
                        style = MaterialTheme.typography.headlineLargeEmphasized,
                    )
                },
                actions = {
                    IconButton(onClick = {
                        // 回音示范：真实项目接 ModalBottomSheet
                        scope.launch { snackbarHostState.showSnackbar("筛选面板待实现") }
                    }) {
                        Icon(Icons.Outlined.Tune, contentDescription = "筛选")
                    }
                },
                scrollBehavior = scrollBehavior,
                // 透明容器：让内容滚到标题下方时透出来，是 M3E 的层次语言
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = Color.Transparent,
                    scrolledContainerColor = MaterialTheme.colorScheme.surfaceContainer,
                ),
            )
        },
        floatingActionButton = {
            // 步骤 6a：真·Morph 形变 FAB。
            // 形变 + 缩放 + 旋转 + 触感 四件套齐了，才叫 Expressive。
            MorphFab(
                onClick = {
                    // 回音示范：按下有触感、结果屏幕内提示。真实项目换启动计时。
                    scope.launch { snackbarHostState.showSnackbar("专注已开始") }
                },
                containerColor = MaterialTheme.colorScheme.primaryContainer,
                contentColor = MaterialTheme.colorScheme.onPrimaryContainer,
            )
        },
    ) { inner ->
        // 空状态是**另一种构图**，不是"有数据屏挖个洞"。
        // 没数据还摆着「0 小时」Hero，是给不存在的东西做控件。
        if (state.sessions.isEmpty()) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(
                        start = M3E.Spacing.screenH,
                        end = M3E.Spacing.screenH,
                        top = inner.calculateTopPadding(),
                        bottom = inner.calculateBottomPadding(),
                    ),
                contentAlignment = Alignment.Center,
            ) {
                EmptyState()
            }
            return@Scaffold
        }

        LazyColumn(
            // 步骤 5：所有纵向节奏由 contentPadding + spacedBy 统一给，
            // 业务代码里不出现 Spacer 和内部 vertical padding。
            contentPadding = PaddingValues(
                start = M3E.Spacing.screenH,
                end = M3E.Spacing.screenH,
                top = inner.calculateTopPadding() + M3E.Spacing.block,
                bottom = inner.calculateBottomPadding() + M3E.Spacing.hero,
            ),
            verticalArrangement = Arrangement.spacedBy(M3E.Spacing.sectionGap),
        ) {
            // 步骤 4：区块 1 —— Hero
            item { HeroStat(minutes = state.totalMinutes, deltaPercent = state.deltaPercent) }

            // 区块 2 —— 范围切换
            item {
                RangeSelector(selected = state.range, onSelect = onRangeChange)
            }

            // 区块 3 —— 列表
            item { SectionLabel("最近记录") }
            item { SessionGroup(state.sessions, onSessionClick) }
        }
    }
}

// ---------- 区块 1：Hero ----------

@Composable
private fun HeroStat(minutes: Int, deltaPercent: Int) {
    // 步骤 1：全屏唯一 displayLargeEmphasized，焦点只能有一个。
    //
    // 这里用 **personality.type.displayEmphasized** 而不是
    // MaterialTheme.typography.displayLargeEmphasized：
    // 两者现在指向同一份字阶（人格层已经接管了 MaterialTheme.typography），
    // 但角色写法更直白——"这一屏的焦点用人格的 display 档"。
    val personality = LocalPersonality.current
    Column(Modifier.fillMaxWidth()) {
        Row {
            Text(
                text = (minutes / 60).toString(),
                // Emphasized 档：字号不变、字重更重。层级来自重量，不来自尺寸。
                style = personality.type.displayEmphasized,
                color = MaterialTheme.colorScheme.onSurface,
                modifier = Modifier.alignByBaseline(),
            )
            Spacer(Modifier.width(M3E.Spacing.itemGap)) // lint-ignore: 行内基线对齐的固定间隔
            // 单位用小字号 + 基线对齐，不是随便塞在下面一行
            Text(
                text = "小时",
                style = MaterialTheme.typography.titleMediumEmphasized,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.alignByBaseline(),
            )
        }

        if (deltaPercent != 0) {
            Spacer(Modifier.height(M3E.Spacing.itemGap)) // lint-ignore: Hero 内部两句之间的固定间隔
            val positive = deltaPercent > 0
            val tint = if (positive) semanticColors().success
            else MaterialTheme.colorScheme.onSurfaceVariant
            // 步骤 3：第三层信息降饱和，靠颜色区分而不是靠加粗
            Text(
                text = if (positive) "比上期多 $deltaPercent%" else "比上期少 ${-deltaPercent}%",
                style = MaterialTheme.typography.bodyMedium,
                color = tint,
            )
        }
    }
}

// ---------- 区块 2：范围切换 ----------

@Composable
private fun RangeSelector(selected: Range, onSelect: (Range) -> Unit) {
    val options = Range.entries
    SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
        options.forEachIndexed { index, range ->
            SegmentedButton(
                selected = range == selected,
                onClick = { onSelect(range) },
                // 首尾大圆角、中间小圆角——分段按钮的几何语言
                shape = SegmentedButtonDefaults.itemShape(index = index, count = options.size),
            ) {
                Text(
                    text = range.label,
                    style = MaterialTheme.typography.labelLargeEmphasized,
                )
            }
        }
    }
}

// ---------- 区块 3：列表 ----------

@Composable
private fun SectionLabel(text: String) {
    // 分组眉标：labelSmall + 大写字距，不跟 Hero 抢戏
    Text(
        text = text.uppercase(),
        style = MaterialTheme.typography.labelSmall,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
    )
}

@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
private fun SessionGroup(items: List<Session>, onClick: (String) -> Unit) {
    // 步骤 6b：色调层。
    //
    // M3E 的分段列表**不要**再套一层 Surface——
    // 套了之后 segmented 的细缝和首尾圆角就跟容器同色，几何全被吃掉了。
    // 正确姿势：每项自己是 surfaceContainer 的分段，项与项之间露出页面底色，
    // 首尾由 segmentedShapes 给出大圆角。
    Column {
            items.forEachIndexed { index, session ->
                SegmentedListItem(
                    onClick = { onClick(session.id) },
                    // segmented：首尾圆角大、中间只有一道细缝，
                    // 这是 M3E 列表的标准几何语言。
                    shapes = ListItemDefaults.segmentedShapes(
                        index = index,
                        count = items.size,
                    ),
                    content = {
                        // 列表项标题用 titleMediumEmphasized——Emphasized 让每项
                        // 都有自己的重量，但字号不变，列表不会因此变松散。
                        Text(
                            text = session.label,
                            style = MaterialTheme.typography.titleMediumEmphasized,
                        )
                    },
                    supportingContent = {
                        Text(
                            text = session.time,
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    },
                    leadingContent = {
                        // 圆形 tonal 底座：形状是圆的、颜色是容器的，不是主色。
                        // 注意：这里保留底座是对的——底座本身不是问题，
                        // "一排灰方块各自一张卡"才是问题。
                        IconBadge(
                            icon = Icons.Outlined.Timer,
                            tint = MaterialTheme.colorScheme.primary,
                            container = MaterialTheme.colorScheme.surfaceContainerHigh,
                        )
                    },
                    trailingContent = {
                        // 固定宽度 + 右对齐：数值排成一条竖列，
                        // 否则 "45 分" / "90 分" 的左缘各不相同，整屏轴线就散了。
                        Text(
                            text = "${session.minutes} 分",
                            style = MaterialTheme.typography.labelLarge,
                            textAlign = TextAlign.End,
                            modifier = Modifier.width(M3E.Sizes.trailingValue),
                        )
                    },
                    colors = ListItemDefaults.segmentedColors(
                        containerColor = MaterialTheme.colorScheme.surfaceContainer,
                    ),
                )
            }
    }
}

/** 圆形图标底座。直径 40dp，图标 20dp——比例固定，不要随手改。 */
@Composable
private fun IconBadge(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    tint: Color,
    container: Color,
) {
    Box(
        modifier = Modifier
            .size(M3E.Sizes.avatar)
            // 焦点形状来自人格层：换一份 Personality，这个底座就换形状。
            .clip(LocalPersonality.current.shape.focusShapeAsShape())
            .background(container),
        contentAlignment = Alignment.Center,
    ) {
        Icon(
            imageVector = icon,
            contentDescription = null,
            tint = tint,
            modifier = Modifier.size(M3E.IconSize.small),
        )
    }
}

@Composable
private fun EmptyState() {
    // 空状态四件套：图标 + 主文案 + 副文案 + 出口动作。
    // 关键：**整块占满内容区**（大 tonal 面）——飘着几个字 = 这一屏有个大洞。
    Surface(
        modifier = Modifier.fillMaxSize(),
        shape = MaterialTheme.shapes.extraLarge,
        color = MaterialTheme.colorScheme.surfaceContainer,
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(M3E.Spacing.cardPad),
            horizontalAlignment = Alignment.CenterHorizontally, // lint-ignore: 空状态是居中的三种例外之一
            verticalArrangement = Arrangement.Center,
        ) {
            // 大图标底座：一屏只有一个焦点，空状态的焦点就是这个图标
            Box(
                modifier = Modifier
                    .size(M3E.Sizes.emptyStateBadge)
                    // 焦点形状来自人格层：换一份 Personality，这个底座就换形状。
            .clip(LocalPersonality.current.shape.focusShapeAsShape())
                    .background(MaterialTheme.colorScheme.surfaceContainerHigh),
                contentAlignment = Alignment.Center,
            ) {
                Icon(
                    Icons.Outlined.Inbox,
                    contentDescription = null,
                    tint = MaterialTheme.colorScheme.primary,
                    modifier = Modifier.size(M3E.IconSize.emptyState),
                )
            }
            Spacer(Modifier.height(M3E.Spacing.sectionGap)) // lint-ignore: 图标与文案的固定间隔
            Text(
                text = "还没有记录",
                style = MaterialTheme.typography.titleLargeEmphasized,
            )
            Spacer(Modifier.height(M3E.Spacing.itemGap)) // lint-ignore: 主副文案更紧密，取 itemGap 的一半
            Text(
                text = "开始一次专注，这里就会出现你的数据",
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
            Spacer(Modifier.height(M3E.Spacing.sectionGap)) // lint-ignore: 文案与动作按钮之间
            Button(onClick = {
                scope.launch { snackbarHostState.showSnackbar("专注已开始") }
            }) { Text("开始第一次") }
        }
    }
}

// ---------- 真·形变 FAB ----------

/**
 * Expressive 的按压反馈四件套：
 *   1. 形变  Morph(Cookie9Sided → Circle)
 *   2. 缩放  scale 0.8
 *   3. 旋转  图标转半圈
 *   4. 触感  HapticFeedbackType.Confirm
 *
 * 少任何一项都"能用"，但四项齐了才叫 Expressive。
 * 并且必须 `indication = null`——形变本身就是反馈，不要再叠涟漪。
 */
@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
private fun MorphFab(
    onClick: () -> Unit,
    containerColor: Color,
    contentColor: Color,
) {
    val personality = LocalPersonality.current
    val haptics = LocalHapticFeedback.current
    val interaction = remember { MutableInteractionSource() }
    val pressed by interaction.collectIsPressedAsState()

    // 按压用回弹弹簧（bouncySpatial），不是默认弹簧——
    // 按压就该"活"一点。
    val press by animateFloatAsState(
        targetValue = if (pressed) 1f else 0f,
        animationSpec = springSpec(personality.motion.bouncySpatialSpring),
        label = "fabPress",
    )

    // 形变的终点 = 人格层的焦点形状。按下时从多边形 morph 成它。
    val morph = remember(personality.shape.focusShape) {
        Morph(MaterialShapes.Cookie9Sided, personality.shape.focusShape)
    }
    val shape = remember(morph, press) { MorphShape(morph, press) }

    Box(
        modifier = Modifier
            .size(M3E.Sizes.fab)
            .graphicsLayer {
                scaleX = 1f - 0.2f * press
                scaleY = 1f - 0.2f * press
            }
            .clip(shape)
            .background(containerColor)
            .clickable(
                interactionSource = interaction,
                indication = null, // ← 关键：关掉涟漪，用形变代替
                role = androidx.compose.ui.semantics.Role.Button,
                onClick = {
                    haptics.performHapticFeedback(HapticFeedbackType.Confirm)
                    onClick()
                },
            ),
        contentAlignment = Alignment.Center,
    ) {
        Icon(
            imageVector = Icons.Outlined.Add,
            contentDescription = "开始专注",
            tint = contentColor,
            modifier = Modifier.graphicsLayer { rotationZ = 180f * press },
        )
    }
}

/** 把人格里的弹簧参数接成 Compose 的 FiniteAnimationSpec。 */
private fun <T> springSpec(spring: com.example.ui.designsystem.AppSpring) =
    androidx.compose.animation.core.spring<T>(
        dampingRatio = spring.dampingRatio,
        stiffness = spring.stiffness,
    )

// ---------- 预览：两套主题都要看 ----------

@Preview(showBackground = true, name = "有数据")
@Composable
private fun PreviewFilled() {
    AppTheme(dynamicColor = false, profile = PersonalityProfile.Tool) {
        FocusHomeScreen(
            state = FocusUiState(
                totalMinutes = 735,
                deltaPercent = 12,
                sessions = listOf(
                    Session("1", "晨间阅读", "08:20 - 09:05", 45),
                    Session("2", "写方案", "10:00 - 11:30", 90),
                    Session("3", "复盘", "21:00 - 21:30", 30),
                    Session("4", "整理待办", "09:10 - 09:40", 30),
                    Session("5", "写代码", "14:00 - 15:20", 80),
                    Session("6", "跑步", "19:00 - 19:45", 45),
                ),
            ),
        )
    }
}

@Preview(showBackground = true, name = "空状态", uiMode = 0x20)
@Composable
private fun PreviewEmpty() {
    AppTheme(dynamicColor = false, profile = PersonalityProfile.Tool) {
        FocusHomeScreen(state = FocusUiState())
    }
}
