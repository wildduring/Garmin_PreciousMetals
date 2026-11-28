# 贵金属行情 PreciousMetals

一个 Garmin Connect IQ 手表应用：在 fēnix 8 Solar 上实时查看 **金、银、铜、铂金、钯金** 五种贵金属报价，支持人民币/美元双单位切换、较昨收涨跌，并带一个可自定义品种的 **Glance 小组件**。数据源全部免费且**无需注册 API Key**。

![主列表](docs/screenshot-list.png)

---

## 一、项目简介

| 项 | 内容 |
| --- | --- |
| 应用名 | 贵金属（`PreciousMetals`） |
| 类型 | `watch-app`（含 Glance 小组件 + 后台刷新服务） |
| 适配设备 | fēnix 8 Solar **47mm** / **51mm**（260×260 MIP 屏，8bpp） |
| Manifest 最低 API 级别 | `5.2.0`（按需求填写；手表实际固件为 Connect IQ 6.0.3 / API level 6.0，见第五节） |
| 权限 | `Communications`（联网）、`Background`（后台定时刷新） |
| 语言 | 中文（默认）/ 英文 |
| 数据源 | gold-api.com + open.er-api.com，**免注册、免 Key** |

设计目标很具体：抬腕能在 1 秒内看清"黄金现在多少一克"，不用打开手机 App，也不用忍受网页广告。所以信息密度做了取舍——列表只放 品种 + 价格，细节（折合价、涨跌、更新时间）放到详情页。

---

## 二、调用了哪些 API，分别显示什么

总共只调用 **两个域名、六个请求**，全部是 HTTP GET + JSON，不需要任何认证头或 Key。

### 1. 金属行情：`api.gold-api.com`

```
GET https://api.gold-api.com/price/{SYMBOL}
```

| 品种 | SYMBOL | 上游报价口径 |
| --- | --- | --- |
| 黄金 | `XAU` | 美元 / 金衡盎司（伦敦现货） |
| 白银 | `XAG` | 美元 / 金衡盎司 |
| 铂金 | `XPT` | 美元 / 金衡盎司 |
| 钯金 | `XPD` | 美元 / 金衡盎司 |
| 铜 | `HG` | 美元 / 磅（COMEX 铜期货） |

实际返回（以黄金为例）：

```json
{
  "currency": "USD",
  "name": "Gold",
  "price": 3563.95,
  "symbol": "XAU",
  "updatedAt": "2026-11-26T13:12:41Z"
}
```

**只用到两个字段**：`price`（数值主体）、`symbol`（详情页标题里的代码）。`name` 和 `updatedAt` 不直接显示——应用显示的是"本机抓取成功的时刻"，避免上游时区/延迟造成误导。

> 铜为什么是 `HG`：该接口没有 `XCU` / `CU`（都返回 404），只有 COMEX 铜期货代码 `HG`。所以铜的口径是"美元/磅期货价"，换算成元/吨，与国内电解铜现货存在价差，这一点在界面上用 `吨` 单位做了区分。

### 2. 汇率：`open.er-api.com`

```
GET https://open.er-api.com/v6/latest/USD
```

返回体较大（含上百种货币），只取一个字段：

```json
{ "result": "success", "base_code": "USD", "rates": { "CNY": 6.64xx, ... } }
```

用途：把美元报价换算成人民币。**只在人民币模式下需要**，但为了切换单位不等待，抓取时总是一并取回并缓存。

> 该接口的 `?currency=CNY` 之类的参数化写法在 gold-api 上不支持（404），所以汇率必须单独一次请求。

### 3. 换算公式（显示出来的数字就是这么算的）

```
金银铂钯：元/克  = USD/oz × USDCNY ÷ 31.1034768
铜：      元/吨  = USD/lb × USDCNY × 2204.622622
美元模式则直接显示上游原值（美元/盎司、美元/磅）
```

### 4. 请求策略：为什么不是并发

