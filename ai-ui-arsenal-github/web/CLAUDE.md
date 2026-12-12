# 项目约定（把下面每一项改成你这个项目的事实，再删掉本行）

> 这份文件比任何 skill 都重要。Agent 读不到你的约定，就只能靠猜，猜出来的东西一定和项目不一致。

## 技术栈

- 框架：Next.js 15 App Router / React 19
- 样式：Tailwind CSS v4 + CSS 变量（OKLCH）
- 组件：shadcn/ui，放 `src/components/ui`
- 图标：lucide-react，不要引入第二套图标库
- 动效：只用 CSS transition + framer-motion（已装），不要新增动画库
- 表单：react-hook-form + zod
- 数据请求：Server Component 内直接 async/await，客户端用 SWR

## 目录

```
src/app/          路由
src/components/ui/       设计系统原语（不许改内部实现，只加 variant）
src/components/sections/ 页面级区块
src/components/shared/   跨页面复用组件
src/lib/          工具函数、常量
```

## 设计 token

颜色只在 `globals.css` 里定义，组件里只允许用语义变量：

```css
--background / --foreground
--card / --card-foreground
--muted / --muted-foreground
--border / --input / --ring
--primary / --primary-foreground
--destructive
```

- **禁止**在组件里写死 `#fff`、`rgb(...)`、`text-gray-500`。
- 间距只用 4 的倍数：`4 8 12 16 24 32 48 64 96`。
- 圆角只用 `sm(6) md(8) lg(12) full`。
- 字号只用 `text-xs sm base lg xl 2xl 3xl 4xl`，不要 `text-[17px]`。

## 硬性禁止

- 不要新建 `Modal` / `Button` / `Input` 的平替实现，先找 `components/ui`
- 不要用 `transition: all`
- 不要 `!important`
- 不要为了排版效果引入新字体，除非我明确要求
- 不要在 JSX 里堆超过 3 层的三元表达式，抽成函数
- 不要编造评价、用户数、客户 logo、奖项

## 完成后自检

1. `pnpm lint && pnpm tsc --noEmit` 必须过
2. 375 / 768 / 1440 三档截图看一遍
3. 键盘 Tab 走一遍，焦点可见
4. 暗色模式看一眼
