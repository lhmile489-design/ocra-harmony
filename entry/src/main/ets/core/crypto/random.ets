/**
 * 安全随机数（CAP-CRYPTO）。
 * 来源契约：orca 移动端用 expo-crypto 注入 tweetnacl 的 PRNG；
 * 鸿蒙对应实现为系统 cryptoFramework.createRandom（技术设计第 2.2 节已采纳）。
 */
import { cryptoFramework } from '@kit.CryptoArchitectureKit';

const SYSCAP_CRYPTO_RAND: string = 'SystemCapability.Security.CryptoFramework.Rand';

export async function secureRandomBytes(length: number): Promise<Uint8Array> {
  if (length <= 0) {
    return new Uint8Array(0);
  }
  // 系统能力守卫：调用放在 canIUse 条件块内（编译器据此识别条件能力检查）。
  if (canIUse('SystemCapability.Security.CryptoFramework.Rand')) {
    const random = cryptoFramework.createRandom();
    const result = await random.generateRandom(length);
    return result.data;
  }
  throw new Error(`Secure random unavailable: ${SYSCAP_CRYPTO_RAND}`);
}
