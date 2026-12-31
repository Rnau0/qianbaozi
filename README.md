# 钱袋子 AI记账管家

## 简介

《移动应用软件开发实训》（2026秋）期末大作业（个人）。一个替自己做的 Flutter 记账 App：每天微信/支付宝花了多少说不清，就让它帮你记——手动记账、微信 / 支付宝账单导入、通知自动记账、票据识别、AI 月报、统计图表。账只存在手机本地，不交账号密码。

## 界面预览

![界面预览：首页 / 添加支出 / 统计分析 / AI 月报](docs/preview.png)

四屏：首页 / 添加支出 / 统计分析 / AI 月报，青色 + 橙色 Material 3，与手绘设计稿一致。

## 下载安装

扫码打开 Release 页面，下载 APK 安装（Android，需允许「安装未知来源应用」）：

![扫码下载](docs/download-qr.png)

也可以直接打开：https://github.com/Rnau0/qianbaozi/releases

## 功能

| 功能 | 在哪 | 说明 |
| --- | --- | --- |
| 手动记账 | 记账 tab / 首页“记一笔” | 金额、分类（餐饮/交通/学习/娱乐/其他）、日期、备注；校验金额 > 0、商家非空；可编辑、删除 |
| 支出列表 | 首页 | 搜索商家/备注，按分类筛选，按日期/金额排序；下拉刷新 |
| 账单导入 | 首页“导入账单” | 微信 / 支付宝导出的 CSV，一键解析、预览、逐条改分类、确认导入、按时间+金额+商家去重 |
| 通知自动记账 | 设置页（可选） | 监听微信 / 支付宝支付通知，本机解析金额和商家，变成“待确认”支出，用户确认后入库 |
| 票据识别 | 记账页“拍票识别” | 选小票 / 账单截图，发给多模态大模型提取金额、商家、日期，自动填表（需 Key + 图片模型） |
| AI 月报 | AI tab | 有 Key：调大模型写本月总结 + 省钱建议；无 Key：本地示例报告，明确标注不是 AI 写的 |
| 统计 | 统计 tab | 分类占比环形图、最近 7 天柱状图（fl_chart）、月预算进度条 |
| 设置 | 设置页 | 月预算、默认排序、深色模式、通知开关、AI 接口地址 / Key / 模型 |
| 多语言 | 设置页「语言」 | 中文 + 泰语（ไทย，泰国）+ 越南语（Tiếng Việt，越南）+ 印尼语（Bahasa Indonesia，印尼）四种界面语言，三个小语种均为一带一路沿线国家语言；切换立即生效并记住选择 |
| 检查更新 | 设置页「应用更新」 | 查 GitHub Releases 最新版，有新版在 App 内下载 APK 并调系统安装器覆盖安装（带进度）；失败可重试或打开 Release 页面手动下载 |

## 三层本地存储（本作业的核心评分点）

课程里唯一一道本地存储题是 Web 的 localStorage（第五章错题）：

```js
const tasks = [{text: '写作业', done: false}];
localStorage.setItem('t', tasks);              // ❌ 直接存对象 → "[object Object]"
localStorage.setItem('t', JSON.stringify(tasks)); // ✅ 先序列化再存
JSON.parse(localStorage.getItem('t'));            // ✅ 读出来再解析
```

本 App 把这个教训原样搬到 Flutter，分三层实现：

1. **sqflite（SQLite）——存支出主体**（`lib/db/expense_db.dart`）
   `expenses` 表：id、amount、category、merchant、date、note、source、confirmed、dedupKey。
   可按分类、时间查询、排序；dedupKey 有唯一索引，账单重复导入会被挡掉。
   `ai_reports` 表存 AI 月报。
2. **SharedPreferences——存设置**（`lib/config/settings.dart`）
   月预算、默认排序、深色模式、通知开关、AI 接口地址 / Key / 模型。
   只存简单键值对，对应 Web 的 localStorage 存简单值。Key 只存在本机。
3. **JSON 文件——导出 / 导入**（`lib/services/json_storage.dart`）
   导出：`jsonEncode(expenses.map((e) => e.toJson()).toList())` 再写文件；
   导入：`jsonDecode` 再 `Expense.fromJson`。
   在 Dart 里也一样：`Expense.toString()` 得到的是 `"Instance of 'Expense'"`，
   存了就丢数据——所以全工程只用 `toJson` / `fromJson`，绝不直接存对象。
   单元测试 `test/expense_test.dart` 专门测了这一点。

## 课程 8 章 → Flutter 实现对照表

