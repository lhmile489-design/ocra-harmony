---
name: harmonyos-gestures-share
description: >-
  HarmonyOS（ArkTS/ArkUI）隔空传送（一抓一放）手势跨设备分享实战。覆盖 harmonyShare.on('gesturesShare')
  监听注册与注销、SharableTarget.share 文件传输（systemShare.SharedData + UTD 类型）与 App Linking
  链接分享（服务端 well-known 配置 + 接收方冷启动/热启动处理）、完整可运行代码模板与 6 类常见坑修复。
  触发：隔空传送、一抓一放、gesturesShare、SharableTarget、跨设备分享、跨端传输、华为分享、
  App Linking 分享、onNewWant、rawfile 转沙箱 URI、getUniformDataTypeByFilenameExtension。
---

# harmonyos-gestures-share

## 何时加载 / 何时不加载

### 加载场景
- 页面需要支持隔空传送（一抓一放）手势跨设备分享**文件**
- 页面需要支持隔空传送手势跨设备分享 **App Linking 链接**并直接拉起目标设备指定页面
- 需要接入华为分享服务进行跨端传输能力

### 不加载场景
- 仅使用系统分享弹窗（`systemShare.ShareController`），不需要隔空传送手势监听
- 非华为硬件设备（隔空传送依赖华为分享服务，非华为设备无该能力）
- 普通应用内页面跳转，不涉及跨设备传输

---

## 功能概述

通过 `harmonyShare.on('gesturesShare')` 注册隔空传送监听事件，在用户做出"抓取-放置"手势时回调 `SharableTarget`，再调用 `sharableTarget.share(shareData)` 将文件（`systemShare.SharedData` + UTD 类型）或 App Linking 链接跨设备传输到目标设备；结合 `canIUse` 能力检查确保在不支持设备上静默降级。

---

## 最低 SDK 要求 & 权限

| 项目 | 要求 |
|---|---|
| HarmonyOS 版本 | HarmonyOS 6.0.0 Beta5 及以上 |
| DevEco Studio | 6.0.0 Beta5 及以上 |
| HarmonyOS SDK | API 26 (HarmonyOS 6.0.0 Beta5 SDK) |
| 支持设备 | 华为手机、华为平板、PC/2in1 |

### 权限配置

隔空传送功能**不需要**在 `module.json5` 中声明额外权限（华为分享服务由系统管理，应用侧无需声明）。

### App Linking 配置（分享链接时必须）

若需要分享链接后拉起目标应用指定页面，必须在 `module.json5` 的 `abilities[].skills` 中配置：

```json5
{
  "module": {
    "abilities": [
      {
        "name": "EntryAbility",
        "exported": true,
        "skills": [
          {
            "entities": [
              "entity.system.home",
              "entity.system.browsable"
            ],
            "actions": [
              "ohos.want.action.home",
              "ohos.want.action.viewData"
            ],
            "uris": [
              {
                "scheme": "https",
                "host": "www.example.com",
                "path": ""
              }
            ],
            "domainVerify": true
          }
        ]
      }
    ]
  }
}
```

> 注意：`scheme` 必须为 `https`；`host` 必须替换为你在华为 App Linking 控制台配置的真实域名；`domainVerify` 必须为 `true`。

### 服务端配置（App Linking）

需要在域名根目录部署 `/.well-known/applinking.json` 文件，内容格式参考华为 App Linking 官方文档。

---

## 核心 Kit 与 Import

```typescript
// Share Kit 核心：隔空传送监听与数据封装
import { harmonyShare, systemShare } from '@kit.ShareKit';

// 文件统一类型描述符：根据文件扩展名获取 UTD 类型
import { uniformTypeDescriptor } from '@kit.ArkData';

// 文件 URI 工具：将沙箱路径转换为 URI
import { fileUri } from '@kit.CoreFileKit';

// 文件 IO：复制 rawfile 资源到沙箱、获取文件列表
import { fileIo } from '@kit.CoreFileKit';

// Ability 上下文：获取 filesDir、resourceManager
import { common } from '@kit.AbilityKit';

// 窗口：获取当前窗口 ID（注册监听时需要）
import { window } from '@kit.ArkUI';

// 错误类型
import { BusinessError } from '@kit.BasicServicesKit';

// 日志
import { hilog } from '@kit.PerformanceAnalysisKit';

// App Linking URL 解析（接收方解析入参 URI）
import { url } from '@kit.ArkTS';
```

