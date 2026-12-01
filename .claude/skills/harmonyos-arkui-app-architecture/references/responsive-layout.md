# 二维断点响应式布局（核心基建）

鸿蒙设备形态多（手机竖/横、折叠展开、平板竖/横、2in1、外屏方屏），单一宽度断点不够。本范式用"**宽度断点 × 高度断点**"的二维查表，把每一个会随设备变化的布局值（位置/方向/尺寸/列数/间距/字号）都抽成一张配置表。

## 1. 二维断点系统（BreakPointSystem2D.ets）

```ts
// 断点类型
type WidthBreakpoint  = 'sm' | 'md' | 'lg' | 'xl';   // 对应数值 1/2/3/4（系统宽度断点）
type HeightBreakpoint = 'hsm' | 'hmd' | 'hlg';        // 对应数值 0/1/2（自定义高度断点）

const WIDTH_BP_ORDER:  WidthBreakpoint[]  = ['sm', 'md', 'lg', 'xl'];
const HEIGHT_BP_ORDER: HeightBreakpoint[] = ['hsm', 'hmd', 'hlg'];

type WidthConfig<T>      = Record<HeightBreakpoint, T>
type BreakpointConfig<T> = Record<WidthBreakpoint, WidthConfig<T>>

/** 函数方案：传入值矩阵，返回 (widthBp, heightBp) => T。构造时预计算成二维数组，调用零开销 */
export function BreakpointFunction2D<T>(config: BreakpointConfig<T>) {
  const valueMatrix: T[][] = []
  for (let w = 0; w < WIDTH_BP_ORDER.length; w++) {
    const row: T[] = []
    for (let h = 0; h < HEIGHT_BP_ORDER.length; h++) {
      row.push(config[WIDTH_BP_ORDER[w]][HEIGHT_BP_ORDER[h]])
    }
    valueMatrix.push(row)
  }
  return (widthBp: number, heightBp: number): T => {
    const wi = Math.min(Math.max(widthBp - 1, 0), WIDTH_BP_ORDER.length - 1)   // widthBp 从 1 起
    const hi = Math.min(Math.max(heightBp, 0),    HEIGHT_BP_ORDER.length - 1)  // heightBp 从 0 起
    return valueMatrix[wi][hi]
  }
}

/** 类方案（等价，按需选用）：const FontSize = new BreakpointType2D({...}); FontSize.getValue(w, h) */
export class BreakpointType2D<T> {
  constructor(private config: BreakpointConfig<T>) {}
  getValue(widthBp: number, heightBp: number): T {
    const wKey = WIDTH_BP_ORDER[Math.min(Math.max(widthBp - 1, 0), WIDTH_BP_ORDER.length - 1)] ?? 'sm';
    const hKey = HEIGHT_BP_ORDER[Math.min(Math.max(heightBp, 0), HEIGHT_BP_ORDER.length - 1)] ?? 'hsm';
    return this.config[wKey][hKey]
  }
}
```

## 2. 断点配置表范式（BreakPoint.ets）

把每个布局维度定义成一张表导出，组件里 `XXX(this.widthBp, this.heightBp)` 取值。例如：

```ts
/** 列表行外边距 */
export const ListItemMarginValue = BreakpointFunction2D<number>({
  ['sm']: {['hsm']: 15, ['hmd']: 15, ['hlg']: 15},
  ['md']: {['hsm']: 16, ['hmd']: 16, ['hlg']: 16},
  ['lg']: {['hsm']: 16, ['hmd']: 16, ['hlg']: 16},
  ['xl']: {['hsm']: 16, ['hmd']: 16, ['hlg']: 16},
})

/** 配置页列表列数（手机 1 列、平板 2 列、PC 3 列） */
export const ListLanes = BreakpointFunction2D<number>({
  ['sm']: {['hsm']: 1, ['hmd']: 1, ['hlg']: 1},
  ['md']: {['hsm']: 2, ['hmd']: 2, ['hlg']: 2},
  ['lg']: {['hsm']: 2, ['hmd']: 2, ['hlg']: 2},
  ['xl']: {['hsm']: 3, ['hmd']: 3, ['hlg']: 3},
})

/** 主页栅格内边距（Padding 类型也能放进表里） */
export const HomeGridRowPadding = BreakpointFunction2D<Padding>({
  ['sm']: {['hsm']: { top: 4, left: 14, right: 14 }, ['hmd']: { top: 4, left: 25, right: 25 }, ['hlg']: { top: 4, left: 14, right: 14 }},
  ['md']: {['hsm']: { top: 4, left: 25, right: 25 }, ['hmd']: { top: 4, left: 50, right: 50 }, ['hlg']: { top: 4, left: 100, right: 100 }},
  ['lg']: {['hsm']: { top: 4, left: 25, right: 25 }, ['hmd']: { top: 4, left: 50, right: 50 }, ['hlg']: { top: 4, left: 25, right: 25 }},
  ['xl']: {['hsm']: { top: 4, left: 25, right: 25 }, ['hmd']: { top: 4, left: 25, right: 25 }, ['hlg']: { top: 4, left: 25, right: 25 }},
})
```

> 值类型可以是 `number / string / boolean / Padding / GutterOption / 枚举` 等任意类型 —— 字号、列数、间距、对齐方式、是否清空路由栈等全都能查表。

## 3. EntryAbility 里计算并写入断点

宽度断点用系统 API，高度断点用"高宽比"自算，统一写入 `AppStorage`：