| 章 | 课程知识点 | 本 App 的实现 |
| --- | --- | --- |
| 一 | Git 代码托管与 HTML 基础 | 工程推 GitHub / Gitee，README、规范提交；界面用 Flutter Widget（对应 HTML 语义化结构） |
| 二 | 语义化 HTML、表单与 CSS | 记账表单 + 校验（金额/商家/日期），Material 3 语义化组件 |
| 三 | CSS 布局、响应式设计 | ConstraintLayout 思想 → Flutter Flex/Row/Column + 响应式布局，手机横竖屏、深色模式 |
| 四 | JavaScript 语法、数据与函数 | Dart 数据类 + 集合操作：筛选 where、排序 sort、合计 fold、按分类聚合 |
| 五 | DOM、事件与交互 | 点击、左滑删除（待确认卡片）、勾选确认、Snackbar 撤销提示、下拉刷新 |
| 六 | jQuery、异步数据与数据可视化、JSON | http 异步调大模型、fl_chart 环形图/柱状图、JSON 导入导出与解析 |
| 七 | Three.js 与 A-Frame 浏览器三维开发 | 不做进核心（强行做 3D 会拖垮项目），见“未做的说明” |
| 八 | 前端技术整合 | 完整可运行 App + 仓库地址提交（与平时大作业、期末大作业提交方式一致） |

## 运行

```bash
flutter pub get
flutter analyze
flutter test
flutter run -d <device-id>   # 真机或模拟器；通知自动记账必须在真机上测
```

需要 Android Studio / Flutter SDK 3.24+，Dart 3.5+。首次运行会走三步引导页。

## 不用 Android Studio 也能出 APK（GitHub Actions）

如果电脑上从 `dl.google.com` 下载 Android SDK 一直失败，不用硬装——
让 GitHub 的服务器帮你编译，电脑上什么 SDK 都不用下：

1. 在 GitHub 上新建一个**空仓库**（名字随便，如 `qianbaozi`）。
2. 把本工程（解压后的 `qianbaozi` 文件夹）全部上传到这个仓库，推到 `main` 分支。
3. 打开仓库页面的 **Actions** 选项卡，等 **Build debug APK** 这条跑完变绿（一般几分钟；第一次跑要下载 Flutter 和 SDK，慢一点正常）。
4. 点进那次运行，在页面底部 **Artifacts** 里下载 **`qianbaozi-apk`**（7 天内有效，过期了重新跑一次就行）。
5. 把里面的 `app-debug.apk` 传到手机上安装即可（手机要允许“安装未知来源应用”）。

注意：debug 包不用签名密钥就能装；这个仓库地址同时就是期末大作业提交表里要填的 GitHub 仓库链接，一举两得。
工作流文件：`.github/workflows/build-apk.yml`（推送到 `main`/`master` 自动跑，也可以在 Actions 页点 Run workflow 手动跑）。

## 微信 / 支付宝账单导入

**微信 / 支付宝没有官方直连接口。** 任何声称能“直连同步”的做法都要交账号密码去爬，是违规且不安全的，本 App 不这么做。
做法是解析**你自己导出**的账单文件，数据只在本机解析入库，不上传。

- 微信：我 > 服务 > 钱包 > 账单 > 导出账单（选 CSV，选时间段）
- 支付宝：我的 > 账单 > 导出账单（选 CSV，选时间段）
- 微信导出的若是 `.xlsx`，请用 Excel / WPS 另存为 CSV 再导入。
- 导入页：选文件 → 解析 → 预览（逐条可改分类）→ 确认导入 → 按时间+金额+商家去重，重复的跳过并计数。
- 示例文件（不用真账单也能试）：`assets/sample_bills/wechat_sample.csv`、
  `assets/sample_bills/alipay_sample.csv`，导入页里有“试用示例”按钮。

## 通知自动记账（可选 / 加分项）

实现：`android/app/src/main/kotlin/com/example/qianbaozi/PaymentNotificationListener.kt`
（Android `NotificationListenerService`）+ `MainActivity.kt`（MethodChannel
`qianbaozi/notification`）+ `lib/services/notification_bridge.dart`。

开启步骤（真机）：
1. 设置页打开“开启通知自动记账”并保存。
2. 点“去授权”，在系统设置里找到“钱袋子”，打开“允许通知读取权限”。
3. 回 App 点“立即同步一次通知”，或回首页点“同步通知”。
4. 收到微信 / 支付宝支付通知后，首页上方出现“待确认”卡片，点 ✓ 确认入库，点 🗑 删除。

注意（请在答辩时主动说，老师会加分）：
- 解析只在本机做，通知内容不上传；开关默认关闭。
- **脆弱**：微信 / 支付宝一改通知文案，正则就可能失效或漏记；通知被划掉、勿扰、应用被杀时收不到。所以它只是辅助，**不能替代账单导入**，抓到的也一律是“待确认”，不直接当正式账。

