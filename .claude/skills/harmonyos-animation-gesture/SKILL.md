---
name: harmonyos-animation-gesture
description: >-
  HarmonyOS 转场动效与手势交互专项技能。覆盖 geometryTransition 共享元素转场、
  自定义 Navigation 转场（含交互式转场）、Grid 拖拽排序、组合手势看板卡片、图标抖动动效等场景。
  触发：转场动效 / geometryTransition / 共享元素 / 自定义转场 / 拖拽排序 / 组合手势 / 动效 / LongPressGesture / PanGesture
  场景：实现卡片→详情页共享元素扩展动效、手势拖拽返回、Grid 元素拖拽重排、长按进入编辑模式图标抖动。
---

# harmonyos-animation-gesture

> HarmonyOS 转场动效与手势专项技能。所有代码来自真实示例项目，标注来源。
> 与 `arkui-knowledge` 的边界：动效/手势/拖拽专题（本技能）vs 通用 ArkUI 组件用法（`arkui-knowledge`）。

## 何时加载（When to load）

- 当任务涉及页面/元素转场动效时加载（尤其是共享元素转场、自定义 Navigation 转场）。
- 当需要实现拖拽排序（Grid 元素交换、看板卡片重排）时加载。
- 当需要组合手势（长按 + 拖拽序列）时加载。
- 当需要实现交互式转场（手势驱动 progress）时加载。

## 何时不加载 / 边界（Boundaries）

- 若任务是通用 ArkUI 组件展示（Tabs 切换动画、组件 visibility 控制）→ 用 `arkui-knowledge`。
- 若任务是 Navigation 路由/导航结构 → 用 `harmonyos-arkui-app-architecture`（本技能处理转场效果，不处理路由逻辑）。

---

## 核心用法

### 1. geometryTransition — 共享元素转场

列表页缩略图点击后扩展到详情页大图，两端绑定相同 ID 即可。

```typescript
// 列表页（页面 A）
Image($r('app.media.cover1'))
  .geometryTransition('card-image-1')
  .onClick(() => navPathStack.pushPathByName('DetailPage', { id: '1' }))

// 详情页（页面 B）
Image($r('app.media.cover1'))
  .geometryTransition('card-image-1')  // 相同 ID，系统自动连接
```

> 来源：`实现转场动效功能合集/entry/src/main/ets/feature/CardLongTakeTransition/`（结构推断）

### 2. 自定义 Navigation 转场

```typescript
// 来源：实现转场动效功能合集/entry/src/main/ets/utils/customtransition/CustomNavigationUtils.ets

// 注册转场参数（在 NavDestination.onReady 中）
CustomTransition.getInstance().registerNavParam(
  navDestinationId,
  1000,         // timeout 毫秒
  (proxy: NavigationTransitionProxy) => {
    // 用 animateTo 驱动 from/to 页的属性变化
    getUIContext().animateTo({ duration: 350, curve: Curve.EaseOut }, () => {
      // 修改 from 页和 to 页的状态变量（透明度/位移/缩放）
    });
    proxy.finishTransition();  // 必须调用！否则转场不结束
  }
);

// 注册到 Navigation
Navigation(pathStack)
  .customNavContentTransition((from, to, operation) => {
    let fromParam = CustomTransition.getInstance().getAnimateParam(from.navDestinationId);
    return {
      transition: fromParam.animation,
      timeout: fromParam.timeout,
    };
  })
```

### 3. 交互式转场（手势驱动进度）

```typescript
// 来源：实现转场动效功能合集/entry/src/main/ets/utils/customtransition/CustomNavigationUtils.ets

// PanGesture 驱动转场进度
PanGesture({ direction: PanDirection.Right })
  .onActionUpdate((event) => {
    let progress = event.offsetX / screenWidth;
    // POP 时：progress 越大越接近完成
    CustomTransition.getInstance().proxy?.updateTransition(progress);
  })
  .onActionEnd((event) => {
    let progress = event.offsetX / screenWidth;
    CustomTransition.getInstance().finishInteractiveAnimation(progress);
    // 内部：progress > 0.5 ? finishTransition() : cancelTransition()
  })
```

### 4. Grid 系统拖拽排序

```typescript
// 来源：实现Grid网格元素拖拽交换排序能力/entry/src/main/ets/pages/SameItemDrag.ets

@State numbers: number[] = [1, 2, 3, 4, 5, 6, 7, 8, 9];

// 数组交换（splice 模式）
changeIndex(index1: number, index2: number) {
  let tmp = this.numbers.splice(index1, 1);
  this.numbers.splice(index2, 0, tmp[0]);
}

Grid() {
  ForEach(this.numbers, (item: number) => {
    GridItem() {
      Image($r(`app.media.image${item}`))
        .draggable(false)           // 图片本身禁止拖拽（重要！）
        .animation({ curve: Curve.Sharp, duration: 300 })
    }
  }, (item: number) => item.toString())
}
.editMode(true)           // 开启编辑模式
.supportAnimation(true)  // 开启位移动画
.onItemDragStart((_, itemIndex) => {
  this.imageNum = this.numbers[itemIndex];
  return this.pixelMapBuilder();  // 返回跟手图 Builder
})
.onItemDrop((_, itemIndex, insertIndex, isSuccess) => {
  if (!isSuccess || insertIndex >= this.numbers.length) return;  // 必须做越界检查
  this.changeIndex(itemIndex, insertIndex);
})
```

