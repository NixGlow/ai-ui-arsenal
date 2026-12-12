# 项目约定（Android）— 请把下面每一项改成你项目的真实事实

> Agent 读不到这些事实就只能靠猜，猜出来的东西一定和项目不一致。
> 这份文件比任何 skill 都重要，装完先花 10 分钟改它。

## 0. 视觉方向（v2 引入，v3 强化为「人格五件套」，最重要）

本项目的视觉方向文件：**`DESIGN.md`**（项目根）

- 有 `DESIGN.md` → 所有界面按它执行：色板、字体、密度、焦点载体、签名元素
- 没有 → 加载 `android-design-direction` 生成一份，先让用户确认
- 参考图在 `reference/`，**人可随时替换**

**写任何界面之前必须先读 `DESIGN.md` 和参考图。**
没有靶子的界面 = 合规但平庸的标准 M3。

## 0.1 读取顺序（省 token，默认按这个来）

1. 本文件 + `DESIGN.md`（项目的真实事实）；先跑 `scripts/target-check.sh` 确认靶子齐了
2. **`android-design-direction/references/decisions.md`** —— 五个决定（D1–D5），一句话一条
3. **`product-ia`** —— 填三张表：功能清单 / 入口表 / 点击语义（不写代码，先想清楚）
4. **`ui-patterns`** —— 选密度档、列表形态、导航形态、转场（拿数值）
5. 当前风格层的 `SKILL.md`（只读一个，不要三套都读）
6. 当前风格层的 `golden-screen.kt`，按文件头行号**只读需要的片段**
7. 卡住时再读 1 份配方：`composition-recipe.md` / `layout-recipes.md` / `theme-recipe.md`
8. 交付前 `runtime-verify` —— 真机跑一遍

**禁止**：读另外两套风格层；整份读 `Personality.kt` / `M3ETokens.kt`；整份读 `README.md` / `CHANGELOG.md`。
一次任务的读取上限约 **12k tokens**；超了先停下来收窄范围，不要继续整份吞。
`scripts/token-audit.py` 会按 SKILL / reference / golden 分档检查。

## 0.2 产品事实（装完必须填，不填就会自己编功能）

### 功能清单

只列**已经在做**的，不列"以后可能做"的：

| 功能 | 谁用 / 什么场景 | 主入口 |
|---|---|---|
| （例）浏览文件 | 找文件、进文件夹 | 文件 tab |
| （例）切换存储源 | 在多个网盘间切 | 文件页顶部切换器 |
| | | |

> **不在这张表里的功能，不许新增。** 要加先跟用户确认，加完补进表里。

### 入口表（一能力一入口）

| 能力 | 唯一主入口 | 允许的次要入口 | 明令禁止 |
|---|---|---|---|
| | | | |

规则见 `product-ia` §2。**设置页只放配置，不放内容浏览。**

### 点击语义

| 对象 | 单击 | 长按 |
|---|---|---|
| 文件夹 | 进入 | 多选 |
| 文件 | 预览 / 打开 | 多选 |
| | | |

> ⚠️ **单击文件永远不是下载。** 下载必须是显式动作。

### 本地服务（没有就删掉这一节）

- 端口：______ ／ 绑定：`0.0.0.0`（不是 `127.0.0.1`，否则局域网连不上）
- 端点：______
- 浏览器入口：`http://<局域网IP>:<端口>/`
- 冒烟：`bash scripts/smoke.sh --base http://<局域网IP>:<端口>`

## 0.3 交付纪律：没有证据就等于没做

这不是道德要求，是接口约定 —— `scripts/audit-claims.sh` 会拿它核你的交付报告。

**每个"通过"必须能指出产物，只有这几种合法写法：**

