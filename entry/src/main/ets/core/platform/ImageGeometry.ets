/**
 * 图片裁剪/缩放边界计算（M7-02）：纯函数，便于本地单测。
 */
export class ImageSize {
  width: number = 0;
  height: number = 0;
}

export class ImageCropRect {
  x: number = 0;
  y: number = 0;
  width: number = 0;
  height: number = 0;
}

/** 居中正方形裁剪区域；非法尺寸 fail-closed。 */
export function centerSquareCrop(width: number, height: number): ImageCropRect {
  if (!Number.isFinite(width) || !Number.isFinite(height) || width <= 0 || height <= 0) {
    throw new Error('invalid image size');
  }
  const side: number = Math.min(width, height);
  const rect = new ImageCropRect();
  rect.x = Math.floor((width - side) / 2);
  rect.y = Math.floor((height - side) / 2);
  rect.width = side;
  rect.height = side;
  return rect;
}

/** 等比缩放到不超过 maxSide；不放大。 */
export function fitWithin(width: number, height: number, maxSide: number): ImageSize {
  if (!Number.isFinite(width) || !Number.isFinite(height) || width <= 0 || height <= 0) {
    throw new Error('invalid image size');
  }
  if (!Number.isFinite(maxSide) || maxSide <= 0) {
    throw new Error('invalid max side');
  }
  const scale: number = Math.min(1, maxSide / width, maxSide / height);
  const result = new ImageSize();
  result.width = Math.max(1, Math.round(width * scale));
  result.height = Math.max(1, Math.round(height * scale));
  return result;
}