六个请求如果一次性并发发出，实测只会回来 4~5 个（钯金和汇率会被丢掉，界面显示 `--`）。Connect IQ 对同时挂起的 `makeWebRequest` 数量有限制，所以实现改成了**串行链式**：

```
XAU → XAG → HG → XPT → XPD → 汇率 → 提交缓存
```

每个回调里发下一个，整条链路约 3~4 秒完成，但 6/6 稳定拿到。这段逻辑在 `MetalsFeed.mc`（前台）和 `MetalsApi.mc`（后台）各有一份同构实现。

### 5. 关于 Key 与限额

| 接口 | 需要 Key？ | 限额 | 备注 |
| --- | --- | --- | --- |
| `api.gold-api.com` | 不需要 | 无公开限制 | 免费公共服务，无 SLA |
| `open.er-api.com` | 不需要 | 无公开限制 | 汇率**每日更新**一次，不是实时 tick |

所以你不需要去任何网站注册、申请 token，装上就能用。代价是这两个服务没有可用性承诺，挂了就只能等它恢复（应用会保留上一次缓存并提示"网络失败"）。

---

## 三、能显示哪些内容

### 主列表

![主列表](docs/screenshot-list.png)

- 顶部：应用名 `贵金属`（`FONT_TINY`）
- 第二行：当前单位 + 数据时间，如 `元/克 12:41` / `美元/盎司 12:41`
- 分隔线下方五行：品种代号（左）+ 价格（右，右对齐）；铜在价格后额外标小号 `吨` / `磅`
- 代号用 `Au / Ag / Cu / Pt / Pd` 而不是中文名：圆形屏一行只有 ~170px 可用，而中文两字（黄金/白银）在中文字体下固定 ~56px，会把价格顶到左边；拉丁字母走真实字体，只占 20px 左右
- 选中行：深灰底 + 左侧 3px 橙色竖条（MIP 屏上比反白更容易识别），未选中的代号为浅灰
- 底部状态行：`同步中…` / `网络失败，点按重试`（正常时不占位）
- 交互：上下键切换品种，START / 点按进详情

### 详情页

![详情页](docs/screenshot-detail.png)

从上到下 8 个信息块：

| 位置 | 内容 | 说明 |
| --- | --- | --- |
| 1 | `黄金 XAU` | 中文名 + 上游代码（这里保留完整中文名，因为详情页只有一行标题，空间够） |
| 2 | `779.79` | 大字号价格（`FONT_NUMBER_MEDIUM`，超宽自动降级） |
| 3 | `元/克` | 当前单位 |
| 4 | `折合 3,633.60 美元/盎司` | **另一单位**的换算结果，省一次设置切换 |
| 5 | `较昨收 0.00%` | 涨红跌绿，\|涨跌\| < 0.005% 显示灰色中性 |
| 6 | `更新 12:41` | 本机抓取成功时间 |
| 7 | `START 刷新` | 操作提示（`START` 是表身右上键） |
| 8 | `gold-api.com` | 数据出处，避免误当官方报价 |

### Glance 小组件

![Glance](docs/screenshot-glance.png)

画布实测 **198×81 像素**，但它被锚定在**圆屏顶部**（设备 y≈3..84）：越靠上，圆屏的可用弦宽越窄（最顶端只有约 104px）。所以 Glance 一律**水平居中、上下三段式**，不做左右分栏：

- y=8：品种中文名 + 涨跌幅（同一行、双色，如 `黄金 +0.10%`）
- y=20：价格大字（默认 `FONT_NUMBER_MEDIUM`；非纯数字或超宽时依次降级为 `FONT_LARGE` / `MEDIUM` / `SMALL`）
- y=62：短单位 + 时间（`g · 12:41`），无缓存时显示 `打开应用同步`

只显示**设置里选中的那一种**，不是轮播——一眼看一个数，比滚动五个更有用。Glance 本身不联网：数据全部来自后台刷新写入的缓存。

### 单位与小数位规则

