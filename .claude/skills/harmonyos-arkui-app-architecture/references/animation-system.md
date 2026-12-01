# 动画体系（集中收口 + 全局可关）

所有动画封装进单例 `customAnimationUtil`，每个方法都吃 `uiConfig`（含 `isAnimation` 开关与 `animationSpeed` 速度），关动画时统一返回 `null`，实现"全应用一键静默"。组件只需链式调用，不在各处手写动画参数。

## 1. 动画工具类（Animation.ets）

```ts
import { UIConfig } from "../../entryability/AppState"
import { curves } from "@kit.ArkUI"

export class isON { toggleAnim: boolean = false }

class AnimationUtil {
  /** 列表/Foreach 递增缩放转场：i 传 index，越靠后延迟越大，形成依次出现 */
  public isScaleTran(i: number, uiConfig: UIConfig) {
    return uiConfig.isAnimation
      ? TransitionEffect.OPACITY
          .combine(TransitionEffect.scale({ x: 0, y: 0 }))
          .animation({ duration: uiConfig.animationSpeed, curve: curves.springMotion(), delay: i * 10 + 30 })
      : null
  }

  /** 递增转场（延迟更小） */
  public isScaleTranFast(i: number, uiConfig: UIConfig) {
    return uiConfig.isAnimation
      ? TransitionEffect.OPACITY.combine(TransitionEffect.scale({ x: 0, y: 0 }))
          .animation({ duration: uiConfig.animationSpeed, curve: curves.springMotion(), delay: i * 5 + 30 })
      : null
  }

  /** 纯隐显 */
  public isOpacity(uiConfig: UIConfig) {
    return uiConfig.isAnimation
      ? TransitionEffect.OPACITY.animation({ duration: uiConfig.animationSpeed, curve: Curve.Ease, delay: 0 })
      : null
  }

  /** 滑入（从左，i 为直接延迟值） */
  public isSlide(i: number, uiConfig: UIConfig) {
    return uiConfig.isAnimation
      ? TransitionEffect.OPACITY
          .animation({ duration: uiConfig.animationSpeed, curve: curves.springMotion(), delay: i })
          .combine(TransitionEffect.SLIDE)
      : null
  }

  /** 底部 Tabs 页签切换转场（隐显 + 上移） */
  public isTranslate(uiConfig: UIConfig) {
    return uiConfig.isAnimation
      ? TransitionEffect.OPACITY.animation({ duration: uiConfig.animationSpeed, delay: 0 })
          .combine(TransitionEffect.translate({ y: 50 }))
      : null
  }

  /** 点击缩放动效 */
  public isClickEffect(uiConfig: UIConfig): ClickEffect | null {
    return uiConfig.isAnimation ? { level: ClickEffectLevel.MIDDLE, scale: 0.95 } : null
  }

  /** 图标 Symbol 动效 */
  public isIconEffect(uiConfig: UIConfig): SymbolEffectStrategy | null {
    return uiConfig.isAnimation ? SymbolEffectStrategy.SCALE : null
  }

  /** 图标缩放 + 旋转转场（配置/更多/设置页图标） */
  public isScaleTranIcon(i: number, uiConfig: UIConfig) {
    return uiConfig.isAnimation
      ? TransitionEffect.scale({ x: 0, y: 0 })
          .combine(TransitionEffect.rotate({ angle: 360 }))
          .animation({ duration: uiConfig.animationSpeed, curve: curves.springMotion(), delay: i * 10 + 50 })
      : null
  }

  /** 右下角悬浮按钮位置切换的非对称滑动（按按钮位置左/中/右切换方向） */
  public isSlideSwitch(uiConfig: UIConfig) {
    if (!uiConfig.isAnimation) return null
    // buttonPositionIndex: 0=右 1=中 2=左 → 不同进/出方向，详见源码
    return TransitionEffect.OPACITY
      .animation({ duration: uiConfig.animationSpeed, curve: curves.springMotion(), delay: 50 })
      .combine(TransitionEffect.SLIDE_SWITCH)
  }
}

export const customAnimationUtil = new AnimationUtil()
```

## 2. 组件侧调用约定

