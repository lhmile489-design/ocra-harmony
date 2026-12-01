# resources 资源目录管理

## 1. 全局资源 vs 模块资源

| 位置 | 范围 | 放什么 |
|---|---|---|
| `AppScope/resources/base` | 应用全局 | `element/string.json`（app_name）、`media`（layered_image 分层图标、各 foreground 图） |
| `<module>/src/main/resources` | 模块私有 | 该模块用到的所有 string/color/float/media/profile 等 |

`AppScope/app.json5` 用 `$media:layered_image` / `$string:app_name` 引用全局资源。

## 2. 模块资源目录结构

```
entry/src/main/resources/
 base/                          # 默认（兜底）资源，必有
   element/
     string.json              # 文本（含中文）—— 上千条键值
     color.json               # 颜色 token（见 UI skill 深浅色主题）
     float.json               # 尺寸（font_size 等）
     string_array.json        # 字符串数组（如 TextPicker 选项）
     index_layout_length.json # 自定义 integer 尺寸（按钮宽高/边距）
   media/                      # 图片/SVG（clash_box_blue.svg、各卡片 png）
   profile/                    # JSON 配置文件
      main_pages.json          # @Entry 页面路径登记
      route_map.json           # 系统路由表
      form_config.json         # 服务卡片配置
      backup_config.json       # 备份扩展配置
 dark/                          # 深色限定：element/color.json + media（同名覆盖）
 en_US/                         # 英文限定：element/string.json + string_array.json
 zh_TW/  zh_HK/                 # 繁体限定：element/string.json
 rawfile/                       # 原样打包，按路径读（html/音频/图片/头像）
   html/ (privacy_policy.html, user_agreement.html, css/, js/)
 resfile/                       # 安装到沙箱只读（GeoIP.dat / geoip.metadb / ASN.mmdb / GeoSite.dat）
```

## 3. 限定目录（多语言 + 深色）同名覆盖

系统按当前 locale/colorMode 自动从对应限定目录取同名键，缺失则回落 `base`。

```jsonc
// base/element/string.json
{ "string": [ { "name": "Home", "value": "主页" }, { "name": "Proxy", "value": "代理" } ] }
// en_US/element/string.json（同名键，英文）
{ "string": [ { "name": "Home", "value": "Home" }, { "name": "Proxy", "value": "Proxy" } ] }
// zh_TW/element/string.json（繁体）
{ "string": [ { "name": "Home", "value": "主頁" } ] }
```

```jsonc
// base/element/color.json（浅色）   vs   dark/element/color.json（深色，同名覆盖）
{ "color": [ { "name": "background", "value": "#F1F3F5" } ] }
{ "color": [ { "name": "background", "value": "#FF000000" } ] }
```

代码引用永远只写 `$r('app.color.background')`，深浅/语言系统自动选。

## 4. element 资源类型

```jsonc
// float.json —— 浮点尺寸（fp/vp）
{ "float": [ { "name": "font_size", "value": "14fp" } ] }
// index_layout_length.json —— 整数尺寸（vp）
{ "integer": [
  { "name": "vp_proxy_not_start_button_width",  "value": 50 },
  { "name": "vp_proxy_started_button_width",    "value": 150 }
]}
```

## 5. 资源引用方式

```ts
// UI 中：$r('app.<type>.<name>')
Text($r('app.string.Home'))
Text('x').fontSize($r('app.float.font_size'))
Image($r('app.media.clash_box_blue'))
Column().width($r('app.integer.vp_proxy_started_button_width'))

// 带占位参数：$r('app.string.key', arg1, arg2)
// rawfile：$rawfile('相对 rawfile 的路径')
Web({ src: $rawfile('html/privacy_policy.html'), controller: this.controller })

// 代码取值（需 context / this）
getContext(this).resourceManager.getStringSync($r('app.string.Home').id)
// 封装工具：兼容 string 与 Resource 两种入参
export function getResourceString(resource: Resource | string, __this: object): string {
  if (typeof resource == "string") return resource
  return getContext(__this).resourceManager.getStringSync(resource.id)
}
```

## 6. profile JSON 配置（$profile:）

`profile` 目录放被 `module.json5` 引用的 JSON：

```json
// main_pages.json —— 登记所有 @Entry 页面（Index 必须在内）
{ "src": ["pages/Index", "pages/HomePage", "pages/ConfigurationPage", "pages/MorePage"] }
```
```jsonc
// module.json5 引用
{ "module": {
    "pages": "$profile:main_pages",
    "routerMap": "$profile:route_map",
    "extensionAbilities": [{ "type": "form", "metadata": [{ "name": "ohos.extension.form", "resource": "$profile:form_config" }] }]
} }
```

## 7. rawfile vs resfile

| 目录 | 打包方式 | 访问方式 | 典型用途 |
|---|---|---|---|
| `rawfile/` | 原样打进 HAP，不编译 | `$rawfile('path')` 或 `resourceManager.getRawFd('path')` | HTML/CSS/JS、音效（wav/mp3）、头像图 |
| `resfile/` | 安装时释放到应用沙箱（只读） | `context.resourceDir + '/file'` 直接文件读 | 大型数据库文件（.mmdb/.dat），需作为文件路径交给 Native |

```ts
// resfile 读取并拷贝到工作目录（GeoIP 数据库初始化）
async initGeoIp() {
  let geoIp = await readFile(this.context?.resourceDir + "/geoip.metadb")
  let home = await getHome(this.context)
  writeFile(home + "/geoip.metadb", geoIp)
  // GeoIP.dat / GeoSite.dat / ASN.mmdb 同理
}
```

## 注意事项

> - `base` 是兜底，任何限定目录缺失的键都会回落到 `base`，所以 `base` 必须最全。
> - 多语言只覆盖**变化的键**，未变的留在 `base` 即可（如 DNS/IPv6 等专有名词不必每语言重写）。
> - `media` 深色变体放 `dark/media` 同名文件，自动随系统切换；SVG 图标可不放双份，用 `Image().fillColor($r('app.color.x'))` / `SymbolGlyph().fontColor([...])` 配合颜色 token 适配深浅色。
> - 颜色优先用**系统资源** `$r('sys.color.*')`（自动适配深浅色），其次才是自定义 `color.json` + `dark/` 同名覆盖；切忌 `if(isDark)` 散落判断（官方深浅色适配最佳实践）。
> - 自定义弹窗内容不会自动跟随深浅色：系统只默认适配了弹窗背景，弹窗内文字/自定义内容必须显式用 token 颜色，否则深色下对比度过低看不清。
> - 大二进制文件别放 `media`（会被当资源编码处理），用 `rawfile`（按名）或 `resfile`（沙箱文件路径）。
> - `profile` 的 JSON 只能经 `$profile:` 在 `module.json5` 引用，代码侧不用 `$r`。
> - 字符串里的 emoji/转义（如 `\uD83D\uDC94`）可直接写在 `value`。
> - 媒体资源适配时若提示"文件已存在于另一目录"，点 continue 即可，不影响适配。