| 你写 | 必须同时给出 | 缺了会怎样 |
|---|---|---|
| lint 通过 | `.ui-evidence/lint-ui-*.json`（exit=0） | 判「声称无证据」 |
| lint-ia 通过 | `.ui-evidence/lint-ia-*.json`（exit=0） | 同上 |
| ui-gate 通过 | `.ui-evidence/ui-gate-*.json`（exit=0） | 同上 |
| 改造完成 | `.ui-evidence/style-check-*.json`（exit=0，且无 IDENTICAL 页） | 判「声称改造了但没改」 |
| smoke 通过 | `.ui-evidence/smoke-*.json` | 同上 |
| N 张截图已看 | `build/ui-shots/` 里真有 N 个 PNG | 同上 |
| 真机 / 录屏 | 人工项，脚本核不了 | 标「人工」，不许写成「通过」 |
| 没跑 | 写「未验证」 | — |

规则：

1. **先跑，再写。** 报告是产物的描述，不是计划书。
2. **「未验证」永远不会被打回，「通过」但没跑一定被打回。** 隐瞒比缺失严重。
3. **禁写「整体良好」「应该没问题」「已充分考虑」** —— 这些词指不出任何产物。
4. 门禁跑完自动留痕到 `.ui-evidence/`，不用手记。**留痕为空 = 没跑过。**

自检脚本：

```bash
bash scripts/doctor.sh            # 装了但没被加载？先看这个
bash scripts/audit-claims.sh 你的交付报告.md   # 报告里的"通过"有产物吗
```

## 1. 风格层（必须只选一个）

本项目使用：**`M3E`** ／ `MD3` ／ `Miuix` ／ `Linear` ← 删掉三个，只留一个

- 选 M3E → 加载 `m3e-ui`，主题入口是**带 `motionScheme` 参数的 `MaterialTheme` 重载**，动效走 `MotionScheme`
- 选 MD3 → 加载 `md3-ui`，主题入口 `MaterialTheme`（material3 1.2–1.4），动效走 `tween`
- 选 Miuix → 加载 `miuix-ui`，主题入口 `MiuixTheme(controller = ThemeController(...))`，
  组件从 `top.yukonga.miuix.kmp.basic.*` 取；`OverlayDialog` / `OverlayBottomSheet` 必须在 Miuix `Scaffold` 内
- 选 Linear → 加载 `linear-ui`，主题入口 `LinearDarkScheme` + `Linear` token；
  近黑画布 `#08090A`、单一靛蓝 `#5E6AD2`、**零 elevation、零渐变**、圆角只允许 4/6/8/12、字重 510

四套互斥。**同时出现两套主题（`MiuixTheme` + `MaterialTheme`）或两套动效 = 混搭**，直接打回。
Miuix 是实验性依赖：锁精确版本，先做一屏试点，不要一上来全量迁移。

**装进来的文件必须和这一行一致**（`install.sh --project --style <层>`）：

| 选层 | `designsystem/` 里会有 | 主题入口 |
|---|---|---|
| M3E | `AppTheme.kt` / `Personality.kt` / `Type.kt` / `M3ETokens.kt` | 带 `motionScheme` 的 `MaterialTheme` |
| MD3 | 只有 `Md3Tokens.kt` + `theme-system.md` | 项目自己的 `MaterialTheme`（material3 1.2–1.4） |
| Miuix | 只有 `MiuixTokens.kt` + `theme-system.md` | `MiuixTheme(controller = …)` |
| Linear | 只有 `LinearTokens.kt` + `theme-system.md` | `MaterialTheme(colorScheme = LinearDarkScheme)` |

> ⚠️ **装错层 = 编译不过。** M3E 的 `AppTheme` 用了 `MotionScheme` / `MaterialShapes`，
> MD3 没有这些 API；Miuix 项目里出现 `MaterialTheme` 会被 `lint-ui.sh` 判 ERROR。
> 从旧版本升上来、换过风格层的项目，先看 `designsystem/` 里有没有上一层的残留文件。

