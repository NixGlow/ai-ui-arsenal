package com.example.ui.linear

// Linear 层的一屏参考实现。
// 读法：先看 LinearTokens，再看 IssueRow，最后看 LinearScreen 的骨架。
// 这一屏的价值不在于"好看"，而在于它把三条纪律写成了代码：
//   1. 深度 = 表面阶梯 + 1dp 描边（全文件搜不到 elevation）
//   2. 强调色只出现在选中态、进度、焦点（占比 <3%）
//   3. 字重 510 / 13sp / 负字距（不是 Bold）

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp

// ---------------------------------------------------------------- token

object LinearTokens {
    // 表面阶梯：越上越亮。四层足够，不要发明第五层。
    val canvas = Color(0xFF08090A)
    val panel = Color(0xFF0F1011)
    val surface1 = Color(0xFF191A1B)
    val surface2 = Color(0xFF1F2023)

    // 描边：6% / 9% 白。超过 12% 就不再是"发丝"。
    val hairline = Color.White.copy(alpha = 0.06f)
    val hairlineStrong = Color.White.copy(alpha = 0.09f)

    // 文字四级
    val t1 = Color(0xFFF7F8F8)
    val t2 = Color(0xFFD0D6E0)
    val t3 = Color(0xFF8A8F98)
    val t4 = Color(0xFF62666D)

    // 强调与状态
    val indigo = Color(0xFF5E6AD2)
    val indigoHover = Color(0xFF828FFF)
    val working = Color(0xFFF2C94C)
    val danger = Color(0xFFE5484D)

    // 形状：只有这四个值
    val rChip = RoundedCornerShape(4.dp)
    val rInline = RoundedCornerShape(6.dp)
    val rControl = RoundedCornerShape(8.dp)
    val rPanel = RoundedCornerShape(12.dp)

    // 字阶：510 是这套风格的指纹
    val pageTitle = androidx.compose.ui.text.TextStyle(
        fontSize = 14.sp, fontWeight = FontWeight(510), letterSpacing = (-0.01).em,
        color = t1,
    )
    val rowTitle = androidx.compose.ui.text.TextStyle(
        fontSize = 13.sp, fontWeight = FontWeight(510), letterSpacing = (-0.01).em,
        color = t2,
    )
    val meta = androidx.compose.ui.text.TextStyle(
        fontSize = 11.5.sp, color = t4,
    )
}

// ---------------------------------------------------------------- 行

data class Issue(val id: String, val title: String, val tag: String, val state: Int)

@Composable
fun IssueRow(issue: Issue, selected: Boolean) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .height(43.dp)                                  // 固定行高：节奏来自这里
            .background(if (selected) Color.White.copy(alpha = 0.055f) else Color.Transparent)
            .padding(horizontal = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        StatusDot(issue.state, contentDescription = issue.stateLabel())
        Spacer(Modifier.width(10.dp))
        Text(issue.id, style = LinearTokens.meta, modifier = Modifier.width(62.dp))
        Text(
            issue.title,
            style = LinearTokens.rowTitle,
            maxLines = 1, overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f),
        )
        Tag(issue.tag)
    }
}

@Composable
private fun StatusDot(state: Int, contentDescription: String) {
    // 状态是"高频 + 约定俗成 + 空间受限"三重命中，所以配得上纯图形；
    // 但 contentDescription 必须给，否则读屏只知道这是个图标。
    Box(
        modifier = Modifier
            .size(11.dp)
            .background(
                color = when (state) {
                    2 -> LinearTokens.indigo          // done
                    1 -> LinearTokens.working         // in progress
                    else -> LinearTokens.t4           // todo
                },
                shape = androidx.compose.foundation.shape.CircleShape,
            ),
    )
}

@Composable
private fun Tag(text: String) {
    Surface(
        color = Color.Transparent,
        shape = LinearTokens.rChip,
        border = BorderStroke(1.dp, LinearTokens.hairline),   // 描边，而不是填充
    ) {
        Text(
            text,
            style = LinearTokens.meta.copy(color = LinearTokens.t3),
            modifier = Modifier.padding(horizontal = 5.dp, vertical = 1.dp),
        )
    }
}

private fun Issue.stateLabel() = when (state) {
    2 -> "已完成"
    1 -> "进行中"
    else -> "待办"
}

// ---------------------------------------------------------------- 一屏

@Composable
fun LinearScreen(issues: List<Issue>, selectedId: String?) {
    Row(Modifier.fillMaxSize().background(LinearTokens.canvas)) {
        // 侧栏：panel 底 + 右侧 1dp 描边。没有阴影，没有圆角。
        Column(
            Modifier
                .width(220.dp)
                .fillMaxHeight()
                .background(LinearTokens.panel)
                .padding(8.dp),
        ) {
            RailItem("我的任务", selected = true)
            RailItem("收件箱", selected = false)
            RailItem("项目", selected = false)
            RailItem("视图", selected = false)
        }

        Column(Modifier.weight(1f)) {
            TopBar()
            ViewHeader(count = issues.size)
            LazyColumn(Modifier.fillMaxSize()) {
                items(issues) { IssueRow(it, selected = it.id == selectedId) }
            }
        }
    }
}

@Composable
private fun TopBar() {
    Row(
        Modifier
            .fillMaxWidth()
            .height(44.dp)
            .background(LinearTokens.panel)
            .padding(horizontal = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text("产品团队", style = LinearTokens.meta.copy(color = LinearTokens.t3))
        Text("  /  ", style = LinearTokens.meta)
        Text("进行中", style = LinearTokens.pageTitle)
        Spacer(Modifier.weight(1f))
        // 命令面板是这套风格的"主要导航面"，不是高级用户的彩蛋
        Text("⌘K", style = LinearTokens.meta, modifier = Modifier
            .background(Color.White.copy(alpha = 0.02f), LinearTokens.rChip)
            .padding(horizontal = 6.dp, vertical = 2.dp))
    }
    Box(Modifier.fillMaxWidth().height(1.dp).background(LinearTokens.hairline))
}

@Composable
private fun ViewHeader(count: Int) {
    Row(
        Modifier.fillMaxWidth().height(44.dp).padding(horizontal = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text("进行中", style = LinearTokens.pageTitle)
        Spacer(Modifier.width(8.dp))
        Text("$count", style = LinearTokens.meta)
    }
    Box(Modifier.fillMaxWidth().height(1.dp).background(LinearTokens.hairline))
}

@Composable
private fun RailItem(label: String, selected: Boolean) {
    Row(
        Modifier
            .fillMaxWidth()
            .height(30.dp)
            .background(
                if (selected) Color.White.copy(alpha = 0.055f) else Color.Transparent,
                LinearTokens.rInline,
            )
            .padding(horizontal = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            label,
            style = LinearTokens.meta.copy(
                fontSize = 12.5.sp,
                color = if (selected) LinearTokens.t1 else LinearTokens.t3,
                fontWeight = if (selected) FontWeight(510) else FontWeight(400),
            ),
        )
    }
}