### 5. 自定义手势拖拽 + 图标抖动

```typescript
// 来源：实现Grid网格元素拖拽交换排序能力/entry/src/main/ets/pages/JitterAnimation.ets

@State rotateZ: number = 0;  // 图标抖动角度
@State dragItem: number = -1;
@State offsetX: number = 0;
@State offsetY: number = 0;

// 进入编辑模式的抖动动效
private jumpWithSpeed(speed: number) {
  if (this.isEdit) {
    this.rotateZ = -1;
    this.getUIContext().animateTo({
      duration: 1000, iterations: -1,
      curve: Curve.Smooth, playMode: PlayMode.Normal, tempo: speed
    }, () => { this.rotateZ = 1; });
  }
}

// GridItem 上的组合手势
GridItem()
  .rotate({ z: this.rotateZ, angle: 1, centerX: '50%', centerY: '50%' })
  .translate(this.dragItem === item ? { x: this.offsetX, y: this.offsetY } : { x: 0, y: 0 })
  .gesture(
    GestureGroup(GestureMode.Sequence,
      LongPressGesture({ repeat: true })
        .onAction(() => {
          if (!this.isEdit) { this.isEdit = true; this.jumpWithSpeed(5); }
        }),
      PanGesture({ fingers: 1, direction: null, distance: 0 })
        .onActionStart(() => { this.dragItem = item; })
        .onActionUpdate((event) => {
          this.offsetX = event.offsetX - this.dragRefOffSetX;
          this.offsetY = event.offsetY - this.dragRefOffSetY;
          // 达到阈值时用弹性曲线驱动数组交换
          this.getUIContext().animateTo(
            { curve: curves.interpolatingSpring(0, 1, 400, 38) },
            () => {
              if (Math.abs(this.offsetX) > FIX_VP_X / 2) {
                this.offsetX > 0 ? this.right(index) : this.left(index);
              }
            }
          );
        })
        .onActionEnd(() => {
          this.getUIContext().animateTo(
            { curve: curves.interpolatingSpring(0, 1, 400, 38) },
            () => { this.dragItem = -1; }
          );
        })
    )
  )
```

### 6. TransitionEffect — 组件进出场动效

```typescript
// 来源：自定义弹窗选型与开发/entry/src/main/ets/pages/Index.ets（非对称动效）

// 进场淡入，出场延迟淡出（弹窗动效）
PromptActionClass.setOptions({
  transition: TransitionEffect.asymmetric(
    TransitionEffect.OPACITY.animation({ duration: 1000 }),               // 进场
    TransitionEffect.OPACITY.animation({ delay: 500, duration: 1000 })   // 出场
  )
});
```

---

## 常见陷阱

| 陷阱 | 说明 | 来源 |
|------|------|------|
| `geometryTransition` ID 大小写敏感 | 两端 ID 必须完全一致，否则无共享动效 | `CardLongTakeTransition/` |
| `finishTransition()` 必须调用 | `customNavContentTransition` 中不调用会卡住转场 | `CustomNavigationUtils.ets` |
| `onItemDrop` 越界 | `insertIndex >= numbers.length` 时需直接 return | `SameItemDrag.ets` |
| 图片需 `draggable(false)` | 否则图片本身可被独立拖拽，行为混乱 | `SameItemDrag.ets` |
| `supportAnimation` 需配合 `editMode` | 单独设置 `supportAnimation` 无效 | `SameItemDrag.ets` |
| `splice` 索引偏移 | 先删后插时，若 insertIndex > itemIndex，实际插入位置偏移 1 | `SameItemDrag.ets` |
| 转场参数需在 `onReady` 中注册 | 不可在 `build()` 中注册，会多次注册 | `CustomNavigationUtils.ets` |

---

## 来源（Sources）

- `实现Grid网格元素拖拽交换排序能力/entry/src/main/ets/pages/SameItemDrag.ets`
- `实现Grid网格元素拖拽交换排序能力/entry/src/main/ets/pages/JitterAnimation.ets`
- `实现转场动效功能合集/entry/src/main/ets/utils/customtransition/CustomNavigationUtils.ets`
- `实现转场动效功能合集/entry/src/main/ets/feature/CardLongTakeTransition/`
- `实现转场动效功能合集/entry/src/main/ets/feature/ImageLongTakeTransition/`
- `组合手势调整运动看板卡片顺序/`