---

## 关键类型定义

```typescript
// 分享类型枚举
export enum ShareType {
  FILE_SHARE,   // 分享文件（rawfile 转沙箱文件 URI）
  LINK_SHARE    // 分享 App Linking 链接
}

// 文件数据模型
export interface FileData {
  url: string;          // 文件沙箱 URI（初始化后被 fileUri.getUriFromPath 替换为真实 URI）
  name: string;         // 文件名称（展示用）
  description: string;  // 文件描述
  thumbnail: string;    // 缩略图沙箱 URI
  index: number;        // 数据索引
}

// harmonyShare.SharableTarget：系统回调提供，调用 .share() 发起传输
// systemShare.SharedData：封装一条或多条分享记录
// systemShare.SharedRecord：单条分享记录（含 utd/uri/thumbnailUri/title/description/content）
```

---

## 实现流程

### 第一步：注册隔空传送监听（页面 onShown 时调用）

```typescript
// 必须先通过 canIUse 检查系统能力，不支持的设备直接跳过，避免崩溃
if (canIUse('SystemCapability.Collaboration.HarmonyShare')) {
  // 必须使用当前窗口的 windowId 注册，否则无法正确接收事件
  window.getLastWindow(this.context).then((data) => {
    try {
      let mainWindowID: number = data.getWindowProperties().id;
      // 第二个参数传入 windowId，第三个参数为触发隔空传送手势后的回调
      harmonyShare.on('gesturesShare', { windowId: mainWindowID }, (target: harmonyShare.SharableTarget) => {
        // target 是系统提供的分享目标对象，调用 target.share() 完成传输
        this.handleShareCallback(target);
      });
    } catch (err) {
      let error = err as BusinessError;
      hilog.error(0x0000, 'YourTag', `注册隔空传送失败 ${error.code} ${error.message}`);
    }
  }).catch((error: BusinessError) => {
    hilog.error(0x0000, 'YourTag', `getLastWindow 失败 ${error.code} ${error.message}`);
  });
}
```

### 第二步：取消监听（页面 onHidden 时调用）

```typescript
// 页面离开时必须取消监听，否则会导致内存泄漏或事件重复触发
if (canIUse('SystemCapability.Collaboration.HarmonyShare')) {
  window.getLastWindow(this.context).then((data) => {
    try {
      let mainWindowID: number = data.getWindowProperties().id;
      harmonyShare.off('gesturesShare', { windowId: mainWindowID });
    } catch (error) {
      let err = error as BusinessError;
      hilog.error(0x0000, 'YourTag', `取消隔空传送监听失败 ${err.code} ${err.message}`);
    }
  });
}
```

### 第三步：构建文件分享数据

```typescript
// 文件必须先从 rawfile 复制到沙箱目录，再转换为 URI，才能被系统分享框架识别
private buildFileShareData(fileDataList: FileData[]): systemShare.SharedData {
  // 第一条记录通过构造函数传入
  let shareData: systemShare.SharedData = new systemShare.SharedData(
    this.buildShareRecord(fileDataList[0])
  );
  // 后续记录通过 addRecord 追加
  for (let i = 1; i < fileDataList.length; i++) {
    shareData.addRecord(this.buildShareRecord(fileDataList[i]));
  }
  return shareData;
}

private buildShareRecord(data: FileData): systemShare.SharedRecord {
  // 根据文件扩展名获取 UTD 统一类型描述符
  let suffix = '.' + data.url.split('.').pop();
  let utd = uniformTypeDescriptor.getUniformDataTypeByFilenameExtension(suffix);
  return {
    utd: utd,           // 统一类型描述符（必填）
    uri: data.url,      // 文件沙箱 URI（必填，不能是 rawfile 路径）
    thumbnailUri: data.thumbnail,   // 缩略图 URI（可选，展示用）
    title: data.name,               // 标题（可选）
    description: data.description   // 描述（可选）
  };
}
```

### 第四步：构建链接分享数据

```typescript
// 链接分享使用 UniformDataType.HYPERLINK 类型，content 字段填入 App Linking 链接
private buildLinkShareData(linkUrl: string, coverUri: string, title: string, description: string): systemShare.SharedData {
  let shareData: systemShare.SharedData = new systemShare.SharedData({
    utd: uniformTypeDescriptor.UniformDataType.HYPERLINK,  // 链接类型固定值
    content: linkUrl,           // 真实的 App Linking 链接地址（必须替换为可用地址）
    thumbnailUri: coverUri,     // 封面图片 URI（可选）
    title: title,
    description: description
  });
  return shareData;
}
```

