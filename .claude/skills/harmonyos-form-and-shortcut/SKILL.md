---
name: harmonyos-form-and-shortcut
description: >-
  HarmonyOS（ArkTS/ArkUI）把应用功能放到桌面的三种官方手段与避坑（通用，可用于任意鸿蒙项目）：
  ①服务卡片 Service Widget（FormExtensionAbility + form_config.json + 卡片 UI + postCardAction(router) 深链拉起应用 + 多规格自适应布局）；
  ②静态快捷方式（shortcuts_config.json + module.json5 metadata，长按应用图标弹出，最多 4 个）；
  ③动态快捷方式 productViewManager.checkPinShortcutPermitted + requestNewPinShortcut（运行时把单个功能固定到桌面，系统弹窗确认，最多 2 个）。
  触发：服务卡片、桌面卡片、Form、FormExtensionAbility、添加到桌面、桌面快捷方式、shortcuts_config、productViewManager、checkPinShortcutPermitted、requestNewPinShortcut、postCardAction、卡片深链、卡片跳转、widget。
---

# HarmonyOS 桌面卡片 / 桌面快捷方式 开发与避坑（通用）

## 何时加载（When to load）

- 当需要实现桌面服务卡片（Form Widget）时加载。
- 当需要实现静态或动态快捷方式（长按图标菜单 / 钉到桌面）时加载。
- 当涉及 `FormExtensionAbility`、`postCardAction`、`productViewManager` 时加载。

## 何时不加载 / 边界（Boundaries）

- 若任务是应用内普通页面导航 → 用 `harmonyos-arkui-app-architecture`。
- 若任务是系统级分享功能 → 用 `harmonyos-huawei-capabilities` 或 `harmonyos-sharekit-and-ui-polish`。

---

> 适用于任意 HarmonyOS NEXT（ArkTS / ArkUI，Stage 模型）项目。
> 下述方案均在真机 / hvigor 构建验证过，含踩坑记录。把"应用功能搬上桌面"有三条路，按需选用：

| 方式 | 用户入口 | 数量上限 | 能否运行时动态添加 | 适用 |
|---|---|---|---|---|
| **服务卡片(Form)** | 桌面卡片库 / 长按应用「服务卡片」 | 多个规格 | 否（用户从卡片库添加） | 信息展示 + 快捷入口聚合 |
| **静态快捷方式** | 长按应用图标弹出菜单 | **4** | 否（配置文件预定义） | 固定高频功能 |
| **动态快捷方式** | 应用内按钮触发，系统确认后落桌面 | **2** | **是**（`productViewManager`） | 让用户把"当前项"钉到桌面 |

> ️ 核心避坑：`@ohos.app.form.formProvider.requestPublishForm`（程序化把卡片/快捷方式钉到桌面）是**系统 API**，三方应用无权调用。三方应用运行时钉桌面**只能用 `productViewManager`（AppGallery Kit）**。

---

## 一、服务卡片 Service Widget（Form）

卡片运行在独立的 `FormExtensionAbility` 沙箱进程，只能用**受限 ArkUI**：无法 `@State` 响应事件直接改 UI，所有交互通过全局函数 `postCardAction` 回传给 Provider 或拉起应用。

### 1.1 目录与文件

```
entry/src/main/ets/<formability>/MyFormAbility.ets     // FormExtensionAbility 子类
entry/src/main/ets/<formability>/pages/Card.ets        // 卡片 UI（@Entry @Component）
entry/src/main/resources/base/profile/form_config.json // 卡片配置
```

### 1.2 FormExtensionAbility

```ts
import { FormExtensionAbility, formBindingData } from '@kit.FormKit';
import { Want } from '@kit.AbilityKit';

export default class MyFormAbility extends FormExtensionAbility {
  onAddForm(want: Want): formBindingData.FormBindingData {
    // 静态卡返回空数据即可；需要动态数据时把数据塞进 createFormBindingData
    const data: Record<string, string> = {};
    return formBindingData.createFormBindingData(data);
  }
  onUpdateForm(formId: string): void { /* 周期/主动刷新；静态卡留空 */ }
  onFormEvent(formId: string, message: string): void { /* postCardAction(action:'message') 回调 */ }
  onRemoveForm(formId: string): void {}
  onCastToNormalForm(formId: string): void {}
  onChangeFormVisibility(newStatus: Record<string, number>): void {}
}
```

### 1.3 form_config.json

