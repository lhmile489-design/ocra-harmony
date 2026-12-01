---
name: harmonyos-huawei-capabilities
description: >-
  鸿蒙/华为原生能力实战指南：华为账号一键登录（Account Kit 前端 + 后端 OAuth2 完整对接）、
  端侧图形识别认证（CoreVisionKit/VisionKit：文本识别 OCR、人脸比对、卡证识别、文档扫描、表格提取、
  收货地址识别、抠图）、语音合成 TTS（CoreSpeechKit）、Share Kit / Form Kit / ArkWeb / 动态快捷方式。
  含真实代码、前后端契约、权限/版本分支/生命周期/错误码踩坑。
  触发：华为账号登录 / 一键登录 / Account Kit / authentication / LoginWithHuaweiIDButton / OAuth /
  人脸比对 / 卡证识别 / 文档扫描 / OCR / 文本识别 / 表格提取 / CoreVisionKit / VisionKit / faceComparator /
  CardRecognition / DocumentScanner / textRecognition / TTS / CoreSpeechKit / 华为能力 / 鸿蒙端侧AI / 图形识别。
keywords: >-
  鸿蒙, HarmonyOS, Account Kit, 华为登录, 一键登录, OAuth2, CoreVisionKit, VisionKit,
  文本识别, OCR, 人脸比对, 卡证识别, 文档扫描, 表格提取, 收货地址识别, 抠图, TTS, CoreSpeechKit,
  Share Kit, Form Kit, 服务卡片, ArkWeb, 动态快捷方式, 端侧AI, 华为能力
---

# 鸿蒙/华为原生能力实战指南

> 将鸿蒙原生能力蒸馏成「可复刻的对接范式」，适用于任意 Stage 模型应用。所有代码来自真实实现。
> **端侧 AI 能力（CoreVisionKit/VisionKit）需真机验证**，hvigor 构建为唯一 ground truth；模拟器可能不支持。

## 何时加载（When to load）

- 当任务涉及华为 Account Kit 一键登录（含 OAuth2 前后端对接）时加载。
- 当需要端侧 AI 能力（OCR 文字识别、人脸比对、卡证识别、文档扫描、表格提取）时加载。
- 当需要华为 Share Kit 系统分享、Form Kit 服务卡片、实况窗（LiveViewKit）时加载。
- 当需要语音合成（TTS / CoreSpeechKit）时加载。
- 当需要动态快捷方式（productViewManager）时加载。

## 何时不加载 / 边界（Boundaries）

- 若任务是纯 H5/Web 页面交互（不涉及华为 Kit）→ 用 `harmonyos-arkweb-h5`。
- 若任务是安全/加密（HMAC、TOTP、人机验证）→ 用 `harmonyos-security-crypto`。
- 若任务是照片选取/PixelMap 编辑等纯图像处理 → 用 `harmonyos-media-image`。

------

## 核心原则

1. **前后端契约统一**：响应格式 `{code, msg, data}`，成功码统一约定；鉴权头统一格式。
2. **端侧 AI 不联网**：CoreVisionKit/VisionKit 全部端侧推理，隐私友好，但必须真机验证。
3. **生命周期管理**：`textRecognition` 需 `init()/release()`；组件类（DocumentScanner/CardRecognition）无需手动管理。
4. **API 版本分支**：部分 Kit（如 CardRecognition）在不同 API 版本回调方式不同，必须按 `deviceInfo.sdkApiVersion` 分支。
5. **权限最小化**：选图用 `PhotoViewPicker` 免权限；拍照/相机声明 `ohos.permission.CAMERA` 并动态申请。
6. **密钥不入库**：后端密钥走环境变量或配置中心，禁止硬编码进公共仓库。

---

## 1. 华为能力地图

| 能力 | Kit | 类型 |
|---|---|---|
| 华为账号一键登录 | `@kit.AccountKit` | 前后端 |
| 通用文本识别 OCR | `@kit.CoreVisionKit` `textRecognition` | 端侧 |
| 人脸比对 | `@kit.CoreVisionKit` `faceComparator` | 端侧 |
| 卡证识别 | `@kit.VisionKit` `CardRecognition` | 端侧 |
| 文档扫描 | `@kit.VisionKit` `DocumentScanner` | 端侧 |
| 表格提取 | `@kit.VisionKit` `DocumentScanner(DocType.SHEET)` | 端侧 |
| 收货地址识别 | `@kit.CoreVisionKit` + `@kit.CameraKit` | 端侧 |
| 智能抠图 | `@kit.ImageKit` 主体分割 | 端侧 |
| 文字转语音 TTS | `@kit.CoreSpeechKit` `textToSpeech` | 端侧 |
| 系统分享 | `@kit.ShareKit` `systemShare` | 端侧 |
| 桌面服务卡片 | `@kit.FormKit` `FormExtensionAbility` | 端侧 |
| 动态快捷方式 | `productViewManager` | 端侧 |