| 场景 | 显示位数 | 示例 |
| --- | --- | --- |
| 金银铂钯，人民币（元/克） | 值 ≥ 10 → 2 位；< 10 → 3 位 | `779.79`、`9.275` |
| 金银铂钯，美元（美元/盎司） | 同上 | `3,633.60`、`41.37` |
| 铜，人民币（元/吨） | 0 位；**列表里不带千分位**，详情页带 | 列表 `82126`、详情 `82,126` |
| 铜，美元（美元/磅） | 3 位 | `5.395` |

千分位是自己实现的（`Float.format()` 不带分组），整数部分分组、小数部分单独格式化，避免出现 `3,562.500` 这种错位。

> 铜为什么在列表里去千分位：`82,126` 有 6 位数字，加上后缀 `吨` 后右侧要占 ~110px，会把左侧代号挤到贴边；`82126` 少两个字符宽度，视觉上留出可读间隙。详情页空间够，所以照常分组。

### 涨跌的基准

涨跌 = 相对**昨收**，不是相对上次刷新。实现上按日期键 `YYYY-MM-DD` 冻结"当日第一个看到的收盘基准"存进 Storage（`pm_base`）；跨日后第一次刷新，用当时价格重置基准。所以一天内多次刷新，百分比不会因为刷新而跳动，只随行情变动。

### 缓存与离线表现

| 键 | 内容 |
| --- | --- |
| `pm_prices` | 五种金属的 USD 原始报价（Dictionary） |
| `pm_fx` | USD→CNY 汇率 |
| `pm_time` | 最近一次抓取成功的时间戳（秒） |
| `pm_day` / `pm_base` | 涨跌基准的日期与数值 |
| `pm_reg` | 已注册的后台刷新间隔（分钟） |
| `pm_note` | 最近一次被捕获到的运行时异常（正常为空，见 4.5 节） |

冷启动无缓存：列表显示 `--`，底部 `同步中…`；有缓存但超过 120 秒：`onShow` 自动静默刷新（不弹错误页，异常只写日志）。存储写在 `GARMIN\APPS\DATA\PRECIOUSMETALS-*.DAT`。

---

## 四、如何设置

设置分三层：**装到手表** → **手表上的交互** → **手机 App 里的三个选项**。

### 1. 装到手表（侧载）

