/**
 * NaCl (tweetnacl-js 1.0.3) ArkTS port — CAP-CRYPTO 的加密原语。
 *
 * 实现范围（与 orca 现网协议兼容所需的最小子集）：
 * - X25519 scalarmult（curve25519 域运算）
 * - HSalsa20 密钥派生
 * - NaCl box.before（X25519 DH + HSalsa20）
 * - XSalsa20 流密码（Salsa20 core）
 * - Poly1305 一次性 MAC（移植自 tweetnacl-js 的 poly1305 类，源算法 floodyberry/poly1305-donna）
 * - secretbox（XSalsa20-Poly1305）
 * - box.after / box.open.after
 *
 * 来源：https://github.com/dchest/tweetnacl-js（nacl-fast.js），MIT / public domain。
 * ArkTS 适配（编译限制与修正）：
 * - 无嵌套函数：全部辅助函数提到模块级；
 * - 无 any/unknown：全部显式类型；
 * - car25519 采用 tweetnacl-js 1.0.3 写法（v = o[i] + c + 65535）；
 * - fMul 的高位折叠为 t[v] += 38 * t[v+16]（v = 0..14）；
 * - HSalsa20 输出为原始 x 字（不做 j 加法），取 x0,x5,x10,x15,x6,x7,x8,x9。
 *
 * 验证：RV-01 在 API 26 模拟器上与 Node tweetnacl 逐字节一致（12/12）；
 * M0-04 用固定向量回归（entry/src/test、entry/src/ohosTest），Poly1305 另用 RFC 8439 §2.5.2 独立向量交叉验证。
 * Poly1305 逐行复核记录见 docs/技术设计.md 第 10 节。
 */

// ============================================================
// Constants
// ============================================================

export const BOX_NONCE_LENGTH: number = 24;
export const BOX_OVERHEAD_LENGTH: number = 16;
export const SECRETBOX_OVERHEAD_LENGTH: number = 16;

// "expand 32-byte k"
const SIGMA: Uint8Array = new Uint8Array(
  [101, 120, 112, 97, 110, 100, 32, 51, 50, 45, 98, 121, 116, 101, 32, 107]
);

// ============================================================
// Field arithmetic (GF(2^255-19)) — tweetnacl-js core
// ============================================================

function gf(init?: number[]): Float64Array {
  const r = new Float64Array(16);
  if (init) {
    for (let i = 0; i < init.length; i++) {
      r[i] = init[i];
    }
  }
  return r;
}

// tweetnacl-js 1.0.3 car25519
function car25519(o: Float64Array): void {
  let v: number;
  let c = 1;
  for (let i = 0; i < 16; i++) {
    v = o[i] + c + 65535;
    c = Math.floor(v / 65536);
    o[i] = v - c * 65536;
  }
  o[0] += c - 1 + 37 * (c - 1);
}

function sel25519(p: Float64Array, q: Float64Array, b: number): void {
  let t: number;
  const c = ~(b - 1);
  for (let i = 0; i < 16; i++) {
    t = c & (p[i] ^ q[i]);
    p[i] ^= t;
    q[i] ^= t;
  }
}

function pack25519(o: Uint8Array, n: Float64Array): void {
  const m = gf();
  const t = gf();
  for (let i = 0; i < 16; i++) {
    t[i] = n[i];
  }
  car25519(t);
  car25519(t);
  car25519(t);
  for (let j = 0; j < 2; j++) {
    m[0] = t[0] - 0xffed;
    for (let i = 1; i < 15; i++) {
      m[i] = t[i] - 0xffff - ((m[i - 1] >> 16) & 1);
      m[i - 1] &= 0xffff;
    }
    m[15] = t[15] - 0x7fff - ((m[14] >> 16) & 1);
    const b = (m[15] >> 16) & 1;
    m[14] &= 0xffff;
    sel25519(t, m, 1 - b);
  }
  for (let i = 0; i < 16; i++) {
    o[2 * i] = t[i] & 0xff;
    o[2 * i + 1] = t[i] >> 8;
  }
}

function unpack25519(o: Float64Array, n: Uint8Array): void {
  for (let i = 0; i < 16; i++) {
    o[i] = n[2 * i] + (n[2 * i + 1] << 8);
  }
  o[15] &= 0x7fff;
}

function fAdd(o: Float64Array, a: Float64Array, b: Float64Array): void {
  for (let i = 0; i < 16; i++) {
    o[i] = a[i] + b[i];
  }
}

function fSub(o: Float64Array, a: Float64Array, b: Float64Array): void {
  for (let i = 0; i < 16; i++) {
    o[i] = a[i] - b[i];
  }
}

