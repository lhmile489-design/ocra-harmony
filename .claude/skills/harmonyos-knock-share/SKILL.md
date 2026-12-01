---
name: harmonyos-knock-share
description: >-
  HarmonyOS（ArkTS/ArkUI）"碰一碰"近场文件分享实战。覆盖 harmonyShare.on('knockShare') 手机/平板路径与
  2in1 带 windowId 路径、dataReceive 接收保存沙箱、基于 getRectangleById 的精准坐标命中检测（判断碰到哪个
  列表项）、AVImageGenerator 视频缩略图生成、完整可运行代码模板、10 类常见坑与 SDK API 26 实测结论。
  触发：碰一碰、knockShare、dataReceive、近场分享、手机碰电脑、2in1 接收文件、坐标命中、
  getRectangleById、AVImageGenerator、视频缩略图、harmonyShare、SharedData。
---

# harmonyos-knock-share

## 何时加载 / 何时不加载

**加载场景：**
- 需要实现"碰一碰"文件分享功能（手机碰手机、手机碰平板、手机碰电脑/2in1）
- 需要在 2in1（电脑设备）上接收来自手机的文件并保存到应用沙箱
- 需要精准碰一碰坐标命中检测（确定碰到哪个文件列表项）
- 涉及 `harmonyShare.on('knockShare')` 或 `harmonyShare.on('dataReceive')` 的任何需求

**不加载场景：**
- 普通文件选择器（FilePicker）或 Share Kit 的面板分享（systemShare.ShowSharePanel）
- 局域网传输、蓝牙传输等非碰一碰方案
- 不涉及跨设备近场分享的功能

---

## 功能概述

基于 Share Kit 的 `harmonyShare` 模块，通过注册 `knockShare` 事件监听，在用户碰一碰时将应用内已选文件（`systemShare.SharedData`）传输到对端设备；2in1 电脑设备额外支持 `dataReceive` 监听，可将接收到的文件保存至应用沙箱，并通过组件坐标命中检测实现精准插入。

---

## 最低 SDK 要求 & 权限

| 项目 | 要求 |
|---|---|
| HarmonyOS 系统 | HarmonyOS 6.0.2 Release 及以上 |
| HarmonyOS SDK | API 26（SDK 26.0.0 Beta1 及以上） |
| DevEco Studio | 26.0.0 Beta1 及以上 |
| 精准碰一碰坐标 | API 26（需 `deviceInfo.apiAvailable('26.0.0')` 判断） |
| 支持设备 | phone、tablet、2in1（折叠屏同手机处理） |

**module.json5 权限配置：**

```json5
{
  "module": {
    "deviceTypes": ["phone", "tablet", "2in1"],
    "requestPermissions": [
      {
        "name": "ohos.permission.SET_WINDOW_TRANSPARENT"
      }
    ]
  }
}
```

> `ohos.permission.SET_WINDOW_TRANSPARENT` 为系统能力权限，碰一碰沉浸式体验所需，不需要用户授权弹窗，直接在 module.json5 声明即可。碰一碰核心功能本身**不涉及额外权限**。

---

## 核心 Kit 与 Import

```typescript
// Share Kit — 碰一碰核心
import { harmonyShare, systemShare } from '@kit.ShareKit';

// CoreFileKit — 文件 URI 转换
import { fileUri, fileIo } from '@kit.CoreFileKit';

// BasicServicesKit — 设备类型判断、错误类型
import { BusinessError, deviceInfo } from '@kit.BasicServicesKit';

// ArkData — UTD（统一数据类型）
import { uniformTypeDescriptor } from '@kit.ArkData';

// AbilityKit — UIAbilityContext
import { common } from '@kit.AbilityKit';

// ArkUI — 窗口获取（2in1 需要传 windowId）
import { window } from '@kit.ArkUI';

// MediaKit — 视频缩略图生成
import { media } from '@kit.MediaKit';

// ImageKit — 图片编码
import { image } from '@kit.ImageKit';
```

---

## 关键类型定义

```typescript
// 待分享文件的数据结构
export interface FileData {
  url: string;         // 文件 URI（file:// 协议，通过 fileUri.getUriFromPath 转换）
  name: string;        // 文件名（显示用）
  description: string; // 文件描述
  thumbnail: string;   // 缩略图 URI（图片或视频封面）
  index: number;       // 列表索引
}

// 组件屏幕坐标矩形（用于精准碰一碰命中检测）
export interface ComponentOffset {
  x: number; // 距屏幕左边缘的像素距离
  y: number; // 距屏幕顶边缘的像素距离
}

export interface ComponentSize {
  width: number;
  height: number;
}

export interface ComponentWindowRect {
  screenOffset: ComponentOffset;
  size: ComponentSize;
}

// 命中类型：发送 or 接收
export enum HitTypes {
  TYPE_SEND = 'send',
  TYPE_RECEIVE = 'receive'
}

// 接收时命中位置：插入当前项 or 插入到当前项之后
export enum HitReceivePlace {
  RECEIVE_THIS = 'this',
  RECEIVE_NEXT = 'next'
}

// KnockController 依赖的两个回调类型
export type KnockUIContextProvider = () => UIContext | undefined;
export type KnockComponentIdsProvider = () => string[];
```

---

## 实现流程

### 总体架构

```
页面组件 (Index.ets)
    ├── aboutToAppear: 初始化 KnockController，按设备类型注册监听
    ├── aboutToDisappear: 注销监听（防止内存泄漏）
    └── build: 文件列表，每个列表项设置唯一 .id()（格式：前缀 + 索引）

KnockController（单例）
    ├── immersiveListening()        手机/平板路径：注册全局 knockShare 监听
    ├── immersiveListeningPC()      2in1 路径：注册带 windowId 的 knockShare 监听
    ├── dataReceiveListeningPC()    2in1 路径：注册 dataReceive 监听（应用内接收）
    └── immersiveCallback()         回调入口，区分两条路径
            ├── immersiveCallbackDefault()       手机/平板：直接分享已勾选文件
            └── immersiveCallbackPcFileList()    2in1：优先已勾选，否则坐标命中检测
```

