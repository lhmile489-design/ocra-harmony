---
name: harmonyos-sharekit-and-ui-polish
description: >-
  HarmonyOS（ArkTS/ArkUI）UI 精致化与分享实战（通用，可用于任意鸿蒙项目）：
  ①Share Kit（systemShare）纯文本/图片分享 + componentSnapshot 离屏把"结果卡片"渲染成 PixelMap 再分享（失败回退文本）；
  ②沉浸光感胶囊（uiMaterial.ImmersiveMaterial ULTRA_THIN）做 Tab/筛选标签，选中实心、未选磨砂；
  ③大屏/折叠屏宽度约束（constraintSize maxWidth + 居中包裹，避免登录/表单卡片撑满）；
  ④页面入场动效（appeared 标记 + animateTo + opacity/translate 错峰渐入）。
  触发：分享、ShareKit、systemShare、分享卡片、componentSnapshot、离屏截图、胶囊标签、沉浸光感按钮、ImmersiveMaterial、宽度撑满、大屏适配、constraintSize、入场动效、卡片渐入。
---

# HarmonyOS 分享卡片 + UI 精致化实战（通用）

## 何时加载（When to load）

- 当需要实现系统分享（Share Kit / systemShare）时加载。
- 当需要实现沉浸光感胶囊标签（ImmersiveMaterial）时加载。
- 当需要大屏/折叠屏宽度约束（constraintSize maxWidth）时加载。
- 当需要页面入场动效时加载。

## 何时不加载 / 边界（Boundaries）

- 华为 Account Kit 登录 / OCR / 文档扫描 → 用 `harmonyos-huawei-capabilities`。
- 沉浸光感完整体系（API 26 UIDesignKit）→ 用 `harmonyos-immersive-light`。
- 多端断点响应式 → 用 `harmonyos-cross-device`。

---

> 适用于任意 HarmonyOS NEXT（ArkTS / ArkUI）项目。以下方案均经真机/hvigor 验证。

---

## 一、Share Kit 结果分享（文本 + 图片卡片）

`@kit.ShareKit` 的 `systemShare` 调起系统分享面板，**无需额外权限**。

### 1.1 通用分享工具（封装一次到处用）

```ts
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { image } from '@kit.ImageKit';
import { fileIo, fileUri } from '@kit.CoreFileKit';

export class ShareKitUtil {
  // 纯文本分享
  static async shareText(ctx: common.UIAbilityContext, content: string, title: string = 'App'): Promise<void> {
    const data = new systemShare.SharedData({
      utd: uniformTypeDescriptor.UniformDataType.PLAIN_TEXT,
      content, title, description: '来自 App'
    });
    await new systemShare.ShareController(data).show(ctx, {
      previewMode: systemShare.SharePreviewMode.DEFAULT,
      selectionMode: systemShare.SelectionMode.SINGLE
    });
  }

  // 图片分享：PixelMap → 缓存 PNG → uri → 系统面板
  static async sharePixelMap(ctx: common.UIAbilityContext, pm: image.PixelMap, title: string = 'App'): Promise<void> {
    const packer = image.createImagePacker();
    const buf = await packer.packing(pm, { format: 'image/png', quality: 100 });
    const p = ctx.cacheDir + `/share_${Date.now()}.png`;
    const f = fileIo.openSync(p, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
    fileIo.writeSync(f.fd, buf); fileIo.closeSync(f); packer.release();
    const data = new systemShare.SharedData({
      utd: uniformTypeDescriptor.UniformDataType.IMAGE,
      uri: fileUri.getUriFromPath(p), title, description: '来自 App'
    });
    await new systemShare.ShareController(data).show(ctx, {
      previewMode: systemShare.SharePreviewMode.DEFAULT,
      selectionMode: systemShare.SelectionMode.SINGLE
    });
  }
}
```
> `SharedData` 关键字段：`utd`（`PLAIN_TEXT`/`IMAGE`/`HYPERLINK`/`HTML`/`FILE`），文本用 `content`，图片用 `uri`（文件 uri，用 `fileUri.getUriFromPath`）。