function fMul(o: Float64Array, a: Float64Array, b: Float64Array): void {
  const t = new Float64Array(31);
  for (let i = 0; i < 16; i++) {
    for (let j = 0; j < 16; j++) {
      t[i + j] += a[i] * b[j];
    }
  }
  // tweetnacl-js 1.0.3: fold high coefficients into low
  for (let v = 0; v < 15; v++) {
    t[v] += 38 * t[v + 16];
  }
  for (let i = 0; i < 16; i++) {
    o[i] = t[i];
  }
  car25519(o);
  car25519(o);
}

function fSquare(o: Float64Array, a: Float64Array): void {
  fMul(o, a, a);
}

function inv25519(o: Float64Array, inp: Float64Array): void {
  const c = gf();
  for (let a = 0; a < 16; a++) {
    c[a] = inp[a];
  }
  for (let a = 253; a >= 0; a--) {
    fSquare(c, c);
    if (a !== 2 && a !== 4) {
      fMul(c, c, inp);
    }
  }
  for (let a = 0; a < 16; a++) {
    o[a] = c[a];
  }
}

// X25519 scalar multiplication (curve25519)
export function scalarmult(q: Uint8Array, n: Uint8Array, p: Uint8Array): void {
  const z = new Uint8Array(32);
  for (let i = 0; i < 31; i++) {
    z[i] = n[i];
  }
  z[31] = (n[31] & 127) | 64;
  z[0] &= 248;

  const b = gf();
  const a = gf();
  const c = gf();
  const d = gf();
  const e = gf();
  const f = gf();

  unpack25519(b, p);
  const x = gf();
  for (let i = 0; i < 16; i++) {
    x[i] = b[i];
    a[i] = 0;
    d[i] = 0;
  }
  a[0] = 1;
  d[0] = 1;

  for (let i = 254; i >= 0; i--) {
    const r = (z[Math.trunc(i / 8)] >> (i & 7)) & 1;
    sel25519(a, b, r);
    sel25519(c, d, r);
    fAdd(e, a, c);
    fSub(a, a, c);
    fAdd(c, b, d);
    fSub(b, b, d);
    fSquare(d, e);
    fSquare(f, a);
    fMul(a, c, a);
    fMul(c, b, e);
    fAdd(e, a, c);
    fSub(a, a, c);
    fSquare(b, a);
    fSub(c, d, f);
    fMul(a, c, gf([0xdb41, 1]));
    fAdd(a, a, d);
    fMul(c, c, a);
    fMul(a, d, f);
    fMul(d, b, x);
    fSquare(b, e);
    sel25519(a, b, r);
    sel25519(c, d, r);
  }
  inv25519(c, c);
  fMul(a, a, c);
  pack25519(q, a);
}

// ============================================================
// Salsa20 core / HSalsa20
// ============================================================

function ld32(x: Uint8Array, i: number): number {
  return x[i] | (x[i + 1] << 8) | (x[i + 2] << 16) | (x[i + 3] << 24);
}

function st32(x: Uint8Array, i: number, v: number): void {
  const u = v >>> 0;
  x[i] = u & 0xff;
  x[i + 1] = (u >> 8) & 0xff;
  x[i + 2] = (u >> 16) & 0xff;
  x[i + 3] = (u >> 24) & 0xff;
}

function rotl(x: number, n: number): number {
  return (x << n) | (x >>> (32 - n));
}