### 步骤一：文件列表项打 ID（精准命中前提）

每个文件列表项的容器组件必须通过 `.id()` 打上唯一标识，格式为 `前缀 + 索引`：

```typescript
// Index.ets，ForEach 内部
ListItem() {
  Stack() {
    Column() {
      Image(item.thumbnail)
        .width('100%')
        .aspectRatio(1)
    }
    // 关键：给文件项容器打 ID，前缀需全局唯一
    .id(`${FILE_ITEM_ID_PREFIX}${index}`)

    // 勾选框（控制 fileShare 数组）
    Column() {
      Checkbox({ name: index + '', group: 'checkboxGroup' })
        .onChange((value: boolean) => {
          if (value) {
            this.fileShare.push(index);
          } else {
            this.fileShare.splice(this.fileShare.indexOf(index), 1);
          }
        })
    }
    .layoutWeight(1)
  }
  .alignContent(Alignment.BottomEnd)
}
```

### 步骤二：页面初始化注册监听

```typescript
// Index.ets
private knockController: KnockController | undefined = undefined;
private context: common.UIAbilityContext =
  this.getUIContext().getHostContext() as common.UIAbilityContext;

aboutToAppear(): void {
  this.knockController = KnockController.getInstance(this.context);

  if (deviceInfo.deviceType === deviceInfo.DeviceTypes.TYPE_2IN1) {
    // 2in1（电脑）路径：需要传 UIContext 和组件 ID 列表给控制器
    this.knockController.setUIContextProvider(() => this.getUIContext());
    this.knockController.setFileItemIdProvider(() =>
      KnockRectUtil.buildFileItemIds(this.dataList.length, FILE_ITEM_ID_PREFIX));
    // 注册发送监听（带 windowId）
    this.knockController.immersiveListeningPC();
    // 注册接收监听（应用内保存文件）
    this.knockController.dataReceiveListeningPC();
  } else {
    // 手机/平板路径：全局监听，无需 windowId
    this.knockController.immersiveListening();
  }
}

aboutToDisappear(): void {
  if (deviceInfo.deviceType === '2in1') {
    this.knockController?.immersiveDisableListeningPC();
    this.knockController?.dataReceiveDisableListeningPC();
  } else {
    this.knockController?.immersiveDisableListening();
  }
}
```

### 步骤三：手机/平板路径——注册全局 knockShare 监听

```typescript
// KnockController.ets
public immersiveListening() {
  // 先判断能力是否可用，避免在不支持的设备上调用报错
  if (canIUse('SystemCapability.Collaboration.HarmonyShare')) {
    harmonyShare.on('knockShare', (target: harmonyShare.SharableTarget) => {
      this.immersiveCallback(target);
    });
  }
}

public immersiveDisableListening() {
  if (canIUse('SystemCapability.Collaboration.HarmonyShare')) {
    harmonyShare.off('knockShare');
  }
}
```

### 步骤四：2in1 路径——注册带 windowId 的 knockShare 监听

```typescript
// KnockController.ets
public immersiveListeningPC() {
  if (canIUse('SystemCapability.Collaboration.HarmonyShare')) {
    // 2in1 必须传 windowId，否则多窗口场景会冲突
    window.getLastWindow(this.context).then((data) => {
      let mainWindowID: number = data.getWindowProperties().id;
      harmonyShare.on('knockShare', { windowId: mainWindowID },
        (target: harmonyShare.SharableTarget) => {
          this.immersiveCallback(target);
        });
    }).catch((error: BusinessError) => {
      Logger.error(TAG, `getLastWindow failed ${JSON.stringify(error)}`);
    });
  }
}

public immersiveDisableListeningPC() {
  if (canIUse('SystemCapability.Collaboration.HarmonyShare')) {
    window.getLastWindow(this.context).then((data) => {
      let mainWindowID: number = data.getWindowProperties().id;
      harmonyShare.off('knockShare', { windowId: mainWindowID });
    }).catch((error: BusinessError) => {
      Logger.error(TAG, `getLastWindow failed ${JSON.stringify(error)}`);
    });
  }
}
```

### 步骤五：回调入口——区分设备类型

```typescript
// KnockController.ets
public immersiveCallback(target: harmonyShare.SharableTarget) {
  // API 26 及以上的 2in1 走精准命中路径
  if (deviceInfo.deviceType === '2in1' && deviceInfo.apiAvailable('26.0.0')) {
    this.immersiveCallbackPcFileList(target);
    return;
  }
  // 手机/平板走默认路径
  this.immersiveCallbackDefault(target);
}

// 手机/平板：直接分享 AppStorage 中已勾选的文件索引
private immersiveCallbackDefault(target: harmonyShare.SharableTarget) {
  let fileShare = AppStorage.get(AppConstants.FILE_SHARE) as number[];
  let videoDataList = AppStorage.get(AppConstants.VIDEO_DATA_LIST) as FileData[];
  if (!fileShare || fileShare.length === 0) {
    return; // 无勾选文件则不响应碰一碰
  }
  this.shareFiles(target, videoDataList, fileShare);
}

// 2in1：优先已勾选，否则用碰撞坐标命中检测确定分享哪个文件
private immersiveCallbackPcFileList(target: harmonyShare.SharableTarget) {
  let fileShare = AppStorage.get(AppConstants.FILE_SHARE) as number[];
  let videoDataList = AppStorage.get(AppConstants.VIDEO_DATA_LIST) as FileData[];
  let indicesToShare: number[] = [];
  let hitIndex: number = -1;

  if (fileShare && fileShare.length > 0) {
    // 有勾选文件，直接使用
    indicesToShare = [...fileShare];
  } else {
    // 无勾选，尝试坐标命中检测
    if (deviceInfo.apiAvailable('26.0.0')) {
      let info = target.getInfo().coordinate;
      if (!info) {
        return;
      }
      const knockX = info.screenX;
      const knockY = info.screenY;
      hitIndex = this.hitTestFileItems(knockX, knockY, videoDataList.length, HitTypes.TYPE_SEND);
    }
    if (hitIndex >= 0) {
      indicesToShare = [hitIndex];
    }
  }

  if (indicesToShare.length === 0) {
    return;
  }
  this.shareFiles(target, videoDataList, indicesToShare);
}
```