---

## 2. 华为账号一键登录（前后端完整对接）

### 2.1 三种触发方式（端侧）

**① 静默预登录**（App 启动时，已登华为账号则无感拿码）：
```typescript
import { authentication } from '@kit.AccountKit';

private loginWithHuaweiID(): void {
  const req = new authentication.HuaweiIDProvider().createLoginWithHuaweiIDRequest();
  req.forceLogin = false;                       // 关键：未登录不强制弹登录页
  const controller = new authentication.AuthenticationController();
  controller.executeRequest(req).then((data) => {
    const resp = data as authentication.LoginWithHuaweiIDResponse;
    const authCode = resp.data?.authorizationCode;   // 拿到授权码 → 交后端
  }).catch((error: BusinessError) => {
    if (error.code === authentication.AuthenticationErrorCode.ACCOUNT_NOT_LOGGED_IN) {
      // 设备未登录华为账号：引导到登录页，不报错打扰
    }
  });
}
```

**② 一键登录按钮**（登录页主入口）：
```typescript
import { authentication, loginComponentManager, LoginWithHuaweiIDButton } from '@kit.AccountKit';

huaweiLoginController: loginComponentManager.LoginWithHuaweiIDButtonController =
  new loginComponentManager.LoginWithHuaweiIDButtonController()
    .onClickLoginWithHuaweiIDButton((error: BusinessError,
        response: loginComponentManager.HuaweiIDCredential) => {
      if (!this.isAgreementChecked) { /* 提示先勾协议 */ return; }
      if (error) { this.handleHuaweiLoginError(error); return; }
      if (response) {
        const authCode = response.authorizationCode;
        const idToken = response.idToken;
        if (authCode) this.getHuaweiAvatarAndLogin(authCode, idToken);
      }
    });

LoginWithHuaweiIDButton({
  controller: this.huaweiLoginController,
  params: { style: loginComponentManager.Style.BUTTON_RED }
})
```

**③ profile 授权**（拿头像昵称，登录后补充）：
```typescript
const authRequest = new authentication.HuaweiIDProvider().createAuthorizationWithHuaweiIDRequest();
authRequest.scopes = ['profile'];
authRequest.forceAuthorization = true;
authRequest.state = util.generateRandomUUID();  // 防 CSRF：回包校验 state
const controller = new authentication.AuthenticationController(this.getUIContext().getHostContext());
const resp = await controller.executeRequest(authRequest) as authentication.AuthorizationWithHuaweiIDResponse;
if (resp.state && authRequest.state !== resp.state) { /* state 不一致告警 */ }
// credential?.avatarUri / credential?.nickName —— 失败不阻断登录
```

### 2.2 送后端换证（端侧）
```typescript
interface HuaweiLoginRequest { authorizationCode: string; idToken?: string; avatarUri?: string; nickName?: string }
const res = await request.post<null, ApiResponse>('/auth/huawei-login', loginData);
if (res.code === 200) { /* 存 token，置 isLoggedIn=true */ }
```

### 2.3 端侧错误码（务必友好兜底）
```typescript
enum HuaweiLoginErrorCode {
  ERROR_CODE_LOGIN_OUT = 1001502001,            // 未登录华为账号 → 提示去登录
  ERROR_CODE_NETWORK_ERROR = 1001502005,        // 网络异常
  ERROR_CODE_USER_CANCEL = 1001502012,          // 用户取消 → 静默不提示
  ERROR_CODE_SYSTEM_SERVICE = 12300001,         // 系统服务异常
  ERROR_CODE_REQUEST_REFUSE = 1001500002,       // 请求被拒（不弹错）
  ERROR_CODE_AGREEMENT_NOT_ACCEPTED = 1005300001// 未同意协议
}
```

### 2.4 后端 OAuth 2.0（Spring Boot 参考）