// Salsa20 core with final state addition (tweetnacl-js core_salsa20)
export function coreSalsa20(o: Uint8Array, p: Uint8Array, k: Uint8Array, c: Uint8Array): void {
  const j0 = ld32(c, 0);
  const j1 = ld32(k, 0);
  const j2 = ld32(k, 4);
  const j3 = ld32(k, 8);
  const j4 = ld32(k, 12);
  const j5 = ld32(c, 4);
  const j6 = ld32(p, 0);
  const j7 = ld32(p, 4);
  const j8 = ld32(p, 8);
  const j9 = ld32(p, 12);
  const j10 = ld32(c, 8);
  const j11 = ld32(k, 16);
  const j12 = ld32(k, 20);
  const j13 = ld32(k, 24);
  const j14 = ld32(k, 28);
  const j15 = ld32(c, 12);

  let x0 = j0, x1 = j1, x2 = j2, x3 = j3;
  let x4 = j4, x5 = j5, x6 = j6, x7 = j7;
  let x8 = j8, x9 = j9, x10 = j10, x11 = j11;
  let x12 = j12, x13 = j13, x14 = j14, x15 = j15;

  for (let i = 0; i < 20; i += 2) {
    x4 ^= rotl(x0 + x12, 7); x8 ^= rotl(x4 + x0, 9);
    x12 ^= rotl(x8 + x4, 13); x0 ^= rotl(x12 + x8, 18);
    x9 ^= rotl(x5 + x1, 7); x13 ^= rotl(x9 + x5, 9);
    x1 ^= rotl(x13 + x9, 13); x5 ^= rotl(x1 + x13, 18);
    x14 ^= rotl(x10 + x6, 7); x2 ^= rotl(x14 + x10, 9);
    x6 ^= rotl(x2 + x14, 13); x10 ^= rotl(x6 + x2, 18);
    x3 ^= rotl(x15 + x11, 7); x7 ^= rotl(x3 + x15, 9);
    x11 ^= rotl(x7 + x3, 13); x15 ^= rotl(x11 + x7, 18);
    x1 ^= rotl(x0 + x3, 7); x2 ^= rotl(x1 + x0, 9);
    x3 ^= rotl(x2 + x1, 13); x0 ^= rotl(x3 + x2, 18);
    x6 ^= rotl(x5 + x4, 7); x7 ^= rotl(x6 + x5, 9);
    x4 ^= rotl(x7 + x6, 13); x5 ^= rotl(x4 + x7, 18);
    x11 ^= rotl(x10 + x9, 7); x8 ^= rotl(x11 + x10, 9);
    x9 ^= rotl(x8 + x11, 13); x10 ^= rotl(x9 + x8, 18);
    x12 ^= rotl(x15 + x14, 7); x13 ^= rotl(x12 + x15, 9);
    x14 ^= rotl(x13 + x12, 13); x15 ^= rotl(x14 + x13, 18);
  }

  st32(o, 0, x0 + j0); st32(o, 4, x1 + j1);
  st32(o, 8, x2 + j2); st32(o, 12, x3 + j3);
  st32(o, 16, x4 + j4); st32(o, 20, x5 + j5);
  st32(o, 24, x6 + j6); st32(o, 28, x7 + j7);
  st32(o, 32, x8 + j8); st32(o, 36, x9 + j9);
  st32(o, 40, x10 + j10); st32(o, 44, x11 + j11);
  st32(o, 48, x12 + j12); st32(o, 52, x13 + j13);
  st32(o, 56, x14 + j14); st32(o, 60, x15 + j15);
}

// HSalsa20 core — RAW output (no j addition), selected words
export function hsalsa20(out: Uint8Array, p: Uint8Array, k: Uint8Array): void {
  const j0 = ld32(SIGMA, 0);
  const j1 = ld32(k, 0);
  const j2 = ld32(k, 4);
  const j3 = ld32(k, 8);
  const j4 = ld32(k, 12);
  const j5 = ld32(SIGMA, 4);
  const j6 = ld32(p, 0);
  const j7 = ld32(p, 4);
  const j8 = ld32(p, 8);
  const j9 = ld32(p, 12);
  const j10 = ld32(SIGMA, 8);
  const j11 = ld32(k, 16);
  const j12 = ld32(k, 20);
  const j13 = ld32(k, 24);
  const j14 = ld32(k, 28);
  const j15 = ld32(SIGMA, 12);

  let x0 = j0, x1 = j1, x2 = j2, x3 = j3;
  let x4 = j4, x5 = j5, x6 = j6, x7 = j7;
  let x8 = j8, x9 = j9, x10 = j10, x11 = j11;
  let x12 = j12, x13 = j13, x14 = j14, x15 = j15;

  for (let i = 0; i < 20; i += 2) {
    x4 ^= rotl(x0 + x12, 7); x8 ^= rotl(x4 + x0, 9);
    x12 ^= rotl(x8 + x4, 13); x0 ^= rotl(x12 + x8, 18);
    x9 ^= rotl(x5 + x1, 7); x13 ^= rotl(x9 + x5, 9);
    x1 ^= rotl(x13 + x9, 13); x5 ^= rotl(x1 + x13, 18);
    x14 ^= rotl(x10 + x6, 7); x2 ^= rotl(x14 + x10, 9);
    x6 ^= rotl(x2 + x14, 13); x10 ^= rotl(x6 + x2, 18);
    x3 ^= rotl(x15 + x11, 7); x7 ^= rotl(x3 + x15, 9);
    x11 ^= rotl(x7 + x3, 13); x15 ^= rotl(x11 + x7, 18);
    x1 ^= rotl(x0 + x3, 7); x2 ^= rotl(x1 + x0, 9);
    x3 ^= rotl(x2 + x1, 13); x0 ^= rotl(x3 + x2, 18);
    x6 ^= rotl(x5 + x4, 7); x7 ^= rotl(x6 + x5, 9);
    x4 ^= rotl(x7 + x6, 13); x5 ^= rotl(x4 + x7, 18);
    x11 ^= rotl(x10 + x9, 7); x8 ^= rotl(x11 + x10, 9);
    x9 ^= rotl(x8 + x11, 13); x10 ^= rotl(x9 + x8, 18);
    x12 ^= rotl(x15 + x14, 7); x13 ^= rotl(x12 + x15, 9);
    x14 ^= rotl(x13 + x12, 13); x15 ^= rotl(x14 + x13, 18);
  }

  st32(out, 0, x0); st32(out, 4, x5);
  st32(out, 8, x10); st32(out, 12, x15);
  st32(out, 16, x6); st32(out, 20, x7);
  st32(out, 24, x8); st32(out, 28, x9);
}