### 步骤六：构造 SharedData 并调用 target.share()

```typescript
// KnockController.ets
private shareFiles(
  target: harmonyShare.SharableTarget,
  videoDataList: FileData[],
  indices: number[]
) {
  // 用第一个文件初始化 SharedData（必须至少有一条记录）
  let shareData: systemShare.SharedData =
    new systemShare.SharedData(this.getShareRecord(videoDataList[indices[0]]));

  // 追加后续文件记录
  for (let i = 1; i < indices.length; i++) {
    try {
      shareData.addRecord(this.getShareRecord(videoDataList[indices[i]]));
    } catch (e) {
      Logger.error(TAG, `addRecord failed ${JSON.stringify(e)}`);
    }
  }

  // 触发碰一碰传输
  target.share(shareData);
}

// 将 FileData 转换为 SharedRecord
getShareRecord(data: FileData): systemShare.SharedRecord {
  // 通过文件扩展名获取 UTD（统一数据类型）
  let suffix = '.' + data.url.split('.').pop();
  let utd = uniformTypeDescriptor.getUniformDataTypeByFilenameExtension(suffix);
  return {
    utd: utd,
    uri: data.url,           // file:// 协议的 URI
    thumbnailUri: data.thumbnail,
    title: data.name,
    description: data.description
  };
}
```

---

## 精准碰一碰坐标命中检测

仅 2in1 设备 + API 26 及以上时生效。通过 `componentUtils.getRectangleById` 获取每个列表项的屏幕坐标矩形，与碰一碰坐标对比，确定命中哪个文件项。

```typescript
// KnockRectUtil.ets — 完整代码

import { ComponentWindowRect, HitReceivePlace, HitTypes } from '../model/ComponentRect';

export class KnockRectUtil {

  /**
   * 遍历所有组件 ID，找到碰一碰坐标命中的那个，返回其索引。
   * 未命中任何组件则返回 -1。
   */
  static hitTestComponentIds(
    uiContext: UIContext,
    x: number,
    y: number,
    componentIds: string[],
    hitType: HitTypes
  ): number {
    if (!componentIds?.length) {
      return -1;
    }
    for (let i = 0; i < componentIds.length; i++) {
      const rect = KnockRectUtil.getRectangleById(uiContext, componentIds[i]);
      if (!rect) {
        continue;
      }
      const hitResult = KnockRectUtil.checkHitForComponent(x, y, rect, hitType, i);
      if (hitResult !== null) {
        return hitResult;
      }
    }
    return -1;
  }

  /**
   * 判断坐标是否命中某个组件矩形，并根据命中类型返回结果。
   * 返回 null 表示未命中。
   */
  private static checkHitForComponent(
    x: number,
    y: number,
    rect: ComponentWindowRect,
    hitType: HitTypes,
    index: number
  ): number | null {
    if (!KnockRectUtil.isPointInWindowRect(x, y, rect)) {
      return null;
    }
    if (hitType === HitTypes.TYPE_SEND) {
      // 发送：直接返回命中项的索引
      return index;
    } else {
      // 接收：判断碰到的是组件左半部分（插在当前位置）还是右半部分（插在下一位置）
      const receiveResult = KnockRectUtil.isPointInWindowRectReceive(x, y, rect);
      return receiveResult === HitReceivePlace.RECEIVE_THIS ? index : index + 1;
    }
  }

  /**
   * 判断接收时命中位置：碰到组件左半区插在当前项，右半区插在当前项之后。
   */
  static isPointInWindowRectReceive(
    x: number,
    y: number,
    rect: ComponentWindowRect
  ): HitReceivePlace {
    let left: number = rect.screenOffset.x;
    let top: number = rect.screenOffset.y;
    let bottom: number = top + rect.size.height;
    let right: number = left + rect.size.width / 2; // 只取左半宽度

    if (x >= left && x <= right && y >= top && y <= bottom) {
      return HitReceivePlace.RECEIVE_THIS;
    } else {
      return HitReceivePlace.RECEIVE_NEXT;
    }
  }

  /**
   * 通过组件 ID 查询其屏幕坐标矩形。
   * 内部调用 uiContext.getComponentUtils().getRectangleById(componentId)。
   */
  static getRectangleById(
    uiContext: UIContext,
    componentId: string
  ): ComponentWindowRect | undefined {
    try {
      let componentInfo = uiContext.getComponentUtils().getRectangleById(componentId);
      let rect: ComponentWindowRect = {
        screenOffset: {
          x: componentInfo.screenOffset.x,
          y: componentInfo.screenOffset.y
        },
        size: {
          width: componentInfo.size.width,
          height: componentInfo.size.height
        }
      };
      return rect;
    } catch (err) {
      // 组件 ID 不存在或组件未挂载时会抛异常，捕获后返回 undefined
      return undefined;
    }
  }

  /**
   * 判断坐标是否在矩形内（全区域检测，用于发送命中）。
   */
  static isPointInWindowRect(
    x: number,
    y: number,
    rect: ComponentWindowRect
  ): boolean {
    let left: number = rect.screenOffset.x;
    let top: number = rect.screenOffset.y;
    let bottom: number = top + rect.size.height;
    let right: number = left + rect.size.width;
    return x >= left && x <= right && y >= top && y <= bottom;
  }

  /**
   * 根据数量和前缀批量构造组件 ID 列表。
   * 例如：buildFileItemIds(3, 'file_item_') 得到 ['file_item_0', 'file_item_1', 'file_item_2']
   */
  static buildFileItemIds(count: number, prefix: string): string[] {
    let ids: string[] = [];
    for (let i = 0; i < count; i++) {
      ids.push(`${prefix}${i}`);
    }
    return ids;
  }
}
```

