---
description: 一屏一闭环地做 Android 界面 —— 读靶子 → 填构图 → 实现 → 渲染 → 看图 → 度量 → 修 → 冻结成组件
argument-hint: <屏幕名>，例如 settings / mounts / file-detail
---

# ui-screen $ARGUMENTS

对 `$ARGUMENTS` 这一屏做一次**完整闭环**，一次只做一屏。

> 一次改 20 屏 = 每屏 60 分（没有「渲染 → 看 → 改」的深迭代机会）。改透一屏 → 冻结成组件 → 后面 19 屏套用。

---

## 步骤 0 · 三张表（不写代码，先想清楚）

先扫一遍现状，拿到事实再填表 —— 否则入口表是凭想象写的：

```bash
bash scripts/lint-ia.sh app/src/main/java
```

怎么读：`IA-1` 重复路由 → 先合并再填表；`IA-4` 死路由 → 顺手删；
`IA-2` 设置页有跳转 → 挪回功能层；`IA-5` 深度 3 层 → 先跟用户确认层级。
其余按输出里的修法处理。

然后加载 `product-ia`，填这三张表贴给用户：

```
### 功能清单（这一屏涉及的能力，以及"不做什么"）
### 入口表（能力 / 唯一主入口 / 次要入口 / 禁止）
### 点击语义（对象 / 单击 / 长按 / 箭头）
```

- **本轮默认不新增功能**；要加，单独说理由等用户点头。
- **单击文件 ≠ 下载**；设置页只放配置；层级 ≤ 2。

**三张表没填完，不许进入步骤 1。** 这一屏后面 80% 的返工都来自这里。

---

## 步骤 1 · 读靶子

```bash
bash scripts/target-check.sh          # 参照物 ≥2 / 无占位符 / 参考图 ≥2
ls DESIGN.md reference/ 2>/dev/null || echo "缺 DESIGN.md —— 先跑 android-design-direction"
```

- **读 `DESIGN.md`**（色板 / 字体 / 密度 / 焦点载体 / 签名元素 / 禁止）
- **Read `reference/` 下的参考图**（至少 2 张）
- 读 `ui/kit/Components.kt`（如果存在）—— 有可复用的先复用

**没有 `DESIGN.md` 就停下**，先跑 `android-design-direction` 生成。
跳过这一步 = 这一屏会是「合规但平庸」的通用 M3 界面。

---

## 步骤 2 · 选密度与形态（30 秒，别跳过）

加载 `ui-patterns`，先定四个数，再谈配色：

| 决策 | 取值 | 依据 |
|---|---|---|
| 密度档 | 浏览 72 / 管理 56 / 紧凑 44 | 一屏要放 ≥10 条 → 56 |
| 列表形态 | 单列 / 双列 / 网格 | 靠文字判断 → 单列 |
| 导航形态 | 通栏 / 胶囊 / 无 | tab 数 3 且浏览型 → 胶囊 |
| 转场 | fade through / shared axis | tab → fade；进详情 → shared axis |

这四项错了，后面所有打磨都是刷漆。

### 再加五个决定

按 `decisions.md` 选五条写进回复：

```
D1 对比 48/16/12（3×）   D2 密度 高密度工具   D3 签名 区块左侧 2dp 竖线
D4 不对称 首行右出血 8dp  D5 删掉 卡片阴影 → surfaceContainerLow
```

五条不必全用，做到三条就够。D5 判据在 `ui-patterns` §9。

---

## 步骤 3 · 填 6 行构图

**按 `android-design-direction/references/mobile-principles.md` 开头的章节表选 2–3 节**——
确认这一屏在导航/内容/手势/触控/反馈 5 组原则上站得住（尤其是"一屏一个任务"与"信息密度"）。
**不要整份读**（~4k）；工具类 App 通常只需要 §二 + §六 + §七。

再读当前风格层的构图材料，把填写区答完：
- M3E：`m3e-ui/references/composition-recipe.md`
- MD3：可复用同一份构图问题，但组件按 `md3-ui` 选
- Miuix：`miuix-ui/references/miuix-mapping.md` + `golden-screen.kt`