1. 用数据线把手表连到电脑，资源管理器里会出现名为 `GARMIN` 的盘符；
2. 把 `build\PreciousMetals-fenix8solar47mm.prg`（51mm 用 `...51mm.prg`）拷进该盘的 `GARMIN\APPS\` 目录；
3. 安全弹出、拔线；手表「Connect IQ 应用」列表里会出现带金锭图标的「贵金属」；
4. **打开应用一次**：完成后台刷新注册 + 首次抓取行情。没打开过就不会有数据，Glance 会一直显示"打开应用同步"；
5. 手表需与手机蓝牙连接、手机有网，才能取到行情（手表本身不直接走 Wi-Fi 拉数据，走的是手机代理链路）。

> 个人开发者密钥签名的包无法从 Connect IQ 商店安装，只能侧载或 `monkeydo` 推送，这是平台规则，不是包有问题。

### 2. 手表上的交互

| 操作 | 效果 |
| --- | --- |
| 上键（左侧中键）/ 下键（左侧下键） | 移动选中行（列表页）、切换品种（详情页） |
| START（右上键）/ 点选中行 | 进入该品种详情页 |
| 详情页 START / 点按 | 强制刷新（忽略 120 秒节流） |
| 触屏：上下滑 / 左右滑 | 列表页换行 / 详情页换品种 |
| BACK（右下键） | 返回列表，再按退出应用 |
| 点 Glance 卡片 | 直接进入应用主界面 |

代码里对按键做了**双保险**：`BehaviorDelegate` 的 `onNext` / `onPrevious`（传统上报方式）和 `onKey`（`KEY_UP` / `KEY_DOWN` 直接上报）都实现了，`onSwipe` 也一并处理，所以不同机型、不同上报路径都能响应。

> 顺带一个模拟器的坑：**Connect IQ 模拟器里，键盘方向键不会送给应用**，而是被系统拿去翻小组件轮播（按 ↑ 时会看到屏幕中央弹出蓝色三角提示）。所以想在模拟器里验证上下键，必须**用鼠标点表身上的物理按键**（左侧上下键 / 右侧 START）——真机上当然直接按表身按键即可。

### 3. 三个设置项（手机 Garmin Connect 里改）

路径：**Garmin Connect App → 我的设备 → 选中的手表 → Connect IQ 应用 → 贵金属 → 设置**（分组名"显示设置"）。

| 设置 | 可选值 | 默认 | 作用范围 |
| --- | --- | --- | --- |
| 小组件显示的品种 | 黄金 / 白银 / 铜 / 铂金 / 钯金 | 黄金 | **仅 Glance**，不动主列表 |
| 价格单位 | 人民币（元/克、元/吨） / 美元（美元/盎司、美元/磅） | 人民币 | 列表 + 详情 + Glance 全部生效 |
| 后台自动刷新 | 每 30 / 60 / 120 / 180 分钟 | 60 分钟 | 后台定时任务间隔 |

改完设置后：**单位与 Glance 品种即时生效**（下次重绘就读新值）；**刷新间隔要等下一次应用启动**才会重新注册后台任务（`onStart` 里比对 `pm_reg`，不一致才 `registerForTemporalEvent`），这是为了不反复注册浪费电量。

想恢复默认：把三项分别改回 黄金 / 人民币 / 60 分钟即可；代码里的默认值在 `AppSettings.mc`（`DEFAULT_GLANCE_METAL = 0`、`DEFAULT_UNIT = 0`、`DEFAULT_REFRESH_MINUTES = 60`）和 `resources\properties\properties.xml` 两处，改完需重新编译。

### 4. 刷新频率的真实行为

- 后台任务由 `Background.registerForTemporalEvent` 触发，`onTemporalEvent` 里跑一次串行抓取，写完缓存就 `Background.exit(null)`。
- 系统对后台频率有额外限制，**实际触发可能晚于设定值**（省电策略、低电量、连续静止时会拉长）。代码里对间隔做了下限保护：小于 5 分钟按 5 分钟注册。
- 打开应用属于"用户主动行为"，不受后台节流影响；列表页停留超过 120 秒也会自动刷新一次。

### 5. 首次安装首次刷新后的异常处理

早期版本在"刚装好、第一次抓完行情"这个时间点偶发闪退（之后再进就好），而第二次启动之所以没事，是因为 120 秒内的缓存还算新鲜、不会重新抓取，等于刚好躲过了会出错的那段代码。为了让它"即使出错也不静默退出"，现在做了三件事：

1. **抓取/写缓存/绘图的每条路径都上了 try/catch**：`MetalsFeed.done()` 里的 `PriceStore.commit()`、`MetalsView.onUpdate()` 的整个绘制、`MetalsGlanceView.onUpdate()` 都包住了，出错只丢一次刷新，不会把应用带走。
2. **Storage 逐个键写入保护**：`PriceStore.store()` 一次只写一个键，某个键的类型不被对象存储接受时只丢那一个键（并在日志/`pm_note` 里留下键名），其余数据照常落盘。
3. **出错信息可见**：捕获到的异常文本会写进 `pm_note`，下次打开应用时**以橙色小字显示在列表底部两行**，同时在下一次成功写入时自动清除。如果还有异常，直接把这两行文字拍照发我，就能精确定位。

另外把类型转换做宽了（`toFloat` / `toNumber` 现在同时接受 `Number` / `Long` / `Float` / `Double`），避免不同固件里 JSON 数字与时间戳类型不一致导致的 `Unexpected Type` 异常。

> 已在本机模拟器上用"清空应用存储 = 全新安装"的方式复现过一遍：抓取 → 写缓存 → 列表/详情/Glance 三段重绘全部正常，`pm_note` 为空。所以真机上若仍出现，橙色小字会给出具体原因。

---

## 五、关于"API 版本 5.2.0"

`manifest.xml` 中 `minApiLevel="5.2.0"`，含义是**最低兼容的 API 级别门槛**，低于它的老设备不给安装，编译与真机运行均通过。

需要澄清的一点：你这块 fēnix 8 Solar 的实际固件是 **Connect IQ 6.0.3 / API level 6.0**（设备描述里 `deviceGroup` 即为 `API level 6.0`），本机安装的 SDK 是 **9.3.0**。所以"5.2.0"不是"运行时版本"，而是"我承诺只用到 5.2 就有的能力"。代码确实只用了 5.x 已有的能力（Glance、Properties、Background、makeWebRequest），没有 6.x 独占特性。想更贴合固件，把这一行改成 `6.0.0` 即可，代价是允许安装的设备范围变窄。

---

## 六、编译

```powershell
cd C:\Users\VMware\Doubao\chats\2026-11-26\new-chat\PreciousMetals