**使用要点：**
- 组件 ID 前缀需全局唯一（避免同一页面内不同列表的 ID 冲突）
- `getRectangleById` 坐标单位为虚拟像素（vp），与 `target.getInfo().coordinate.screenX/Y` 单位一致
- 必须在 `aboutToAppear` 时通过 `setUIContextProvider` 传入 UIContext，否则 `getComponentUtils` 无法调用

---

## 视频缩略图生成（AVImageGenerator）

2in1 设备接收文件后，若接收到的是视频文件，需动态生成缩略图显示在列表中。

```typescript
// FileUtil.ets — 视频缩略图生成

import { fileIo } from '@kit.CoreFileKit';
import { media } from '@kit.MediaKit';
import { image } from '@kit.ImageKit';

export class FileUtil {
  /**
   * 从视频文件第一帧提取缩略图并保存为 JPEG 文件。
   *
   * @param path  视频文件路径（沙箱路径，非 URI）
   * @param thumbPath  输出缩略图路径（如 xxx.thumb.png）
   * @returns  成功返回 true，失败返回 false
   */
  public async getVideoThumbnail(path: string, thumbPath: string): Promise<boolean> {
    // 先判断能力是否可用
    if (!canIUse('SystemCapability.Multimedia.Media.AVImageGenerator')) {
      return false;
    }
    try {
      // 创建 AVImageGenerator 实例
      let avImageGenerator: media.AVImageGenerator = await media.createAVImageGenerator();

      // 以只读模式打开视频文件并赋给 fdSrc
      avImageGenerator.fdSrc = fileIo.openSync(path, fileIo.OpenMode.READ_ONLY);

      // 从第 0 微秒（首帧）获取关键帧
      let timeUs = 0;
      let queryOption = media.AVImageQueryOptions.AV_IMAGE_QUERY_NEXT_SYNC;
      let param: media.PixelMapParams = {
        width: 300,
        height: 300
      };
      let pixmap: image.PixelMap =
        await avImageGenerator.fetchFrameByTime(timeUs, queryOption, param);

      // 将 PixelMap 编码为 JPEG 并写入目标路径
      let packOpts: image.PackingOption = { format: 'image/jpeg', quality: 98 };
      const imagePackerApi = image.createImagePacker();
      let file = fileIo.openSync(thumbPath, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE);
      await imagePackerApi.packToFile(pixmap, file.fd, packOpts);
      return true;
    } catch (error) {
      // 视频文件损坏或不支持时静默失败，调用方使用默认缩略图
      return false;
    }
  }
}
```

**调用方式（在 dataReceive 回调内）：**

```typescript
// 接收文件后处理缩略图的完整逻辑
shareRecords.forEach(async (record: systemShare.SharedRecord) => {
  if (!record.uri) {
    return;
  }
  let thumbPath: string = defaultThumbnailUri; // 默认封面兜底

  if (record.uri.endsWith('mp4') || record.uri.endsWith('mkv')) {
    // 视频：生成缩略图，路径 = 视频路径去扩展名 + 'thumb.png'
    let videoThumbPath = record.uri.slice(0, record.uri.lastIndexOf('.')) + 'thumb.png';
    let result = await new FileUtil().getVideoThumbnail(record.uri, videoThumbPath);
    thumbPath = result ? videoThumbPath : defaultThumbnailUri;
  } else if (
    record.uri.endsWith('png') ||
    record.uri.endsWith('jpg') ||
    record.uri.endsWith('jpeg')
  ) {
    // 图片：直接用文件本身作缩略图
    thumbPath = record.uri;
  }
  // 其他文件类型：保持默认封面
});
```

---

## 完整可运行代码模板

以下为精简后可直接 copy-paste 到项目的核心代码，去掉了 Demo 中的示例数据，只保留逻辑骨架。

### 1. 数据模型（FileData.ets）

```typescript
export interface FileData {
  url: string;         // file:// URI
  name: string;
  description: string;
  thumbnail: string;   // file:// URI 或资源路径
  index: number;
}
```

### 2. 组件矩形模型（ComponentRect.ets）

```typescript
export interface ComponentOffset {
  x: number;
  y: number;
}

export interface ComponentSize {
  width: number;
  height: number;
}

export interface ComponentWindowRect {
  screenOffset: ComponentOffset;
  size: ComponentSize;
}

export enum HitTypes {
  TYPE_SEND = 'send',
  TYPE_RECEIVE = 'receive'
}

export enum HitReceivePlace {
  RECEIVE_THIS = 'this',
  RECEIVE_NEXT = 'next'
}
```

### 3. 坐标命中工具（KnockRectUtil.ets）

