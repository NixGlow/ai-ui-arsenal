/*
 * 经典 MD3 黄金样板（非 Expressive）
 *
 * 行号索引：
 *   1–30    主题/依赖
 *   31–80   Scaffold + TopAppBar + NavigationBar
 *   81–145  LazyColumn：搜索 / 筛选 / Hero Card / ListItem
 *   146–175 AlertDialog + 空状态
 *
 * 约束：
 *   - 不出现 MotionScheme / MaterialShapes / Morph / Emphasized
 *   - 一屏只有一个 filled Button
 *   - 层级靠 surfaceContainer*，不靠 shadow
 */
package com.example.ui.screen

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.nestedScroll
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ListItem
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.example.ui.designsystem.Md3

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun Md3GoldenScreen() {
    var query by rememberSaveable { mutableStateOf("") }
    var selectedTab by rememberSaveable { mutableStateOf(0) }
    var selectedFilter by rememberSaveable { mutableStateOf(0) }
    var showDialog by remember { mutableStateOf(false) }
    val scrollBehavior = TopAppBarDefaults.pinnedScrollBehavior()

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("Library") },
                scrollBehavior = scrollBehavior
            )
        },
        bottomBar = {
            NavigationBar {
                val tabs = listOf("Home", "Search", "Settings")
                val icons = listOf(Icons.Default.Home, Icons.Default.Search, Icons.Default.Settings)
                tabs.forEachIndexed { index, label ->
                    NavigationBarItem(
                        selected = selectedTab == index,
                        onClick = { selectedTab = index },
                        icon = { Icon(icons[index], contentDescription = null) },
                        label = { Text(label) }
                    )
                }
            }
        },
        contentWindowInsets = WindowInsets.safeDrawing
    ) { padding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .nestedScroll(scrollBehavior.nestedScrollConnection),
            contentPadding = PaddingValues(
                start = Md3.Spacing.screenH,
                end = Md3.Spacing.screenH,
                top = padding.calculateTopPadding() + Md3.Spacing.itemGap,
                bottom = padding.calculateBottomPadding() + Md3.Spacing.sectionGap
            ),
            verticalArrangement = Arrangement.spacedBy(Md3.Spacing.itemGap)
        ) {
            item {
                OutlinedTextField(
                    value = query,
                    onValueChange = { query = it },
                    modifier = Modifier.fillMaxWidth(),
                    label = { Text("Search") },
                    singleLine = true
                )
            }

            item {
                Row(horizontalArrangement = Arrangement.spacedBy(Md3.Spacing.itemGap)) {
                    listOf("All", "Recent", "Starred").forEachIndexed { index, label ->
                        FilterChip(
                            selected = selectedFilter == index,
                            onClick = { selectedFilter = index },
                            label = { Text(label) }
                        )
                    }
                }
            }

            // 一屏唯一的焦点：Hero Card
            item {
                Card(
                    modifier = Modifier.fillMaxWidth(),
                    shape = MaterialTheme.shapes.medium,
                    colors = CardDefaults.cardColors(
                        containerColor = MaterialTheme.colorScheme.surfaceContainer
                    )
                ) {
                    Column(modifier = Modifier.padding(Md3.Spacing.cardPad)) {
                        Text(
                            text = "Focus card",
                            style = MaterialTheme.typography.titleLarge
                        )
                        Text(
                            text = "一屏只留一个主操作，其余降级为列表行。",
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                        Button(onClick = { showDialog = true }) {
                            Text("Open")
                        }
                    }
                }
            }

            item {
                Text(
                    text = "Recent",
                    style = MaterialTheme.typography.titleMedium
                )
            }

            items(3) { index ->
                ListItem(
                    headlineContent = { Text("Item $index") },
                    supportingContent = { Text("Supporting text") },
                    leadingContent = {
                        Icon(Icons.Default.Home, contentDescription = null)
                    },
                    trailingContent = { Text("12") },
                    modifier = Modifier.clickable { showDialog = true }
                )
            }

            item { HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant) }
        }
    }

    if (showDialog) {
        AlertDialog(
            onDismissRequest = { showDialog = false },
            title = { Text("Settings") },
            text = { Text("这里是对话框内容。") },
            confirmButton = {
                TextButton(onClick = { showDialog = false }) { Text("Close") }
            }
        )
    }
}