> ⚠️ **material3 没有 `MaterialExpressiveTheme` 这个函数**（1.5.0 也没有）。
> Expressive 的官方入口就是 `MaterialTheme(colorScheme, motionScheme, shapes, typography)`。
> 照着旧教程写主题入口 = 编译不过。

## 1b. 人格层（本项目的视觉语言）

人格层 = **色 / 形 / 字 / 动效** 四件套，换一份就是换一种观感，组件层无感。

本项目人格：**`Tool`** ／ `Classic` ← 删掉一个，只留一个

- `Tool` —— 工具类 App：信息密度优先、秩序感强、单一强调色、圆角收敛
- `Classic` —— 圆润亲和的消费类风格

对应到代码：`AppTheme(profile = PersonalityProfile.Tool) { ... }`

⚠️ **动态取色会接管配色**——`dynamicColor = true` 时壁纸说了算，人格层的色板不生效。
要人格层生效就保持 `dynamicColor = false`。

改人格 = 改 `designsystem/Personality.kt` 里的色板 / 圆角 / 字阶 / 弹簧参数，
**并同步改项目根的 `DESIGN.md` 第 3 节**（verify-kit 会检查两边字段是否一一对应）。

## 2. 技术栈

- Kotlin 2.3.x / Compose BOM 2026.11.01 / material3 1.5.0
  （实测组合：1.5.0-alpha15 / compileSdk 36 / AGP 8.6.0 / Kotlin 2.3.21 / JDK 21）
- **选 MD3 时不要求 material3 1.5**：1.2–1.4 即可，`compileSdk` 35 也能跑；
  但不能引入 `MotionScheme` / `MaterialShapes` / `Emphasized`
- 选 Miuix 时不强制 material3 1.5；以 Miuix 版本矩阵为准，锁精确版本
- minSdk 26 / targetSdk 36 / compileSdk 36
  （若用 material3 1.5.0 stable，则 targetSdk/compileSdk 要 37、AGP 要 9.1.0）
- 📋 版本要求以 `m3e-ui/references/version-matrix.md` 为准
- 架构：MVVM + 单向数据流，UiState 用 `sealed interface`
- 依赖注入：Hilt
- 序列化：kotlinx-serialization（不用 Gson）
- 图片：Coil 3，必须传 `size()`
- 导航：Navigation Compose（类型安全路由）

## 3. 目录

```
app/src/main/java/<pkg>/
├── ui/
│   ├── designsystem/     Token、主题、语义色（唯一允许写颜色/尺寸常量的地方）
│   ├── kit/              跨屏复用组件（每屏验收通过后冻结到这里）
│   └── <feature>/        屏级 Composable + ViewModel
├── data/                 Repository、DataSource
└── domain/               UseCase、模型
```

项目根额外需要：
```
DESIGN.md              视觉方向（色板/字体/密度/焦点/签名元素）
reference/*.png        参考图（人提供，AI 不许删改）
scripts/               lint-ui.sh / lint-ia.sh / style-check.sh / ui-render.sh / ui-gate.sh / measure.py
```

## 4. 硬性规则

- 所有尺寸来自 `M3E.Spacing` / `Md3.Spacing` / `MiuixTokens.Spacing`，**不许字面量 dp**
- 所有字号来自 `MaterialTheme.typography` / `MiuixTheme.textStyles`，**不许 `fontSize = 18.sp`**
- 所有颜色来自 `colorScheme` / `semanticColors()` / `MiuixTheme.colorScheme`，**不许 `Color(0xFF...)`**
- **所有颜色取值来自 `DESIGN.md` 第 2 节的色板**，不许自造色值
- 圆角来自 `MaterialTheme.shapes.*` / `CardDefaults.CornerRadius` / `MiuixTokens.Radius`，字面量圆角视为错误
- 列表一律 `LazyColumn` + `key`，禁止 `Column { forEach }`
- Flow 用 `collectAsStateWithLifecycle()`
- 触控区 ≥ 48.dp
- 必须 edge-to-edge（`enableEdgeToEdge()`），内容吃 `inner` padding
- **一屏一个焦点**（用缩略图三问确认第一眼落点，不靠焦点比数值），底部留白 ≤ 50%
- **一能力一入口**：同一份数据不许从两个地方进（设置页放内容入口 = 违规）
- **单击文件/卡片 ≠ 下载**：下载必须是显式按钮或多选后的动作
- **每个异步动作四态齐全**（idle / loading / success / error），刷新必须有可见反馈
- 错误文案必须是**人话 + 一个动作**；原始 `code=/stacktrace` 只能折叠展示
- 列表密度按 `ui-patterns` §1 选档：文件/任务列表用 56dp，不许 72dp 铺满

