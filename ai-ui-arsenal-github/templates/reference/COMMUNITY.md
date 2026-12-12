# COMMUNITY — 社区研究结论登记

> 这份文件登记**外部社区对 AI 生成 UI 的实测结论与资源**，
> 以及我们**采纳了哪一条、改成了什么**。
>
> 它管的是「**说法与证据**」，不是素材：
> - `reference/CASEBOOK.md` = 能打开、能读源码的**活样本**（仓库、demo）
> - `reference/SOURCES.md` = `reference/` 里每一张**图**的来源与许可
> - **本文件** = 社区**说了什么**、**我们信不信**、**我们改了什么**
>
> 收录标准：必须**有实测数据或可核对的原文**，不能只有观点。
> 「某博客说 AI 写的 UI 很丑」不收；「8 款工具在同任务下表现如何」
> 那种有对照组和可复现描述的，收。

---

## 收录标准

| 条件 | 为什么 |
|---|---|
| 有**对照实验**（同一任务、不同提示词/工具的对比） | 没有对照的观点无法验证，只能当口味 |
| 能追到**原文或原始研究** | 转述会失真，尤其"某研究表明"这类 |
| 结论**可落成判据** | 落不成规则的洞察，写进 README 就行，不进这里 |
| 标注**日期** | AI 生成 UI 的规律半年一变，2024 年的结论不算数 |

---

## 01 · NN/g：AI 原型实测（2025-10 / 2025-12）

| | |
|---|---|
| 地址 | <https://www.nngroup.com/articles/ai-prototyping/> · <https://www.nngroup.com/articles/vague-prototyping> |
| 类型 | Nielsen Norman Group 官方研究（8 款 AI 原型工具实测） |

**关键结论**：

1. **"Good from afar, but far from good."** — 泛化提示下，各工具产出**差异巨大**；
   详细提示下才接近人类设计师水平。即便接近了，仍有层级弱、分组错、
   颜色过多、间距不均的问题。
2. **泛化提示的四种典型病**（他们叫 *Frankenstein layout*）：
   多余视觉杂物、重复设计元素、反直觉内容流、
   **视觉突出但信息密度低的容器**。
3. **"Wrong design pattern"** — "profile page" 在他们的语境里是
   *课程学员页*，泛化提示下却被做成了**社交资料页**：
   头像和联系方式占了显眼位置，真正该优先的课程内容被挤下去。
4. **提示的精确度决定质量，不是长度决定质量**：
   *Verbosity without precision hurts clarity*。
   指向一个**有名字的风格**（neobrutalism / flat design）比写"简洁现代"有效。

**我们采纳了什么**：

- §10 的「**不许一刀切禁日期**」直接来自第 3 条的教训：
  **不能靠元素类型判死刑，要看它在不在这个语境里。**
  社交页的头像在课程页是错的——反之，课程页的时间戳在签到工具也可能是错的。
- §10 的提示词侧写法（第 8 节）用了第 4 条：
  **给具体字段，而不是给形容词。**
- `references/no-origin.md` 第七节的「⑤ 移植测试」
  （*原样搬到另一个产品上还成立吗*）就是他们那句
  *unnecessary visual attention is placed over information that is not essential*。

**我们没采纳什么**：他们建议"附加 Figma 稿 / 视觉参考图"。
我们这套是**代码层**工具链，参考图的成本高于收益，
所以只在 `reference/` 留了三张真实截图做靶子。

---

## 02 · 20 slop signals（2026-11 社区流传）

| | |
|---|---|
| 地址 | <https://github.com/Jsolee/jsolee-kit/blob/main/skills/jsolee-kit/references/slop.md> |
| 类型 | 社区整理的 AI 设计反模式清单（20 条） |

**关键结论**：作者自己给了使用方式——
> *One hit can be a choice; three is the default look coming back.*
> （中一条可能是风格，三条就说明模型在滑回默认长相。）

清单里 20 条，与我们直接相关的三条：

| # | 信号 | 我们怎么处理 |
|---|---|---|
| **#5** | *Over-the-top detailed UI*：假 chrome——状态行、版本标签、**时间戳**、LIVE 圆点、**没人要的元数据** | **§10 的核心来源**。这一条精确描述了用户反馈的"日期" |
| #10 | *Verbose, redundant text*：副标题重复标题、三句话说一件事 | §9 清单同类，已覆盖 |
| #13 | *Eyebrows*：每个标题上方一行小标签。默认不要，最多一个且必须带事实 | 未单列规则，归入 §10 第 9 类 |

**我们采纳了什么**：§10 的定义与 `NOORIGIN`/`FAKEDATA` 两条规则，
直接按 #5 的要素拆的（时间戳 / 版本号 / LIVE / 统计）。