```typescript
import { ComponentWindowRect, HitReceivePlace, HitTypes } from './ComponentRect';

export class KnockRectUtil {
  static hitTestComponentIds(
    uiContext: UIContext,
    x: number,
    y: number,
    componentIds: string[],
    hitType: HitTypes
  ): number {
    if (!componentIds?.length) {
      return -1;
    }
    for (let i = 0; i < componentIds.length; i++) {
      const rect = KnockRectUtil.getRectangleById(uiContext, componentIds[i]);
      if (!rect) {
        continue;
      }
      const hitResult = KnockRectUtil.checkHitForComponent(x, y, rect, hitType, i);
      if (hitResult !== null) {
        return hitResult;
      }
    }
    return -1;
  }

  private static checkHitForComponent(
    x: number,
    y: number,
    rect: ComponentWindowRect,
    hitType: HitTypes,
    index: number
  ): number | null {
    if (!KnockRectUtil.isPointInWindowRect(x, y, rect)) {
      return null;
    }
    if (hitType === HitTypes.TYPE_SEND) {
      return index;
    } else {
      const receiveResult = KnockRectUtil.isPointInWindowRectReceive(x, y, rect);
      return receiveResult === HitReceivePlace.RECEIVE_THIS ? index : index + 1;
    }
  }

  static isPointInWindowRectReceive(x: number, y: number, rect: ComponentWindowRect): HitReceivePlace {
    let left: number = rect.screenOffset.x;
    let top: number = rect.screenOffset.y;
    let bottom: number = top + rect.size.height;
    let right: number = left + rect.size.width / 2;
    if (x >= left && x <= right && y >= top && y <= bottom) {
      return HitReceivePlace.RECEIVE_THIS;
    } else {
      return HitReceivePlace.RECEIVE_NEXT;
    }
  }

  static getRectangleById(uiContext: UIContext, componentId: string): ComponentWindowRect | undefined {
    try {
      let componentInfo = uiContext.getComponentUtils().getRectangleById(componentId);
      return {
        screenOffset: { x: componentInfo.screenOffset.x, y: componentInfo.screenOffset.y },
        size: { width: componentInfo.size.width, height: componentInfo.size.height }
      };
    } catch (err) {
      return undefined;
    }
  }

  static isPointInWindowRect(x: number, y: number, rect: ComponentWindowRect): boolean {
    let left: number = rect.screenOffset.x;
    let top: number = rect.screenOffset.y;
    let bottom: number = top + rect.size.height;
    let right: number = left + rect.size.width;
    return x >= left && x <= right && y >= top && y <= bottom;
  }

  static buildFileItemIds(count: number, prefix: string): string[] {
    let ids: string[] = [];
    for (let i = 0; i < count; i++) {
      ids.push(`${prefix}${i}`);
    }
    return ids;
  }
}
```

### 4. 碰一碰控制器（KnockController.ets）

