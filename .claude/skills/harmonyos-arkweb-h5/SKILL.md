---
name: harmonyos-arkweb-h5
description: >-
  HarmonyOS ArkWeb（Web 组件）与 H5 页面交互开发技能。覆盖 ArkTS↔H5 双向通信、用户代理设置、Web 历史导航管理、
  Web 页面预渲染瞬开、H5 长按保存图片/复制链接等场景。
  触发：ArkWeb / Web组件 / H5交互 / javaScriptProxy / 预渲染 / WebviewController / H5保存图片 / User-Agent
  场景：嵌入 H5 页面并与 ArkTS 双向通信、H5 调用 ArkTS 跳转原生页面、Web 页面秒开优化、
  H5 长按图片保存到相册、设置自定义 User-Agent。
---

# harmonyos-arkweb-h5

> ArkWeb（Web 组件）专项技能。所有代码来自真实示例项目，标注来源。
> 与 `harmonyos-huawei-capabilities` 的边界：纯 Web/H5 交互用本技能；ArkWeb 承载华为 Kit 网页登录（如 Account Kit WebView 登录）用 `harmonyos-huawei-capabilities`。

## 何时加载（When to load）

- 当任务涉及 ArkUI `Web` 组件的使用、配置或 H5↔ArkTS 通信时加载。
- 当需要在 ArkTS 中控制 Web 页面导航（后退/前进/刷新）时加载。
- 当需要设置或获取 User-Agent 时加载。
- 当需要对 Web 页面做预渲染优化（瞬开效果）时加载。
- 当 H5 页面需要调用 ArkTS 能力（如保存图片、复制链接、跳转原生页）时加载。

## 何时不加载 / 边界（Boundaries）

- 若任务是纯原生 ArkUI 页面开发（无 Web 组件）→ 用 `arkui-knowledge`。
- 若任务是 ArkWeb 中嵌入华为 Kit 网页（如 Account Kit H5 登录页）→ 优先用 `harmonyos-huawei-capabilities`。
- 若任务涉及 H5 保存图片的 base64 解码逻辑（纯图像处理）→ 同时参考 `harmonyos-media-image`。

---

## 核心用法

### 1. 基础 Web 组件

```typescript
// 来源：基于Web组件实现ArkTS页面与H5页面间跳转的功能/entry/src/main/ets/pages/IndexPage.ets
@State controller: webview.WebviewController = new webview.WebviewController();

Web({ src: $rawfile('product_list.html'), controller: this.controller })
  .layoutWeight(1)
  .onPageEnd(() => {
    // 页面加载完成后更新历史状态
    this.webCanBack = this.controller.accessBackward();
    this.webCanForward = this.controller.accessForward();
  })
```

### 2. javaScriptProxy — ArkTS↔H5 双向通信

将 ArkTS 对象注入到 H5 的 `window` 命名空间，H5 直接调用注入的方法。

```typescript
// ArkTS 侧：来源：基于Web组件实现ArkTS页面与H5页面间跳转的功能/entry/src/main/ets/pages/IndexPage.ets
arkTSObj: ArkTSFunModel = {
  jumpOrderConfirm: (detailStr: string) => this.jumpOrderConfirm(detailStr)
};

Web({ src: $rawfile('product_list.html'), controller: this.controller })
  .javaScriptProxy({
    object: this.arkTSObj,        // ArkTS 侧对象实例
    name: 'arkTSFunObj',          // H5 侧：window.arkTSFunObj
    methodList: ['jumpOrderConfirm'],  // 暴露的方法名
    controller: this.controller
  })

// H5 侧调用（JavaScript）：
// window.arkTSFunObj.jumpOrderConfirm(JSON.stringify(detail));
```

**反向通信（H5 → ArkTS 提供数据）**：

```typescript
// 来源：H5页面base64图片保存/entry/src/main/ets/pages/Photos.ets
Web({ src: $rawfile('Photos.html'), controller: this.webController })
  .javaScriptProxy({
    object: this.pictureManagement,  // @Component 实例
    name: 'picture',                 // H5 侧：window.picture
    methodList: ['chosePicture'],    // 暴露的方法
    controller: this.webController
  })

@Component
struct PictureManagement {
  chosePicture() {
    // ArkTS 返回 base64 图片数组给 H5
    let base64strings: string[] = [];
    let base64helper = new util.Base64Helper();
    for (let i = 0; i < IMAGE_DATA.length; i++) {
      let arrayBuff = context.resourceManager.getRawFileContentSync(IMAGE_DATA[i]);
      let base64string = base64helper.encodeToStringSync(arrayBuff, util.Type.MIME);
      base64strings.push(base64string);
    }
    return base64strings;
  }
}
```

### 3. 拦截长按菜单 — H5 保存图片 / 复制链接

```typescript
// 来源：H5页面base64图片保存/entry/src/main/ets/pages/Photos.ets
Web({ src: $rawfile('Photos.html'), controller: this.webController })
  .onContextMenuShow((event) => {
    if (event.param.getMediaType() === ContextMenuMediaType.Image) {
      // 截取纯 base64 数据（去除 "data:image/png;base64," 前缀）
      this.base64Image = event.param.getSourceUrl().split(',')[1];
      // URL 编码字符需替换
      this.base64Image = this.base64Image.replace(/%0D%0A/g, '\r\n');
      this.dialogController?.open();
      return true;   // 返回 true 阻止默认菜单
    }
    return false;
  })
```