```ts
// EntryAbility.onWindowStageCreate
windowStage.getMainWindow().then((data: window.Window) => {
  this.uiContext = data.getUIContext()
  let widthBp: WidthBreakpoint = this.uiContext.getWindowWidthBreakpoint()
  AppStorage.setOrCreate('currentWidthBreakpoint', widthBp)
  data.on('windowSizeChange', this.onWindowSizeChange)   // 尺寸变化重算
})

// 高度断点：用高宽比，避免与宽度强相关
onHeightBpChange(WindowHeight: number, WindowWidth: number) {
  const ratio = WindowHeight / WindowWidth
  let heightBp = 0
  if (ratio < 0.79)        { heightBp = 0 }   // 偏宽（横屏）
  else if (ratio < 1.2)    { heightBp = 1 }   // 接近方形（折叠/分屏）
  else                     { heightBp = 2 }   // 偏高（竖屏）
  AppStorage.setOrCreate('currentHeightBreakpoint', heightBp)
}
```

组件侧消费：

```ts
@StorageLink('currentWidthBreakpoint')  widthBp: WidthBreakpoint = 1
@StorageLink('currentHeightBreakpoint') heightBp: HeightBreakpoint = 0
// 用：.lanes(ListLanes(this.widthBp, this.heightBp), ListGutter(this.widthBp, this.heightBp))
```

## 4. 特殊设备形态识别（@Watch onWindowChange）

除断点外，再用窗口宽高判定具体形态，写进各自 `@StorageLink/@Provide` 布尔量，供各页消费切换布局：

```ts
onWindowChange() {
  if (320 < this.windowHeight && this.windowHeight <= 500 && 640 < this.windowWidth && this.windowWidth <= 1000) {
    this.isLandscapePhone = true          // 手机横屏
  } else if (640 < this.windowWidth && this.windowWidth < 1000 && 640 < this.windowHeight && this.windowHeight < 1000) {
    this.isFoldStatus = true              // 折叠屏展开
  } else if (this.windowWidth > 1000 && this.windowHeight > 530) {
    this.istabletLandscape = true         // 平板横屏
  } else if (328 < this.windowHeight && this.windowHeight < 440 && 328 < this.windowWidth && this.windowWidth <= 440) {
    this.isSmallSquareScreen = true       // 分屏方窗
  } else if (this.windowHeight < 328 && this.windowWidth < 328) {
    this.isPXSecScreen = true             // 外屏（超小方屏）
  } else {
    this.isLandscapePhone = this.istabletLandscape = this.isSmallSquareScreen = this.isFoldStatus = this.isPXSecScreen = false
  }
}
```

这些布尔量再通过 `@Provide` → `@Consume` 下发，例如 `isLandscapePhone` 决定 `Navigation` 用 `Stack` 还是 `Auto`，`isPXSecScreen` 决定是否渲染外屏专用页面。

## 5. 主页卡片栅格 GridRow / GridCol（可编辑布局）

`Scroll > Column > GridRow > ForEach > GridCol`，卡片 `span`/`order`/间距全走断点；用 `boolean[]` 控制显隐，编辑态摇摆 + 删除角标：

```ts
GridRow({ gutter: HomeCardGutter(this.widthBp, this.heightBp) }) {
  ForEach(this.homeCardList(), (item: HomeCardInfo, index: number) => {
    HomeCard({ item, index })
  }, (item: HomeCardInfo, index: number) => `${item.order}${index}`)
}

// HomeCard 内：
GridCol({
  span: {
    sm: HomeCardSpan36sm(this.widthBp, this.heightBp)  * (this.index == 0 || this.index == 8 ? 2 : 1),  // 大卡跨 2 列
    md: HomeCardSpan346md(this.widthBp, this.heightBp) * (this.index == 0 || this.index == 8 ? 2 : 1),
    lg: HomeCardSpan346lg(this.widthBp, this.heightBp) * (this.index == 0 || this.index == 8 ? 2 : 1)
  },
  order: this.item.order
}) {
  Stack({ alignContent: Alignment.TopEnd }) {
    this.HomeCardContent(this.index)
    if (this.isShowDeleteButton) {                       // 编辑态显示删除角标
      DeleteButton().onClick(() => {
        animateTo({ duration: this.uiConfig.animationSpeed, curve: Curve.Linear }, () => {
          this.theCurrentHomeCard.splice(this.index, 1, false)
        })
      })
    }
  }
}
.aspectRatio(this.item.aspectRatio)
.borderRadius(20)
.backgroundColor($r('app.color.container_background'))
.clickEffect(customAnimationUtil.isClickEffect(this.uiConfig))
.transition(customAnimationUtil.isScaleTran(this.index, this.uiConfig))
.rotate({ angle: this.uiConfig.isAnimation ? this.rotateAngle : null })  // 编辑态摇摆
```

布局持久化：`uiConfig.isShowHomeCard` 存 `JSON.stringify(boolean[])`，PC 首启用 `showHomeCardPC` 全开。

## 注意事项

> - `widthBp` 系统断点从 **1** 开始（sm=1…xl=4），`heightBp` 自定义从 **0** 开始（hsm=0…hlg=2），断点函数内部已做 `-1`/夹取处理。
> - `display.width` 单位是 **px**，判断是否平板要除以 `densityPixels` 转 vp。
> - `GridRow/GridCol` 是响应式栅格容器，**不支持 `LazyForEach`**，用 `ForEach`；需要懒加载的长列表用 `List + LazyForEach`。
> - 卡片显隐用 `if (this.theCurrentHomeCard[index])` 控制，不要用 `.visibility(None)`（后者仍参与布局测量）。
> - 配置表新增一种设备形态时，只需在每张表里补一行/一列值，组件代码零改动 —— 这是该范式最大的可维护性收益。
