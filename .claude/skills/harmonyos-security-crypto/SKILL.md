---
name: harmonyos-security-crypto
description: >-
  HarmonyOS 安全与验证技能。覆盖 HMAC 消息认证码计算与验证、TOTP 动态口令生成（RFC 6238）、
  文本点击顺序人机验证（图形验证码）、滑块拼图验证码等场景。
  触发：HMAC / 动态口令 / TOTP / 人机验证 / 验证码 / 加密 / cryptoFramework / 滑块验证
  场景：计算 HMAC-SHA256 消息摘要、生成6位 TOTP 动态口令、实现图形文字点击验证码、滑块拼图验证。
---

# harmonyos-security-crypto

> HarmonyOS 安全与验证专项技能。所有代码来自真实示例项目，标注来源。

## 何时加载（When to load）

- 当任务涉及 `cryptoFramework`（HMAC/加解密）时加载。
- 当需要生成或验证 TOTP 动态口令时加载。
- 当需要实现人机验证（图形验证码、滑块拼图）时加载。

## 何时不加载 / 边界（Boundaries）

- 若任务是华为 Account Kit 登录（含 HuaweiID 一键登录） → 用 `harmonyos-huawei-capabilities`。
- 若任务是纯 UI 弹窗（不涉及加密逻辑） → 用 `arkui-knowledge`。

---

## 核心用法

### 1. HMAC-SHA256 计算与验证

```typescript
// 来源：HMAC的计算与验证/entry/src/main/ets/utils/HMACUtils.ets

// 计算 HMAC
export async function computeHmac(data: string, secretKey: string): Promise<Uint8Array> {
  // Step 1: 生成对称密钥
  const keyData = new Uint8Array(buffer.from(secretKey, 'utf-8').buffer);
  const keyBlob: cryptoFramework.DataBlob = { data: keyData };
  const generator = cryptoFramework.createSymKeyGenerator('HMAC|SHA256');
  const symKey = await generator.convertKey(keyBlob);

  // Step 2: 创建 MAC 并计算
  const mac = cryptoFramework.createMac('SHA256');  // 注意：参数只需算法名
  await mac.init(symKey);
  await mac.update({ data: new Uint8Array(buffer.from(data, 'utf-8').buffer) });
  const result = await mac.doFinal();
  return result.data;  // Uint8Array
}

// 验证 HMAC
export async function verifyHmac(data: string, secretKey: string, receivedMac: Uint8Array): Promise<boolean> {
  const computedMac = await computeHmac(data, secretKey);
  return computedMac.toString() === receivedMac.toString();  // 均转 string 后比较
}

// Uint8Array → 十六进制字符串
export function uint8ArrayToHex(buffer: Uint8Array): string {
  return Array.from(buffer)
    .map(byte => byte.toString(16).padStart(2, '0'))
    .join('');
}
```

> **注意**：`createSymKeyGenerator` 参数为 `'HMAC|SHA256'`，而 `createMac` 参数为 `'SHA256'`，两者格式不同。

### 2. TOTP 动态口令生成（RFC 6238）