**Controller**（`/auth/huawei-login`）：
```java
@PostMapping("/huawei-login")
public Result<String> huaweiLogin(@RequestBody HuaweiLoginRequest request) {
  // 1) authCode → access_token + id_token
  HuaweiTokenResponse tokenResponse = huaweiAccountService.getAccessToken(request.getAuthorizationCode());
  // 2) id_token → 用户信息（unionId/openId/display_name）
  HuaweiTokenInfo info = huaweiAccountService.getTokenInfo(tokenResponse.getId_token());
  String unionId = info.getUnionId();
  String nick = (request.getNickName() != null && !request.getNickName().isEmpty())
      ? request.getNickName() : (info.getDisplay_name() != null ? info.getDisplay_name() : "华为用户");
  // 3) 头像：下载华为头像 → 上传自有存储（隐私/可控/防失效）
  String avatar = huaweiAccountService.downloadAndSaveAvatar(request.getAvatarUri(), unionId);
  // 4) 按 unionId 查/建用户
  User user = userService.huaweiLoginOrRegister(unionId, info.getOpenId(), nick, avatar);
  // 5) 签发业务 token
  return Result.success(authService.login(user.getId()));
}
```

**换 token / 取用户信息**（HttpClient form-urlencoded）：
```java
// access_token：authorization_code 模式
String params = String.format(
  "grant_type=authorization_code&code=%s&client_id=%s&client_secret=%s",
  enc(authorizationCode), enc(config.getClientId()), enc(config.getClientSecret()));
HttpPost post = new HttpPost(config.getTokenUrl());       // oauth-login.cloud.huawei.com/oauth2/v3/token
post.setEntity(new StringEntity(params, ContentType.APPLICATION_FORM_URLENCODED));

// 用户信息：id_token 换
String p = "id_token=" + enc(idToken);
HttpPost post2 = new HttpPost(config.getTokenInfoUrl());  // .../oauth2/v3/tokeninfo
// → HuaweiTokenInfo { unionId, openId, display_name }
```

**配置与数据：**
- `application.yml`：`huawei.account.{client-id, client-secret, token-url, token-info-url}`。密钥走环境变量，勿进公共仓库。
- `user` 表加 `huawei_union_id` / `huawei_open_id` 列 + 索引；`huaweiLoginOrRegister` 按 unionId 查不到则建号。
- 头像迁移：华为头像 URL 会过期，后端必须下载转存到自有对象存储（如 OSS/COS/MinIO）。

### 2.5 一键登录踩坑速查
- `forceLogin=false` 做静默预登录，未登录设备不打扰；登录页按钮才是显式入口。
- profile `state` 必须用 UUID 并回包校验（防 CSRF）；取头像失败**不要**阻断登录主流程。
- 华为头像 URL 时效性 → 后端务必下载转存自有存储。
- 鉴权格式按项目自身约定（如 `Authorization: <token>`，有无 Bearer 前缀保持一致）。

---

## 3. 端侧图形识别认证（CoreVisionKit / VisionKit）

> 全部**端侧推理、不联网、隐私友好**。原子能力 API 用 `@kit.CoreVisionKit`（如 textRecognition/faceComparator）；
> 开箱即用的 UI 组件用 `@kit.VisionKit`（如 DocumentScanner/CardRecognition）。

### 3.0 通用：选图 → PixelMap（识别类共用前置）
```typescript
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { image } from '@kit.ImageKit';
import { fileIo } from '@kit.CoreFileKit';

const picker = new photoAccessHelper.PhotoViewPicker();
const res = await picker.select({ MIMEType: photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE, maxSelectNumber: 1 });
const file = fileIo.openSync(res.photoUris[0], fileIo.OpenMode.READ_ONLY);
const imageSource = image.createImageSource(file.fd);
const pixelMap = await imageSource.createPixelMap();
// 用完 pixelMap.release() / imageSource.release()
```
> 用 `photoAccessHelper.PhotoViewPicker` 选图**免相册权限**（系统安全选择器）；拍照走 `@kit.CameraKit` `cameraPicker`。

### 3.1 通用文本识别 OCR（textRecognition）
**有 init/release 生命周期**：
```typescript
import { textRecognition } from '@kit.CoreVisionKit';

async aboutToAppear(): Promise<void> { await textRecognition.init(); }
aboutToDisappear(): void { textRecognition.release(); }

const visionInfo: textRecognition.VisionInfo = { pixelMap: this.chooseImage };
const cfg: textRecognition.TextRecognitionConfiguration = { isDirectionDetectionSupported: false };
const result = await textRecognition.recognizeText(visionInfo, cfg);
this.recognizedText = result.value;
```

