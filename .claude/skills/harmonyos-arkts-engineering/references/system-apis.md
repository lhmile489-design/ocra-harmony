# 系统工程 API 参考：网络 / 文件 / 持久化 / Worker

> 本文件为 `harmonyos-arkts-engineering/SKILL.md` 的补充，覆盖常用系统 API 的完整用法。
> 纯语言语法（Date 计算、时间格式化等）见 `arkts-grammar-standards`。

---

## 1. 网络状态查询（connection）

```typescript
// 来源：网络状态信息查询/entry/src/main/ets/utils/NetworkUtil.ets
import { connection } from '@kit.NetworkKit';

connection.getDefaultNet().then((netHandle) => {
  if (netHandle.netId === 0) {
    // netId === 0 = 无网络连接（必须先判断，否则后续调用报错）
    return;
  }
  connection.getNetCapabilities(netHandle, (err, caps) => {
    // 网络承载类型
    const bearerType = caps.bearerTypes[0];
    // connection.NetBearType.BEARER_WIFI / BEARER_CELLULAR / BEARER_ETHERNET / BEARER_VPN

    // 上/下行带宽（kb/s）
    const upBandwidth = caps.linkUpBandwidthKbps;
    const downBandwidth = caps.linkDownBandwidthKbps;

    // 同步获取 IP / 网卡 / 路由（在异步回调内调用）
    const props = connection.getConnectionPropertiesSync(netHandle);
    const ip = props.linkAddresses[0]?.address.address;
    const interfaceName = props.interfaceName;   // 'wlan0' / 'eth0' 等
    const mtu = props.mtu;
  });
});
```

**权限**：`module.json5` 中声明 `ohos.permission.GET_NETWORK_INFO`

**常见陷阱**：
- `netId === 0` 时调用 `getNetCapabilities` 会报错，必须先判断
- `getConnectionPropertiesSync` 是同步 API，但必须在异步 `getNetCapabilities` 回调内调用（依赖有效 netHandle）
- `bearerTypes` 是数组，可能有多个承载类型，通常取 `[0]`

---

## 2. ZIP 压缩/解压（zlib）

### 2.1 主线程（小文件）

```typescript
// 来源：解压Zip文件/entry/src/main/ets/pages/UnzipPage.ets
import zlib from '@ohos.zlib';
import fs from '@ohos.file.fs';

const options: zlib.Options = {
  level: zlib.CompressLevel.COMPRESS_LEVEL_DEFAULT_COMPRESSION
};

// 压缩目录为 ZIP
zlib.compressFile(sourceDirPath, outZipPath, options, (errData) => {
  if (errData) console.error(`压缩失败: ${errData.message}`);
});

// 解压 ZIP 到目录（目标目录必须提前存在）
fs.mkdirSync(outDirPath);   // 确保目录存在
zlib.decompressFile(inZipPath, outDirPath, options, (errData) => {
  if (errData) console.error(`解压失败: ${errData.message}`);
});
```

### 2.2 Worker 线程（大文件推荐）

```typescript
// 主线程
import worker, { MessageEvents } from '@ohos.worker';

const workerInstance = new worker.ThreadWorker('entry/ets/work/Worker.ets');
workerInstance.onmessage = (e: MessageEvents) => {
  console.info('Worker 结果：' + e.data);  // '解压成功'
  workerInstance.terminate();              // 完成后必须销毁
};
workerInstance.postMessage({
  pathDir: outDirPath,
  rawfileZipName: zipFilePath
});

// Worker.ets（Worker 侧）
import { worker as workerModule, MessageEvents, ThreadWorkerGlobalScope } from '@kit.ArkTS';
const WORKERPORT: ThreadWorkerGlobalScope = workerModule.workerPort;

WORKERPORT.onmessage = (e: MessageEvents) => {
  const { pathDir, rawfileZipName } = e.data;
  zlib.decompressFile(rawfileZipName, pathDir, {}, (errData) => {
    WORKERPORT.postMessage('解压成功');
  });
};
```

**Worker 常见陷阱**：
- Worker 文件路径是相对 module 根目录的字符串：`'entry/ets/work/Worker.ets'`
- 完成后**必须** `terminate()`，否则 Worker 线程持续存活占用内存
- 解压目标目录须提前用 `fs.mkdirSync` 创建，否则解压失败

---

## 3. 缓存清除

```typescript
// 来源：多张图片合成GIF动图/entry/src/main/ets/pages/MainPage.ets
import fs from '@ohos.file.fs';

const cacheDir = context.cacheDir;
try {
  fs.rmdir(cacheDir);   // 递归删除（不可恢复）
} catch (e) {
  // 目录不存在时 rmdir 可能抛异常，catch 忽略即可
}
fs.mkdir(cacheDir);     // 重新创建空目录
```

---

## 4. 轻量级持久化（preferences）

```typescript
// 来源：加载时间及次数统计展示/（推断）
import { preferences } from '@kit.ArkData';

// 获取实例（同一 name 返回同一实例）
const pref = preferences.getPreferencesSync(context, { name: 'myAppStats' });

// 读取（带默认值防 undefined）
const loadCount = pref.getSync('loadCount', 0) as number;
const lastTime = pref.getSync('lastLoadTime', 0) as number;

// 写入并持久化（putSync 只写内存，flushSync 写磁盘）
pref.putSync('loadCount', loadCount + 1);
pref.putSync('lastLoadTime', Date.now());
pref.flushSync();  // 必须调用，否则 App 退出后数据丢失
```

**陷阱**：
- `getSync` 返回 `ValueType`（联合类型），需 `as number/string` 断言
- 只有调用 `flush()/flushSync()` 数据才真正写入磁盘

---

## 5. 文件系统基础操作（fileIo）

```typescript
import fs from '@ohos.file.fs';

// 创建/读写文件
function writeTextFile(path: string, content: string) {
  let file: fs.File | null = null;
  try {
    file = fs.openSync(path, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE);
    fs.writeSync(file.fd, content);
  } finally {
    if (file !== null) fs.closeSync(file);  // 必须关闭 fd
  }
}

// 目录操作
fs.mkdirSync('/data/user/0/xxx/cacheDir');          // 创建目录（已存在时抛异常）
fs.rmdir('/data/user/0/xxx/cacheDir');               // 递归删除目录
const stat = fs.statSync(filePath);                   // 获取文件信息（含 size）
```

---

## 职责边界（与 arkts-grammar-standards 互补）

| 职责 | 技能包 |
|------|--------|
| 纯 ArkTS 语言语法（无 UI / 无系统 API） | `arkts-grammar-standards` |
| 日期计算、时间格式化 | `arkts-grammar-standards` |
| 网络状态查询（connection） | 本技能 |
| ZIP 归档/解压（zlib） | 本技能 |
| Worker 线程管理 | 本技能 |
| 缓存清除（fs） | 本技能 |
| 持久化（preferences / relationalStore） | 本技能 |