**诚实说明**：这 20 条是社区经验总结，**不是实测研究**，
我们按"有对照实验"的标准收进来，是因为每一条都对应一个**可观察的机器痕迹**
（而不是审美主张），且能被机器检查或人工快速核对。

---

## 03 · Trinetix：best practice trap（2025）

| | |
|---|---|
| 地址 | <https://www.trinetix.com/insights/ai-design-hallucination> |
| 类型 | 行业分析文章（含 UX 侧专家访谈） |

**关键结论**（原文）：
> *The AI acts as a mirror of the open-source web. It might add a "User Settings"
> gear or a complex filtering system simply because it's a common internet pattern,
> even if those features don't exist in your product's back-end.*

以及：
> *When context is unclear or missing, the model doesn't stop — instead, it fills
> the gap with something that seems right.*

**我们采纳了什么**：§10 的**根因判断**直接来自这两段——
**模型补全的是训练语料里的统计常态，不是你的接口返回了什么**。
这个判断决定了整个修法：不靠"少做点"的自觉，靠**把缺项补上**。

---

## 04 · CMU @ACL：需求欠定下的推断准确率（2025）

| | |
|---|---|
| 转述地址 | <https://designmybit.com/ai-keeps-adding-things-nobody-asked-for> |
| 类型 | 转述 CMU 研究者发表于 ACL 2025 的论文 |

**关键数据**：LLM 正确推断**未指定需求**的默认准确率仅 **41.1%**；
需求缺项的提示，在改动后产生回归的概率是完整提示的**两倍**。

**我们采纳了什么**：这是"为什么必须有门禁、不能只靠提示词"的**量化依据**。
41.1% 意味着**近六成的情况下模型会自己填**——
所以 `lint-ui.sh` 的 `NOORIGIN` / `FAKEDATA` 不是可有可无的辅助，
而是把"欠定"这件事**显式暴露出来**的工具。

**诚实说明**：这项研究覆盖的是三个 LLM 任务，**不是界面设计本身**。
我们引用它是为了说明"欠定 → 猜"这个机制的普遍性，
不是拿它给 UI 领域的结论背书。

---

## 05 · 减法设计：两篇实操方法论

| | |
|---|---|
| 地址 A | <https://www.imooc.com/article/397775>（前 Figma 工程师的七条方法论） |
| 地址 B | <https://blog.gitcode.com/237a276be8dff853a1a85aa0fcbd87f6.html>（Impeccable distill 完整方法论） |

**A 的关键结论**：
> *Agent 天生爱加东西——多余文案、分割线、图标，
> 正如它在代码里爱加冗余 try-catch、重复实现工具函数。*
> *Agent 特别爱加多余的文案、线条和图标。最后你得到的设计，
> 看起来比大多数工程师手写的要"像那么回事"，但其实并不怎么样。*

对策只有一句：
> *逐个元素追问"我真的需要它吗？"*

**B 的关键结论**：减法分五个维度（结构 / 布局 / 交互 / 内容 / 代码），
但它划了**三条红线**——这份「不许减过头」的清单比减法本身更值钱：

1. 绝不删除必要功能（简单 ≠ 无功能）
2. 绝不为简洁牺牲可访问性（清晰的标签与 ARIA 仍然必需）
3. 绝不简化到语义不明（mystery ≠ minimalism）

**我们采纳了什么**：

- A 那句"逐个元素追问"就是 §9 的判据原型
  （*删掉它，用户完成这件事的路径变了吗*）。
- **B 的三条红线进 §9 的"不能省的"清单**——
  减法最容易变成误伤，而"功能还在但可访问性没了"这种减法，
  门禁查不出来（`contentDescription` 有了就放行）。
  所以 §8 的可访问性要求在减法面前**优先级更高**，不是更低。

**我们没采纳什么**：B 里"删掉营销套话、法律文书腔"等文案层规则。
我们这套是**结构层**工具链，文案不归它管——留给 `product-ia` 和文案规范。

---

## 06 · NN/g：AI 工具的可用性提示词策略（2025-12）

| | |
|---|---|
| 地址 | <https://www.nngroup.com/articles/vague-prototyping>（同上，提示词策略部分） |

**关键结论**：五条提高精确度的策略，其中两条对我们影响最大：

1. **Generate Mock Data** — 用真实形状的数据驱动设计，
   比任何形容词都有效。字段清单本身就是最好的约束。
2. **Use Precise Visual Keywords** — 指向**有名字的风格**
   （neobrutalism / flat / glassmorphism），别用 simple / clean / modern。