## AI 设置（直连大模型，参考 ai_studio）

设置页填三项，只存在本机：
- 接口地址：OpenAI 兼容地址，默认 `https://api.openai.com/v1`；
  DeepSeek 用户填 `https://api.deepseek.com/v1`
- API Key：你自己的 Key
- 模型 ID：默认 `gpt-4o-mini`；DeepSeek 填 `deepseek-chat`（纯文本，拍票识别需要支持图片输入的多模态模型）

无 Key 时：AI 月报生成的是**本地示例报告**（用本月真实数据算的，但不是 AI 写的），界面和数据库里都明确标注，不伪造 AI 输出。

## 工程结构（参考 ai_studio / message_wall）

```
lib/
├── main.dart                 入口：首次引导 → 首页（底部导航：首页/记账/统计/AI）
├── theme.dart                颜色、字号、圆角（浅色 / 深色）
├── config/settings.dart      设置的保存与读取（SharedPreferences）
├── models/expense.dart       Expense / AiReport，toJson/fromJson，去重键
├── db/expense_db.dart        sqflite：expenses + ai_reports
├── api/chat_client.dart      直连大模型（OpenAI 兼容 chat/completions）
├── services/
│   ├── ai_service.dart       AI 月报（有 Key 调模型，无 Key 本地示例）
│   ├── bill_import.dart      微信/支付宝 CSV 解析 + 自动分类
│   ├── json_storage.dart     JSON 导出/导入（附课程 localStorage 教训）
│   └── notification_bridge.dart  通知自动记账的 Dart 侧桥接
└── pages/
    ├── onboarding_page.dart  首次启动三步介绍
    ├── home_page.dart        首页：本月支出、预算、待确认、列表/搜索/筛选/排序
    ├── add_expense_page.dart 记一笔/编辑 + 拍票识别
    ├── import_page.dart      账单导入：解析 → 预览 → 确认
    ├── stats_page.dart       分类环形图 + 最近 7 天柱状图
    ├── ai_report_page.dart   AI 月报
    ├── settings_page.dart    设置 + 通知授权 + AI 设置
    └── about_page.dart       关于 / 隐私说明
android/app/src/main/kotlin/com/example/qianbaozi/
├── MainActivity.kt                 MethodChannel 原生端
└── PaymentNotificationListener.kt  支付通知监听 + 本机解析
assets/sample_bills/           微信/支付宝示例账单 CSV
test/                          expense_test.dart、bill_import_test.dart
```

## 未做的说明（答辩时可主动讲）

- Three.js / A-Frame 的 3D 内容没有做进 App 核心：强行做 3D 会拖垮项目，只在报告里说明对应关系。
- 通知自动记账是可选加分项，见上文脆弱性说明。
- 账单导入先支持 CSV；微信导出的 xlsx 需另存为 CSV（见上文）。
- 本项目在开发机上只验证到 `flutter analyze` / `flutter test`（均通过）和 Kotlin 原生代码编译；`flutter build apk` 需要从 Gradle 插件中心下载 Android Gradle Plugin 与 Kotlin 插件，本机出网代理拉不到 `plugins.gradle.org`。替代办法见上文“不用 Android Studio 也能出 APK（GitHub Actions）”，或在自己电脑的 Android Studio 里首次构建一次。

## 验收清单

- [ ] `flutter pub get` / `flutter analyze` / `flutter test` 通过
- [ ] 手动记一笔：金额校验、分类、日期、备注；编辑、删除都可用
- [ ] 退出重进、重启手机，支出和设置不丢失（sqflite + SharedPreferences）
- [ ] 导入微信示例 CSV：9 笔支出入库，收入那行跳过；再导一次，重复的全部跳过
- [ ] 导出 JSON，再清空后导入，数据完整回来
- [ ] 统计页环形图、柱状图、预算进度与首页数字一致
- [ ] 无 Key 时 AI 月报显示“本地示例”；填 Key 后生成真正的 AI 月报并入库
- [ ] 真机上打开通知授权，微信/支付宝支付后首页出现待确认卡片，确认后入库
- [ ] 拍一张小票截图，AI 识别后自动填表（需图片模型）

## 开发

Flutter 3.35 / Dart 3.5+。`flutter pub get` 后 `flutter analyze`、`flutter test` 均通过；`flutter build apk --debug` 出包，或推送到 GitHub 由 Actions 自动构建并发布到 Release（见 `.github/workflows/build-apk.yml`）。

## 隐私

账单、设置与 API Key 全部只存在手机本地，不上传自有服务器；账单导入只解析用户自己从微信/支付宝导出的 CSV 文件，不索取账号密码；通知自动记账在本机解析、默认关闭，通知内容不上传。真机运行照片只放在课程报告里，不在本仓库。