### 3.2 人脸比对（faceComparator）
```typescript
import { faceComparator } from '@kit.CoreVisionKit';

const left: faceComparator.VisionInfo  = { pixelMap: this.imagePixelMapLeft };
const right: faceComparator.VisionInfo = { pixelMap: this.imagePixelMapRight };
const compareResult = await faceComparator.compareFaces(left, right);
// 两图均不出端
```

### 3.3 卡证识别（CardRecognition）—— API 版本分支
```typescript
import { deviceInfo } from '@kit.BasicServicesKit';
import { CardRecognition as CardRecognitionKit, CardType, CardRecognitionResult } from '@kit.VisionKit';

private sdkApiVersion: number = deviceInfo.sdkApiVersion;

build() {
  Stack({ alignContent: Alignment.Top }) {
    if (this.sdkApiVersion <= 18) {
      CardRecognitionKit({ supportType: this.selectedCardType,
        callback: (p: CardRecognitionResult) => { if (p.code === -1) this.pageStack.pop(); } })
    } else {
      CardRecognitionKit({ supportType: this.selectedCardType,
        onResult: (p: CardRecognitionResult) => { if (p.code === 200) { /* 成功 */ } } })
    }
  }
}
```
> **坑**：API ≤18 用 `callback`、>18 用 `onResult`，必须按 `deviceInfo.sdkApiVersion` 分支。

### 3.4 文档扫描 & 表格提取（DocumentScanner）
```typescript
import { DocumentScanner, DocumentScannerConfig, DocType, SaveOption, FilterId, ShootingMode } from '@kit.VisionKit';

private docScanConfig: DocumentScannerConfig = new DocumentScannerConfig();

DocumentScanner({
  scannerConfig: this.docScanConfig,
  onResult: (code: number, saveType: SaveOption, uris: string[]) => {
    if (code === 200 && uris.length > 0) { /* 扫描结果：可存 JPG / PDF / Excel */ }
  }
})
```
> 组件自带**自动透视矫正 + 多页 + 滤镜 + 拍摄模式**；`DocType.SHEET` 走表格提取。

### 3.5 收货地址识别（OCR + 规则拆分）
```typescript
// 拍照/选图 → pixelMap → OCR → NLP 拆分姓名/电话/地址
const visionInfo: textRecognition.VisionInfo = { pixelMap };
const result = await textRecognition.recognizeText(visionInfo);
visionInfo.pixelMap.release();
// 对 result.value 正则/规则拆出 收件人 + 手机号 + 地址
```

### 3.6 智能抠图 & TTS
- **抠图**：`@kit.ImageKit` 主体分割，选图 → 分割 → 输出透明底 PNG。
- **文字转语音 TTS**：
```typescript
import { textToSpeech } from '@kit.CoreSpeechKit';
let ttsEngine = await textToSpeech.createEngine({ language: 'zh-CN', person: 0, online: 1 });
ttsEngine.speak(text, { requestId: util.generateRandomUUID() });
```

### 3.7 识别类通用踩坑
- **生命周期**：`textRecognition` 需 `init()/release()`；组件类无需手动初始化。
- **PixelMap 释放**：识别后 `pixelMap.release()`，避免内存堆积。
- **权限**：选图用 `PhotoViewPicker` 免权限；拍照需 `module.json5` 声明 `ohos.permission.CAMERA` 并动态申请。
- **真机为准**：端侧 AI 在模拟器常不可用，必须 hvigor 真机构建验证。
- **API 版本分支**：`CardRecognition` callback/onResult 按 `deviceInfo.sdkApiVersion` 分支。

---

## 4. 其它华为能力（速查）

### 4.1 Share Kit 系统分享
```typescript
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor } from '@kit.ArkData';
// 文本：SharedData({ utd: PLAIN_TEXT, content, title }) → ShareController(data).show(ctx, {...})
// 图片：PixelMap → pack → 写缓存文件 → fileUri → SharedData({ utd: IMAGE, uri })
// 结果卡片：componentSnapshot 离屏渲染成 PixelMap → sharePixelMap（失败回退 shareText）
```