### 1.2 离屏把"结果卡片"渲染成图片再分享 

用 `componentSnapshot.createFromBuilder` 把一个 `@Builder` **离屏**渲染成 `PixelMap`（无需上屏），再走 `sharePixelMap`；失败回退纯文本。

```ts
import { componentSnapshot } from '@kit.ArkUI';

@Builder
ShareCardBuilder(content: string) {     // 固定宽度的精致卡片：品牌头 + 内容 + 落款
  Column() {
    Row({ space: 8 }) { Image($r('app.media.icon')).width(26).height(26).borderRadius(8); Text('品牌名').fontSize(15).fontWeight(FontWeight.Bold) }
    Text(content).fontSize(16).margin({ top: 14 })
    Text('来自 App').fontSize(10).margin({ top: 16 })
  }
  .width(330)              // 必须给固定宽度，离屏才有确定尺寸
  .padding(24).backgroundColor(Color.White).borderRadius(22)
}

async shareCard(content: string) {
  const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
  try {
    const pm = await componentSnapshot.createFromBuilder(() => { this.ShareCardBuilder(content); }, 350, true);
    await ShareKitUtil.sharePixelMap(ctx, pm, '分享');
  } catch (e) {
    await ShareKitUtil.shareText(ctx, content + '\n\n—— 来自 App', '分享');   // 兜底
  }
}
```
要点：
- `createFromBuilder(builder, delay, checkImageStatus)`：给 ~350ms `delay` + `checkImageStatus=true`，确保图片/字体渲染完成再截图。
- 卡片 **必须固定宽度**（如 330），离屏才有确定布局尺寸。
- 内容过长卡片会很高，仍可分享；对超长文本可改纯文本分享。
- 任何失败务必兜底到 `shareText`，分享体验不中断。

---

## 二、沉浸光感胶囊（Tab / 筛选标签）

选中态实心主题色、未选态用系统材质磨砂，做出"沉浸光感"质感。**少量胶囊**（一行几个）才用材质，别给长列表每项加。

```ts
import { uiMaterial } from '@kit.ArkUI';

@Builder
Capsule(label: string, selected: boolean, onTap: () => void) {
  Row() {
    Text(label).fontSize(14)
      .fontWeight(selected ? FontWeight.Medium : FontWeight.Regular)
      .fontColor(selected ? Color.White : $r('app.color.font_main_color'))
  }
  .height(38).padding({ left: 18, right: 18 }).borderRadius(19).justifyContent(FlexAlign.Center)
  .backgroundColor(selected ? $r('app.color.main_color') : Color.Transparent)
  .systemMaterial(selected ? undefined : new uiMaterial.ImmersiveMaterial({
    style: uiMaterial.ImmersiveStyle.ULTRA_THIN,
    interactive: false,
    lightEffect: { color: undefined }
  }))
  .animation({ duration: 200, curve: Curve.EaseOut })
  .onClick(onTap)
}
```
> 选中用 `backgroundColor` 实心、`systemMaterial(undefined)` 关材质；未选 `Color.Transparent` + `ImmersiveMaterial(ULTRA_THIN)` 透出背景磨砂。HDS titleBar/HdsTabs 另有 `systemMaterialEffect`，那是组件级配置，与此处的通用 `systemMaterial` 区分。

---

## 三、大屏/折叠屏宽度约束（登录/表单别撑满）

**踩坑**：登录/注册/表单卡片用 `width('100%')` 或 `width('86%')` + `margin`，在折叠屏/平板/2in1 上会**撑满整屏**，很丑。

**做法**：内容包一层"居中 + 最大宽度"容器；卡片自身去掉左右 `margin`，由容器 `padding` 控制内缩。