```json
{
  "forms": [
    {
      "name": "MyWidget",
      "displayName": "$string:widget_display_name",
      "description": "$string:widget_desc",
      "src": "./ets/<formability>/pages/Card.ets",
      "uiSyntax": "arkts",
      "window": { "designWidth": 720, "autoDesignWidth": true },
      "colorMode": "auto",
      "isDefault": true,
      "updateEnabled": false,
      "scheduledUpdateTime": "10:30",
      "updateDuration": 0,
      "defaultDimension": "2*2",
      "supportDimensions": ["2*2", "2*4"]
    }
  ]
}
```

> 规格命名是 `行*列`：`2*2` 近似正方，`2*4` 同高更宽。`colorMode:"auto"` 自动深浅色（卡片可正常读取 `$r('app.color.xxx')`，记得 base+dark 都配色值）。

### 1.4 module.json5 注册

```json5
"extensionAbilities": [
  {
    "name": "MyFormAbility",
    "srcEntry": "./ets/<formability>/MyFormAbility.ets",
    "type": "form",
    "exported": true,
    "metadata": [
      { "name": "ohos.extension.form", "resource": "$profile:form_config" }
    ]
  }
]
```

### 1.5 卡片 UI：点击拉起应用 + 深链

卡片内**只能用 `postCardAction` 触发跳转**。`action:'router'` 拉起指定 UIAbility，并通过 `params` 携带深链参数：

```ts
@Entry
@Component
struct Card {
  private launch(target: string): void {
    postCardAction(this, {
      'action': 'router',              // 'router' 拉起应用 / 'message' 回调 onFormEvent / 'call' 后台
      'abilityName': 'EntryAbility',
      'params': { 'targetPage': target } // 深链参数，应用侧从 want.parameters 读取
    });
  }
  build() { /* ... */ }
}
```

> 坑：`postCardAction` 第二参在类型上是 `Object`，正常会触发 `arkts-no-untyped-obj-literals`，但**卡片编译环境对它有豁免**，直接写内联字面量即可（官方样例也这么写）。键名建议带引号。

### 1.6 多规格自适应（避免小卡拥挤）

**踩坑**：把 4 个入口塞进**一行**，在 `2*2` 小卡上宽度不够，文字被截断成「米…」「收…」。

**做法**：小卡用 **2 列网格（2 行 × 2 列）的横向胶囊**（图标 + 文案并排），每格 `layoutWeight(1)` 平分宽度，文字就放得下；`2*4` 宽卡同样适配。头部尽量只放「图标 + 标题」，别堆副标题再被截断。

```ts
@Builder ActionChip(item: QuickAction) {
  Row({ space: 6 }) {
    Image(item.icon).width(18).height(18)
    Text(item.label).fontSize(12).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
  }
  .layoutWeight(1).height(34).borderRadius(10).justifyContent(FlexAlign.Center)
  .onClick(() => this.launch(item.target))
}
// build: Column { 头部Row; Column { Row{chip0 chip1}; Row{chip2 chip3} } }
```

> **按规格自适应（已验证）**：
> 1. `onAddForm(want)` 读规格：`want.parameters['ohos.extra.param.key.form_dimension']`（number：2=2x2, 3=2x4, 4=4x4…），
>    `const data: Record<string, number> = { 'dimension': dim }; return formBindingData.createFormBindingData(data);`
> 2. 卡片侧 `@LocalStorageProp('dimension') dimension: number = 2;` 读取，按值 `if/else` 切换不同 `@Builder` 布局：
>    2x2 → 2 列网格；2x4 宽卡 → 一行四个纵向磁贴 + 加粗头部；4x4 大卡 → 头部 + 2×2 大磁贴。
> 3. 磁贴高度想"撑满行"时，`@Builder` 的高度参数用 `Length` 类型传 `'100%'`，固定高度场景传数字。
> 4. `supportDimensions` 要把 `"4*4"` 等都列上，用户才能选到。
> 注意：用户**拖拽改变规格**时 `onAddForm` 不一定带新规格重走，所以每种布局都要能独立看；不做检测时，2 列网格在各规格下都不难看，是最省事的兜底。

---

## 二、静态快捷方式（长按应用图标）

固定、高频功能。**最多 4 个**，用户长按桌面应用图标即可看到。

### 2.1 resources/base/profile/shortcuts_config.json

```json
{
  "shortcuts": [
    {
      "shortcutId": "shortcut_a",
      "label": "$string:shortcut_a",
      "icon": "$media:shortcut_a",
      "wants": [
        {
          "bundleName": "com.example.app",
          "moduleName": "entry",
          "abilityName": "EntryAbility",
          "parameters": { "targetPage": "pageA" }
        }
      ]
    }
  ]
}
```

### 2.2 module.json5（EntryAbility 的 metadata）

```json5
"abilities": [
  {
    "name": "EntryAbility",
    "metadata": [
      { "name": "ohos.ability.shortcuts", "resource": "$profile:shortcuts_config" }
    ]
  }
]
```