**base64 解码保存相册**：

```typescript
// 来源：H5页面base64图片保存/entry/src/main/ets/utils/Base64Utils.ets
static async base64ToArrayBuffer(base64Str: string): Promise<ArrayBuffer> {
  let base64 = new util.Base64Helper();
  let uint8Array: Uint8Array = await base64.decode(base64Str);  // 异步
  return uint8Array.buffer.slice(0, uint8Array.byteLength);
}
```

### 4. Web 历史导航（拦截返回键）

```typescript
// 来源：基于Web组件实现ArkTS页面与H5页面间跳转的功能/entry/src/main/ets/pages/IndexPage.ets
onBackPress() {
  if (this.webCanBack) {
    try {
      this.controller.backward();
    } catch (exception) { /* 处理错误 */ }
    return true;    // 拦截系统返回，交由 Web 处理
  }
  return false;     // 放行给系统返回栈
}
```

### 5. User-Agent 设置与获取

```typescript
// 来源：基于Web组件实现设置和获取用户代理的功能/entry/src/main/ets/pages/Index.ets

// 读取默认 UA（必须在 webInited 后）
webview.once('webInited', () => {
  this.userAgent = this.controller.getUserAgent();
});

// 设置自定义 UA（追加标识）
let ua = this.customUserAgent.length > 0 ? this.customUserAgent : this.userAgent;
this.controller.setCustomUserAgent(ua + ' MyApp/1.0');

// 获取已设置的自定义 UA
this.customUserAgent = this.controller.getCustomUserAgent();

// 刷新使 UA 变更生效
this.controller.refresh();
```

### 6. Web 页面预渲染（瞬开效果）

```typescript
// 来源：基于预渲染技术实现Web页面瞬开效果/entry/src/main/ets/pages/WebPage.ets

// ① 自定义 NodeController
export class MyNodeController extends NodeController {
  private rootNode: BuilderNode<Data[]> | null = null;

  makeNode(_uiContext: UIContext): FrameNode | null {
    return this.rootNode !== null ? this.rootNode.getFrameNode() : null;
  }

  initWeb(url: string, uiContext: UIContext, control: WebviewController) {
    if (this.rootNode != null) return;  // 防重复初始化
    this.rootNode = new BuilderNode(uiContext);
    this.rootNode.build(wrap, { url, controller: control });
  }
}

// ② 预渲染（应用启动时）
export const createNWeb = (url: string, uiContext: UIContext) => {
  let baseNode = new MyNodeController();
  let controller = new webview.WebviewController();
  baseNode.initWeb(url, uiContext, controller);
  NodeMap.set(url, baseNode);  // 缓存
};

// ③ 展示时直接挂载预渲染节点（binding 到 Sheet 或页面）
NodeContainer(getNWeb(Constants.WEB_URL))
  .height('100%').width('90%')
```

---

## 常见陷阱

| 陷阱 | 说明 | 来源 |
|------|------|------|
| `getSourceUrl()` 含 base64 前缀 | 结果为 `data:image/png;base64,xxx`，必须 `.split(',')[1]` 截取 | `Photos.ets` |
| URL 编码字符未处理 | `%0D%0A` 需替换为 `\r\n` 才能正确解码 | `Photos.ets` |
| `getUserAgent()` 时机 | 必须在 `webview.once('webInited')` 回调后调用，过早调用报初始化错误 | `Index.ets` |
| `getCustomUserAgent()` 含义 | 只返回通过 `setCustomUserAgent` 设置的部分，不含默认 UA | `Index.ets` |
| `javaScriptProxy.methodList` 拼写 | 拼写错误不报编译错，H5 调用静默失败 | `IndexPage.ets` |
| `buildNode` 只能调一次 | `rootNode.build()` 重复调用报错，需 guard | `WebPage.ets` |
| 开发调试后须关闭 | `setWebDebuggingAccess(true)` 仅开发期使用，生产包需关闭 | `IndexPage.ets` |
| `base64.decode()` 是异步 | 需要 `await`，不可同步调用 | `Base64Utils.ets` |

---

## 来源（Sources）

- `H5页面base64图片保存/entry/src/main/ets/pages/Photos.ets`
- `H5页面base64图片保存/entry/src/main/ets/utils/Base64Utils.ets`
- `H5页面图片保存或链接复制/entry/src/main/ets/`
- `基于Web组件实现ArkTS页面与H5页面间跳转的功能/entry/src/main/ets/pages/IndexPage.ets`
- `基于Web组件实现设置和获取用户代理的功能/entry/src/main/ets/pages/Index.ets`
- `基于预渲染技术实现Web页面瞬开效果/entry/src/main/ets/pages/WebPage.ets`
- `基于预渲染技术实现Web页面瞬开效果/entry/src/main/ets/pages/Index.ets`