```
1. 焦点   ：用户打开这一屏，第一眼必须看到的那一样东西是 ______________
2. 轴     ：全页所有内容左缘对齐到 ______________________
3. 分层   ：Hero 区 = ______ ／ 主体 = ______ ／ 次要 = ______
4. 密度   ：一屏放 ______ 个区块（默认上限 3；数据密集屏按任务放宽，但必须有层级）
5. 节奏   ：区块间距 ______，组内间距 ______
6. 细节   ：一个形变 ______ ／ 一个色调层 ______ ／ 一个滚动联动 ______
```

**先把这 6 行输出给用户看，再写代码。** 不要跳过——跳过这一步，
这一步本身就不会发生。

---

## 步骤 4 · 列状态矩阵

在写布局前，先列出这一屏的状态。每态写一句「用户看到什么 + 能做什么」：

| 状态 | 这一屏要不要 | 用户看到什么 / 能做什么 | 反馈或出口 |
|---|---|---|---|
| Content | 必须有 | | |
| Loading | 必须有 | | 骨架 / 居中 loading，>800ms 必现 |
| Empty | 必须有 | | 主按钮（不是只有"暂无数据"） |
| Error | 必须有 | | 人话 + 重试 + 原始错误折叠 |
| Offline / Partial / Permission / Disabled | 按需 | | 见 `quality-gates.md` §1 |

缺一个态就在回复里说明为什么；**不要只做 Content 就交付**。

---

## 步骤 5 · 实现

**不要从零写**：先 `ui/kit/Components.kt` → 再当前风格层的黄金样板变形
（如 `md3-ui/references/golden-screen.kt`；M3E / Miuix 各用自己那份）→ 最后才新写。
复用时只改数据模型、文案、业务组件；`Scaffold` 的 `inner` padding 与
`LazyColumn(verticalArrangement = spacedBy(sectionGap))` 结构原样保留。

一整组列表**按风格层选，别串**：

- **M3E**：`SegmentedListItem` + `ListItemDefaults.segmentedShapes(index, count)` /
  `segmentedColors(containerColor = surfaceContainer)`。
  **不要**再套一层 Surface——细缝和首尾圆角会跟容器同色，几何全被吃掉
- **MD3**：`ListItem` + `HorizontalDivider(color = outlineVariant)`。
  MD3 **没有** `SegmentedListItem`，照 M3E 抄会编译不过
- **Miuix**：`BasicComponent` / `Card`，按压反馈交给 `PressFeedbackType`，不自绘缩放

空状态四件套：图标 / 主文案 / 副文案 / 出口按钮。

**必须遵守 `DESIGN.md`**：色板取自第 2 节、字体取自第 3 节、
密度取自第 4 节、焦点载体取自第 5 节。

**偏离 `golden-screen.kt` 的结构**（分栏、地图、播放器等）——
先在回复里说明「我是基于黄金样板改的，第 X 区块是新结构」，再写。

---

## 步骤 6 · 渲染

```bash
./scripts/ui-render.sh
```

产出在 `build/ui-shots/`。至少六张：竖屏浅色 / 竖屏深色 / 横屏 / 空 / 加载 / 错误。

**没有渲染后端**：按 `android-ui-visual` skill 第 2.1 节配置 Roborazzi。
配好后继续，不要跳过这步——**跳过渲染就等于这一屏没做完**。

---

## 步骤 7 · 看图（不可跳过）

**先读 `build/ui-thumbs/*.thumb.png`（200px），再读原图。** 细节被抹掉，
剩下的是层级本身。逐张回答三问，每问指到具体位置：

1. **第一眼落在哪？** 位置 + 它是什么（合格：`顶部偏左的「已签到」`）
2. **灰度下还剩几层？** 只剩 1–2 层 = 层级靠彩色硬撑
3. **哪块最碍眼？** 指位置，并说改哪一处

**落点 ≠ 步骤 3 声明的焦点 → 改布局，不许改声明迁就现状。**

成对比较：和上一版/标杆并排，只答「哪个更好 / 好在哪 / 输的改哪一处」；
连续两轮都选对手 → 回滚。

再看：空 / 加载 / 错误三张，有没有告诉用户"下一步做什么"？
- 空 / 加载 / 错误三张：有没有告诉用户"下一步做什么"，还是只写"暂无数据/出错了"？
- 列表 / 搜索结果：够不够让用户**不开新页就能做判断**（片段、面包屑、关键字段）？

### 五处最容易自己看不见的地方（逐张核对）

