/*
 * Miuix 黄金样板（试点层）
 *
 * 依据 Miuix 0.9.x 文档的 API 编写；Miuix 是实验性库，升级后先编译再抄。
 * 行号索引：
 *   1–35    主题根 + 依赖
 *   36–85   Scaffold + SmallTopAppBar + NavigationBar
 *   86–145  LazyColumn：搜索 / Hero Card / BasicComponent 列表
 *   146–190 OverlayBottomSheet + OverlayDialog（必须在 Scaffold 内）
 *
 * 结构约束（不要改）：
 *   MiuixTheme > Scaffold > Box > { LazyColumn, OverlayBottomSheet, OverlayDialog }
 *   弹层放在 Scaffold 外 = 不显示，而且不报编译错。
 */
package com.example.ui.screen

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.example.ui.designsystem.MiuixTokens
import top.yukonga.miuix.kmp.basic.BasicComponent
import top.yukonga.miuix.kmp.basic.Button
import top.yukonga.miuix.kmp.basic.ButtonDefaults
import top.yukonga.miuix.kmp.basic.Card
import top.yukonga.miuix.kmp.basic.Icon
import top.yukonga.miuix.kmp.basic.IconButton
import top.yukonga.miuix.kmp.basic.NavigationBar
import top.yukonga.miuix.kmp.basic.NavigationBarItem
import top.yukonga.miuix.kmp.basic.Scaffold
import top.yukonga.miuix.kmp.basic.SmallTopAppBar
import top.yukonga.miuix.kmp.basic.Text
import top.yukonga.miuix.kmp.basic.TextButton
import top.yukonga.miuix.kmp.basic.TextField
import top.yukonga.miuix.kmp.icon.MiuixIcons
import top.yukonga.miuix.kmp.icon.extended.Contacts
import top.yukonga.miuix.kmp.icon.extended.Settings
import top.yukonga.miuix.kmp.icon.extended.VerticalSplit
import top.yukonga.miuix.kmp.overlay.OverlayBottomSheet
import top.yukonga.miuix.kmp.overlay.OverlayDialog
import top.yukonga.miuix.kmp.theme.ColorSchemeMode
import top.yukonga.miuix.kmp.theme.MiuixTheme
import top.yukonga.miuix.kmp.theme.ThemeController

@Composable
fun MiuixGoldenScreen() {
    // 1. 主题根：整个 App 只能有一个
    val controller = remember { ThemeController(ColorSchemeMode.System) }

    MiuixTheme(controller = controller) {
        var query by rememberSaveable { mutableStateOf("") }
        var selectedTab by rememberSaveable { mutableStateOf(0) }
        var showSheet by remember { mutableStateOf(false) }
        var showDialog by remember { mutableStateOf(false) }

        // 2. Scaffold 同时是 popup host：Overlay* 必须放在它的 content 里
        Scaffold(
            topBar = {
                SmallTopAppBar(
                    title = "Library",
                    actions = {
                        IconButton(onClick = { showDialog = true }) {
                            Icon(
                                imageVector = MiuixIcons.Settings,
                                contentDescription = "Settings"
                            )
                        }
                    }
                )
            },
            bottomBar = {
                NavigationBar {
                    val tabs = listOf("Home", "Contacts", "Settings")
                    val icons = listOf(
                        MiuixIcons.VerticalSplit,
                        MiuixIcons.Contacts,
                        MiuixIcons.Settings
                    )
                    tabs.forEachIndexed { index, label ->
                        NavigationBarItem(
                            selected = selectedTab == index,
                            onClick = { selectedTab = index },
                            icon = icons[index],
                            label = label
                        )
                    }
                }
            }
        ) { padding ->
            Box(modifier = Modifier.fillMaxSize()) {
                LazyColumn(
                    modifier = Modifier.fillMaxSize(),
                    contentPadding = PaddingValues(
                        start = MiuixTokens.Spacing.screenH,
                        end = MiuixTokens.Spacing.screenH,
                        top = padding.calculateTopPadding() + MiuixTokens.Spacing.itemGap,
                        bottom = padding.calculateBottomPadding() + MiuixTokens.Spacing.sectionGap
                    ),
                    verticalArrangement = Arrangement.spacedBy(MiuixTokens.Spacing.itemGap)
                ) {
                    item {
                        TextField(
                            value = query,
                            onValueChange = { query = it },
                            label = "Search"
                        )
                    }

                    // 一屏唯一的焦点：Hero Card
                    item {
                        Card(insideMargin = PaddingValues(MiuixTokens.Spacing.cardPad)) {
                            Text(
                                text = "Focus card",
                                style = MiuixTheme.textStyles.headline1
                            )
                            Spacer(modifier = Modifier.height(MiuixTokens.Spacing.itemGap))
                            Text(
                                text = "一屏只留一个主操作，其余降级为列表行。",
                                style = MiuixTheme.textStyles.body2,
                                color = MiuixTheme.colorScheme.onSurfaceContainerVariant
                            )
                            Spacer(modifier = Modifier.height(MiuixTokens.Spacing.cardPad))
                            Button(
                                onClick = { showSheet = true },
                                colors = ButtonDefaults.buttonColorsPrimary()
                            ) {
                                Text("Open sheet")
                            }
                        }
                    }

                    items(3) { index ->
                        BasicComponent(
                            title = "Item $index",
                            summary = "Supporting text",
                            onClick = { showSheet = true }
                        )
                    }
                }

                // 3. 弹层：放在 Scaffold content 内，而不是 MiuixTheme 下
                OverlayBottomSheet(
                    show = showSheet,
                    title = "Actions",
                    onDismissRequest = { showSheet = false }
                ) {
                    Column(modifier = Modifier.fillMaxWidth()) {
                        BasicComponent(
                            title = "Share",
                            onClick = { showSheet = false }
                        )
                        BasicComponent(
                            title = "Duplicate",
                            onClick = { showSheet = false }
                        )
                    }
                }

                OverlayDialog(
                    title = "Settings",
                    summary = "Dialog content",
                    show = showDialog,
                    onDismissRequest = { showDialog = false }
                ) {
                    Column(modifier = Modifier.fillMaxWidth()) {
                        Text(
                            text = "这里是对话框内容。",
                            style = MiuixTheme.textStyles.body2
                        )
                        Spacer(modifier = Modifier.height(MiuixTokens.Spacing.cardPad))
                        TextButton(
                            text = "Close",
                            onClick = { showDialog = false },
                            modifier = Modifier.fillMaxWidth()
                        )
                    }
                }
            }
        }
    }
}