// ============================================================
// XSalsa20 stream
// ============================================================

// Salsa20 stream XOR (tweetnacl-js crypto_stream_salsa20_xor), 8-byte nonce
export function salsa20Xor(c: Uint8Array, cpos: number, m: Uint8Array, mpos: number, b: number, n: Uint8Array, k: Uint8Array): void {
  const z = new Uint8Array(16);
  const x = new Uint8Array(64);
  let u: number;
  if (b === 0) {
    return;
  }
  for (let i = 0; i < 16; i++) {
    z[i] = 0;
  }
  for (let i = 0; i < 8; i++) {
    z[i] = n[i];
  }
  let remaining = b;
  let cp = cpos;
  let mp = mpos;
  while (remaining >= 64) {
    coreSalsa20(x, z, k, SIGMA);
    for (let i = 0; i < 64; i++) {
      c[cp + i] = m[mp + i] ^ x[i];
    }
    u = 1;
    for (let i = 8; i < 16; i++) {
      u = z[i] + u;
      z[i] = u & 0xff;
      u >>>= 8;
    }
    remaining -= 64;
    cp += 64;
    mp += 64;
  }
  if (remaining > 0) {
    coreSalsa20(x, z, k, SIGMA);
    for (let i = 0; i < remaining; i++) {
      c[cp + i] = m[mp + i] ^ x[i];
    }
  }
}

// XSalsa20 stream XOR: hsalsa20 subkey + salsa20 with nonce[16..24]
export function xsalsa20Xor(c: Uint8Array, cpos: number, m: Uint8Array, mpos: number, b: number, n: Uint8Array, k: Uint8Array): void {
  const z = new Uint8Array(16);
  const subkey = new Uint8Array(32);
  hsalsa20(subkey, n, k);
  for (let i = 0; i < 16; i++) {
    z[i] = n[i + 16];
  }
  salsa20Xor(c, cpos, m, mpos, b, z, subkey);
}

// XSalsa20 stream (for poly1305 key generation): writes zeros XOR stream
function xsalsa20Stream(c: Uint8Array, cpos: number, b: number, n: Uint8Array, k: Uint8Array): void {
  const zeros = new Uint8Array(b);
  xsalsa20Xor(c, cpos, zeros, 0, b, n, k);
}

// ============================================================
// Poly1305 (tweetnacl-js poly1305 class port, floodyberry poly1305-donna)
// ============================================================

class Poly1305State {
  buffer: Uint8Array = new Uint8Array(16);
  r: Uint16Array = new Uint16Array(10);
  h: Uint16Array = new Uint16Array(10);
  pad: Uint16Array = new Uint16Array(8);
  leftover: number = 0;
  fin: number = 0;

  constructor(key: Uint8Array) {
    let t0: number;
    let t1: number;
    let t2: number;
    let t3: number;
    let t4: number;
    let t5: number;
    let t6: number;
    let t7: number;

    t0 = key[0] & 0xff | (key[1] & 0xff) << 8;
    this.r[0] = t0 & 0x1fff;
    t1 = key[2] & 0xff | (key[3] & 0xff) << 8;
    this.r[1] = ((t0 >>> 13) | (t1 << 3)) & 0x1fff;
    t2 = key[4] & 0xff | (key[5] & 0xff) << 8;
    this.r[2] = ((t1 >>> 10) | (t2 << 6)) & 0x1f03;
    t3 = key[6] & 0xff | (key[7] & 0xff) << 8;
    this.r[3] = ((t2 >>> 7) | (t3 << 9)) & 0x1fff;
    t4 = key[8] & 0xff | (key[9] & 0xff) << 8;
    this.r[4] = ((t3 >>> 4) | (t4 << 12)) & 0x00ff;
    this.r[5] = (t4 >>> 1) & 0x1ffe;
    t5 = key[10] & 0xff | (key[11] & 0xff) << 8;
    this.r[6] = ((t4 >>> 14) | (t5 << 2)) & 0x1fff;
    t6 = key[12] & 0xff | (key[13] & 0xff) << 8;
    this.r[7] = ((t5 >>> 11) | (t6 << 5)) & 0x1f81;
    t7 = key[14] & 0xff | (key[15] & 0xff) << 8;
    this.r[8] = ((t6 >>> 8) | (t7 << 8)) & 0x1fff;
    this.r[9] = (t7 >>> 5) & 0x007f;

    this.pad[0] = key[16] & 0xff | (key[17] & 0xff) << 8;
    this.pad[1] = key[18] & 0xff | (key[19] & 0xff) << 8;
    this.pad[2] = key[20] & 0xff | (key[21] & 0xff) << 8;
    this.pad[3] = key[22] & 0xff | (key[23] & 0xff) << 8;
    this.pad[4] = key[24] & 0xff | (key[25] & 0xff) << 8;
    this.pad[5] = key[26] & 0xff | (key[27] & 0xff) << 8;
    this.pad[6] = key[28] & 0xff | (key[29] & 0xff) << 8;
    this.pad[7] = key[30] & 0xff | (key[31] & 0xff) << 8;
  }

