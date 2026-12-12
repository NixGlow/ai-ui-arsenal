---
name: ui-component-reuse
description: Web 前端（HTML/CSS/React/Vue/Next）写 UI 组件前先检索已有组件与成熟实现，避免重复造轮子和"从记忆里发明"组件。新增按钮、表单、弹窗、导航、落地页区块、仪表盘布局时使用。不适用于 Android/Compose。
---

# 先查，再装，最后才写

从零"回忆"出一个组件，是前端 Agent 最贵的失败模式：代码能跑、单独看还行，但和项目里已有的东西毫无关系，而且大概率是项目里第四个按钮。

## 检索顺序（严格按此顺序）

1. **项目内已有组件**
   ```
   ls src/components/ui src/components/shared 2>/dev/null
   grep -r "export function" src/components --include=*.tsx | head -50
   ```
   有就直接用；需要变体就加 variant，不要新建文件。

2. **设计系统原语**（shadcn / 团队 UI 库）
   用 shadcn MCP 的 add 能力，或：
   ```
   npx shadcn@latest add button dialog input
   ```
   只装真正需要的，装完立即改成项目的 token，不要留默认样式。

3. **有真实预览的区块**（落地页 hero、定价表、仪表盘骨架）
   用 21st.dev Magic MCP 检索或生成，拿到的是带依赖声明的真实代码，可以预览再决定。
   只当作**结构参考**：拿它的骨架和交互思路，换成项目的 token、字体、间距。

4. **实在没有先例**，再自己写。写的时候遵守项目已有的变体命名与 props 约定。

## 硬性规则

- 新建组件前，必须在回答里说明"已检索过 X、Y、Z，没有可复用的"。没有这句就不许写新文件。
- 一个页面里同一种交互只能有一种实现：不要出现两个 Dialog 封装、两套按钮尺寸。
- 装进来的第三方组件必须过一遍改造清单：
  - [ ] 颜色改用项目 CSS 变量，不留硬编码 hex
  - [ ] 圆角、间距对齐项目刻度
  - [ ] 补齐 `focus-visible` 样式
  - [ ] 补齐 `aria-*` 与键盘操作
  - [ ] 动效尊重 `prefers-reduced-motion`
  - [ ] 暗色模式下检查一遍
  - [ ] 删掉用不到的依赖和 props

## 反面例子

> 用户说"加个确认删除的弹窗"，Agent 直接写了一个 80 行的自定义 Modal，带自己的遮罩、自己的 focus trap、自己的动画。
> 项目里已有 `@/components/ui/dialog` 和 `useConfirm()` hook。

正确做法：`useConfirm({ title, description, destructive: true })`，一行调用。
