/**
 * 系统 Picker / 文件 / 图片 / 剪贴板 / 外链轻封装（M7-02）。
 * 不新增静态权限、不新增 ohpm 依赖；调用方传入 UIAbilityContext。
 */
import { common } from '@kit.AbilityKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { centerSquareCrop, ImageCropRect } from './ImageGeometry';

export async function pickPhoto(context: common.Context): Promise<string[]> {
  const options = new photoAccessHelper.PhotoSelectOptions();
  options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
  options.maxSelectNumber = 1;
  const selector = new photoAccessHelper.PhotoViewPicker(context);
  const result: photoAccessHelper.PhotoSelectResult = await selector.select(options);
  return result.photoUris;
}

export async function pickDocuments(context: common.Context): Promise<string[]> {
  const options = new picker.DocumentSelectOptions();
  const selector = new picker.DocumentViewPicker(context);
  return selector.select(options);
}

export async function readFileChunk(uri: string, offset: number, length: number): Promise<Uint8Array> {
  const file: fileIo.File = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
  try {
    const buffer: ArrayBuffer = new ArrayBuffer(length);
    const options: fileIo.ReadOptions = { offset: offset, length: length };
    const read: number = fileIo.readSync(file.fd, buffer, options);
    return new Uint8Array(buffer.slice(0, read));
  } finally {
    fileIo.closeSync(file);
  }
}

/** 居中正方形裁剪并编码为 JPEG；不写磁盘。 */
export async function transcodeSquareJpeg(
  sourceData: ArrayBuffer,
  maxSide: number,
  quality: number = 90
): Promise<Uint8Array> {
  const source: image.ImageSource = image.createImageSource(sourceData);
  let pixelMap: image.PixelMap | null = null;
  const packer: image.ImagePacker = image.createImagePacker();
  try {
    const info: image.ImageInfo = await source.getImageInfo();
    const crop: ImageCropRect = centerSquareCrop(info.size.width, info.size.height);
    const size: image.Size = { width: maxSide, height: maxSide };
    const region: image.Region = {
      x: crop.x,
      y: crop.y,
      size: { width: crop.width, height: crop.height }
    };
    const decodeOptions: image.DecodingOptions = {
      desiredRegion: region,
      desiredSize: size
    };
    pixelMap = await source.createPixelMap(decodeOptions);
    const packing: image.PackingOption = { format: 'image/jpeg', quality: quality };
    const encoded: ArrayBuffer = await packer.packToData(pixelMap, packing);
    return new Uint8Array(encoded);
  } finally {
    if (pixelMap !== null) {
      pixelMap.release();
    }
    packer.release();
    source.release();
  }
}

export async function copyPlainText(text: string): Promise<void> {
  const data: pasteboard.PasteData =
    pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
  await pasteboard.getSystemPasteboard().setData(data);
}

export async function openHttpsLink(context: common.UIAbilityContext, url: string): Promise<void> {
  if (!url.startsWith('https://')) {
    throw new Error('only https links are allowed');
  }
  await context.openLink(url);
}