  blocks(m: Uint8Array, mpos: number, bytes: number): void {
    const hibit = this.fin ? 0 : (1 << 11);
    let t0: number, t1: number, t2: number, t3: number;
    let t4: number, t5: number, t6: number, t7: number, c: number;
    let d0: number, d1: number, d2: number, d3: number, d4: number;
    let d5: number, d6: number, d7: number, d8: number, d9: number;

    let h0 = this.h[0], h1 = this.h[1], h2 = this.h[2], h3 = this.h[3], h4 = this.h[4];
    let h5 = this.h[5], h6 = this.h[6], h7 = this.h[7], h8 = this.h[8], h9 = this.h[9];

    const r0 = this.r[0], r1 = this.r[1], r2 = this.r[2], r3 = this.r[3], r4 = this.r[4];
    const r5 = this.r[5], r6 = this.r[6], r7 = this.r[7], r8 = this.r[8], r9 = this.r[9];

    let mp = mpos;
    let rem = bytes;

    while (rem >= 16) {
      t0 = m[mp + 0] & 0xff | (m[mp + 1] & 0xff) << 8; h0 += t0 & 0x1fff;
      t1 = m[mp + 2] & 0xff | (m[mp + 3] & 0xff) << 8; h1 += ((t0 >>> 13) | (t1 << 3)) & 0x1fff;
      t2 = m[mp + 4] & 0xff | (m[mp + 5] & 0xff) << 8; h2 += ((t1 >>> 10) | (t2 << 6)) & 0x1fff;
      t3 = m[mp + 6] & 0xff | (m[mp + 7] & 0xff) << 8; h3 += ((t2 >>> 7) | (t3 << 9)) & 0x1fff;
      t4 = m[mp + 8] & 0xff | (m[mp + 9] & 0xff) << 8; h4 += ((t3 >>> 4) | (t4 << 12)) & 0x1fff;
      h5 += (t4 >>> 1) & 0x1fff;
      t5 = m[mp + 10] & 0xff | (m[mp + 11] & 0xff) << 8; h6 += ((t4 >>> 14) | (t5 << 2)) & 0x1fff;
      t6 = m[mp + 12] & 0xff | (m[mp + 13] & 0xff) << 8; h7 += ((t5 >>> 11) | (t6 << 5)) & 0x1fff;
      t7 = m[mp + 14] & 0xff | (m[mp + 15] & 0xff) << 8; h8 += ((t6 >>> 8) | (t7 << 8)) & 0x1fff;
      h9 += (t7 >>> 5) | hibit;

      c = 0;

      d0 = c;
      d0 += h0 * r0;
      d0 += h1 * (5 * r9);
      d0 += h2 * (5 * r8);
      d0 += h3 * (5 * r7);
      d0 += h4 * (5 * r6);
      c = (d0 >>> 13); d0 &= 0x1fff;
      d0 += h5 * (5 * r5);
      d0 += h6 * (5 * r4);
      d0 += h7 * (5 * r3);
      d0 += h8 * (5 * r2);
      d0 += h9 * (5 * r1);
      c += (d0 >>> 13); d0 &= 0x1fff;

      d1 = c;
      d1 += h0 * r1;
      d1 += h1 * r0;
      d1 += h2 * (5 * r9);
      d1 += h3 * (5 * r8);
      d1 += h4 * (5 * r7);
      c = (d1 >>> 13); d1 &= 0x1fff;
      d1 += h5 * (5 * r6);
      d1 += h6 * (5 * r5);
      d1 += h7 * (5 * r4);
      d1 += h8 * (5 * r3);
      d1 += h9 * (5 * r2);
      c += (d1 >>> 13); d1 &= 0x1fff;

      d2 = c;
      d2 += h0 * r2;
      d2 += h1 * r1;
      d2 += h2 * r0;
      d2 += h3 * (5 * r9);
      d2 += h4 * (5 * r8);
      c = (d2 >>> 13); d2 &= 0x1fff;
      d2 += h5 * (5 * r7);
      d2 += h6 * (5 * r6);
      d2 += h7 * (5 * r5);
      d2 += h8 * (5 * r4);
      d2 += h9 * (5 * r3);
      c += (d2 >>> 13); d2 &= 0x1fff;

      d3 = c;
      d3 += h0 * r3;
      d3 += h1 * r2;
      d3 += h2 * r1;
      d3 += h3 * r0;
      d3 += h4 * (5 * r9);
      c = (d3 >>> 13); d3 &= 0x1fff;
      d3 += h5 * (5 * r8);
      d3 += h6 * (5 * r7);
      d3 += h7 * (5 * r6);
      d3 += h8 * (5 * r5);
      d3 += h9 * (5 * r4);
      c += (d3 >>> 13); d3 &= 0x1fff;

      d4 = c;
      d4 += h0 * r4;
      d4 += h1 * r3;
      d4 += h2 * r2;
      d4 += h3 * r1;
      d4 += h4 * r0;
      c = (d4 >>> 13); d4 &= 0x1fff;
      d4 += h5 * (5 * r9);
      d4 += h6 * (5 * r8);
      d4 += h7 * (5 * r7);
      d4 += h8 * (5 * r6);
      d4 += h9 * (5 * r5);
      c += (d4 >>> 13); d4 &= 0x1fff;

      d5 = c;
      d5 += h0 * r5;
      d5 += h1 * r4;
      d5 += h2 * r3;
      d5 += h3 * r2;
      d5 += h4 * r1;
      c = (d5 >>> 13); d5 &= 0x1fff;
      d5 += h5 * r0;
      d5 += h6 * (5 * r9);
      d5 += h7 * (5 * r8);
      d5 += h8 * (5 * r7);
      d5 += h9 * (5 * r6);
      c += (d5 >>> 13); d5 &= 0x1fff;

      d6 = c;
      d6 += h0 * r6;
      d6 += h1 * r5;
      d6 += h2 * r4;
      d6 += h3 * r3;
      d6 += h4 * r2;
      c = (d6 >>> 13); d6 &= 0x1fff;
      d6 += h5 * r1;
      d6 += h6 * r0;
      d6 += h7 * (5 * r9);
      d6 += h8 * (5 * r8);
      d6 += h9 * (5 * r7);
      c += (d6 >>> 13); d6 &= 0x1fff;

      d7 = c;
      d7 += h0 * r7;
      d7 += h1 * r6;
      d7 += h2 * r5;
      d7 += h3 * r4;
      d7 += h4 * r3;
      c = (d7 >>> 13); d7 &= 0x1fff;
      d7 += h5 * r2;
      d7 += h6 * r1;
      d7 += h7 * r0;
      d7 += h8 * (5 * r9);
      d7 += h9 * (5 * r8);
      c += (d7 >>> 13); d7 &= 0x1fff;

      d8 = c;
      d8 += h0 * r8;
      d8 += h1 * r7;
      d8 += h2 * r6;
      d8 += h3 * r5;
      d8 += h4 * r4;
      c = (d8 >>> 13); d8 &= 0x1fff;
      d8 += h5 * r3;
      d8 += h6 * r2;
      d8 += h7 * r1;
      d8 += h8 * r0;
      d8 += h9 * (5 * r9);
      c += (d8 >>> 13); d8 &= 0x1fff;

      d9 = c;
      d9 += h0 * r9;
      d9 += h1 * r8;
      d9 += h2 * r7;
      d9 += h3 * r6;
      d9 += h4 * r5;
      c = (d9 >>> 13); d9 &= 0x1fff;
      d9 += h5 * r4;
      d9 += h6 * r3;
      d9 += h7 * r2;
      d9 += h8 * r1;
      d9 += h9 * r0;
      c += (d9 >>> 13); d9 &= 0x1fff;

      c = ((c << 2) + c) | 0;
      c = (c + d0) | 0;
      d0 = c & 0x1fff;
      c = (c >>> 13);
      d1 += c;

      h0 = d0; h1 = d1; h2 = d2; h3 = d3; h4 = d4;
      h5 = d5; h6 = d6; h7 = d7; h8 = d8; h9 = d9;

      mp += 16;
      rem -= 16;
    }

    this.h[0] = h0; this.h[1] = h1; this.h[2] = h2; this.h[3] = h3; this.h[4] = h4;
    this.h[5] = h5; this.h[6] = h6; this.h[7] = h7; this.h[8] = h8; this.h[9] = h9;
  }

