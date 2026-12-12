# 动作反馈：点了之后必须有回音

> 对应 `SKILL.md` §6.5。实测案例来自一个真实 App（WorkBuddy 签到工具），
> 用 v3.6 技能包 + 「Linear 风格，控件能用图标代替就不要用文字」提示词生成。

## 一、判据

> **任何一个可点的元素，点下去之后必须有一处可见变化。**

「可见变化」可以是：按钮转圈 / 置灰 / 数值更新 / 列表新增一项 / Snackbar 弹出。

不算可见变化：颜色微调（用户注意不到）、轻微缩放（不改变状态认知）。

## 二、三段式

| 段 | 时长 | 放哪 | 长什么样 | 漏了会怎样 |
|---|---|---|---|---|
| 按下 | 100–160ms | 按钮自身 | 缩放 0.96 或变深一层 | 感觉「点不动」 |
| 进行中 | ≤ 3s | 原地 | 该按钮转 spinner / 置灰 | 用户连点，发 5 次请求 |
| 有结果 | 2–4s | 屏幕内 | Snackbar 提示成功**或**失败 | **不知道成没成** |

第三段最常被漏掉。实测案例里，App 有转圈动画，数字也变了，
但**全程没有任何文字提示**——成功失败都沉默。这正是用户抱怨的
「有动画但没有提示」。

## 三、实测量出来的东西

对一段 17.5 秒、512 帧的录屏做逐帧差分：

| 帧区间 | 时长 | 现象 |
|---|---|---|
| 20→21 | 0.03s | 环形进度圈内文字变形、位移 |
| 40→41 | 0.03s | **整页横向拖影**（单帧内跳 185px） |
| 41→42 | 0.03s | 拖影仍在，底部选中态与内容不同步 |
| 46→49 | 0.10s | 选中态胶囊继续滑 26px |
| 84→511 | **14.6s** | **完全静止**：无 spinner、无 Toast、数字不变 |

三条结论：

1. **切页动画是两段叠加的**：一次瞬时跳转（单帧 185px）+ 一段慢速滑移。
   两段不同步，看起来像「卡了一下又自己动起来」。
2. **状态不同步**：帧 41 内容已经是「设置」页，底部导航还高亮「账号」。
3. **动作完成后 14.6 秒完全静止**——这就是「有动画但没提示」的实体：
   用户按下按钮，界面动了一下，然后什么也没发生，用户无法判断成败。

## 四、Compose 实现

### 4.1 状态：每个动作一个独立的 flag

```kotlin
data class UiState(
    val refreshing: Boolean = false,   // 刷新余额
    val signingIn: Boolean = false,    // 签到
    val error: String? = null,
    val message: String? = null,
)
```

**不要**用一个 `loading` 管所有操作。用户同时点两个按钮时，
其中一个的转圈会莫名其妙跟着停。

### 4.2 局部反馈：只让那个元素转圈

```kotlin
IconButton(
    onClick = { scope.launch { vm.refresh() } },
    enabled = !state.refreshing,          // ← 置灰，防连点
) {
    if (state.refreshing) {
        CircularProgressIndicator(
            modifier = Modifier.size(20.dp),
            strokeWidth = 2.dp,
        )
    } else {
        Icon(Icons.Default.Refresh, contentDescription = "刷新余额")
    }
}
```

局部操作的加载态放在**元素内部**，不要盖住整屏——
整屏遮罩会让用户以为 App 死了。

### 4.3 结果提示：成功失败都要说

```kotlin
val snackbarHostState = remember { SnackbarHostState() }

LaunchedEffect(state.message, state.error) {
    val text = state.error ?: state.message
    if (text != null) {
        val result = snackbarHostState.showSnackbar(
            message = text,
            actionLabel = if (state.error != null) "重试" else null,
            duration = SnackbarDuration.Short,   // 2–4s
        )
        if (result == SnackbarResult.ActionPerformed) vm.retry()
        vm.clearFeedback()
    }
}

Scaffold(
    snackbarHost = { SnackbarHost(snackbarHostState) },
    // Snackbar 会被底栏挡住，加这个 padding
    modifier = Modifier.navigationBarsPadding(),
) { padding -> /* ... */ }
```

要点：

- **失败要给 actionLabel**（「重试」），成功可不给（「撤销」可选）
- **不要用 Toast 承载可交互动作**——Toast 点不了「重试」
- 失败文案写**原因**：「签到失败：网络超时」而不是「操作失败」
- **成功也要提示**：只在失败时提示，用户会一直怀疑到底成没成

### 4.4 一次性事件用 Channel，不要塞进 State

```kotlin
// ✅ 一次性事件
private val _events = Channel<UiEvent>(Channel.BUFFERED)
val events = _events.receiveAsFlow()

// ❌ 塞进 UiState 再用 LaunchedEffect(state.event) 消费
//    → 旋转屏幕或配置变更后会重复弹两次
```

`Channel` + `receiveAsFlow()` 是 Compose 里传一次性事件的正解。

## 五、常见失败写法

### 5.1 静默失败（最严重）

```kotlin
// ❌ 什么都没说
fun refresh() {
    viewModelScope.launch {
        val r = api.refresh()
        _state.update { it.copy(balance = r.balance) }  // 失败了就失败了吧
    }
}
```

改法：所有 `runCatching` / `try-catch` 的失败分支**必须**写进状态并弹提示。

```kotlin
// ✅
val r = runCatching { api.refresh() }
_state.update {
    it.copy(
        balance = r.getOrNull()?.balance ?: it.balance,
        error = r.exceptionOrNull()?.let { e -> "刷新失败：${e.message}" },
    )
}
```

### 5.2 只有一个全局 loading

```kotlin
// ❌ 所有按钮共用一个 loading
if (state.loading) CircularProgressIndicator(modifier = Modifier.fillMaxSize())
```

### 5.3 成功/失败静默，只改数字

数字变了用户不一定注意到，尤其是数字在屏幕上方、
用户视线在按钮上的时候。**Snackbar 是必需的，不是锦上添花。**

### 5.4 选中态和内容不同步

```kotlin
// ❌ 切页时先改内容、忘了改 selectedTab
```

一次操作后，**页面上所有表达同一状态的东西必须同时更新**：
底部导航高亮、标题、列表选中项、返回栈。

## 六、自检

```bash
# 1. 按钮数 vs 状态 flag 数（差太远说明有按钮点了没反应）
grep -rn "onClick" app/src/main/java | wc -l
grep -rn "isLoading\|isRefreshing\|isSubmitting\|pending" app/src/main/java | wc -l

# 2. 有没有 runCatching 之后不处理失败
grep -rn "runCatching" app/src/main/java | wc -l
grep -rn "exceptionOrNull\|onFailure\|catch" app/src/main/java | wc -l
# 两个数字应接近

# 3. 有没有 Snackbar（至少一个结果提示）
grep -rn "SnackbarHost\|showSnackbar" app/src/main/java | wc -l
```

## 七、和门禁的关系

门禁**查不出**这一类问题——它看的是渲染结果，不是交互逻辑。

- 一屏静止不动、完全没有 spinner 的页面，像素上是「规整的」
- 数字从 2629 变成 2630，像素上是「有变化的」
- 选中态停在旧 tab，像素上是「有图标的」

**动作反馈只能靠代码审查和真机点击验证。**
录屏逐帧差分是最有效的验证手段：按一次按钮，前后 15 秒内的帧差分
应该能看到「按下 → 进行中 → 结果」三段变化，而不是一片死寂。