### 4.2 Form Kit 桌面服务卡片
- `FormExtensionAbility` + 卡片页面；`form_config.json` 声明 2×2 / 2×4 / 4×4 规格。
- 卡片内点击：`postCardAction(this, { action:'router', abilityName:'EntryAbility', params:{ targetPage } })` 拉起应用并深链。
- 深链落地：`EntryAbility` 解析 want → 全局状态 → 主页面切 Tab/路由。

### 4.3 动态/静态快捷方式
- 静态：`resources/base/profile/shortcuts_config.json`（长按图标入口，`targetPage` 深链）。
- 动态：`productViewManager` 运行时把功能钉到桌面（系统弹窗确认，上限约 2 个）。
- 图标统一品牌底板 SVG（48×48 + rx14 + 品牌色底 + 白前景）。

### 4.4 ArkWeb（WebView）
- `@kit.ArkWeb` `webview.WebviewController`；可自建 `WebPreRender` 缓存池预热 URL → 工具页瞬开。

---

## 5. 标准执行流程

1. **登录**：端侧三入口（静默/按钮/profile）→ 后端 OAuth2（getAccessToken → getTokenInfo → 按 unionId 查建 → 签发 token）→ 头像转存自有存储；错误码友好兜底。
2. **识别类**：选图(PhotoViewPicker) → PixelMap → 对应 Kit API；textRecognition 记得 init/release；CardRecognition 按 API 版本分支；用完 release。
3. **权限**：选图免权限，拍照/相机在 module.json5 声明 + 动态申请。
4. **验证**：端侧 AI 必须真机 hvigor 构建；`@kit.*` 的 IDE 报错为已知误报。
5. **后端**：密钥走环境变量（勿进公共仓库）；改 user 表需数据迁移。
6. **统一契约**：前后端响应格式 `{code, msg, data}`，鉴权头格式一致。

---

## 6. 检查清单

- [ ] 静默预登录 `forceLogin=false`，未登录不弹窗打扰
- [ ] profile `state` 用 UUID 并回包校验
- [ ] 华为头像已下载转存自有存储（防过期）
- [ ] 登录错误码已分类友好提示（非一律弹"失败"）
- [ ] `textRecognition` 有 `init()` 和 `release()`
- [ ] `CardRecognition` 按 `deviceInfo.sdkApiVersion` 分支 callback/onResult
- [ ] 识别后 `pixelMap.release()`
- [ ] 拍照权限已在 module.json5 声明 + 动态申请
- [ ] 后端密钥走环境变量，未进公共仓库
- [ ] 前后端响应格式与鉴权头格式一致
- [ ] 端侧 AI 功能已真机验证

---

## 来自示例项目的补充（文档表格提取、文字自动填充、实况窗、Share Kit 分享服务）

> 以下内容补充自示例项目研读，与上文华为能力实战指南互补。
> 与 `harmonyos-arkweb-h5` 的职责边界：纯 Web/H5 交互 → `harmonyos-arkweb-h5`；ArkWeb 承载华为 Kit 网页登录（Account Kit H5 登录页）→ 本技能。

### Account Kit 一键登录（含匿名手机号预取，来自示例项目）

```typescript
// 来源：使用 Account Kit登录/entry/src/main/ets/pages/QuickLoginPage.ets

// 预取匿名手机号（onShown 时执行，超时兜底）
async onShown() {
  // 超时处理（5秒后跳转其他登录方式）
  const timer = setTimeout(() => this.jumpToOtherLoginPage(), 5000);

  // 创建授权请求
  const authRequest = new authentication.HuaweiIDProvider().createAuthorizationWithHuaweiIDRequest();
  authRequest.scopes = ['quickLoginAnonymousPhone'];
  authRequest.forceAuthorization = false;

  const controller = new authentication.AuthenticationController();
  const response = await controller.executeRequest(authRequest);
  const unionID = response.data?.unionID as string;
  this.quickLoginAnonymousPhone = response.data?.extraInfo?.quickLoginAnonymousPhone ?? '';

  clearTimeout(timer);
  if (!this.quickLoginAnonymousPhone) this.jumpToOtherLoginPage();
}

// 协议同意后继续登录（两步流程）
controller
  .setAgreementStatus(loginComponentManager.AgreementStatus.NOT_ACCEPTED)
  .onClickLoginWithHuaweiIDButton((error, response) => {
    if (error?.code === ErrorCode.ERROR_CODE_AGREEMENT_STATUS_NOT_ACCEPTED) {
      this.agreementDialog.open();  // 弹出协议弹窗
    } else if (!this.isSelected) {
      this.agreementDialog.open();
    } else {
      // 正式登录：response.authorizationCode 发后端
      const authCode = response.authorizationCode;
      // ... 发后端换 token
    }
  })

// 协议弹窗确认后
this.controller.setAgreementStatus(loginComponentManager.AgreementStatus.ACCEPTED);
this.controller.continueLogin((err) => { /* 继续登录 */ });
```