  finish(mac: Uint8Array, macpos: number): void {
    const g = new Uint16Array(10);
    let c: number;
    let mask: number;
    let f: number;
    let i: number;

    if (this.leftover) {
      i = this.leftover;
      this.buffer[i++] = 1;
      for (; i < 16; i++) {
        this.buffer[i] = 0;
      }
      this.fin = 1;
      this.blocks(this.buffer, 0, 16);
    }

    c = this.h[1] >>> 13;
    this.h[1] &= 0x1fff;
    for (i = 2; i < 10; i++) {
      this.h[i] += c;
      c = this.h[i] >>> 13;
      this.h[i] &= 0x1fff;
    }
    this.h[0] += (c * 5);
    c = this.h[0] >>> 13;
    this.h[0] &= 0x1fff;
    this.h[1] += c;
    c = this.h[1] >>> 13;
    this.h[1] &= 0x1fff;
    this.h[2] += c;

    g[0] = this.h[0] + 5;
    c = g[0] >>> 13;
    g[0] &= 0x1fff;
    for (i = 1; i < 10; i++) {
      g[i] = this.h[i] + c;
      c = g[i] >>> 13;
      g[i] &= 0x1fff;
    }
    g[9] -= (1 << 13);

    mask = (c ^ 1) - 1;
    for (i = 0; i < 10; i++) {
      g[i] &= mask;
    }
    mask = ~mask;
    for (i = 0; i < 10; i++) {
      this.h[i] = (this.h[i] & mask) | g[i];
    }

    this.h[0] = ((this.h[0]) | (this.h[1] << 13)) & 0xffff;
    this.h[1] = ((this.h[1] >>> 3) | (this.h[2] << 10)) & 0xffff;
    this.h[2] = ((this.h[2] >>> 6) | (this.h[3] << 7)) & 0xffff;
    this.h[3] = ((this.h[3] >>> 9) | (this.h[4] << 4)) & 0xffff;
    this.h[4] = ((this.h[4] >>> 12) | (this.h[5] << 1) | (this.h[6] << 14)) & 0xffff;
    this.h[5] = ((this.h[6] >>> 2) | (this.h[7] << 11)) & 0xffff;
    this.h[6] = ((this.h[7] >>> 5) | (this.h[8] << 8)) & 0xffff;
    this.h[7] = ((this.h[8] >>> 8) | (this.h[9] << 5)) & 0xffff;

    f = this.h[0] + this.pad[0];
    this.h[0] = f & 0xffff;
    for (i = 1; i < 8; i++) {
      f = (((this.h[i] + this.pad[i]) | 0) + (f >>> 16)) | 0;
      this.h[i] = f & 0xffff;
    }

    mac[macpos + 0] = (this.h[0] >>> 0) & 0xff;
    mac[macpos + 1] = (this.h[0] >>> 8) & 0xff;
    mac[macpos + 2] = (this.h[1] >>> 0) & 0xff;
    mac[macpos + 3] = (this.h[1] >>> 8) & 0xff;
    mac[macpos + 4] = (this.h[2] >>> 0) & 0xff;
    mac[macpos + 5] = (this.h[2] >>> 8) & 0xff;
    mac[macpos + 6] = (this.h[3] >>> 0) & 0xff;
    mac[macpos + 7] = (this.h[3] >>> 8) & 0xff;
    mac[macpos + 8] = (this.h[4] >>> 0) & 0xff;
    mac[macpos + 9] = (this.h[4] >>> 8) & 0xff;
    mac[macpos + 10] = (this.h[5] >>> 0) & 0xff;
    mac[macpos + 11] = (this.h[5] >>> 8) & 0xff;
    mac[macpos + 12] = (this.h[6] >>> 0) & 0xff;
    mac[macpos + 13] = (this.h[6] >>> 8) & 0xff;
    mac[macpos + 14] = (this.h[7] >>> 0) & 0xff;
    mac[macpos + 15] = (this.h[7] >>> 8) & 0xff;
  }

