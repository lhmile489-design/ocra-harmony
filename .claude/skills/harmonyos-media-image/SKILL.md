---
name: harmonyos-media-image
description: >-
  HarmonyOS 媒体图像处理技能。覆盖 PhotoPicker 选图（含智能推荐）、PixelMap 编解码与编辑（裁剪/缩放/旋转/滤镜）、
  ColorPicker 颜色提取与自适应背景色、GIF 多帧合成、图片保存到相册等场景。
  触发：PhotoPicker / PixelMap / 图片编辑 / 颜色提取 / GIF合成 / 图片保存 / 相册 / ColorPicker
  场景：选取相册图片、编辑裁剪图片、提取主色设置背景色、将多张图片合成 GIF、保存图片到相册。
---

# harmonyos-media-image

> HarmonyOS 媒体图像处理专项技能。所有代码来自真实示例项目，标注来源。
> 与 `harmonyos-video-playback` 的边界：静态图/PixelMap 操作 → 本技能；视频流/AVPlayer/帧处理 → `harmonyos-video-playback`。

## 何时加载（When to load）

- 当任务涉及选取相册图片（PhotoPicker）时加载。
- 当需要对图片进行解码（`image.createImageSource`）或 PixelMap 编辑（裁剪/缩放/旋转）时加载。
- 当需要提取图片主色实现自适应背景色（ColorPicker）时加载。
- 当需要将多张图片合成 GIF 时加载。
- 当需要将 PixelMap 保存到相册时加载。

## 何时不加载 / 边界（Boundaries）

- 若任务是视频处理（水印/裁剪/转码）→ 用 `harmonyos-video-playback`。
- 若任务是 H5 页面 base64 图片保存（需配合 Web 组件）→ 同时参考 `harmonyos-arkweb-h5`。

---

## 核心用法

### 1. PhotoPicker 选图

```typescript
// 来源：基于PhotoPicker实现图片推荐功能/entry/src/main/ets/utils/SmartPhotoPickerUtils.ets

// 标准选图
async photoPicker() {
  const photoPicker = new photoAccessHelper.PhotoViewPicker();
  let option: photoAccessHelper.PhotoSelectOptions = {
    isPhotoTakingSupported: true,     // 支持拍照
    maxSelectNumber: 1,               // 最多选 1 张
    MIMEType: photoAccessHelper.PhotoViewMIMETypes.IMAGE_VIDEO_TYPE
  };
  photoPicker.select(option).then(() => { /* 选图完成 */ });
}

// 智能推荐（按推荐类型）
async smartPhotoPickerByRecommendType(recommendType: number) {
  const photoPicker = new photoAccessHelper.PhotoViewPicker();
  let option: photoAccessHelper.PhotoSelectOptions = {
    recommendationOptions: {
      recommendationType: recommendType  // 场景分类枚举值
    },
    maxSelectNumber: 1,
    MIMEType: photoAccessHelper.PhotoViewMIMETypes.IMAGE_VIDEO_TYPE
  };
  photoPicker.select(option);
}

// 文本语义推荐（Smart PhotoPicker）
async smartPhotoPickerByTextInfo(content: string) {
  let option: photoAccessHelper.PhotoSelectOptions = {
    recommendationOptions: {
      textContextInfo: { text: content }  // 如：'旅游风景'
    },
    ...
  };
}
```

> **注意**：`photoPicker.select()` 回调不返回选中文件 URI（安全沙箱设计），无需声明相册读写权限。

### 2. PixelMap 解码（从 URI 或 rawfile）

```typescript
// 来源：基于PixelMap编解码图片编辑功能/entry/src/main/ets/utils/DecodeUtil.ets

// 打开文件
const file = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);

// 创建 ImageSource
const imageSource = image.createImageSource(file.fd);

// 解码为 PixelMap（必须设 editable: true 才能裁剪/修改）
const options: image.DecodingOptions = {
  editable: true,
  desiredPixelFormat: 3,                       // RGBA_8888
  desiredDynamicRange: image.DecodingDynamicRange.AUTO  // 自动 HDR
};
const pixelMap = await imageSource.createPixelMap(options);

// 获取图片信息
const imageInfo = await pixelMap.getImageInfo();
const { width, height } = imageInfo.size;
```

### 3. PixelMap 编辑操作