### 第五步：在回调中调用 share() 完成传输

```typescript
// 隔空传送手势触发后，系统回调此方法
private handleShareCallback(target: harmonyShare.SharableTarget): void {
  // 根据分享类型选择数据
  let shareData: systemShare.SharedData;
  if (this.shareType === ShareType.FILE_SHARE) {
    if (!this.selectedFiles || this.selectedFiles.length === 0) {
      return; // 未选择文件，不触发分享
    }
    shareData = this.buildFileShareData(this.selectedFiles);
  } else {
    shareData = this.buildLinkShareData(
      'https://www.example.com?param=value',
      this.coverUri,
      this.title,
      this.description
    );
  }
  // 调用 target.share() 发起跨设备传输
  target.share(shareData);
}
```

### 第六步：接收方处理 App Linking（EntryAbility）

```typescript
// onCreate：冷启动时解析 want 中的 App Linking 参数
onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
  let videoIndex = this.parseWantUri(want);
  if (videoIndex !== '') {
    // 存入 AppStorage 供页面读取
    AppStorage.setOrCreate('shareVideoIndex', Number.parseInt(videoIndex));
    AppStorage.setOrCreate('isShareLink', true);
  }
}

// onNewWant：应用已在前台或后台时，通过 App Linking 再次拉起
onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
  let videoIndex = this.parseWantUri(want);
  if (videoIndex !== '') {
    AppStorage.setOrCreate('shareVideoIndex', Number.parseInt(videoIndex));
    AppStorage.setOrCreate('isShareLink', true);
  }
}

private parseWantUri(want: Want): string {
  try {
    let uri = want?.uri;
    if (uri) {
      // 使用 url.URL.parseURL 解析 App Linking 的 query 参数
      let urlObject = url.URL.parseURL(want?.uri);
      return urlObject.params.get('videoIndex') as string ?? '';
    }
  } catch (err) {
    let error = err as BusinessError;
    hilog.error(0x0000, 'YourTag', `解析 App Linking 参数失败 ${error.code} ${error.message}`);
  }
  return '';
}
```

### 第七步：文件初始化（rawfile 转沙箱 URI）

分享的文件 URI 必须是沙箱路径的真实 URI，不能直接使用 rawfile 路径：

```typescript
// 页面 aboutToAppear 时调用，将 rawfile 中的文件复制到沙箱目录并更新 URI
private initFiles(context: common.UIAbilityContext, dataList: FileData[]): void {
  let filesDir = context.filesDir;
  // 清理旧文件
  try {
    let fileList = fileIo.listFileSync(filesDir);
    for (let fileName of fileList) {
      fileIo.unlinkSync(filesDir + '/' + fileName);
    }
  } catch (err) {
    hilog.error(0x0000, 'YourTag', `清理旧文件失败 ${(err as BusinessError).message}`);
  }
  // 将 rawfile 写入沙箱，更新 url 为真实 URI
  for (const item of dataList) {
    let file: fileIo.File | undefined;
    try {
      let sandboxPath = filesDir + '/' + item.url;
      file = fileIo.openSync(sandboxPath, fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE);
      fileIo.writeSync(file.fd,
        (context.resourceManager.getRawFileContentSync(item.url) as Uint8Array).buffer);
      // 关键：更新 url 为沙箱 URI，后续分享使用此 URI
      item.url = fileUri.getUriFromPath(sandboxPath);
    } catch (err) {
      hilog.error(0x0000, 'YourTag', `文件写入失败 ${(err as BusinessError).message}`);
    } finally {
      if (file) {
        fileIo.close(file).catch((error: BusinessError) => {
          hilog.error(0x0000, 'YourTag', `关闭文件失败 ${error.message}`);
        });
      }
    }
  }
}
```

---

## 完整可运行代码模板

以下是一个将隔空传送能力封装为独立 Manager 的完整模板，可直接在项目中使用。

### GesturesShareManager.ets（核心封装）

