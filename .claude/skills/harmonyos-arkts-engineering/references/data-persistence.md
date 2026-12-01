# 数据持久化（relationalStore / preferences / PersistentStorage / 文件）

三层持久化策略：结构化数据 → relationalStore；轻量 KV → preferences；UI 状态 → PersistentStorage/AppStorage；二进制/文本 → fileIo。

## 1. relationalStore（关系型数据库，Repo 模式）

把建表/增删改查/游标读取封装成 Repo 类，与 UI 隔离。

```ts
import { relationalStore, ValuesBucket } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'

export class ProfileRepo {
  store: relationalStore.RdbStore | undefined

  // 初始化：获取库 + 建表
  async init(context: common.Context) {
    const STORE_CONFIG: relationalStore.StoreConfig = {
      name: 'fsclash.db',
      securityLevel: relationalStore.SecurityLevel.S1
    }
    this.store = await relationalStore.getRdbStore(context, STORE_CONFIG)
    this.initDb()
  }
  initDb() {
    try {
      const SQL = "CREATE TABLE IF NOT EXISTS Profiles(id TEXT PRIMARY KEY, name TEXT, type INTEGER NOT NULL, " +
        "url TEXT, currentGroupName TEXT, isUpdating INTEGER, autoUpdate INTEGER, lastUpdateDate INTEGER, " +
        "autoUpdateDuration INTEGER, subscriptionInfo TEXT, proxySelected TEXT)"
      this.store?.executeSql(SQL)
    } catch (e) { console.error("initDb failure", e) }
  }

  // 删除（谓词）
  async delete(uuid: string) {
    const p = new relationalStore.RdbPredicates('Profiles'); p.equalTo('id', uuid)
    await this.store!.delete(p)
  }

  // 单查
  async query(uuid: string | undefined): Promise<Profile | null> {
    if (uuid == undefined) return null
    const p = new relationalStore.RdbPredicates('Profiles'); p.equalTo('id', uuid)
    const cursor = await this.store!.query(p)
    if (cursor.rowCount > 0) { cursor.goToNextRow(); return this.getFromCursor(cursor) }
    return null
  }

  // 全查（游标遍历）
  async queryAll(): Promise<Profile[]> {
    const p = new relationalStore.RdbPredicates('Profiles')
    const cursor = await this.store!.query(p)
    const list: Profile[] = []
    cursor.goToNextRow()
    while (cursor.rowIndex >= 0 && cursor.rowIndex < cursor.rowCount) {
      list.push(this.getFromCursor(cursor)); cursor.goToNextRow()
    }
    return list
  }

  // upsert：先查存在性决定 insert/update
  async addOrUpdate(d: Profile): Promise<number> {
    const p = new relationalStore.RdbPredicates('Profiles'); p.equalTo('id', d.id)
    const old = await this.store!.query(p)
    const input: ValuesBucket = {
      id: d.id, name: d.name, type: d.type, url: d.url,
      currentGroupName: d.currentGroupName,
      isUpdating: d.isUpdating ? 1 : 0,            //  布尔存 0/1
      autoUpdate: d.autoUpdate ? 1 : 0,
      lastUpdateDate: d.lastUpdateDate,
      autoUpdateDuration: d.autoUpdateDuration,
      subscriptionInfo: JSON.stringify(d.subscriptionInfo),   //  复杂对象 JSON 存 TEXT
      proxySelected: JSON.stringify(d.getSelectedMap())
    }
    if (old.rowCount > 0) { await this.store!.update(input, p); return 1 }
    await this.store!.insert("Profiles", input); return 0
  }

  // 游标 → 对象（按列索引取值 + 兜底）
  getFromCursor(c: relationalStore.ResultSet): Profile {
    const d = new Profile(0, "")
    d.id = c.getString(0); d.name = c.getString(1); d.type = c.getLong(2); d.url = c.getString(3)
    d.isUpdating = c.getLong(5) == 1                          // 0/1 → boolean
    d.lastUpdateDate = c.getLong(7)
    try {
      d.subscriptionInfo = JSON.parse(c.getString(9)) as SubscriptionInfo   // TEXT → 对象
      let json = JSON.parse(c.getString(10)) as Record<string, string>
      const map = new Map<string, string>()
      Object.keys(json).forEach((k) => map.set(k, json[k]))   // Record → Map
      d.proxySelected = map
    } catch (e) { d.subscriptionInfo = null; d.proxySelected = new Map() }
    return d
  }
}
```