  update(m: Uint8Array, mpos: number, bytes: number): void {
    let want: number;
    let mp = mpos;
    let rem = bytes;

    if (this.leftover) {
      want = 16 - this.leftover;
      if (want > rem) {
        want = rem;
      }
      for (let i = 0; i < want; i++) {
        this.buffer[this.leftover + i] = m[mp + i];
      }
      rem -= want;
      mp += want;
      this.leftover += want;
      if (this.leftover < 16) {
        return;
      }
      this.blocks(this.buffer, 0, 16);
      this.leftover = 0;
    }

    if (rem >= 16) {
      want = rem - (rem % 16);
      this.blocks(m, mp, want);
      mp += want;
      rem -= want;
    }

    if (rem > 0) {
      for (let i = 0; i < rem; i++) {
        this.buffer[this.leftover + i] = m[mp + i];
      }
      this.leftover += rem;
    }
  }
}

// One-time authentication
export function onetimeauth(out: Uint8Array, outpos: number, m: Uint8Array, mpos: number, n: number, k: Uint8Array): void {
  const s = new Poly1305State(k);
  s.update(m, mpos, n);
  s.finish(out, outpos);
}

// Constant-time 16-byte compare
function verify16(h: Uint8Array, hpos: number, x: Uint8Array, xpos: number): boolean {
  let d = 0;
  for (let i = 0; i < 16; i++) {
    d |= h[hpos + i] ^ x[xpos + i];
  }
  return d === 0;
}

// ============================================================
// Box / secretbox
// ============================================================