```typescript
import { harmonyShare, systemShare } from '@kit.ShareKit';
import { fileUri } from '@kit.CoreFileKit';
import { BusinessError, deviceInfo } from '@kit.BasicServicesKit';
import { uniformTypeDescriptor } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { FileData } from './FileData';
import { HitTypes } from './ComponentRect';
import { KnockRectUtil } from './KnockRectUtil';
import { FileUtil } from './FileUtil';

// 全局 AppStorage 键名（替换为本项目专属前缀，避免冲突）
const KEY_FILE_LIST = 'Knock_fileList';
const KEY_FILE_SHARE = 'Knock_fileShare';
const FILE_ITEM_ID_PREFIX = 'Knock_item_';

export type KnockUIContextProvider = () => UIContext | undefined;
export type KnockComponentIdsProvider = () => string[];

export class KnockController {
  private static controller: KnockController;
  private context: common.UIAbilityContext;
  private uiContextProvider: KnockUIContextProvider | undefined = undefined;
  private fileItemIdProvider: KnockComponentIdsProvider | undefined = undefined;

  public static getInstance(context: common.UIAbilityContext): KnockController {
    if (!KnockController.controller) {
      KnockController.controller = new KnockController(context);
    }
    return KnockController.controller;
  }

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  public setUIContextProvider(provider: KnockUIContextProvider): void {
    this.uiContextProvider = provider;
  }

  public setFileItemIdProvider(provider: KnockComponentIdsProvider): void {
    this.fileItemIdProvider = provider;
  }

  // 手机/平板：注册全局 knockShare 监听
  public immersiveListening(): void {
    if (canIUse('SystemCapability.Collaboration.HarmonyShare')) {
      harmonyShare.on('knockShare', (target: harmonyShare.SharableTarget) => {
        this.immersiveCallback(target);
      });
    }
  }

  // 2in1：注册带 windowId 的 knockShare 监听
  public immersiveListeningPC(): void {
    if (canIUse('SystemCapability.Collaboration.HarmonyShare')) {
      window.getLastWindow(this.context).then((data) => {
        let mainWindowID: number = data.getWindowProperties().id;
        harmonyShare.on('knockShare', { windowId: mainWindowID },
          (target: harmonyShare.SharableTarget) => {
            this.immersiveCallback(target);
          });
      }).catch((error: BusinessError) => {
        console.error(`getLastWindow failed ${JSON.stringify(error)}`);
      });
    }
  }

  // 手机/平板：注销监听
  public immersiveDisableListening(): void {
    if (canIUse('SystemCapability.Collaboration.HarmonyShare')) {
      harmonyShare.off('knockShare');
    }
  }

  // 2in1：注销带 windowId 的监听
  public immersiveDisableListeningPC(): void {
    if (canIUse('SystemCapability.Collaboration.HarmonyShare')) {
      window.getLastWindow(this.context).then((data) => {
        let mainWindowID: number = data.getWindowProperties().id;
        harmonyShare.off('knockShare', { windowId: mainWindowID });
      }).catch((error: BusinessError) => {
        console.error(`getLastWindow failed ${JSON.stringify(error)}`);
      });
    }
  }

  public immersiveCallback(target: harmonyShare.SharableTarget): void {
    if (deviceInfo.deviceType === '2in1' && deviceInfo.apiAvailable('26.0.0')) {
      this.immersiveCallbackPcFileList(target);
      return;
    }
    this.immersiveCallbackDefault(target);
  }

  private immersiveCallbackDefault(target: harmonyShare.SharableTarget): void {
    let fileShare = AppStorage.get(KEY_FILE_SHARE) as number[];
    let fileList = AppStorage.get(KEY_FILE_LIST) as FileData[];
    if (!fileShare || fileShare.length === 0) {
      return;
    }
    this.shareFiles(target, fileList, fileShare);
  }

  private immersiveCallbackPcFileList(target: harmonyShare.SharableTarget): void {
    let fileShare = AppStorage.get(KEY_FILE_SHARE) as number[];
    let fileList = AppStorage.get(KEY_FILE_LIST) as FileData[];
    let indicesToShare: number[] = [];
    let hitIndex: number = -1;

    if (fileShare && fileShare.length > 0) {
      indicesToShare = [...fileShare];
    } else {
      if (deviceInfo.apiAvailable('26.0.0')) {
        let info = target.getInfo().coordinate;
        if (!info) {
          return;
        }
        hitIndex = this.hitTestFileItems(info.screenX, info.screenY, fileList.length, HitTypes.TYPE_SEND);
      }
      if (hitIndex >= 0) {
        indicesToShare = [hitIndex];
      }
    }

    if (indicesToShare.length === 0) {
      return;
    }
    this.shareFiles(target, fileList, indicesToShare);
  }

  private shareFiles(
    target: harmonyShare.SharableTarget,
    fileList: FileData[],
    indices: number[]
  ): void {
    let shareData: systemShare.SharedData =
      new systemShare.SharedData(this.getShareRecord(fileList[indices[0]]));
    for (let i = 1; i < indices.length; i++) {
      try {
        shareData.addRecord(this.getShareRecord(fileList[indices[i]]));
      } catch (e) {
        console.error(`addRecord failed ${JSON.stringify(e)}`);
      }
    }
    target.share(shareData);
  }

  getShareRecord(data: FileData): systemShare.SharedRecord {
    let suffix = '.' + data.url.split('.').pop();
    let utd = uniformTypeDescriptor.getUniformDataTypeByFilenameExtension(suffix);
    return {
      utd: utd,
      uri: data.url,
      thumbnailUri: data.thumbnail,
      title: data.name,
      description: data.description
    };
  }

  private hitTestFileItems(x: number, y: number, fileCount: number, hitType: HitTypes): number {
    let uiContext = this.uiContextProvider?.();
    if (!uiContext) {
      return -1;
    }
    let componentIds = this.fileItemIdProvider?.() ??
      KnockRectUtil.buildFileItemIds(fileCount, FILE_ITEM_ID_PREFIX);
    return KnockRectUtil.hitTestComponentIds(uiContext, x, y, componentIds, hitType);
  }

  // 2in1：注册 dataReceive 监听，支持接收最多 5 个文件
  public dataReceiveListeningPC(): void {
    if (!canIUse('SystemCapability.Collaboration.HarmonyShare')) {
      return;
    }
    let uiContext = this.uiContextProvider?.();
    if (!uiContext) {
      return;
    }
    window.getLastWindow(this.context).then((data) => {
      let mainWindowID: number = data.getWindowProperties().id;
      harmonyShare.on('dataReceive', {
        windowId: mainWindowID,
        capabilities: [
          { 'utd': uniformTypeDescriptor.UniformDataType.MEDIA, 'maxSupportedCount': 5 },
          { 'utd': uniformTypeDescriptor.UniformDataType.FILE, 'maxSupportedCount': 5 }
        ]
      }, (receiveTarget: harmonyShare.ReceivableTarget) => {
        this.handleDataReceive(receiveTarget);
      });
    }).catch((error: BusinessError) => {
      console.error(`failed to obtain the window. cause ${error.code} ${error.message}`);
    });
  }

  private handleDataReceive(receiveTarget: harmonyShare.ReceivableTarget): void {
    if (!this.context) {
      return;
    }
    let hitIndex: number = -1;
    if (deviceInfo.apiAvailable('26.0.0')) {
      let info = receiveTarget.getInfo();
      if (info.coordinate) {
        const fileList = AppStorage.get(KEY_FILE_LIST) as FileData[];
        hitIndex = this.hitTestFileItems(
          info.coordinate.screenX,
          info.coordinate.screenY,
          fileList.length,
          HitTypes.TYPE_RECEIVE
        );
      }
    }

    receiveTarget.receive(fileUri.getUriFromPath(this.context.filesDir), {
      onDataReceived: (shareData: systemShare.SharedData) => {
        let shareRecords = shareData.getRecords();
        let fileList = AppStorage.get(KEY_FILE_LIST) as FileData[];
        shareRecords.forEach(async (record: systemShare.SharedRecord) => {
          if (!record.uri) {
            return;
          }
          // 处理缩略图
          let thumbPath: string = (fileList[0] as FileData).thumbnail;
          if (record.uri.endsWith('mp4') || record.uri.endsWith('mkv')) {
            let videoThumbPath = record.uri.slice(0, record.uri.lastIndexOf('.')) + 'thumb.png';
            let result = await new FileUtil().getVideoThumbnail(record.uri, videoThumbPath);
            if (result) {
              thumbPath = videoThumbPath;
            }
          } else if (record.uri.endsWith('png') || record.uri.endsWith('jpg') || record.uri.endsWith('jpeg')) {
            thumbPath = record.uri;
          }

          let fileName = record.uri.split('/').pop()?.split('.')[0] ?? '';
          const insertFileData: FileData = {
            url: record.uri,
            name: fileName,
            description: record.description ?? '',
            thumbnail: thumbPath,
            index: fileList.length
          };

          if (hitIndex < 0) {
            fileList.push(insertFileData);
          } else {
            fileList.splice(hitIndex, 0, insertFileData);
          }
        });
      },
      onResult(resultCode: harmonyShare.ShareResultCode) {
        if (resultCode !== harmonyShare.ShareResultCode.SHARE_SUCCESS) {
          console.error('receive failed ' + resultCode);
        }
      }
    });
  }

  // 2in1：注销 dataReceive 监听
  public dataReceiveDisableListeningPC(): void {
    if (!canIUse('SystemCapability.Collaboration.HarmonyShare')) {
      return;
    }
    window.getLastWindow(this.context).then((data) => {
      let mainWindowID: number = data.getWindowProperties().id;
      harmonyShare.off('dataReceive', {
        windowId: mainWindowID,
        capabilities: [
          { 'utd': uniformTypeDescriptor.UniformDataType.MEDIA, 'maxSupportedCount': 5 },
          { 'utd': uniformTypeDescriptor.UniformDataType.FILE, 'maxSupportedCount': 5 }
        ]
      });
    }).catch((error: BusinessError) => {
      console.error(`failed to obtain the window. cause ${error.code} ${error.message}`);
    });
  }
}
```