```typescript
// 来源：动态口令生成/entry/src/main/ets/utils/HMACUtil.ets

static generateTOTP(secret: string, timeStep: number = 30, digits: number = 6): string {
  // Step 1: Base32 解码密钥
  let secretData = HMACUtil.decodeBase32(secret);

  // Step 2: 生成对称密钥（HMAC-SHA1）
  const aesGenerator = cryptoFramework.createSymKeyGenerator('HMAC');
  const symKey = aesGenerator.convertKeySync({ data: secretData });

  // Step 3: 构造时间计数器（大端 8 字节，关键！）
  let timeWindow = Math.floor(Date.now() / 1000 / timeStep);
  let counterBuffer = new DataView(new ArrayBuffer(8));
  counterBuffer.setBigUint64(0, BigInt(timeWindow), false);  // false = 大端
  let timeCounter = new Uint8Array(counterBuffer.buffer);

  // Step 4: HMAC-SHA1
  let hmac = cryptoFramework.createMac('SHA1');
  hmac.initSync(symKey);
  hmac.updateSync({ data: timeCounter });
  let hash = hmac.doFinalSync().data;

  // Step 5: 动态截取（RFC 6238 标准算法）
  let offset = hash[hash.length - 1] & 0x0F;
  let binary = ((hash[offset] & 0x7F) << 24) | ((hash[offset + 1] & 0xFF) << 16)
             | ((hash[offset + 2] & 0xFF) << 8) | (hash[offset + 3] & 0xFF);
  let otp = binary % Math.pow(10, digits);  // 取模得到 N 位数字
  return otp.toString().padStart(digits, '0');
}

// Base32 解码
static decodeBase32(originKey: string): Uint8Array {
  const base32Chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
  const charMap = new Map<string, number>();
  for (let i = 0; i < base32Chars.length; i++) charMap.set(base32Chars[i], i);
  let bits = 0, value = 0, result: number[] = [];
  originKey = originKey.replace(/[^A-Z2-7]/gi, '').toUpperCase();
  for (const c of originKey) {
    if (!charMap.has(c)) continue;
    value = (value << 5) | charMap.get(c)!;
    bits += 5;
    if (bits >= 8) { result.push((value >> (bits - 8)) & 0xFF); bits -= 8; }
  }
  return new Uint8Array(result);
}

// 获取当前 TOTP 有效期剩余毫秒数
static getRemainingMilliseconds(timeStep = 30): number {
  const now = Date.now();
  const timeWindow = Math.floor(now / (timeStep * 1000));
  const startTime = timeWindow * timeStep * 1000;
  return Math.max(0, timeStep * 1000 - (now - startTime));
}
```

### 3. 图形文字点击验证码

```typescript
// 来源：基于Text和弹窗实现人机验证/entry/src/main/ets/components/CustomDialogBuilder.ets

// 核心：AppStorage 共享验证状态
let curClickOrder = AppStorage.get<number>('curClickOrder');  // 当前点击序号
let orderIsCorrected = AppStorage.get<boolean>('orderIsCorrected');

// 用户点击文字时
function clickText(textList: TextModel[], textItem: TextModel) {
  if (!textItem.isClicked) {
    textItem.isClicked = true;
    curClickOrder++;
    AppStorage.setOrCreate('curClickOrder', curClickOrder);
    textItem.curClickIndex = curClickOrder;

    // 验证点击顺序
    orderIsCorrected = (curClickOrder === textItem.clickIndex);

    DialogUtils.upDateCustomDialog(textList);  // 刷新弹窗显示

    // 全部4个字点击完后判断
    let intervalID = setInterval(() => {
      if (curClickOrder === 4) {
        if (!orderIsCorrected) {
          // 验证失败，刷新
          refreshText(textList);
        } else {
          // 验证成功，关闭弹窗
          DialogUtils.closeCustomDialog();
          AppStorage.setOrCreate('isValidated', true);
        }
      }
      clearInterval(intervalID);
    }, 300);
  }
}
```

---

## 常见陷阱

| 陷阱 | 说明 | 来源 |
|------|------|------|
| `createSymKeyGenerator` vs `createMac` 参数格式不同 | 前者 `'HMAC\|SHA256'`，后者 `'SHA256'` | `HMACUtils.ets` |
| Uint8Array 比较不能用 `===` | 需 `.toString()` 后比较（均转为逗号分隔数字串） | `HMACUtils.ets` |
| TOTP 时间计数器必须大端 | `setBigUint64(0, n, false)` 第三参数 `false` = 大端，`true` = 小端 | `HMACUtil.ets` |
| TOTP 依赖时钟同步 | 设备与服务端时钟偏差超过 ±30 秒验证会失败 | `HMACUtil.ets` |
| AppStorage 变量 `undefined` | `AppStorage.get<T>()` 返回值可能为 `undefined`，计算前需防御 | `CustomDialogBuilder.ets` |
| Builder 函数修改 AppStorage 需手动刷新 | 修改后需调用 `DialogUtils.upDateCustomDialog()` 才能触发弹窗内容更新 | `CustomDialogBuilder.ets` |

---

## 来源（Sources）

- `HMAC的计算与验证/entry/src/main/ets/utils/HMACUtils.ets`
- `动态口令生成/entry/src/main/ets/utils/HMACUtil.ets`
- `基于Text和弹窗实现人机验证/entry/src/main/ets/components/CustomDialogBuilder.ets`
- `基于Text和弹窗实现人机验证/entry/src/main/ets/utils/DialogUtil.ets`
- `滑块拼图验证/`（PanGesture + Canvas 拼图验证）