// NaCl box.before: X25519 DH + HSalsa20
export function boxBefore(theirPublicKey: Uint8Array, mySecretKey: Uint8Array): Uint8Array {
  const s = new Uint8Array(32);
  scalarmult(s, mySecretKey, theirPublicKey);
  const out = new Uint8Array(32);
  const zeros16 = new Uint8Array(16);
  hsalsa20(out, zeros16, s);
  return out;
}

// X25519 public key from secret key
export function scalarMultBase(secretKey: Uint8Array): Uint8Array {
  const pk = new Uint8Array(32);
  const basepoint = new Uint8Array(32);
  basepoint[0] = 9;
  scalarmult(pk, secretKey, basepoint);
  return pk;
}

// secretbox: XSalsa20-Poly1305 encrypt
// Output layout: 16-byte MAC ‖ ciphertext. Input message m is plaintext.
export function secretbox(m: Uint8Array, n: Uint8Array, k: Uint8Array): Uint8Array {
  const d = m.length;
  const c = new Uint8Array(d + 16);
  // crypto_stream_xor(c, 0, m, 0, d+32... wait: tweetnacl secretbox:
  // c has d bytes. crypto_stream_xor(c,0,m,0,d,n,k) then onetimeauth(c,16,c,32,d-32,c)
  // Actually: c = ciphertext buffer of length d (32 + (d-32))
  // The poly1305 key is the FIRST 32 bytes of the stream (which XOR into c[0..31] = 0 initially... no)
  //
  // tweetnacl:
  // function crypto_secretbox(c,m,d,n,k) {
  //   if (d < 32) return -1;
  //   crypto_stream_xor(c,0,m,0,d,n,k);
  //   crypto_onetimeauth(c, 16, c, 32, d - 32, c);
  //   for (i = 0; i < 16; i++) c[i] = 0;
  // }
  // m has d bytes where the first 32 are ZEROS (caller must zero-pad message)
  // Output: c[0..15]=0, c[16..31]=MAC, c[32..d-1]=ciphertext
  //
  // In practice: message buffer = 32 zero bytes ‖ plaintext. Output length = 32 + plaintext.length.
  // The 16-byte overhead comes from the caller zeroing c[0..15] and keeping c[16..31]=MAC.
  //
  // Correct usage from box():
  //   var c = new Uint8Array(32 + m.length);
  //   crypto_box_afternm(c, m, m.length + 32, n, k);  // m must be 32 zero bytes ‖ plaintext
  const full = new Uint8Array(d + 32);
  full.set(m, 32);
  const cc = new Uint8Array(d + 32);
  xsalsa20Xor(cc, 0, full, 0, d + 32, n, k);
  onetimeauth(cc, 16, cc, 32, d, cc);
  for (let i = 0; i < 16; i++) {
    cc[i] = 0;
  }
  // Return MAC ‖ ciphertext (16 + d bytes), which matches NaCl box format (minus nonce)
  const out = new Uint8Array(16 + d);
  out.set(cc.subarray(16, 32), 0);      // MAC
  out.set(cc.subarray(32), 16);          // ciphertext
  return out;
}

// secretbox.open: returns plaintext or null on MAC failure
export function secretboxOpen(box: Uint8Array, n: Uint8Array, k: Uint8Array): Uint8Array | null {
  const d = box.length;
  if (d < 16) {
    return null;
  }
  // Poly1305 key = pure stream[0..31]
  const polyKey = new Uint8Array(32);
  xsalsa20Stream(polyKey, 0, 32, n, k);

  // Compute MAC over ciphertext (box[16..]) and compare with box[0..15]
  const cipherText = new Uint8Array(d - 16);
  cipherText.set(box.subarray(16));
  const computedMac = new Uint8Array(16);
  onetimeauth(computedMac, 0, cipherText, 0, cipherText.length, polyKey);
  if (!verify16(box, 0, computedMac, 0)) {
    return null;
  }

  // Decrypt: plaintext = ciphertext XOR stream[32..]
  const fullIn = new Uint8Array(32 + cipherText.length);
  fullIn.set(cipherText, 32);
  const fullOut = new Uint8Array(32 + cipherText.length);
  xsalsa20Xor(fullOut, 0, fullIn, 0, 32 + cipherText.length, n, k);
  const plaintext = new Uint8Array(cipherText.length);
  plaintext.set(fullOut.subarray(32));
  return plaintext;
}

// NaCl box.after: secretbox with precomputed shared key
// Output: 16-byte MAC ‖ ciphertext (nonce prefix added by caller per Orca protocol)
export function boxAfter(m: Uint8Array, n: Uint8Array, sharedKey: Uint8Array): Uint8Array {
  return secretbox(m, n, sharedKey);
}

// NaCl box.open.after: returns plaintext or null
export function boxOpenAfter(ciphertextWithMac: Uint8Array, n: Uint8Array, sharedKey: Uint8Array): Uint8Array | null {
  return secretboxOpen(ciphertextWithMac, n, sharedKey);
}