### 5. 页面中注册/注销监听的骨架（Index.ets 核心部分）

```typescript
import { common } from '@kit.AbilityKit';
import { deviceInfo } from '@kit.BasicServicesKit';
import { KnockController } from '../controller/KnockController';
import { KnockRectUtil } from '../utils/KnockRectUtil';
import { FileData } from '../model/FileData';

const KEY_FILE_LIST = 'Knock_fileList';
const KEY_FILE_SHARE = 'Knock_fileShare';
const FILE_ITEM_ID_PREFIX = 'Knock_item_';

@Entry
@Component
struct FileSharePage {
  @StorageLink(KEY_FILE_LIST) dataList: FileData[] = [];
  @StorageLink(KEY_FILE_SHARE) fileShare: number[] = [];
  private knockController: KnockController | undefined = undefined;
  private context: common.UIAbilityContext =
    this.getUIContext().getHostContext() as common.UIAbilityContext;

  aboutToAppear(): void {
    this.knockController = KnockController.getInstance(this.context);

    if (deviceInfo.deviceType === deviceInfo.DeviceTypes.TYPE_2IN1) {
      this.knockController.setUIContextProvider(() => this.getUIContext());
      this.knockController.setFileItemIdProvider(() =>
        KnockRectUtil.buildFileItemIds(this.dataList.length, FILE_ITEM_ID_PREFIX));
      this.knockController.immersiveListeningPC();
      this.knockController.dataReceiveListeningPC();
    } else {
      this.knockController.immersiveListening();
    }
  }

  aboutToDisappear(): void {
    if (deviceInfo.deviceType === '2in1') {
      this.knockController?.immersiveDisableListeningPC();
      this.knockController?.dataReceiveDisableListeningPC();
    } else {
      this.knockController?.immersiveDisableListening();
    }
  }

  build() {
    Navigation() {
      List({ space: 16 }) {
        ForEach(this.dataList, (item: FileData, index: number) => {
          ListItem() {
            Stack() {
              Column() {
                Image(item.thumbnail)
                  .width('100%')
                  .aspectRatio(1)
                  .borderRadius(10)
              }
              // 关键：给列表项容器打上唯一 ID
              .id(`${FILE_ITEM_ID_PREFIX}${index}`)

              Column() {
                Checkbox({ name: index + '', group: 'checkboxGroup' })
                  .onChange((value: boolean) => {
                    if (value) {
                      this.fileShare.push(index);
                    } else {
                      this.fileShare.splice(this.fileShare.indexOf(index), 1);
                    }
                  })
              }
              .layoutWeight(1)
            }
            .alignContent(Alignment.BottomEnd)
          }
        }, (item: FileData, index: number) => index + JSON.stringify(item))
      }
    }
    .title('碰一碰文件分享')
  }
}
```

---

## 常见坑与修复

| 坑 | 原因 | 修复 |
|---|---|---|
| 2in1 设备碰一碰无响应 | 手机/平板路径不传 `windowId`，多窗口时无法精确匹配 | 2in1 必须用 `window.getLastWindow` 获取 `mainWindowID`，传给 `harmonyShare.on('knockShare', { windowId }, callback)` |
| `getRectangleById` 抛异常 | 组件尚未挂载或 ID 不存在 | 用 try-catch 包裹并返回 `undefined`，调用方跳过该项 |
| `target.getInfo().coordinate` 为 undefined | API 25 或更低版本不支持精准坐标 | 调用前检查 `deviceInfo.apiAvailable('26.0.0')` |
| `harmonyShare.on` 调用报错 | 当前设备不支持 `SystemCapability.Collaboration.HarmonyShare` | 所有 `harmonyShare` 调用前必须先检查 `canIUse('SystemCapability.Collaboration.HarmonyShare')` |
| 已选文件碰一碰后只分享了部分 | `fileShare` 数组与实际勾选状态不同步 | 确保 Checkbox `onChange` 时正确维护 `fileShare` 数组（push/splice），且通过 `@StorageLink` 与 AppStorage 双向绑定 |
| 接收文件后列表不刷新 | 接收回调内直接修改本地数组引用，未触发 AppStorage 响应式更新 | 修改 `AppStorage.get` 返回的对象（引用修改）可触发响应式；若仍不刷新，用 `AppStorage.setOrCreate` 重新写入强制触发 |
| 视频缩略图生成失败 | 传入的是 `file://` 协议 URI，`fileIo.openSync` 不接受 URI | `fileIo.openSync` 需要沙箱路径（`/data/user/...`）；URI 需先通过 `fileUri.getPathFromUri` 转换为路径再传入 |
| `dataReceive` 监听注册失败 | `uiContextProvider` 未设置时提前调用 `dataReceiveListeningPC` | 确保 `setUIContextProvider` 在 `dataReceiveListeningPC` 之前调用 |
| 接收文件上限超出 | `maxSupportedCount` 设置过高 | 电脑端限制最多接收 5 个文件，`maxSupportedCount` 不应超过 5 |
| 手机与电脑碰一碰无法触发 | 两端未登录同一华为账号 | 手机与电脑必须登录同一华为账号才能互通，这是平台约束不可绕过 |

---

## 接入指南（通用）

### 适用场景

凡是"把文件送到附近设备"的页面都适合接入碰一碰，按内容形态归类：