```ts
Scroll() {
  Column() {                                  // 居中包裹层
    Column() {
      // ...品牌区 / 表单卡片(width 100%) / 按钮...
    }
    .width('100%')
    .constraintSize({ maxWidth: 440 })         // 关键：限制最大宽度
    .padding({ left: 24, right: 24 })          // 手机端也有侧边留白
  }
  .width('100%')
  .alignItems(HorizontalAlign.Center)          // 关键：把约束容器水平居中
}
```
要点：
- `constraintSize({ maxWidth })` 单独用**不会居中**，必须外层 `Column().alignItems(HorizontalAlign.Center)`（Scroll 不会自动居中子节点）。
- 卡片去掉自身 `margin({left,right})`，统一用容器 `padding`，避免"约束 + margin"叠加难算。
- 表单页 `maxWidth` 取 420~480 较自然；内容页可更大。

---

## 四、页面入场动效（渐入 + 上移 + 错峰）

```ts
@State appeared: boolean = false;

aboutToAppear() {
  // ...加载数据...
  this.getUIContext()?.animateTo({ duration: 500, curve: Curve.Friction }, () => { this.appeared = true; });
}

// 各区块按 delay 错峰渐入（值变一次即播放）
build() {
  Column() { /* 卡片A */ }
    .opacity(this.appeared ? 1 : 0)
    .translate({ y: this.appeared ? 0 : 24 })
    .animation({ duration: 460, curve: Curve.Friction })          // delay 0

  Column() { /* 卡片B */ }
    .opacity(this.appeared ? 1 : 0).translate({ y: this.appeared ? 0 : 24 })
    .animation({ duration: 460, delay: 90, curve: Curve.Friction })  // 错峰 90ms
}
```
要点：`animateTo` 在 `aboutToAppear` 触发一次把 `appeared` 翻 true；各区块用 `.animation()` 隐式动画 + 不同 `delay` 做层次。优先 transform（opacity/translate），不要动 width/height。

### 暖色"沉浸光感"卡片头（非 HDS 也能做）
```ts
Column() { /* 用户卡片内容 */ }
  .clip(true).borderRadius(16)
  .linearGradient({ angle: 165, colors: [[$r('app.color.main_color_light'), 0.0], [$r('app.color.stack_app_color'), 0.5]] })
  .shadow({ radius: 20, color: 'rgba(255,140,66,0.10)', offsetX: 0, offsetY: 6 })
```
> 用 `linearGradient`（资源色，深浅色安全）+ 柔光 `shadow` 即可营造光感，无需 HDS 材质；记得 `clip(true)` 让渐变贴合圆角。

---

## 五、踩坑速查表

| 现象 | 根因 | 解法 |
|---|---|---|
| IDE 报 `Cannot find module '@kit.ShareKit'`/`@kit.UIDesignKit`/`@kit.AppGalleryKit` | tsserver 索引不到闭源 Kit | **已知误报**，以 hvigor/真机为准 |
| 分享图片报体积/编码失败 | 图片过大 | 分享前用 ImageKit 缩放/控制尺寸；图标类先缩到合适分辨率 |
| `createFromBuilder` 截图空白/不全 | 渲染未完成 / 卡片无固定尺寸 | 给 `delay`(~350ms)+`checkImageStatus=true`，卡片设**固定宽度** |
| 登录/表单大屏撑满 | 只用 width 百分比 | `constraintSize(maxWidth)` + 外层 `alignItems(Center)`（见三） |
| 胶囊磨砂看不出效果 | 选中态也开了材质 / 背景不透 | 选中实心+`systemMaterial(undefined)`，未选 `Transparent`+`ImmersiveMaterial` |
| 入场动画不播放 | 初始就 appeared=true | 初始 false，`aboutToAppear` 里 `animateTo` 翻 true |

---

## 六、TL;DR
1. 分享：封装 `ShareKitUtil`(text/image)；卡片用 `componentSnapshot.createFromBuilder` 离屏成图，**必兜底 shareText**。
2. 胶囊：未选 `uiMaterial.ImmersiveMaterial(ULTRA_THIN)`，选中实心主题色。
3. 大屏：`constraintSize(maxWidth)` + 外层 `Column().alignItems(Center)`，卡片去 margin。
4. 动效：`appeared` + `animateTo` + 各区块 `.animation({delay})` 错峰；卡片头用 `linearGradient` 做光感。
5. 闭源 Kit 的 "Cannot find module" 一律忽略，**hvigor/真机为准**。