> **新增要点**（来自示例项目）：
> - `quickLoginAnonymousPhone` 预取应设超时兜底（示例用 5 秒）
> - `LoginWithHuaweiIDButtonController` 必须在字段初始化时创建（字段声明处），不可在 `aboutToAppear` 中创建
> - 协议接受后调用 `controller.continueLogin()` 而非再次点击按钮
> - `getCustomUserAgent()` 需先 `webview.once('webInited')` 才可调用

### 文档表格提取（DocumentScanner + DocType.SHEET）

```typescript
// 来源：基于文档扫描控件实现从图像中提取表格的功能/（示例项目）
import { DocumentScanner, DocumentScannerConfig, DocType } from '@kit.VisionKit';

// 已在上文"3.4 文档扫描 & 表格提取"中覆盖
// 补充：DocType.SHEET 专门用于表格图像提取
let config = new DocumentScannerConfig();
config.docType = DocType.SHEET;  // 表格提取模式
```

### 文字自动填充（拍照 OCR → 表单）

```typescript
// 来源：基于拍照识别能力实现文字自动填充/（示例项目）
// 完整流程：调用 cameraPicker 拍照 → PixelMap → textRecognition.recognizeText → 填充 TextInput

import { cameraPicker } from '@kit.CameraKit';
import { camera } from '@kit.CameraKit';
import { textRecognition } from '@kit.CoreVisionKit';

// 1. 调起相机拍照
const result = await cameraPicker.pick(
  context,
  [cameraPicker.PickerMediaType.PHOTO],
  { cameraPosition: camera.CameraPosition.CAMERA_POSITION_BACK }
);

// 2. 解码为 PixelMap
const file = fileIo.openSync(result.resultUri, fileIo.OpenMode.READ_ONLY);
const imageSource = image.createImageSource(file.fd);
const pixelMap = await imageSource.createPixelMap();

// 3. OCR 识别
await textRecognition.init();
const ocrResult = await textRecognition.recognizeText({ pixelMap });
textRecognition.release();
pixelMap.release();

// 4. 填充到 TextInput
this.formFieldValue = ocrResult.value;
```

### 实况窗（LiveViewKit）

```typescript
// 来源：实现多场景实况窗展示功能/（示例项目，Coverage_Area: huawei-capabilities + system-immersive）

import { liveView } from '@kit.LiveViewKit';  // 华为实况窗 Kit

// 启动实况窗
const params: liveView.LiveViewParams = {
  event: { eventId: '123', groupId: 'delivery' },
  primary: {
    title: { text: '外卖配送中' },
    body: { text: '距离 500m' }
  }
};
liveView.startLiveView(context, params);

// 更新实况窗内容
liveView.updateLiveView(context, {
  event: { eventId: '123', groupId: 'delivery' },
  primary: { title: { text: '即将到达' }, body: { text: '100m' } }
});

// 结束实况窗
liveView.stopLiveView(context, { event: { eventId: '123', groupId: 'delivery' } });
```

> **Coverage_Area**：实况窗同时属于 `huawei-capabilities`（LiveViewKit 华为专有能力）和 `system-immersive`（系统级 UI 覆盖层），加载本技能时一并处理。

### 来源（Sources）（补充）

- `使用 Account Kit登录/entry/src/main/ets/pages/QuickLoginPage.ets`（一键登录含匿名手机号预取）
- `基于文档扫描控件实现从图像中提取表格的功能/`（表格提取 DocType.SHEET）
- `基于拍照识别能力实现文字自动填充/`（OCR 表单填充）
- `实现多场景实况窗展示功能/`（LiveViewKit 实况窗）
- `分享服务/`（systemShare.share 系统分享）
- `卡证识别控件/`（CardRecognition API 版本分支）
- `文档扫描控件/`（DocumentScanner 基础用法）
- `通用文字识别/`（textRecognition OCR）
- `人脸比对/`（faceComparator 1:1 比对）