# 47mm
monkeyc.bat -f monkey.jungle -o build\PreciousMetals-fenix8solar47mm.prg `
           -d fenix8solar47mm -y keys\developer_key.der

# 51mm
monkeyc.bat -f monkey.jungle -o build\PreciousMetals-fenix8solar51mm.prg `
           -d fenix8solar51mm -y keys\developer_key.der
```

模拟器：

```powershell
simulator.exe --device fenix8solar47mm
monkeydo.bat build\PreciousMetals-fenix8solar47mm.prg fenix8solar47mm
```

注意两点：`monkeydo` 会一直占用到应用退出，**下次推送前先结束 java 进程**，否则新包不会被安装（看起来像"改了没生效"）；有 Glance 的应用启动后先停在 Glance 卡片，点表盘中部才进主界面。

---

## 七、目录结构

```
PreciousMetals/
├─ manifest.xml                  # UUID / 产品 / 权限 / 语言 / minApiLevel
├─ monkey.jungle                 # project.manifest + sourcePath + resourcePath
├─ keys/
│  ├─ developer_key.der          # 签名私钥（勿外发）
│  └─ developer_key.pem
├─ source/
│  ├─ MetalsApp.mc               # AppBase：注册后台任务、挂三个 View、ServiceDelegate
│  ├─ MetalsView.mc              # 主列表 + BehaviorDelegate
│  ├─ MetalsDetailView.mc        # 详情页 + Delegate
│  ├─ MetalsGlanceView.mc        # Glance（198×81）
│  ├─ MetalsFeed.mc              # 前台串行抓取（完成后 requestUpdate）
│  ├─ MetalsApi.mc               # 后台串行抓取（完成后 Background.exit）
│  ├─ MetalsLib.mc               # 换算 / 取整 / 千分位 / 涨跌（纯计算，无 UI）
│  ├─ PriceStore.mc              # Storage 缓存读写
│  ├─ AppSettings.mc             # Properties 读取与默认值
│  └─ MetalText.mc               # 所有 Rez 文本集中处（避免资源表进后台进程）
├─ resources/                    # 中文（base）
│  ├─ strings/strings.xml
│  ├─ properties/properties.xml  # glanceMetal / unit / refreshMinutes
│  ├─ settings/settings.xml      # 设置界面
│  └─ drawables/                 # 启动图标 40×40
├─ resources-eng/strings/strings.xml
├─ docs/                         # 模拟器截图
└─ build/                        # .prg 产物
```

---

## 八、已知限制与免责

- 两个接口均为免费公共服务，**无 SLA**，可能限流或临时不可用；失败时保留上次缓存并在底部提示。
- 铜为 COMEX 期货（美元/磅）折算，铂/钯为伦敦场外现货，与国内上金所/沪铜报价存在价差；非交易日价格不动。
- 汇率为每日更新，非实时，人民币价存在汇率滞后。
- 无历史曲线、无 K 线、无多币种、无到价提醒（可按需扩展）。
- 价格仅供个人参考，可能存在延迟与偏差，**不构成投资建议**。