### 2.3 图标要好看：自己画一套一致的 SVG 

**踩坑**：直接拿现成业务图标当快捷方式图标，颜色/风格不统一（如三个橙色 + 一个蓝色），被系统圆形容器一裹很丑；**纯透明字形**还会显得"悬浮/快溢出"。

**做法**：SVG 是纯文本，**直接手写一套风格统一的图标**：
- **整块烘焙底色**：`<rect width="48" height="48" rx="14" fill="主题色"/>` 铺满做底板，再叠**白色字形**（字形控制在 ~12..36 留足留白）。这样无论系统是否再套圆形遮罩，都是"实心色块 + 白字"的成品图标，不会悬浮/溢出，也自带"底色"。
- 四个图标同色系、同留白、统一 `viewBox="0 0 48 48"`，作为一组看起来才整齐。
- 卡片内也复用同一套：浅色胶囊里放一枚小尺寸实心图标，既一致又"大胆"。

---

## 三、动态快捷方式（运行时把“单个项”钉到桌面）

三方应用运行时钉桌面的**唯一**官方途径：AppGallery Kit 的 `productViewManager`。系统会弹确认框，**最多 2 个**。

### 3.1 流程

```ts
import { productViewManager } from '@kit.AppGalleryKit';
import { common, Want } from '@kit.AbilityKit';

async function pinToDesktop(ctx: common.UIAbilityContext): Promise<void> {
  const iconPath: string = await ensureIconFile(ctx);          // 见 3.2：必须 ≤100KB
  const shortcutId = 'tool_xxx';                                // 唯一 id
  const params: Record<string, Object> = {};
  params['route'] = 'DetailPage';
  params['itemId'] = '7';                                       //  用字符串，见 3.3
  const want: Want = {
    bundleName: 'com.example.app', moduleName: 'entry', abilityName: 'EntryAbility', parameters: params
  };
  // 自定义资源方式（6 参）：label 任意字符串，foregroundIcon=图标文件路径，backgroundIcon 传空
  const r = await productViewManager.checkPinShortcutPermitted(ctx, shortcutId, want, '详情', iconPath, '');
  await productViewManager.requestNewPinShortcut(ctx, r.tid ?? '');
}
```

> 另有“静态资源方式（5 参）”：`checkPinShortcutPermitted(ctx, shortcutId, want, labelResName, iconResName)`，
> 但要求 `shortcutId` 在 `shortcuts_config.json` 里预定义。**任意条目**用上面的 6 参自定义方式。

### 3.2 图标必须 ≤100KB —— 先缩放再写盘 

**踩坑**：把应用大图标原样拷到 `filesDir` 传 `foregroundIcon`，日志报
`ReadImageToBase64ByBinary: The image is too big, bigger than 100k` → `ForegroundIcon base64 result fail`。

**做法**：用 ImageKit 解码 → 缩放到 **108×108**（RGBA 上限 ~46KB）→ 重新编码 PNG → 写盘；首次生成后复用：

```ts
import { image } from '@kit.ImageKit';
import { fileIo } from '@kit.CoreFileKit';

async function ensureIconFile(ctx: common.UIAbilityContext): Promise<string> {
  const dest = ctx.filesDir + '/shortcut_icon_108.png';
  try { if (fileIo.accessSync(dest)) return dest; } catch (e) {}
  const data = await ctx.resourceManager.getMediaContent($r('app.media.appIcon').id);
  const ab = data.buffer.slice(data.byteOffset, data.byteOffset + data.byteLength);
  const src = image.createImageSource(ab);
  const pm = await src.createPixelMap();
  const info = await pm.getImageInfo();
  await pm.scale(108 / info.size.width, 108 / info.size.height);
  const packer = image.createImagePacker();
  const out = await packer.packing(pm, { format: 'image/png', quality: 100 });
  const f = fileIo.openSync(dest, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
  fileIo.writeSync(f.fd, out); fileIo.closeSync(f);
  packer.release(); pm.release(); src.release();
  return dest;
}
```

### 3.3 Want 数值参数会变成字符串 （高频坑）

**踩坑**：钉桌面成功，但点图标进去**永远打开第 0 项**（id 用 `0` 兜底了）。原因：Want 被持久化为桌面快捷方式、重启拉起时，**`parameters` 里的 number 会被转成 string（或丢失）**，而接收端写了 `typeof x === 'number'` 判断 → 不成立 → 取默认 0。

**做法**：① 发送端把数值参数**一律用字符串**（`id.toString()`）；② 接收端**兼容两种类型并 `parseInt`**：