```typescript
import { harmonyShare, systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor } from '@kit.ArkData';
import { fileUri } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';

// 分享类型
export enum GesturesShareType {
  FILE,   // 分享文件
  LINK    // 分享 App Linking 链接
}

// 文件信息（调用方按此结构提供数据）
export interface ShareFileItem {
  uri: string;           // 文件沙箱 URI（必须是 fileUri.getUriFromPath 的结果）
  thumbnailUri: string;  // 缩略图沙箱 URI
  name: string;          // 文件名
  description: string;   // 描述
}

// 链接分享信息
export interface ShareLinkItem {
  url: string;           // App Linking 完整链接
  thumbnailUri: string;  // 封面图 URI
  title: string;
  description: string;
}

const TAG = 'GesturesShareManager';

export class GesturesShareManager {
  private context: common.UIAbilityContext;
  private shareType: GesturesShareType = GesturesShareType.FILE;
  private fileItems: ShareFileItem[] = [];
  private linkItem: ShareLinkItem | undefined = undefined;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  /** 设置当前分享类型 */
  setShareType(type: GesturesShareType): void {
    this.shareType = type;
  }

  /** 设置要分享的文件列表（FILE 模式） */
  setFileItems(items: ShareFileItem[]): void {
    this.fileItems = items;
  }

  /** 设置要分享的链接（LINK 模式） */
  setLinkItem(item: ShareLinkItem): void {
    this.linkItem = item;
  }

  /**
   * 注册隔空传送监听。
   * 调用时机：页面 onShown 回调中（NavDestination.onShown）。
   */
  startListening(): void {
    if (!canIUse('SystemCapability.Collaboration.HarmonyShare')) {
      hilog.info(0x0000, TAG, '当前设备不支持隔空传送，跳过注册');
      return;
    }
    window.getLastWindow(this.context).then((win) => {
      try {
        let windowId: number = win.getWindowProperties().id;
        harmonyShare.on('gesturesShare', { windowId: windowId }, (target: harmonyShare.SharableTarget) => {
          this.onGesturesShare(target);
        });
        hilog.info(0x0000, TAG, '隔空传送监听注册成功，windowId=' + windowId);
      } catch (err) {
        let error = err as BusinessError;
        hilog.error(0x0000, TAG, `注册失败 ${error.code} ${error.message}`);
      }
    }).catch((error: BusinessError) => {
      hilog.error(0x0000, TAG, `获取窗口失败 ${error.code} ${error.message}`);
    });
  }

  /**
   * 取消隔空传送监听。
   * 调用时机：页面 onHidden 回调中（NavDestination.onHidden）。
   */
  stopListening(): void {
    if (!canIUse('SystemCapability.Collaboration.HarmonyShare')) {
      return;
    }
    window.getLastWindow(this.context).then((win) => {
      try {
        let windowId: number = win.getWindowProperties().id;
        harmonyShare.off('gesturesShare', { windowId: windowId });
        hilog.info(0x0000, TAG, '隔空传送监听已取消');
      } catch (error) {
        let err = error as BusinessError;
        hilog.error(0x0000, TAG, `取消监听失败 ${err.code} ${err.message}`);
      }
    });
  }

  /** 隔空传送手势触发回调（内部方法） */
  private onGesturesShare(target: harmonyShare.SharableTarget): void {
    let shareData: systemShare.SharedData;
    if (this.shareType === GesturesShareType.FILE) {
      if (this.fileItems.length === 0) {
        hilog.warn(0x0000, TAG, '未设置分享文件，忽略此次手势');
        return;
      }
      shareData = this.buildFileShareData();
    } else {
      if (!this.linkItem) {
        hilog.warn(0x0000, TAG, '未设置分享链接，忽略此次手势');
        return;
      }
      shareData = this.buildLinkShareData();
    }
    target.share(shareData);
  }

  /** 构建文件分享数据 */
  private buildFileShareData(): systemShare.SharedData {
    let firstRecord = this.buildRecord(this.fileItems[0]);
    let shareData: systemShare.SharedData = new systemShare.SharedData(firstRecord);
    for (let i = 1; i < this.fileItems.length; i++) {
      shareData.addRecord(this.buildRecord(this.fileItems[i]));
    }
    return shareData;
  }

  /** 构建单条文件记录 */
  private buildRecord(item: ShareFileItem): systemShare.SharedRecord {
    // 根据扩展名获取 UTD 类型，确保对端能正确识别文件格式
    let suffix = '.' + item.uri.split('.').pop();
    let utd = uniformTypeDescriptor.getUniformDataTypeByFilenameExtension(suffix);
    return {
      utd: utd,
      uri: item.uri,
      thumbnailUri: item.thumbnailUri,
      title: item.name,
      description: item.description
    };
  }

  /** 构建链接分享数据 */
  private buildLinkShareData(): systemShare.SharedData {
    let item = this.linkItem!;
    return new systemShare.SharedData({
      utd: uniformTypeDescriptor.UniformDataType.HYPERLINK,
      content: item.url,
      thumbnailUri: item.thumbnailUri,
      title: item.title,
      description: item.description
    });
  }
}
```