```typescript
// 来源：基于PixelMap编解码图片编辑功能/entry/src/main/ets/utils/CropUtil.ets

// 裁剪（原地修改，不可逆，需要撤销时先 copy）
// 1:1 正方形裁剪（居中）
const minSide = Math.min(width, height);
await pixelMap.crop({
  size: { width: minSide, height: minSide },
  x: Math.round((width - minSide) / 2),
  y: Math.round((height - minSide) / 2)
});

// 4:3 比例裁剪
const cropWidth = Math.floor(height / (3/4));
await pixelMap.crop({
  size: { width: cropWidth, height: height },
  x: Math.round((width - cropWidth) / 2),
  y: 0
});

// 缩放
await pixelMap.scale(0.5, 0.5);  // 缩小到 50%

// 旋转
await pixelMap.rotate(90);  // 顺时针旋转 90 度（角度制）

// 翻转
await pixelMap.flip(true, false);  // 水平翻转
```

### 4. ColorPicker — 提取主色实现自适应背景

```typescript
// 来源：基于ColorPicker实现自适应背景色功能（结构推断）

effectKit.createColorPicker(pixelMap, (err, colorPicker) => {
  if (err) return;
  const mainColor = colorPicker.getMainColor();  // color.Color { alpha, red, green, blue }

  // 设置背景色
  this.backgroundColor = `rgba(${mainColor.red}, ${mainColor.green}, ${mainColor.blue}, ${mainColor.alpha})`;

  // 亮度判断（确保文字对比度）
  const luminance = mainColor.red * 0.299 + mainColor.green * 0.587 + mainColor.blue * 0.114;
  this.textColor = luminance > 128 ? Color.Black : Color.White;
});
```

### 5. 图片保存到相册

```typescript
// 推荐方式（新 API，无需相册权限）
const changeRequest = photoAccessHelper.MediaAssetChangeRequest.createImageAssetRequest(context, photoUri);
changeRequest.saveCameraPhoto();
await phAccessHelper.applyChanges(changeRequest);

// 备选：ImagePacker 编码后写文件
const imagePacker = image.createImagePacker();
await imagePacker.packToFile(pixelMap, file.fd, { format: 'image/jpeg', quality: 95 });
```

### 6. GIF 合成

```typescript
// 来源：多张图片合成GIF动图/entry/src/main/ets/pages/MainPage.ets

// 准备：启动时清理缓存目录
const cacheDir = context.cacheDir;
fs.rmdir(cacheDir);
fs.mkdir(cacheDir);

// 每帧用 ImagePacker 编码
const imagePacker = image.createImagePacker();
for (const pixelMap of pixelMapList) {
  // 编码为 GIF 帧并追加
  const frameData = await imagePacker.packing(pixelMap, { format: 'image/gif', quality: 100 });
  // 写入 GIF 文件（需按 GIF 格式拼接帧头）
}
```

---

## 常见陷阱

| 陷阱 | 说明 | 来源 |
|------|------|------|
| 忘设 `editable: true` | `pixelMap.crop()` 等修改会报"不可编辑"错误 | `DecodeUtil.ets` |
| `crop/scale` 原地修改 | 需要撤销功能时先 `pixelMap.copy()` 再操作 | `CropUtil.ets` |
| `fd` 过早关闭 | `createImageSource` 后需等 `createPixelMap` 完成再关闭 `fd` | `DecodeUtil.ets` |
| 忘记 `release()` | 多图操作后不 `release()` 会持续占用内存 | — |
| 保存到相册 | 直接写文件路径不出现在图库，需通过 `photoAccessHelper` | `PhotoUtils.ets` |
| `photoPicker.select()` 不返回 URI | 该接口安全沙箱设计，不直接返回路径 | `SmartPhotoPickerUtils.ets` |
| `createColorPicker` 需 PixelMap | 不能直接传 `Image` 组件的 `src`，需先解码 | — |

---

## 来源（Sources）

- `基于PhotoPicker实现图片推荐功能/entry/src/main/ets/utils/SmartPhotoPickerUtils.ets`
- `基于PixelMap编解码图片编辑功能/entry/src/main/ets/utils/DecodeUtil.ets`
- `基于PixelMap编解码图片编辑功能/entry/src/main/ets/utils/CropUtil.ets`
- `基于ColorPicker实现自适应背景色功能/`
- `实现根据图标自适应背景色功能/`
- `多张图片合成GIF动图/entry/src/main/ets/pages/MainPage.ets`
- `实现图片获取与保存功能/`