**我们采纳了什么**：§10 的提示词侧示例直接用了这条——
把「数据只有 `checkedInToday` 和 `points`」写进需求，
比写「做一个简洁的签到页」有效得多。

---

## 07 · 反 AI 味的工程化实现（2026）

| | |
|---|---|
| 地址 | <https://github.com/Nutlope/hallmark> · <https://www.aydesign.ai/blog/ai-dashboard-ui-design-best-practices-2026> |
| 类型 | 开源设计 skill / 行业实践总结 |

**关键结论**：

1. **Hallmark 三层门禁**：`Floor`（硬底线：对比度、焦点、减弱动效、**瞎编事实**、移动端崩坏）
   / `Reflex`（模型坏习惯，默认拦，可申诉）/ `Finish`（工艺细节，不拦发布）。
   **规则要分级**，不能所有问题都同等对待。
2. **Hallmark 的数据诚实原则**：*没有真实数据就不写 "+47% conversion"，
   用占位符或者换结构*；禁止假浏览器窗口、假手机外框。
3. **aydesign 的"one hero, not seven"**：*七块等重指标不告诉用户任何事*；
   层级比密度更有力。

**我们采纳了什么**：

- **第 1 条 → 我们两条新规则的级别选择**：
  `NOORIGIN` / `FAKEDATA` 都是 **WARN**，不是 ERROR——
  和 §9 的 `EMOJI`/`DECOR` 同一档。理由写在规则注释里：
  **无源元素不是编译错误，是需要你说出理由的东西。**
  这与 Hallmark 的 `Reflex`（默认可拦、有理由可申诉）思路一致。
- **第 2 条 → §10 清单第 4 类**（伪造统计、假 logo 墙）。
- **第 3 条 → 与我们已有的「一屏一个焦点」（§9.3 下限）同源，不重复收。**

**我们没采纳什么**：Hallmark 的主题目录（48 套材质）与
Figma MCP 集成路线——那是一条**不同的产品路径**（换皮），
我们这套是**约束 + 门禁**（不改皮肤）。两者可以叠加，
但不该混成一套东西。

---

## 08 · m3e-canvas：确定性构图与结构化 brief（2026-11）

**仓库**：<https://github.com/lnkiai/m3e-canvas>（11.2k★，MIT，2026-11 活跃）

**是什么**：浏览器端 M3 Expressive 草图工具——真实 M3E 组件画屏幕、点通流程、
一键把设计转成给编码 agent 的精确 brief。另提供 MCP server。

**它最值得学的判断**：自动布局器 `tidy.ts` 全部规则是**确定性**的
（作者原话：*Nothing here is guessed by a model*）——
栏贴边、FAB 贴角、弹窗居中、两档行距（8/16）、同族合并阈值（24/48）、
圆角统一（差 ≤4 归一）。位置不该由模型「创作」，由规则决定。

**我们采纳了什么**：

| 采纳 | 落在哪 |
|---|---|
| 四个确定位置（栏贴边 / FAB 角 / 弹窗居中 / 设置行左右形态） | `ui-patterns/references/tidy-layout.md` §一 |
| 两档行距 + 「刻意分开必须拉开到可见」 | 同上 §二 |
| 同族合并判据（同族 / 同轴 / ≤24dp / 重叠 ≥50% / 无阻挡） | 同上 §三 |
| 圆角统一（众数差 ≤4，box 与 card 分开统计） | 同上 §五 |
| 布局不变性（只改位置，不改尺寸 / 顺序 / 内容） | 同上 §六 |
| brief 三写法（默认不写只写偏离 / 结构 spelled out / 交互一跳一句） | 同上 §七 |

**没采纳什么**：

- 它的 16dp 区块间距与我们 §1 的 24dp 大区块间距并存（粒度不同），不改。
- MCP server 形态不适用于技能包（我们是规则与脚本，不是常驻服务）。
- 它的部分内部数值（rail 96/220dp 等）是它自己的实现口径，不照搬。

**顺带参考**：[matraic/m3e](https://github.com/matraic/m3e)——
M3E 的 Lit Web Components 实现，写 Web 版 M3E 时可作参照（未采纳进本包）。

---

## 与其他两份文件的分工

| 文件 | 管什么 | 回答什么问题 |
|---|---|---|
| `SOURCES.md` | 每一张**图**的来源与许可 | 这张图能不能用 |
| `CASEBOOK.md` | 能打开、能读源码的**活样本** | 别人怎么写的 |
| **本文件** | 社区**说了什么**、**证据是什么**、**我们改了什么** | 这个说法值不值得信、我们跟进了没有 |

> **收进来的每一条，本文件里必须写清「我们采纳了什么」**。
> 只写结论不写动作的条目，等于收藏——不进本文件。