| 页面类型 | 接入价值 | 实现要点 |
|---|---|---|
| 图片 / 视频处理结果页 | 处理后的媒体文件碰一碰传给附近设备 | 结果文件 URI 作为 `FileData.url`；视频需先生成缩略图 |
| 素材库 / 收藏列表 | 列表内文件支持逐项碰一碰分享 | 列表项容器打唯一 ID，接入 `KnockController` 做坐标命中 |
| 文档扫描结果页 | 扫描结果 PDF/图片碰一碰传给电脑 | 结果文件 URI 作为 `FileData.url`，注意外部 URI 先复制进沙箱 |

### 接入步骤

1. **把工具类文件复制到项目公共目录**（如 `entry/src/main/ets/core/`）：
   - `ComponentRect.ets`、`KnockRectUtil.ets`、`KnockController.ets`
   - `FileUtil.ets`（视频缩略图部分）合并进已有工具类

2. **约定 AppStorage 键名前缀**：给所有键统一加前缀（如 `Knock_`），避免与项目已有键名冲突。

3. **在列表项容器上打唯一 ID**：
   ```typescript
   Column() {
     // 列表项缩略图、标题等内容
   }
   .id(`Knock_item_${index}`) // 必须唯一，坐标命中依赖它
   ```

4. **在页面 `aboutToAppear` / `aboutToDisappear` 中注册/注销监听**：参照上方「页面骨架」代码。

5. **把业务数据适配为 `FileData`**：
   ```typescript
   const fileData: FileData = {
     url: item.fileUri,        // 沙箱 file:// URI
     name: item.fileName,
     description: item.category,
     thumbnail: item.thumbnailUri,
     index: index
   };
   AppStorage.setOrCreate('Knock_fileList', fileDataList);
   ```

6. **module.json5 检查**：
   - `deviceTypes` 需包含 `2in1`（如需支持电脑端接收）
   - `requestPermissions` 需包含 `ohos.permission.SET_WINDOW_TRANSPARENT`

7. **构建验证**：改完后执行 hvigor 构建，确认无编译错误再上真机测试。

---

## 工程化落地建议（优先复用，不要再按上文模板另起一套）

上文「接入步骤」是单页面视角的最小实现；当多个页面都要支持近场分享时，建议改为**全局单控制器 + 结果文件统一模型**：

| 模块 | 职责 |
|---|---|
| `ResultFile` 模型 + `ResultFileStore` | 统一结果文件模型：`fromRemoteUrl`（流式下载）/ `fromPixelMap` / `fromLocalPath` / `fromExternalUri`（把外部 URI 复制进沙箱）/ `remove`（延迟删除）/ `cleanupStale`（启动清理过期文件） |
| `NearbyShareController` | 单例。在 `EntryAbility.onWindowStageCreate` 注册一次 knockShare + gesturesShare；页面用 `setShareable(owner, files)` 或 `setShareableProvider(owner, fn)` 提供内容，**owner 栈**保证页面返回后回退到上一页内容 |
| `ResultFileActions` | 保存（图片/视频→相册，并发 applyChanges；其它→一次 DocumentViewPicker）+ 系统分享面板（多文件用 `SelectionMode.BATCH`） |
| 结果卡片 / 悬浮操作栏 / 导出提示组件 | 结果卡片挂载即注册可发送；操作栏主按钮跟随握持手；编辑类工具用导出提示，碰一碰时才导出当前效果 |

**新文件类工具接入三步**：
1. 处理完成后把结果转成 `ResultFile`（远程 URL 用 `fromRemoteUrl`，PixelMap 用 `fromPixelMap`，已有沙箱文件用 `fromLocalPath`），存进页面状态。
2. 结果区顶部放结果卡片组件，声明可发送文件。
3. 页面底部按需挂悬浮操作栏，提供保存 / 系统分享 / 碰一碰统一入口。

**编辑类工具**（结果随编辑变化）：放导出提示组件，在 exporter 内导出当前画面；临时截图用完 `release()`。

### 落地踩坑（SDK API 26 实测）

| 坑 | 结论 |
|---|---|
| `http.request` 下载大结果失败 | 默认 `maxLimit` 5MB；用 `requestInStream` + `on('dataReceive')` 逐块写盘，`on('dataEnd')` 判定完成 |
| 碰一碰后立刻删文件 | 系统异步读取 URI，立即 unlink 会让传输失败；删除必须延迟 |
| 页面 B 盖在 A 上，B 返回后 A 碰一碰无内容 | 单槽位会被 B 覆盖再清空；控制器要用 owner 栈 |
| 系统分享多文件只能选一个 | `SelectionMode.SINGLE` 下多 record 只能选一条，多文件用 `BATCH` |
| 图片/视频入相册报 201 | `applyChanges` 需 `WRITE_IMAGEVIDEO`；未申请时必须用 `SaveButton` 安全控件获取临时授权，且授权有时效 → 多文件并发 applyChanges，不要逐个 await |
| SaveButton 点击返回授权失败 | 安全控件不能处于半透明/位移动画中、不能被遮挡；容器不要加入场 transition；`layoutWeight` 不是安全控件属性，需外包 Column |
| 扫描器返回的 URI 直接分享 | 非本应用沙箱文件，先 `fromExternalUri` 复制到结果目录 |
| `TextOverflow.MIDDLE` 编译报错 | API 26 无此枚举，用 `.textOverflow({ overflow: TextOverflow.Ellipsis }).ellipsisMode(EllipsisMode.CENTER)` |
| `throw failure`（`Error \| undefined`）报 10605087 | arkts-limited-throw：存成 string，`throw new Error(msg)` |
| `SET_WINDOW_TRANSPARENT` | normal 级 system_grant，仅 2in1/tablet 生效，手机声明无副作用 |
| 无可发送内容时碰一碰 | `clarifyNonShare`（API 22+）给系统提示；隔空传送用 `reject(NO_CONTENT_ERROR)` |