## 5. 禁止

- 同时使用两套风格层（M3 / M3E / Miuix 任意两套）
- `androidx.compose.material.*`（M2）
- `expressiveDarkColorScheme()`（不存在）
- `Modifier.shadow()` 做常规层级
- 自绘官方已有的组件（`ListItem` / `Switch` / `TopAppBar` / `BasicComponent`）
- 一屏多个 filled Button
- 图标底座墙（每行左边套一个 40dp 灰方块）
- `fillParentMaxHeight(0.72f)` 这类硬挪重心的写法
- 编造评价、用户数、假数据
- **凭空加功能**（最近访问 / 推荐 / 使用统计 / 新手引导）——不在 `0.2` 功能清单里就不许做
- **双层底栏**（多选条 + 导航栏同时存在）
- **整页红底错误**、把后端错误码当主文案铺在页面上
- **设置页里再放一个"管理 XX"**（和某个 tab 首屏长得一样的入口）

## 6. 交付前

```bash
# 三道脚本门禁，一次跑完（推荐；漏跑一道会被汇总记录抓出来）
./scripts/gate-all.sh --src app/src/main/java --shots build/ui-shots

# 想分开跑也行，但三道都得跑
./scripts/lint-ia.sh app/src/main/java     # 结构：入口重复 / 死路由 / 层级过深 → .ui-evidence/
./scripts/lint-ui.sh app/src/main/java     # 写法合规 → .ui-evidence/
./scripts/ui-render.sh                     # 渲染出图
./scripts/ui-gate.sh build/ui-shots --profile list   # 渲染达标（退出码必须 0）→ .ui-evidence/
# 屏型按这一屏选：list/detail/form/dashboard/empty；不填按 list 处理

./scripts/build-check.sh                   # 编译留痕；不跑就不能在报告里写「编译通过」
bash scripts/doctor.sh                     # 这套包真的被加载了吗（装错位置=没装）
bash scripts/audit-claims.sh 报告.md        # 报告里的"通过"对得上产物吗
```

**三道脚本门禁都要跑，缺一不可：**
- `lint-ia.sh` 查「**这个页面该不该存在、这个入口该不该在这里**」
- `lint-ui.sh` 查「写法合规吗」
- `ui-gate.sh` 查「画出来对不对」

只有后两个 = 合规、好看、但结构是烂的（页面重复、入口嵌套、三级跳）。
结构错了返工成本最高：视觉不对改一天，结构不对要重做。

> **`ui-gate` 第 0 关是「这一屏到底有没有画东西」**：内容面积 < 0.8% 直接判空屏失败。
> v3.9.4 及以前所有判据都是「越界才失败」，一张纯色空白 PNG 没有任何指标越界，
> 输出「全部通过 ✅」—— 门禁给它要消灭的东西打了满分。
> 如果 `ui-gate` 报「不能算通过 / 无样本」，不是让你加 `--skip-gate`，
> 是这一屏的构图没被验证过。