### 页面组件使用示例（NavDestination 结构）

```typescript
import { common } from '@kit.AbilityKit';
import { GesturesShareManager, GesturesShareType, ShareFileItem } from './GesturesShareManager';

@Component
export struct MySharePageComponent {
  private context: common.UIAbilityContext =
    this.getUIContext().getHostContext() as common.UIAbilityContext;
  private shareManager: GesturesShareManager = new GesturesShareManager(this.context);

  // 用户勾选的文件（调用方维护）
  @State selectedItems: ShareFileItem[] = [];

  build() {
    NavDestination() {
      Column() {
        // 你的文件列表 UI
        // 勾选时更新 selectedItems，并同步给 shareManager
        Button('模拟文件选择')
          .onClick(() => {
            this.selectedItems = [
              {
                uri: 'file://你的沙箱文件URI',
                thumbnailUri: 'file://你的缩略图URI',
                name: '示例文件.png',
                description: '这是一个示例文件'
              }
            ];
            this.shareManager.setFileItems(this.selectedItems);
          })
      }
    }
    .onShown(() => {
      // 页面显示时注册监听
      this.shareManager.setShareType(GesturesShareType.FILE);
      this.shareManager.startListening();
    })
    .onHidden(() => {
      // 页面隐藏时取消监听，防止内存泄漏
      this.shareManager.stopListening();
    })
  }
}
```

---

## 常见坑与修复

### 坑 1：`harmonyShare.on` 不生效或报错

**现象**：注册监听后隔空传送手势无响应，或 `harmonyShare.on` 抛出异常。

**根因**：未通过 `canIUse('SystemCapability.Collaboration.HarmonyShare')` 检查就直接调用，或未传入正确的 `windowId`。

**修复**：
```typescript
// 必须先检查能力，再获取窗口 ID，最后注册
if (canIUse('SystemCapability.Collaboration.HarmonyShare')) {
  window.getLastWindow(context).then((win) => {
    let id = win.getWindowProperties().id;
    harmonyShare.on('gesturesShare', { windowId: id }, callback);
  });
}
```

### 坑 2：文件分享失败，对端收到空文件或报错

**现象**：接收方拿到文件但无法打开，或 `uri` 字段无效。

**根因**：直接使用 rawfile 路径（如 `video_cover_0.png`）而非沙箱 URI。`systemShare.SharedRecord` 的 `uri` 字段必须是通过 `fileUri.getUriFromPath()` 转换后的真实 URI。

**修复**：
```typescript
// 先将 rawfile 写入沙箱
let sandboxPath = context.filesDir + '/' + fileName;
let file = fileIo.openSync(sandboxPath, fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE);
fileIo.writeSync(file.fd, rawfileContent.buffer);
// 再转换为 URI
let uri = fileUri.getUriFromPath(sandboxPath);  // 这才是合法的分享 URI
```

### 坑 3：App Linking 链接无法拉起目标应用

**现象**：设备 B 收到链接后无响应，或提示"无法打开链接"。

**根因**：
1. `module.json5` 中未配置 `skills` 或 `domainVerify: true`
2. 域名未在华为 App Linking 控制台完成验证（需部署 `/.well-known/applinking.json`）
3. 应用未完成手动签名（需使用华为开发者账号的 AGC 证书）

**修复**：严格按照华为官方文档完成 App Linking 配置、域名验证和应用签名，缺一不可。

### 坑 4：`onNewWant` 未处理导致应用已在前台时无法响应链接

**现象**：首次通过 App Linking 拉起正常，但应用已在后台/前台时再次点击链接无响应。

**根因**：App Linking 触发的是 `onNewWant`，而不是 `onCreate`，必须在 EntryAbility 的 `onNewWant` 中同样处理参数。

**修复**：
```typescript
// EntryAbility 中必须同时实现
onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
  this.handleWant(want);
}

onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
  this.handleWant(want);  // 应用已运行时通过此生命周期接收
}
```