## 2. preferences（轻量 KV）

卡片 ID 列表等轻量数据，同步 API 简洁：

```ts
import { preferences } from '@kit.ArkData'

const store = preferences.getPreferencesSync(this.context, { name: 'cardPreference' })
let list = store.getSync('formId', []) as string[]
list = list.filter(id => id !== formId)
store.putSync('formId', list)
store.flushSync()                                  //  落盘
```

## 3. PersistentStorage / AppStorage（UI 状态跨重启）

UI 配置类的持久化（详见另一份 ArkUI skill 的状态主题）：

```ts
// 初始化：把配置类登记为持久化属性
PersistentStorage.persistProp("appConfig", new AppConfig())
PersistentStorage.persistProp("uiConfig", new UIConfig())
PersistentStorage.persistProp("favoriteProfiles", new Map<string, string>([]))
// 运行时非持久全局态
AppStorage.setOrCreate<AppFlowingState>("appFlowingState", new AppFlowingState())

// 组件内读写
@StorageLink('uiConfig') uiConfig: UIConfig = new UIConfig()
const cfg = AppStorage.get<AppConfig>("appConfig")

//  PersistentStorage 不支持嵌套对象，改嵌套属性需深拷贝整体重赋值
export function copy<T>(obj: T): T { return JSON.parse(JSON.stringify(obj)) }
config[key] = copy(innerObj)
```

## 4. 文件读写（fileIo）

二进制（GeoIP 数据库从 resfile 拷到工作目录）与文本：

```ts
import fs from "@ohos.file.fs"

// 读二进制为 Uint8Array
export async function readFile(filePath: string): Promise<Uint8Array | null> {
  if (!await fs.access(filePath)) return null
  const file = await fs.open(filePath)
  const stats = await fs.stat(filePath)
  let buf = new ArrayBuffer(stats.size)
  await fs.read(file.fd, buf, { offset: 0, length: stats.size })
  await fs.close(file)
  return new Uint8Array(buf)
}

// 写二进制（带防覆盖 + 同步刷盘）
export function writeFile(filePath: string, data: Uint8Array | null) {
  try {
    if (fs.accessSync(filePath, fs.AccessModeType.EXIST)) return     // 防覆盖
    if (data != null && data.byteLength > 0) {
      const file = fs.openSync(filePath, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC)
      fs.writeSync(file.fd, data.buffer)
      fs.fsyncSync(file.fd)                                          // 强制落盘
      fs.closeSync(file)
    }
  } catch (e) { hilog.error(0x0, 'TAG', 'write fail: ' + e.message) }
}
```

应用目录路径（来自 Context）：`filesDir`(持久) / `cacheDir`(缓存) / `tempDir`(临时) / `databaseDir`(库) / `preferencesDir`(KV) / `resourceDir`(resfile 释放目录) / `distributedFilesDir`(跨设备)。

```ts
// 业务目录约定（在 filesDir 下建子目录）
export async function getHome(context: Context | undefined): Promise<string> {
  let home = context?.filesDir + "/ClashBox"
  if (!await fs.access(home, fs.AccessModeType.EXIST)) fs.mkdir(home)
  return home
}
```

## 注意事项

> - relationalStore：`ValuesBucket` 字段类型受限，**布尔用 `? 1 : 0` 存 INTEGER**，读时 `getLong()==1` 还原。
> - 复杂对象（Map/嵌套对象）`JSON.stringify` 存 TEXT 列，读时 `JSON.parse(c.getString(i)) as T`，并用 try/catch 兜底脏数据。
> - 游标读取按**列索引**（`getString(0)`/`getLong(2)`），列序要与建表/查询投影一致；`goToNextRow()` 推进。
> - `this.store!` 非空断言用在已 `init` 的前提下；lint 会提示"may throw exceptions"，按需 try/catch。
> - `PersistentStorage` **不支持嵌套对象**持久化，改嵌套属性必须 `copy()` 深拷贝整体重赋值才触发落盘。
> - 文件写入后 `fsync` 强制刷盘；从 `resfile`(`resourceDir`) 释放的只读资源要拷到 `filesDir` 工作目录后再交给 Native 使用。
> - Repo 模式：把所有 SQL 关进仓库类，UI/ViewModel 只调 `query/addOrUpdate/delete`，便于替换存储实现与单测。