> **看图不是可选项。** `ui-render.sh` 会生成 `build/ui-thumbs/`（200px 缩略 / 灰度 / 九宫格）。
> 交付前必须 Read 每张 `*.thumb.png`，回答 `android-ui-visual` §2.2 的三问：
> 第一眼落在哪 / 灰度剩几层 / 哪块最碍眼。
> `ui-gate` 的焦点比自 v3.9.12 起只提示、不阻塞 —— 它量的是显著量占比，不是层级。

> `lint-ia` 最好**在动手之前**先跑一遍现有代码，把历史遗留的死路由和重复入口
> 先清掉。等到交付前才跑，问题已经长进代码里了。

**改风格 / 重构视觉时，再加一道「到底变了没有」：**

```bash
./scripts/style-check.sh --before build/ui-baseline --after build/ui-shots --style m3e

# Linear 层换成 --style linear（它会额外查反签名：投影/渐变/大圆角）
# 确实只是换品牌色、不改设计语言，才加这个（证据里会留 color_only=true）
./scripts/style-check.sh --before build/ui-baseline --after build/ui-shots --style m3e --allow-color-only
```

默认按 **M3E** 校验：逐像素比对 + 风格签名覆盖，签名不足 3 类直接判失败。
`--style` 要和 §1 选定的层一致——选错层会表现为「签名 0/5」，不是代码错了。
`IDENTICAL`（0.0%）的页面一律视为没改，不许在报告里写「已完成」。
实测过的假改造：文件页逐像素相同、多选页只变 0.6%、设置页只变 7.4%，
而 `lint-ui` 与 `ui-gate` 全绿。**只换一套深色主题也会被判失败**，
因为 5 类签名（主题/形状/组件/字阶/圆角）仍然是 0。

> 改造任务先用 `/ui-restyle m3e`，不要直接套 `/ui-screen`。
> 前者会强制拍基线、写组件级清单、用差异收尾；后者是从零做一屏。

**再加一道「能用吗」**（前两个门禁都不管这个）：

```bash
bash scripts/smoke.sh --base http://<局域网IP>:<端口>   # 端点 405/404/超时 → 失败
```

自检：

1. lint-ia ERROR = 0（页面重复 / 设置页嵌套入口）
2. lint-ui ERROR = 0
3. **ui-gate 退出码 = 0**（内容面积 ≥0.8% / 孤立间隙档 ≤1 / 离群比 ≤3 / 左缘 ≤2 / 底部留白复合条件；焦点比只提示）
4. **实际 Read 过渲染出的 PNG**（度量只报异常点，图才给"为什么难受"）
5. Release 包能编译（`assembleRelease`，别只测 debug）
6. 深色模式 + 动态取色各看一遍
7. 375dp 宽（小屏）横竖屏各看一遍
8. 字体缩放 1.3× 无裁切
9. Miuix 项目额外：`Overlay*` 在 `Scaffold` 内？没有残留 `androidx.compose.material3`？`miuix-icons` 依赖在？
10. **冷启动 → 每个 tab → 每个二级页 → 返回** 都点过（`runtime-verify` §1）
11. **每个 HTTP 端点用系统浏览器打开过**，不是只在 App 内 WebView 里看
12. **刷新/提交/删除** 各点一次，确认有可见反馈（不是"没反应"）
13. **录 10 秒屏**看转场：不闪白、不横推、返回是倒放（`runtime-verify` §5）

## 7. 工作节奏

**一次只做一屏。** 用 `/ui-screen <屏幕名>` 走完整闭环：

```
三张表（功能/入口/点击） → 选密度与形态 → 填 6 行构图 → 实现
  → 渲染 → 看图 → 度量 → 修 → 真机跑 → 冻结成组件
```

一次改 20 屏 = 每屏 60 分。改一屏 → 冻结成 kit 组件 → 后面 19 屏套用。

**改造已有应用**用 `/ui-restyle <风格>`：它多两步 —— 动手前拍基线，收尾时逐像素比对。
没有这两步，你无法证明自己不是只换了个主题色。