```ts
const raw = params['itemId'];
let id = 0;
if (typeof raw === 'number') id = raw;
else if (typeof raw === 'string') { const n = parseInt(raw, 10); id = isNaN(n) ? 0 : n; }
```

> 字符串型参数（route 名等）能正常透传，所以**优先全部用字符串传深链参数**最稳。

---

## 四、深链路由落地（卡片 / 快捷方式 → 打开具体页面）

统一在 `EntryAbility` 解析 `want.parameters`，写进 `AppStorage`，由首页组件监听后 `pushPathByName`。

### 4.1 EntryAbility：冷启 onCreate + 热启 onNewWant 都要解析

```ts
onCreate(want: Want, p: AbilityConstant.LaunchParam): void { /*...*/ this.routeFromWant(want); }
onNewWant(want: Want, p: AbilityConstant.LaunchParam): void { this.routeFromWant(want); }

private routeFromWant(want: Want): void {
  const params = want.parameters as Record<string, Object> | undefined;
  if (!params) return;
  const target = params['targetPage'];
  if (typeof target === 'string' && target.length > 0) {
    AppStorage.setOrCreate('widgetTargetPage', target);   // 触发键最后写
  }
}
```

### 4.2 首页：@Watch 监听 + 冷启在 aboutToAppear 主动调一次 

**踩坑**：只靠 `@StorageLink + @Watch` 时，**冷启动**时 EntryAbility 在页面挂载前就写好了值，`@Watch` 对“初始值”**不触发**，导致冷启不跳转。

**做法**：`@Watch` 负责热启（值变化时触发）；冷启在 `aboutToAppear` 里**主动调用一次**处理函数：

```ts
@StorageLink('widgetTargetPage') @Watch('handleNav') widgetTargetPage: string = '';

aboutToAppear() { this.handleNav(); }  // 冷启补一刀

handleNav(): void {
  if (!this.widgetTargetPage) return;
  const t = this.widgetTargetPage;
  this.widgetTargetPage = '';          // 先清空，避免重复触发
  // ...按 t 切 Tab 或 pushPathByName
}
```

> 多个前置参数 + 一个“触发键”时，**触发键最后写入 AppStorage**，保证 @Watch 回调里能读到完整前置参数。

---

## 五、踩坑速查表

| 现象 / 报错 | 根因 | 解法 |
|---|---|---|
| 想程序化钉卡片，`requestPublishForm` 调不动 | 它是**系统 API**，三方无权 | 用 `productViewManager`（AppGallery Kit） |
| `The image is too big, bigger than 100k` / `ForegroundIcon base64 result fail` | 快捷方式图标 >100KB | ImageKit 缩放到 108×108 再传（见 3.2） |
| 钉桌面后点进去**永远是第 0 项** | Want 的 number 参数持久化后变 string，接收端只认 number | 参数**用字符串发**，接收端 `parseInt`（见 3.3） |
| 冷启动卡片/快捷方式**不跳转**，热启正常 | `@Watch` 不对初始值触发 | `aboutToAppear` 主动调一次处理函数（见 4.2） |
| 小卡（2*2）文字被截断、拥挤 | 4 入口挤一行 | 2 列网格横向胶囊 / 按规格自适应（见 1.6） |
| 快捷方式图标花哨不统一、被圆形裹着很丑 | 复用业务图标，色系/留白不一致 | 手写一套统一风格、带留白的 SVG（见 2.3） |
| IDE 报 `Cannot find module '@kit.AppGalleryKit'`/`@kit.UIDesignKit` | tsserver 索引不到闭源 Kit | **已知误报**，以 hvigor 构建/真机日志为准 |
| `arkts-no-untyped-obj-literals` 指向 `postCardAction` 字面量 | 第二参类型是 `Object` | 卡片环境对其豁免，**直接内联字面量**即可 |

---

## 六、最小落地清单（TL;DR）

1. **卡片**：`FormExtensionAbility` + `form_config.json` + `Card.ets`（`postCardAction(router)` 拉起 + 深链），module.json5 注册 `type:"form"`；小卡用 2 列网格防截断。
2. **静态快捷方式**：`shortcuts_config.json` + `EntryAbility` 的 `ohos.ability.shortcuts` metadata；最多 4 个；图标手写统一 SVG。
3. **动态快捷方式**：`productViewManager.checkPinShortcutPermitted` → `requestNewPinShortcut`；最多 2 个；图标先缩到 108px PNG（≤100KB）。
4. **深链**：`EntryAbility.onCreate/onNewWant` 解析 `want.parameters`（参数全用**字符串**）→ `AppStorage` → 页面 `@Watch` + `aboutToAppear` 兜底冷启。
5. IDE 对闭源 Kit 的 “Cannot find module” 报错忽略，**以 hvigor/真机为准**。