```ts
// 转场（列表项依次出现）
.transition(customAnimationUtil.isScaleTran(index, this.uiConfig))
// 点击缩放
.clickEffect(customAnimationUtil.isClickEffect(this.uiConfig))
// 图标动效
.effectStrategy(customAnimationUtil.isIconEffect(this.uiConfig))
// 滑入
.transition(customAnimationUtil.isSlide(100, this.uiConfig))
```

## 3. 显式动画（animateTo）包裹状态变更

凡是希望"状态改变带动画"的，都用 `animateTo` 包住赋值，曲线统一 `springMotion()`：

```ts
// 代理测速按钮切换
this.proxyEnabled = !this.proxyEnabled

// 主页卡片删除
animateTo({ duration: this.uiConfig.animationSpeed, curve: Curve.Linear }, () => {
  this.theCurrentHomeCard.splice(this.index, 1, false)
})

// 分组切换平移
animateTo({ duration: this.uiConfig.animationSpeed, iterations: 1, curve: Curve.Friction }, () => {
  this.clashConfig.mode = n["v"]
  this.switchTranslateY(i)
})

// 标签页切换（根 Tabs）
.onAnimationStart((index, targetIndex) => {
  animateTo({ duration: this.uiConfig.animationSpeed, curve: curves.springMotion() }, () => {
    if (index != targetIndex) this.IndexCurrentindex = targetIndex
  })
})
```

## 4. 卡片编辑态"摇摆"循环动画

进入编辑态时卡片无限交替旋转，退出归零：

```ts
startAnim() {
  this.rotateAngle = 0
  animateTo({ duration: this.uiConfig.animationSpeed, curve: Curve.Linear, iterations: -1, playMode: PlayMode.Alternate }, () => {
    this.rotateAngle = 1
  })
}
stopAnim() {
  animateTo({ delay: 0, duration: 0, iterations: 0, curve: Curve.Linear }, () => { this.rotateAngle = 0 })
}
// 卡片：.rotate({ angle: this.uiConfig.isAnimation ? this.rotateAngle : null })
```

## 5. 共享元素转场 geometryTransition

同一 `id` 绑定源/目标，在 `animateTo` 中切状态实现形变过渡：

```ts
// 主页标题栏：
Row() { /* TopBar */ }.geometryTransition("Button")
// 列表行标题：
Text(this.title).geometryTransition(this.name)
```

## 6. 计时器（代理运行时长，前后台暂停/恢复）

`HHmmssTimer.ts` 的 `Timer` 配合页面前后台状态精确计时：

```ts
@Provide proxyStartedTimer: Timer = new Timer()

// 启动
this.proxyStartedTimer.start(time => {
  this.proxyTime = time
  this.proxyStartingDuration = number2Time(time)   // 'XX:XX:XX'
})
// 前后台切换：onForeward 监听 isForeward
this.proxyStartedTimer.pause()                       // 进后台暂停
this.proxyStartedTimer.resumeWithExtraTime(gapTime)  // 回前台补上间隔
this.proxyStartedTimer.reset()                       // 停止重置
```

## 注意事项

> - **优先 transform 类动画**（`scale`/`translate`/`rotate`/`opacity`），避免改 `width`/`height`/`margin` 触发重排掉帧。
> - 全应用动画基调是 `curves.springMotion()` 弹性曲线；速度统一取 `uiConfig.animationSpeed`（由设置页"动画速度：快/正常/慢/关"映射）。
> - `uiConfig.isAnimation === false` 时所有工具方法返回 `null`，组件即静默 —— 给低端机/无障碍/省电场景一个全局关闭入口。
> - 列表转场用 `delay: index * 系数` 制造"依次入场"；`edgeEffect(this.uiConfig.isAnimation ? EdgeEffect.Spring : null)` 让回弹也跟随开关。
> - 计时类计数用单独 `Timer` 工具 + 页面前后台 `@Watch`，不要直接 `setInterval` 改 `@State`（后台仍跑会偏移），并在 `aboutToDisappear` `clearInterval`。
> - 用透明度而非 `visibility` 控制计时文本显隐：`fontColor(this.Switch ? Color.White : Color.Transparent)` —— 避免 `visibility` 长时间隐藏后再显示有 1s 延迟。
