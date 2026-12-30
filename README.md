# 蛊道修仙

**[下载五域整合版 · Windows 64 位 · 692.32 MiB](https://github.com/pgszz/-Cultivation-in-the-Gu-Realm/releases/download/win64-20261230-70bdf588/Gudao-World-Win64-20261230-70bdf588.zip)**　[发布说明与校验值](https://github.com/pgszz/-Cultivation-in-the-Gu-Realm/releases/tag/win64-20261230-70bdf588)　[快速上手](docs/快速上手指南.md)　[完整游戏指南](godot/README.md)

《蛊道修仙》（Cultivation in the Gu Realm）是以《蛊真人》为背景的非官方 2D 单机自由探索游戏。你从南疆的一名凡人起步，可以去古月寨寻找开窍花海，也可以先沿江南下，或穿过界壁，到东海乘舟访友。行程由你决定，无需按小说章节推进。

| [五域山河 · 点地名标记路线](docs/screenshots/landscape_atlas.png) | [东海听潮港 · 何明烛送灯](docs/screenshots/living_lantern_give.png) |
| :---: | :---: |
| ![五域全图与地理志](docs/screenshots/landscape_atlas.png) | ![灯影茶楼外，叶照水接过摇尾鱼灯](docs/screenshots/living_lantern_give.png) |

[山水与蛊术演示](docs/screenshots/landscape_depth.mp4) · [天气与行路](docs/screenshots/weather_journey.mp4) · [近看阿箬编篓](docs/screenshots/living_study_pupil_close.png) · [叶照水提灯](docs/screenshots/living_study_gift_close.png) · [更多实机画面](docs/screenshots/README.md)

## 启动游戏

**2026 年 12 月 30 日 · 五域整合版**　完整解压下载的 ZIP，打开 `Gudao-Win64` 文件夹，双击 `Gudao.exe`。请让 `Gudao.pck` 与程序保留在同一目录。无需安装 Godot 或 Python，显卡驱动需支持 OpenGL 3.3。

1. **创建角色**　点击「新建角色」，从[十二套形貌](docs/screenshots/living_choose.png)中选一套，输入名字并确认创建，再点「开始游戏」。用 **WASD** 或方向键移动，滚轮缩放，靠近人物或门口按 **E** 交互。
2. **寻找开窍花海**　按 **Q** 查看指引，按 **M** 打开山志标记目的地。开窍后再按 **Q**，可以查看未来两分钟的蛊粮缺口。
3. **试一次远行**　按 **T** 看沿途天气。在 **M → 五域全图** 搜「归帆埠」，点「街巷」选鱼市，再点「标记门前」。关图后沿金线走，进入东海水域会自动登舟。

**更新前请备份角色。** Windows 试玩版共用 `%APPDATA%\Godot\app_userdata\Gudao-Win64-Trial\characters`，与源码版分开保存。按 **Esc** 可以保存并返回角色选择。角色陨落后无法继续。[存档规则](godot/README.md#保存与范围) · [历史版本](https://github.com/pgszz/-Cultivation-in-the-Gu-Realm/releases)

**随包地图**　双击 `五域行图.html` 可离线查地标、补给和路线。包内另有 9 张高清地图和 6 条行程示例。行图包含两处隐藏洞口，想自行发现的玩家可以先用游戏内的山志。[行图用法](docs/design/五域连续世界地图.md#离线行图)

## 当前可玩内容

- **修行与用蛊**　借希望蛊开窍后，通过温养空窍和冲关修至五转巅峰。120 种正式蛊虫各有用途与供养需求。击杀不会增加修为。[蛊虫图鉴](docs/design/蛊虫图鉴.md) · [开窍与修行](docs/design/希望蛊开窍系统.md)
- **五域游历**　从南疆走到中洲、北原和西漠，或出海探岛。五域有 203 处踏查点，四季中会出现 16 种天气。按 **M** 查驿站和补给，按 **T** 看预报。[五域地图](docs/design/五域连续世界地图.md) · [天气与避险](docs/design/时辰与天气.md)
- **街坊往来**　到驿站接一封托信，去古月寨看阿箬学编药篓，或在听潮港帮何明烛挑一盏灯。按 **C** 查看你亲历的往来，隔天再访还能听到后话。[寻人和托信](godot/README.md#寻人托信与街坊往来)
- **战斗与纪事**　在商家城演武场练习架招、反击和蛊术对波。按 **L** 翻阅[青茅纪事](godot/README.md#青茅纪事)，追踪人物行踪，或在狼潮来时参加[东南山口守寨](godot/README.md#东南山口守寨)。[实机对练](docs/screenshots/attack_streams.mp4) · [青茅山人物](docs/screenshots/canon_people_gallery.png)

<details>
<summary>展开完整玩法表，查看各域地理志、战斗、生态和存档说明</summary>

| 内容 | 当前范围 | 详细说明 |
| --- | --- | --- |
| 地表与地下 | **M → 五域全图**。地表共 2432×1920 格，五域连续通行，可步行或行舟。203 处踏查点含 28 营，130 处建筑入口，另有两层 128×96 洞网 | [五域地图与行路](docs/design/五域连续世界地图.md) · [实机全图](docs/screenshots/five_regions.png) · [五域实景与柜台](docs/screenshots/README.md#五域连续世界与行图--2026-12-29) · [离线行图](docs/design/五域连续世界地图.md#离线行图) · [地图设计](docs/design/地图设计.md) |
| 时辰与天气 | 按 **T** 或点左上角天气看五域预报。早晨、中午、傍晚、深夜随青茅历轮转，四季影响 16 种天气。恶劣天气提前 8 秒预警 | [时段、天气与避险](docs/design/时辰与天气.md) · [实机短片](docs/screenshots/weather_journey.mp4) |
| 探索与交互 | 随行小地图、山志就近定位、可拖动概览、分类搜索与跨层标点。支持攀山、横凿山洞、游泳、挖连片浅坑、砍倒树竹、[击飞撞物](docs/design/环境破坏系统设计.md#人物击飞与碰撞)、破墙通行和房屋地板修缮，水火霜可联动破岩 | [地图设计](docs/design/地图设计.md#地图交互)、[环境破坏](docs/design/环境破坏系统设计.md)、[元素反应](docs/design/元素碰撞反应.md) |
| 南疆与商家城 | 29 处山川、23 家族的地理志；搜“赌石坊”可预览商家城街图，进城后按 M 点门牌引路。提供演武、赌石、交易和订单 | [南疆地理志](docs/design/南疆地图与家族.md)、[商家城](docs/design/商家城与演武赌石.md) |
| 五域目录 | **M → 按原著整理**，查阅 164 条有正文依据的地名、家族、门派等记录。切换“游戏地点”可看其余 85 条。各域详图的“全境踏查”可选街市、补给营地或待踏查地点。“在售补给”可按货品查找营业店铺并标记门前 | [地图设计](docs/design/地图设计.md#五域目录) · [沿路指引](docs/screenshots/five_route.png) |
| 北原山川 | M → 五域全图 → 北原，可查出处和标记路线。从人烟山或碧龙江北上，经中洲驿路步行到北原。21 处踏查点含 4 个营地 | [北原山川与步行路线](docs/design/北原山川.md) |
| 东海舆图 | M → 东海地图，查阅海域、岛屿和势力关系。27 条记录中，10 处有相对位置依据，5 处用菱形示意，12 条只收录文字。东海地表 30 个落脚点，入海自动登舟 | [东海舆图与出处](docs/design/东海舆图.md) |
| 中洲山河志 | M → 中洲地图，按地名或门派查 21 条地理记录与十大古派。图上区别有据方位和推定落点，20 处可标地表，加上补充地名与自设关津共 27 处可踏查 | [中洲山河志](docs/design/中洲山河志.md) |
| 西漠地理志 | M → 五域全图 → 西漠，查阅 15 处地名和正文依据，可预览商路。连通地表共 29 处，韩家村等四地有柜台 | [西漠地理志](docs/design/西漠地理志.md) |
| 单人对练 | 商家城演武场可练拳脚、险避反击和蛊术对波。开窍后按 G 为自己和电脑陪练配蛊，可试五套杀招与拆招。[三种喷法与持续对波](docs/screenshots/attack_streams.mp4) · [六式与各类蛊术](docs/screenshots/attack_vfx.mp4) | [练习方法](godot/README.md#演武场单人对练)、[对战规则](docs/design/多人联机详细设计.md#双方面对面的切磋规则) |
| 近战与破防 | 凡人也能右键架招、左键反打。强盗残血追击，成年妖兽受伤狂怒，战后按 G 收取遗物和猎获。连续攻击同一墙段能打开缺口 | [近战与反击](godot/README.md#近战与反击)、[建筑耐久](docs/design/环境破坏系统设计.md#建筑耐久与硬度) |
| 人物与社交 | [十二套开局形貌](docs/screenshots/living_choose.png)。111 名移动人员含 76 名街坊、柳禾等 31 名行人及四位原著人物。19 个街区另有 57 位新店主。可[寻访](docs/screenshots/living_roster.png)、捎信、互相包扎和见证手艺传承。37 对亲友有各自的心事，能在[听潮港看送灯](docs/screenshots/living_lantern_give.png)，隔天再去听后话 | [人员系统](docs/design/人员活动系统设计.md)、[街坊实机图](docs/screenshots/README.md#街坊往来与山野生态--2026-12-30)、[关键人物](docs/design/青茅山关键人物.md) |
| 开窍与修行 | 凡人开局，希望蛊开窍；创建时固定随机资质，一至五转温养/冲关、同转舍利与四五转原创资质蛊 | [开窍](docs/design/希望蛊开窍系统.md)、[资质与舍利](docs/design/百蛊扩充.md) |
| 用、养、炼 | 120 种正式蛊的独立插画、实例、专属供养与能力。1–9 催动，Z / X 翻页，Q 定位任一已炼化的体内蛊。另有三条二转合炼路线 | [多蛊操作](godot/README.md#同时使用多只蛊)、[名录总索引](docs/design/蛊虫图鉴.md)、[供养](docs/design/蛊虫饥饿度系统设计.md)、[合炼](docs/design/蛊虫升炼系统.md) |
| 身体与生态 | [身体页](docs/screenshots/body_overview.png)可点选 15 组部位。按住 Shift 瞄准人物四肢，刃击可造成[断肢](godot/README.md#瞄准四肢与止血)。另有 20 种肉身蛊、七种动物、两种独立妖兽及 41 处栖息地，狼与赤狐会追猎，幼兽会跟群 | [人体](docs/design/人体结构系统设计.md)、[肉身蛊](docs/design/肉身状态蛊.md)、[动物](docs/design/动物系统设计.md)、[妖兽](docs/design/妖兽系统设计.md) |
| 角色与保存 | 多角色选择、人物状态明细、独立角色存档 version 8，死亡永久作废 | [人物状态](docs/guides/PLAYER_STATUS.md)、[存档规则](docs/development/技术方案.md#存档) |

</details>

游戏仍在开发中。多人联机、专用服务器、完整的 NPC 持蛊修炼和野生寄生生态尚未开放。原著依据、玩法改编与开放范围见 [CANON](godot/CANON.md)。

## 交流与反馈

欢迎加入 QQ 交流群 **568395119**，或发邮件至 [3079231146@qq.com](mailto:3079231146@qq.com)。反馈问题时请附上版本、出错前的操作和截图。

## 文档导航

| 阅读目的 | 文档 |
| --- | --- |
| 开始游玩 | [快速上手](docs/快速上手指南.md)、[完整游戏指南](godot/README.md) |
| 理解规则与时代 | [核心设定](docs/design/核心设定对比.md)、[原著依据](godot/CANON.md)、[世界结构](docs/design/世界维度系统设计.md) |
| 查蛊虫批次 | [图鉴总索引](docs/design/蛊虫图鉴.md)、[十三种用途蛊](docs/design/蛊虫用途扩展.md)、[三十一种原创蛊](docs/design/六十蛊扩充.md)、[四十种修炼与用途蛊](docs/design/百蛊扩充.md)、[二十种肉身蛊](docs/design/肉身状态蛊.md) |
| 查生态与世界 | [完整玩法表](#当前可玩内容)中的专题，以及 [植物与采集](docs/design/植物系统设计.md) |
| 开发与验证 | [技术方案](docs/development/技术方案.md)、[开发检查清单](docs/development/开发检查清单.md)、[验证记录](godot/VALIDATION.md)、[文档维护](docs/development/文档维护说明.md)、[协作说明](AGENTS.md) |
| 美术与素材 | [美术和动画](docs/development/ART.md)、[素材清单与署名](docs/development/CREDITS.md)、[素材接入](docs/development/资源获取实操指南.md)、[截图索引](docs/screenshots/README.md) |
| 后续联机与发布 | [多人设计目标](docs/design/多人联机详细设计.md)、[源码发布与部署边界](docs/development/服务器部署指南.md) |

## 检查项目

### 从源码启动

使用 Godot 4.3 标准版和 GL Compatibility 渲染器。Windows 可双击 [start_game.cmd](start_game.cmd) 导入并启动，也可从 Godot 项目管理器导入 [godot/project.godot](godot/project.godot)，等待导入完成后按 F5。Python 3.10+ 用于检查和打包工具。其他平台尚未验收。

[手动指定引擎](docs/快速上手指南.md#打开现有工程) · [五域整合版打包步骤](docs/development/开发检查清单.md#复现五域行图和-windows-整合包) · [五域山河与动作细节](docs/development/山水光影与动作.md) · [同机位画面对比](docs/screenshots/landscape_comparison.mp4)

### 运行检查

**AI 辅助开发**　Windows 双击根目录的 [AI工作台.cmd](AI工作台.cmd)，或在仓库根目录运行 `python -X utf8 tools/ai.py desk` 后打开打印的本地页面。选一个主题、补充要求，点“复制任务给 AI”。工作台还能查脚本、技能、测试和最近复盘。使用说明见 [AI 协作与验证](docs/development/AI协作.md)。

```powershell
python -X utf8 tools/ai.py doctor
python -X utf8 tools/ai.py plan 地图移动卡顿
python -X utf8 tools/ai.py check 天气 --visual --report
```

源码调试运行时，进入角色后按 **F12** 打开[开发调试台](docs/development/开发调试台.md)，可观察运行状态、检查碰撞并进入临时沙盒试验。

在仓库根目录运行以下命令，将示例引擎路径换成本机实际位置。

```powershell
python -X utf8 tools/check_docs.py
python -X utf8 tools/check_game.py --godot 'C:/Tools/Godot/Godot_v4.3-stable_win64_console.exe' --checks canontest --timeout 240
```

游戏检查自动隔离工程与测试存档。默认保留最近 3 次成功和最近 1 次失败的完整副本。需要长期复用某次工程时，在该次命令末尾加 `--keep-project`。报告、日志和指定截图的保存位置见[自动清理说明](docs/development/开发检查清单.md#测试副本自动清理)。各次验证的断言与限制见 [VALIDATION](godot/VALIDATION.md)。

## 仓库与许可

| 目录 | 内容 |
| --- | --- |
| [godot/scripts](godot/scripts) | 正式代码。先看 [Main.gd](godot/scripts/Main.gd) 和 [模块分工](docs/development/技术方案.md#目录与依赖) |
| [godot/assets](godot/assets) | 游戏素材、着色器与生成来源 |
| [godot/tests](godot/tests) | 隔离测试场景、回归脚本和演示夹具 |
| [docs/design](docs/design) | 世界、人物、修行与生态设计 |
| [docs/development](docs/development) | 架构、验收、素材接入与发布说明 |
| [docs/guides](docs/guides) | 人物状态说明 |
| [docs/screenshots](docs/screenshots/README.md) 与 [docs/validation](docs/validation) | 历史截图、演示和检查记录 |
| [tools](tools) 与 [.agents/skills](.agents/skills) | 启动、检查、打包与协作流程 |

缓存、测试副本、玩家存档、导出二进制及本地归档不提交。

第三方作者、许可与生成来源见 [CREDITS](docs/development/CREDITS.md)。仓库未附小说全文，项目代码尚未指定统一开源许可证。