```
□ 底栏遮挡：最后一项能不能滚到导航栏上方？多选条和导航栏有没有同时出现？
□ 文字裁切：分组标题、副标题、按钮文字有没有被切掉半个字？
□ 文字换行：副标题有没有被挤成三行、单字成行（"…679 毫 / 秒"）？
□ 重复信息：标题已经说了的信息，下面有没有再占一整行说一遍（路径条/文件名）？
□ 空态出口：空/错/无权限，有没有一个能点的按钮，还是只有一句"暂无数据"？
```

发现任何一条 → 这是 P0，先修再谈审美。

---

## 步骤 8 · 度量

```bash
./scripts/ui-gate.sh build/ui-shots --profile list   # 按屏型：list/detail/form/dashboard/empty
```

按 `android-ui-visual` 的 P0/P1/P2 分级。
**焦点比只提示、不阻塞** —— 它量的是显著量占比，不是层级；层级以上一步的三问为准。

---

## 步骤 9 · 修（按看到的改，不是按"我觉得"改）

对着步骤 7 的观察 + 步骤 8 的数字改。改完重跑步骤 6~8。

**门禁退出码必须为 0**，且图上没有问题，才算这一屏完成。

---

## 步骤 10 · 冻结

把这一屏里可复用的部分抽成组件，追加到 `ui/kit/Components.kt`：

```kotlin
@Composable
fun SettingRow(
    title: String,
    value: String?,
    modifier: Modifier = Modifier,
    onClick: () -> Unit = {},
) { ... }
```

规则：
- 组件必须带 `@Preview`（它就是下一轮的黄金样板）
- 组件里的取值必须来自 `DESIGN.md` + 风格层 Token
- `Components.kt` 超过 500 行就拆（按 feature 分文件）

**不要冻结**：只有这一屏用的业务逻辑、数据模型、一次性状态。

---

## 步骤 11 · 真机跑一遍（截图不算）

加载 `runtime-verify`，对这一屏做最小集：

```bash
./gradlew :app:installDebug
adb shell am force-stop <pkg>
adb shell am start -n <pkg>/.MainActivity
```

逐项：

```
□ 能进入这一屏（不是白屏 / 不是崩溃）
□ 每个可点元素都点一次，150ms 内有可见反馈
□ 刷新：有转圈，完成后有"刚刚更新"之类的痕迹
□ 空 / 错 / 无权限：三态都能真的触发一次（断网、空目录、拒绝权限）
□ 返回：回到上一屏，滚动位置还在
□ 若有本地服务：bash scripts/smoke.sh --base http://<局域网IP>:<端口>
□ 录 10 秒屏：转场不闪白、不横推、返回是倒放
```

**这一屏有 HTTP 服务入口的，必须用系统浏览器打开一次**，不能只在 App 内 WebView 里看。

没跑过的项，在验收里写「未验证」，不要写「通过」。

---

## 输出格式

```
## $ARGUMENTS 已完成

### 三张表
| 能力 | 主入口 | 点击语义 | 本轮是否新增 |
|---|---|---|---|

### 密度与形态
密度 56dp / 单列 / 胶囊导航 / fade through

### 构图
<6 行填写区>

### 改了什么
| 文件:行 | 改动 | 为什么 |
|---|---|---|

### 验收（每条必须指得出产物，指不出的写"未验证"）
- lint-ia：`.ui-evidence/lint-ia-<ts>.json`（ERROR 0；路由 N 条 / 屏 N 个）
- lint：`.ui-evidence/lint-ui-<ts>.json`（ERROR 0）
- ui-gate：`.ui-evidence/ui-gate-<ts>.json`（exit 0，焦点比 2.8 / 原 1.05）
- 截图：`build/ui-shots/` 6 张，逐张 Read 过（浅色/深色/横屏/空/加载/错误）
- 五查已核对：底栏遮挡/文字裁切/换行/重复信息/空态出口
- 真机：人工项（冷启动、可点元素 N/N 有反馈、刷新有 loading）
- 转场录屏：未验证

### 冻结
- SettingRow → ui/kit/Components.kt

### 下一步
<建议做哪一屏，为什么>
```

**没检查就写"未检查"，别默认通过；别写"整体良好"这种指不出产物的话。**

写完存成文件，再自核一遍：`bash scripts/audit-claims.sh <文件>`。
退出码非 0 = 某个"通过"对不上产物 —— 改报告，或者去真跑。
