# 蛊道修仙

**Cultivation in the Gu Realm** — 基于 Godot 4.3 的 2D 实时单机自由探索试玩。以《蛊真人》青茅山前期为背景，围绕蛊虫的用、养、炼与空窍修行展开，不强制复演小说剧情。

当前正式蛊虫 **120 种**，人物可修行至五转。原著依据、游戏改编与未开放内容分别记录，详见 [CANON](godot/CANON.md)。

![青茅山关键人物与独立动作](docs/screenshots/canon_people_gallery.png)

## 启动游戏

**Windows 64 位试玩包**可直接分享完整 ZIP。解压后打开 `Gudao-Win64` 文件夹，双击 `Gudao.exe`，让同目录的 `Gudao.pck` 与它保持在一起。无需安装 Godot 或 Python。试玩包使用独立的角色目录，见[游戏指南](godot/README.md#启动与角色)。

**从源码启动**需要 Godot 4.3 标准版，使用 GL Compatibility 渲染器。Windows 双击 [start_game.cmd](start_game.cmd)，启动器先完成资源导入与检查，再打开角色选择。也可用 Godot 项目管理器导入 [godot/project.godot](godot/project.godot)，等待导入完成后按 F5。

初次安装、手动指定引擎与开局路线见 [快速上手](docs/快速上手指南.md)；完整键位和游玩说明见 [游戏指南](godot/README.md)。Python 3.10+ 仅用于仓库检查脚本，游戏运行不依赖 Python。已有 Windows 验证记录，其他平台尚未验收。

## 当前可玩内容

玩家是同时代的独立角色，从凡人开局，修行至五转巅峰。可从古月寨沿多条山路南下，走到黄龙江、白骨山和三叉山，自选次序或中途折返。**P** 只查阅[三域见闻](docs/design/远游纪年.md)。

想往南走，可以在岔口看木牌，或在渡口营、崖下营和谷底营按 **E** 问路。开窍后可按 **Q** 查未来两分钟的蛊粮缺口。打开 **M** 搜索已经发现的物资，给沿途想再来的地方留一枚能改名的个人图钉。回寨后可凭先前的[踏查记录](godot/README.md#可选山寨委托)交付委托。

按 **L** 打开“世界”，可查阅[青茅纪事](godot/README.md#青茅纪事)、标记人物行踪，或翻阅《人祖传》七篇选读。左上角显示青茅历。世界页可预览事件日期，查阅人物变故及其后果。狼潮来时，可沿[东南山口防线](godot/README.md#东南山口守寨)迎敌、包扎、领料修门，或交验狼眼换取物资。使用远睛蛊、望野枭蛾蛊观察他人持蛊，亲眼看到的蛊术和杀招会记入人物资料。你也可以抢先寻得酒虫、示警青书、向白凝冰指路或请方正疏散寨民。纪事结束后仍可自由游历。

| 内容 | 当前范围 | 详细说明 |
| --- | --- | --- |
| 地表与地下 | 480×480 格地表、25 处建筑入口、44 处野外探索点，白家与熊家各九处建筑。黄龙江沙洲、白骨山枯松径与石板隘、三叉山花径可双向步行。地下有两层 128×96 洞网 | [地图设计](docs/design/地图设计.md)、[南境步行路线](docs/design/地图设计.md#南境步行路线) |
| 探索与交互 | 随行小地图、山志就近定位、可拖动概览、分类搜索与跨层标点。支持攀山、横凿山洞、游泳、挖连片浅坑、砍倒树竹、[击飞撞物](docs/design/环境破坏系统设计.md#人物击飞与碰撞)、破墙通行和房屋地板修缮，水火霜可联动破岩 | [地图设计](docs/design/地图设计.md#地图交互)、[环境破坏](docs/design/环境破坏系统设计.md)、[元素反应](docs/design/元素碰撞反应.md) |
| 南疆与商家城 | 29 处山川、23 家族的地理志；商家城独立商区可行走，提供演武、赌石、交易和订单 | [南疆地理志](docs/design/南疆地图与家族.md)、[商家城](docs/design/商家城与演武赌石.md) |
| 单人对练 | 商家城演武场可练拳脚、险避反击和蛊术对波。开窍后按 G 为自己和电脑陪练配蛊，可试五套杀招与拆招。[对波短片](docs/screenshots/duel_clash.mp4) | [练习方法](godot/README.md#演武场单人对练)、[对战规则](docs/design/多人联机详细设计.md#双方面对面的切磋规则) |
| 近战与破防 | 凡人也能右键架招、左键反打。强盗残血追击，成年妖兽受伤狂怒，战后按 G 收取遗物和猎获。连续攻击同一墙段能打开缺口 | [近战与反击](godot/README.md#近战与反击)、[建筑耐久](docs/design/环境破坏系统设计.md#建筑耐久与硬度) |
| 人物与社交 | 31 名普通移动人员（含南境散商柳禾）及方源、方正、白凝冰、青书。24 套固定形象与 [NPC 分层素材库](docs/development/ART.md#npc-分层素材库)生成的 [28 种不同搭配](docs/screenshots/README.md#npc-分层外观与动作--2026-12-14)，含日程、交流、交易、赠礼、盗窃和伤亡记录 | [人员系统](docs/design/人员活动系统设计.md)、[关键人物](docs/design/青茅山关键人物.md) |
| 开窍与修行 | 凡人开局，希望蛊开窍；创建时固定随机资质，一至五转温养/冲关、同转舍利与四五转原创资质蛊 | [开窍](docs/design/希望蛊开窍系统.md)、[资质与舍利](docs/design/百蛊扩充.md) |
| 用、养、炼 | 120 种正式蛊的独立插画、实例、专属供养与能力。1–9 催动，Z / X 翻页，Q 定位任一已炼化的体内蛊。另有三条二转合炼路线 | [多蛊操作](godot/README.md#同时使用多只蛊)、[名录总索引](docs/design/蛊虫图鉴.md)、[供养](docs/design/蛊虫饥饿度系统设计.md)、[合炼](docs/design/蛊虫升炼系统.md) |
| 身体与生态 | [身体页](docs/screenshots/body_overview.png)可点选 15 组部位。按住 Shift 瞄准人物四肢，刃击可造成[断肢](godot/README.md#瞄准四肢与止血)。另有 20 种肉身蛊、七种动物、两种独立妖兽及 16 处栖息地 | [人体](docs/design/人体结构系统设计.md)、[肉身蛊](docs/design/肉身状态蛊.md)、[动物](docs/design/动物系统设计.md)、[妖兽](docs/design/妖兽系统设计.md) |
| 角色与保存 | 多角色选择、人物状态明细、独立角色存档 version 8，死亡永久作废 | [人物状态](docs/guides/PLAYER_STATUS.md)、[存档规则](docs/development/技术方案.md#存档) |

背包、空窍与快捷位分别管理。击杀不奖励修为，玩家可通过采集、[野外拾取](godot/README.md#野外掉落与拾取)、交易和可选委托维持供养。商家城为单独商区。地理志中的其他远地仍有部分仅供查阅；完整五域、NPC 持蛊修炼、完整野生寄生生态、未炼化蛊供养、多人及专服尚未开放。

## 文档导航

| 阅读目的 | 文档 |
| --- | --- |
| 开始游玩 | [快速上手](docs/快速上手指南.md)、[完整游戏指南](godot/README.md) |
| 理解规则与时代 | [核心设定](docs/design/核心设定对比.md)、[原著依据](godot/CANON.md)、[世界结构](docs/design/世界维度系统设计.md) |
| 查蛊虫批次 | [图鉴总索引](docs/design/蛊虫图鉴.md)、[十三种用途蛊](docs/design/蛊虫用途扩展.md)、[三十一种原创蛊](docs/design/六十蛊扩充.md)、[四十种修炼与用途蛊](docs/design/百蛊扩充.md)、[二十种肉身蛊](docs/design/肉身状态蛊.md) |
| 查生态与世界 | 上表各专题，以及 [植物与采集](docs/design/植物系统设计.md) |
| 开发与验证 | [技术方案](docs/development/技术方案.md)、[开发检查清单](docs/development/开发检查清单.md)、[验证记录](godot/VALIDATION.md)、[文档维护](docs/development/文档维护说明.md)、[协作说明](AGENTS.md) |
| 美术与素材 | [美术和动画](docs/development/ART.md)、[素材清单与署名](docs/development/CREDITS.md)、[素材接入](docs/development/资源获取实操指南.md)、[截图索引](docs/screenshots/README.md) |
| 后续联机与发布 | [多人设计目标](docs/design/多人联机详细设计.md)、[源码发布与部署边界](docs/development/服务器部署指南.md) |

## 检查项目

在仓库根目录执行；将引擎示例路径替换为本机实际位置。

```powershell
python -X utf8 tools/check_docs.py
python -X utf8 tools/check_game.py --godot 'C:/Tools/Godot/Godot_v4.3-stable_win64_console.exe' --checks canontest --timeout 240
```

游戏检查自动隔离工程与测试存档。各次运行的源码快照、断言、截图与限制统一记录在 [VALIDATION](godot/VALIDATION.md)，不能把历史通过数视为当前完整版本已经验收。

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

## 交流与反馈

- QQ 交流群：**568395119**，[游戏首页](docs/screenshots/character_roster.png)左下角也显示群号。可在 QQ 中搜索加入，交流玩法或反馈问题。
- 联系邮箱：[3079231146@qq.com](mailto:3079231146@qq.com)。