### 坑 5：监听未取消导致多次触发

**现象**：回到首页后再重新进入分享页，每次隔空传送会触发多次回调。

**根因**：页面 `onHidden` 时未调用 `harmonyShare.off` 取消监听，导致监听事件累积。

**修复**：NavDestination 的 `onHidden` 中**必须调用** `harmonyShare.off`，与 `onShown` 中的 `harmonyShare.on` 严格成对出现。

### 坑 6：`getUniformDataTypeByFilenameExtension` 返回通用类型

**现象**：接收方无法识别文件类型，显示为未知文件。

**根因**：传入的后缀格式不对，必须以 `.` 开头（如 `.mp4`），而不是裸扩展名（如 `mp4`）。

**修复**：
```typescript
// 正确写法：带点号
let suffix = '.' + filePath.split('.').pop();
let utd = uniformTypeDescriptor.getUniformDataTypeByFilenameExtension(suffix);
```

---

## 接入指南（通用）

### 适用场景

凡是"把处理结果送到另一台设备"的页面都可以接入隔空传送，按内容形态分两种模式：

| 页面类型 | 接入方式 | 说明 |
|---|---|---|
| 图片 / 视频 / 文档处理结果页 | FILE 模式 | 将结果文件写入沙箱后，通过隔空传送发送到其他设备 |
| 素材库 / 收藏列表 | FILE 模式 | 多选素材后通过隔空传送批量发送文件 |
| OCR / 扫描识别结果页 | FILE 模式 | 将识别结果文件发送到其他设备 |
| 功能页链接分享 | LINK 模式 | 把功能页封装成 App Linking 链接，发送到其他设备后直接打开对应页面 |

### 接入步骤

**步骤 1：确认版本与能力**

隔空传送最低要求 HarmonyOS 6.0.0 Beta5。即使目标 SDK 满足要求，功能仍依赖华为分享服务，必须用 `canIUse` 做运行时检查，不支持时静默降级。

**步骤 2：把 GesturesShareManager 放进工程**

将上文模板中的 `GesturesShareManager.ets` 放到项目的公共目录（如 `entry/src/main/ets/core/`），与你们现有的系统分享工具类并列。

**步骤 3：在目标页面注入 Manager**

```typescript
import { GesturesShareManager, GesturesShareType, ShareFileItem } from '../../core/GesturesShareManager';
import { fileUri } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';

@Component
struct ResultPage {
  private context: common.UIAbilityContext =
    this.getUIContext().getHostContext() as common.UIAbilityContext;
  private gesturesShareManager: GesturesShareManager = new GesturesShareManager(this.context);

  // 处理完成后，把结果文件路径转为 ShareFileItem
  private buildShareItems(resultFilePaths: string[]): ShareFileItem[] {
    return resultFilePaths.map((filePath: string) => ({
      uri: fileUri.getUriFromPath(filePath),          // 必须是沙箱绝对路径
      thumbnailUri: fileUri.getUriFromPath(filePath), // 缩略图可复用同一文件
      name: filePath.split('/').pop() ?? '结果文件',
      description: '处理结果'
    } as ShareFileItem));
  }

  build() {
    NavDestination() {
      Column() {
        // 结果内容展示...
      }
    }
    .onShown(() => {
      // 更新待分享内容并启动监听
      let items = this.buildShareItems(['结果文件的沙箱路径']);
      this.gesturesShareManager.setShareType(GesturesShareType.FILE);
      this.gesturesShareManager.setFileItems(items);
      this.gesturesShareManager.startListening();
    })
    .onHidden(() => {
      this.gesturesShareManager.stopListening();
    })
  }
}
```

**步骤 4：App Linking 配置（仅链接分享模式需要）**

若要接入链接分享，需在服务器部署 `/.well-known/applinking.json`，并在 `module.json5` 的 `skills` 中配置与应用域名一致的 `host`。

### 注意事项

- 隔空传送**不影响现有系统分享弹窗**，两者并存互不干扰。
- 文件分享的 URI 必须是沙箱路径，不能是 rawfile 路径或网络 URL。
- 临时结果文件建议在处理完成时就写入 `context.filesDir`，同时更新 `ShareFileItem`。
- 用户做隔空传送手势时若还没准备好内容（`fileItems.length === 0`），`GesturesShareManager` 会静默忽略，不会报错。
- 隔空传送开关需要用户在系统设置中手动开启，应用无法代替用户开启。
