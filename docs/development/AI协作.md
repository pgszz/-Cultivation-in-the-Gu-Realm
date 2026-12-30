# AI 协作与验证

[项目协作说明](../../AGENTS.md) · [实现与存档](技术方案.md) · [验收要求](开发检查清单.md) · [专项断言](../../.agents/skills/gudao-godot-check/references/checks.md) · [验证记录](../../godot/VALIDATION.md)

从仓库根目录执行。导航、任务记录与复盘用 Python 3.10+ 标准库即可，离线运行。工作区状态和任务基线还需 Git。执行游戏检查另需 Godot 4.3 stable。

## 用 GODOT BOX 查素材和场景

在已配置 GODOT BOX 的电脑上，先用 Godot 4.3 编辑器打开 [正式工程](../../godot/project.godot)。让编辑器保持打开。盒子里点“新对话”，再点输入框上方的“未归属项目”，选绿色的“蛊道修仙 · 已连接”。只开了编辑器时，新对话仍可能没有归属。

第一次可以用这句话熟悉工程。

> 只查看，不修改文件。读一下当前场景，在资产库里找到月光蛊，告诉我它的图片路径和引用它的脚本。

打开 [主场景](../../godot/main.tscn) 时，编辑器中只有 Main 根节点是正常的。地图和人物由 [Main.gd](../../godot/scripts/Main.gd) 在运行时建立。月光蛊插画可在 [GuArt.gd](../../godot/scripts/art/GuArt.gd) 里按 `moon_blade` 核对。

在本机“资产库”页选“蛊道修仙 · 工程素材”，展开“全部 → Godot 4.3 → 蛊道修仙”。选中“蛊道修仙”可跨分类搜索，选中子目录会缩小范围。试搜“月光”“元石”“南疆”，或双击“蛊虫 gu → 蛊虫插画 painted”浏览。单击图片可查右侧详情中的中文标签和路径。只有标注过的资源可以按对应中文名检索，其他文件可用英文文件名。

该库在本机引用 `godot/assets/` 和 `godot/art/` 的原件。引用索引不随 Git 分发，移动或删除原文件会让引用失效。新增文件可以在目标分类空白处右键选“导入文件”。无需把已有素材再次导入工程。

Godot 4.3 使用 GDBox Link 的场景连接功能。插件按引擎能力加载新版文件系统右键菜单。盒子升级后若连接中断，先检查“项目设置 → 插件”里的 GDBox Link 是否启用，再核对盒子自带的插件模板是否仍兼容 4.3。隔离检查只在测试副本里停用这个插件，避免测试工程自动出现在项目库。

## 打开工作台

Windows 双击 [AI工作台.cmd](../../AI工作台.cmd)。在终端调用时加 `--no-open` 只刷新文件。也可以运行 `python -X utf8 tools/ai.py desk`，用浏览器打开它打印的本地页面。切换主题能暂存本页草稿，刷新页面后草稿清空。搜索框支持玩法词、脚本名、专项名。页面从主题表和技能文件生成，更新项目或完成复盘后重新打开启动脚本即可刷新。

1. 选常用任务或开发主题。写清要改善的操作、复现步骤和想保留的规则。点击“复制任务给 AI”后粘贴到项目对话。生成的文字包含目标、建议技能、检查重点和验证命令。页面不会发送内容或执行命令。
2. 需要自己查阅时，展开实现入口，点技能或专项名打开本地文件。右侧第一条命令只列方案，第二条命令在隔离副本执行并生成报告。浏览器不允许直接复制时，可在已选中的内容上按 Ctrl+C。
3. “最近复盘”只列本机生成的报告，按生成时间取最近六份不同批次。选中一份可筛选同名截图、查看原图、对照日志和性能。工作台使用项目已有的青茅山背景，不依赖本地服务器、账号或 API 密钥。

## 从需求到验证

```powershell
python -X utf8 tools/ai.py
python -X utf8 tools/ai.py start 天气
python -X utf8 tools/ai.py find open_weather
python -X utf8 tools/ai.py plan godot/scripts/ui/WeatherUI.gd
python -X utf8 tools/ai.py plan 地图移动卡顿
python -X utf8 tools/ai.py check 优化天气界面 --dry-run --visual
python -X utf8 tools/ai.py check 天气 --visual --report
```

- 不带参数可看分支、未提交工作量、工程入口、工具位置和主要命令。用 `doctor` 核对主题表、技能、脚本、方法、专项、截图和引擎版本。可传 `--godot` 或设置 `GODOT_EXE`，默认尝试本机 WinGet 安装与 PATH。新脚本和专项尚无主题时列为提示。按新脚本路径规划时，也会从直接引用它的已登记模块推测相关专项。已有路径或方法失效会返回失败。
- 开工用 `start` 记录一份本机任务基线。多人共用工作区时，保留打印的编号。用 `plan --since 编号` 查此后有内容变化的文件，连开工前已修改或未跟踪的文件也能发现。`Main.gd` 按函数内容摘要标出变化，能映射到主题的函数会带出对应专项，全局和未知改动保留基础回归。并行改动也会出现，时间范围无法判定作者。只想处理一个主题时直接用 `plan 喂食`，全部未提交内容用 `plan --changed`。
- `find` 按类名、Autoload 名、方法或中文原文找定义、引用、测试与文档。输出为当前文件行号，需读对应函数确认调用条件。用 `plan` 查入口及建议命令，可以组合多个主题、模块、路径或明确的测试名。英语标识可按文件名输入。中文按关键词匹配，例如“优化天气界面”查天气和布局，“地图移动卡顿”另选多场景性能。主题不匹配时用 `topics` 查同义词。只看机器可读结果可加 `--json`。
- `check` 按计划执行，检查失败会返回非零。界面与美术改动加 `--visual`，按顺序验证 1280×720 和 960×540，含推荐场景。性能采样单独执行。指定 `--report` 生成本轮复盘，双窗口时合并展示。运行前可加 `--dry-run` 核对命令。只查解析可用 `python -X utf8 tools/check_game.py --checks --reuse-imports`。
- `check 文档` 运行文档校验。`check 工具` 运行仓库 Python 测试，涉及打包、浏览器或游戏运行器时要补实际验收。默认每个 Godot 进程超时 420 秒，按任务用 `--timeout` 调整。独立处理较大改动时先用 `plan --changed` 看范围，避免无意间运行其他任务的专项。
- 改动前后固定相同场景、分辨率与画质。保留各自的 `RUN` 批次号，随后用 `python -X utf8 tools/ai.py review 新批次号 --before 旧批次号`。报告里按同名截图对照，查文字截断、对比度、交互区域、动作落点和低画质反馈。没有截图或配置不一致时需补测，不从文件是否存在推断画面质量。

## 主题索引

下表同时供人和 [ai.py](../../tools/ai.py) 使用。模块名按 `godot/scripts/` 下的文件名查找，方法按 [Main.gd](../../godot/scripts/Main.gd) 定位。每格可用空格分隔多项，空项写短横线。命中共享文件时结合改动的具体函数缩小范围。场景调度以 [TestMain.gd](../../godot/tests/TestMain.gd) 和 [隔离运行器](../../tools/check_game.py) 为准。

<!-- ai-topics -->
| 关键词 | 模块 | Main 方法 | 专项 | 补充截图 | 阅读与检查重点 |
| --- | --- | --- | --- | --- | --- |
| 主循环 入口 启动 开局 游戏开发 Godot core | Main GameData | _ready wait_for_world _process _step_world | canontest | menu | [工程入口](技术方案.md#目录与依赖) 确认动态建场、暂停和重进。独立场景先等世界就绪。 |
| 存档 读档 角色 死亡 选角 保存失败 save | CharacterSaves CharacterLoading CharacterPreview StartScreen | enter_character save_game _snapshot _restore_character player_death | charactertest | menu | [存档](技术方案.md#存档) 覆盖缺省、回滚、重启和死亡锁。 |
| 开窍 希望蛊 凡人 awakening | AwakeningUI AwakeningView | guide_awakening open_awakening | awakeningtest | - | [开窍](../design/希望蛊开窍系统.md) 潜力在创建时固定，仪式中断与保存失败不能发蛊。 |
| 空窍 修炼 资质 舍利 突破 温养 aptitude | ApertureState ApertureUI ApertureView CultivationGu | _update_meditation attempt_breakthrough | hundredgutest | aperture meditation | [资质与升阶](../design/百蛊扩充.md) 核对同转限制、上限、消费与保存原子性。 |
| 喂食 喂养 饥饿 供养 蛊粮 feeding | HungerSystem FoodSystem GuManager GuVirtual | _update_owned_gu | feedingsavetest canontest | bag | [食性与饥饿](../design/蛊虫饥饿度系统设计.md) 用实例 ID，核对同名蛊、断粮、本命反噬、失败退粮。 |
| 捕获 炼化 炼蛊 refine | RefinementUI | try_capture _capture_success _update_refine _finish_refine | refinesavetest canontest | refine | [用养炼](../../godot/README.md#开局与用养炼) 检查中断、本命及保存失败时的状态。 |
| 合炼 升炼 guupgrade | GuRefinement GuProgression | register_refined_gu | guupgradetest | aperture | [合炼](../design/蛊虫升炼系统.md) 核对两个实例、材料、费用、继承和失败扣费。 |
| 快捷栏 快捷位 多蛊 居处 multigu | GuBar SkillLibrary GuVirtual | cast_skill equip_gu move_gu turn_gu_page | multigutest gulocationsavetest | aperture | [多蛊](../../godot/README.md#同时使用多只蛊) 检查同名实例、换页、体外禁用与旧档迁移。 |
| 蛊虫 图鉴 蛊术 新蛊 用途蛊 皮蛊 | GameData GuArt CompendiumUI GuEffects UtilityGuEffects BoarCultivation | cast_skill _update_owned_gu buy_gu | utilitygutest sixtygutest canontest | comp gushop | [图鉴](../design/蛊虫图鉴.md) 同步名录、插画、专用供养、实际效果与获取途径。 |
| 肉身蛊 骨改造 锻筋 | BodyGuEffects | cast_skill damage_player | bodygutest | body | [肉身蛊](../design/肉身状态蛊.md) 区分永久改造与临时效果。 |
| 身体 人体 包扎 伤势 治疗 | BodyComponent BodyUI BodyDiagram ActorInjuries NpcInjuries BloodTrail InjuryArt | damage_player treat_part _save_treatment | treatmentsavetest uilayouttest | body | [人体](../design/人体结构系统设计.md) 核对左右部位、出血、无效治疗与退回物品。 |
| 四肢 断肢 瞄准 limb | LimbArt BodyComponent | basic_attack hit_person | limbtest | body | [四肢](../design/人体结构系统设计.md) 检查命中部位、离断和移动限制。 |
| 背包 物品 元石 货币 inventory | Inventory InventoryUI ItemArt | absorb_primeval_stone buy_supply sell_supply | inventorystonetest stonesavetest | bag | [背包](../../godot/CANON.md#背包空窍与快捷位) 检查容量、货币单位与失败回滚。 |
| 拾取 掉落 猎获 战利品 | GroundDrops | kill_enemy | droptest | drops itemtimber | [拾取](../../godot/README.md#野外掉落与拾取) 验证满包余量、隔墙及跨层。 |
| 战斗 战斗手感 打击感 手感 出招 攻防 平衡 难度 疾步 闪避 近战 攻击 敌人AI 架招 反击 击飞 combat | CombatFlow CombatBalance CombatSounds CombatHUD ActorImpact Player Enemy | basic_attack damage_enemy damage_player _update_enemies | combattest balancetest | gucombat | [战斗](../design/人员活动系统设计.md) 检查攻防时序、受伤、位移和结算。 |
| 特效 弹道 投射 月刃 对波 喷射 拖尾 粒子 护盾 护体 vfx | GuVfx CombatDepth GuardSurface GuSpellArt AttackArt AttackLayers Fx FxMaterials ClashVfx GuClash ElementJet StreamCombat TopLayer | cast_skill spawn_projectile _advance_projectiles | guvfxtest | gucombat | [材质](ART.md#战斗特效材质) 对照两档画质、命中帧、尾迹与残留，表现层不重复结算。 |
| 对练 陪练 切磋 演武场 duel | DuelGu DuelRules DuelPractice DuelPartner DuelLoadout | _unhandled_input | dueltest guvfxtest | - | [单人对练](../../godot/README.md#演武场单人对练) 检查换边、同帧判定和正式角色隔离。 |
| 人物动画 角色动画 角色动作 人物动作 角色美术 动作 动画 外观 受击 序列帧 美术 素材 精灵 | ActorAnimation ActorMotion LayeredActor CollapseAnimation PaintedArt PortraitArt PaintedPortrait | _build_player | arttest appearancetest | vitals | [人物美术](ART.md) 核对轮廓、动作重心、暂停和倒地终态。 |
| 人员 行人 商队 强盗 人物AI NPC 日程 population | PopulationSystem WorldPerson Npc NpcConversation | active_npcs talk_to_person _step_world | populationtest | population | [人员](../design/人员活动系统设计.md) 核对日程、路线、遮挡、交战、交易与存档。 |
| 街市 街坊 摊位 街头 住民 药篓 接活 | StreetLife StreetFolk StreetServices StreetGesture BasketOrders | active_npcs talk_to_person | livingtest populationtest | population | [街市](../design/人员活动系统设计.md) 核对摊位、人物日程、服务、药篓交付和保存失败的回滚。 |
| 人物查看 社交 好感 交谈 目击 | NpcSocial NpcInspectUI NpcSightCard NpcSightUI NpcBubbles NpcGuArts | inspect_person person_at_screen | inspecttest socialtest | npcinspect npcrelations | [社交](../design/人员活动系统设计.md) 检查视距、头像、点击穿透、死亡与跨场景。 |
| 赠礼 盗窃 交易 物品交换 | PersonExchange NpcGiftRules | talk_to_person | exchangetest inspecttest | npcitems | [交易](../design/人员活动系统设计.md) 对照双方库存、拒收和敌对分支。 |
| 人物素材 分层形象 肖像 衣装 | CharacterLibrary NpcAppearance NpcHeadRig StreetPortrait | _build_npc | librarytest appearancetest | population | [人物分层](ART.md#npc-分层素材库) 对照朝向、透明边缘、头肩与存档恢复。 |
| 原著人物 方源 方正 青书 白凝冰 | CanonPeople | _build_npc | canonpeopletest | npcinspect | [关键人物](../design/青茅山关键人物.md) 区分正文、游戏台词与未还原的完整持蛊。 |
| 纪事 狼潮 守寨 人祖传 冰爆 | MountainJourney JourneyUI MountainSigns WolfTide WolfSigns WarPost IceBloom IceField IceMemory RenZuBook | _step_world | journeytest | - | [青茅纪事](../../godot/README.md#青茅纪事) 对照介入和无人干预，死亡、跨层与读档不重复结算。 |
| 生态 动物 妖兽 野兽 wildlife | WildlifeSystem WildlifeData WildlifeTracks WildlifeArt | _spawn_initial_enemies _make_host _update_spawn | wildlifetest | wildlife wildlifebeasts | [动物](../design/动物系统设计.md) 和[妖兽](../design/妖兽系统设计.md) 分开核对成长、刷新、战利品与修炼。 |
| 五域生态 栖息地 兽迹 觅食 追猎 兽群 足迹 动物AI | WildlifeSystem WildlifeData WildlifeTracks TravelGuide WildInstinct WildFootprints | _update_spawn | ecologytest wildlifetest | wildlifefield | [栖息地](../design/动物系统设计.md) 核对地表落点、道路可达、安全区、感知与捕食，区分位置探查和实际刷新。 |
| 动物动画 步态 追击 | WildlifeAnimation | update_enemy _enemy_attack | wildlifeanimtest | wildlifefield | [生灵动作](ART.md) 检查命中帧、追击、碰撞停步和倒地。 |
| 界面 布局 菜单 修行录 按钮 面板 排版 截断 字号 UI | UIStyle HUD JournalUI | _build_menus open_journal _unhandled_input | uilayouttest | menu journal | [布局](../../godot/README.md#画面与设置) 两档窗口都点最窄按钮，检查长文本、焦点、返回与暂停。 |
| 状态 属性 状态栏 血条 HUD | PlayerStatus PlayerHUD CharacterUI WorldVitals VitalBar | _build_hud | statustest uilayouttest | character vitals | [人物状态](../guides/PLAYER_STATUS.md) 检查状态来源、持续时间、遮挡和真元上限。 |
| 操作 移动 输入 设置 窗口 快捷键 按键 操控 迟滞 | GameSettings SettingsUI | _input _unhandled_input _update_player _toggle_quality | controltest | menu | [输入](../../godot/README.md#操作) 复查焦点、关闭、缩放与重启恢复。 |
| 天气 时辰 时段 预报 雨雪 暴雨 夜色 天色 weather | WeatherSystem WeatherData WeatherClock WeatherUI WeatherIcon WeatherSurface WeatherView WeatherAudio | _build_weather open_weather _update_night | weathertest | - | [时辰与天气](../design/时辰与天气.md) 比较晴雨、夜色、预警、遮蔽和跨区，改属性再查 statustest。 |
| 天气性能 weatherperf | WeatherView WeatherSurface | _update_night | weatherperf | - | [天气](../design/时辰与天气.md) 同机核对七场全画质采样，低画质另验可读性。 |
| 地图 小地图 标点 图钉 迷雾 山志 导航 map | MiniMapUI AtlasMap AtlasOverview MapPins FogOfWar MapPlaces | set_waypoint _update_waypoint | maptest worldquerytest | map worldmap | [地图](../design/地图设计.md) 核对点击坐标、未知地表、读档和跨层导航。 |
| 五域 全图 跨域 界壁 行舟 街巷 迁移 画卷 | FiveRegions RegionalTerrain TravelSettlements RegionArt RegionBanner RegionMigration WorldAtlas ScrollAtlas WorldDirectory TravelGuide StreetAtlas StreetArt WorldLoading | wait_for_world _try_poi_interact | fiveregionstest maptest worldquerytest | worldmap | [连续世界](../design/五域连续世界地图.md) 检查步行、航海、门户、旧图迁移和迷雾，避免按站传送。 |
| 行图 导图 图册 atlasexport | FiveRegions TravelSettlements | wait_for_world | atlasexporttest | - | [行图导出](开发检查清单.md#复现五域行图和-windows-整合包) 保留本次副本供构建路网。 |
| 南疆 出生 青茅山 | SouthTerrain SouthernBorderData SouthernBorderMap SouthernBorderUI | random_spawn | southterraintest maptest southwildstest | village | [南疆](../design/南疆地图与家族.md) 核对三江、山脊、家族和出生可达性。 |
| 南境 黄龙江 白骨山 三叉山 | SouthWilds SouthWildsArt | _try_poi_interact | southwildstest southapproachtest | mapfrontier | [南境](../design/地图设计.md#南境步行路线) 检查过桥、揭雾、采集、防重复和保存。 |
| 路牌 木牌 桥梁 问路 指路 | SouthWilds BridgeArt | _try_poi_interact | southlandmarktest southwayposttest southcamptest | mapguide | [地标](../design/地图设计.md#南境步行路线) 核对两头方向、能见范围和取消标记。 |
| 营地 委托 踏查 | CommissionLedger VillageUI | claim_camp_supplies mark_commission_counter | southordertest southcamptest canontest | commissions camp | [委托](../../godot/README.md#可选山寨委托) 核对接取前踏查、柜台停办、容量与唯一奖励。 |
| 北原 草原 | NorthernPlainsData NorthernPlainsArt NorthernPlainsMap NorthernPlainsUI NorthTerrain | _try_poi_interact | northplainstest fiveregionstest | - | [北原](../design/北原山川.md) 检查南行入口、界壁与旧档。 |
| 东海 舆图 | EasternSeaData EasternSeaUI EasternSeaMap | update_water_state | eastseatest fiveregionstest | - | [东海](../design/东海舆图.md) 核对方位依据、航线和查阅隔离。 |
| 中洲 古派 | CentralContinentData CentralContinentMap CentralContinentUI | _try_poi_interact | centraltest fiveregionstest | - | [中洲](../design/中洲山河志.md) 核对门派检索与地表对应。 |
| 西漠 沙丘 沙漠 | WesternDesertData WesternDesertMap WesternDesertUI WesternDesertTerrain | _try_poi_interact | westdeserttest fiveregionstest | - | [西漠](../design/西漠地理志.md) 检查绿洲、商路连通和预览。 |
| 三域 见闻 远游 | PilgrimageUI PilgrimageMap PilgrimageRecords WorldLore | _unhandled_input | pilgrimagetest | notes | [见闻](../design/远游纪年.md) 查阅不移动人物、不揭雾、不发奖励。 |
| 商家城 商量山 商区 赌石 | ShangCity ShangCityData ShangStreets ShangCityUI ShangCityMap ShangStoneView ShangOpponent | _try_house_interact | shangtest | - | [商区](../design/商家城与演武赌石.md) 覆盖门牌、交易、赌石、演武死亡和返程。 |
| 村寨 山寨 白家寨 熊家寨 建筑 商铺 | SettlementData SettlementWalls VillageUI HouseInterior HouseStructure | _try_house_interact enter_house exit_house | villagetest | baidistrict xiongdistrict | [聚落](../../godot/README.md#白家与熊家街区) 检查进出、逐户交谈、毁屋与服务状态。 |
| 地形 地下 山体 洞穴 挖掘 凿岩 | TerrainLayers TerrainChunk MountainRelief | change_layer hit_terrain | terraintest worldquerytest | blockmountain underground | [地层](../design/地图设计.md#分层山体与地下洞网) 逐层耐久、横凿、入口和双向路线。 |
| 环境 元素 反应 水火霜 游泳 | EnvironmentInteractions ElementUI | projectile_terrain_hit update_water_state | adventuretest | reaction | [元素反应](../design/元素碰撞反应.md) 用实际落点验证首障碍与有限反应。 |
| 破坏 修缮 砍树 房屋 坍塌 | DestructionSystem GroundDamage TimberDamage InteriorFixtureVisual HouseAnimation | strike_world repair_world_object | arttest terraintest worldquerytest | destruction repair | [破坏](../design/环境破坏系统设计.md) 检查开路、产料唯一性、修复占位与读档。 |
| 碰撞 查询 寻路 遮挡 | World SurfaceObstacles | _update_player active_enemies | worldquerytest maptest | occlusion | [地表查询](技术方案.md#地图与性能边界) 核对边界与命中顺序、破损恢复和小地图。 |
| 渲染 地表 缓存 地块 景观 植被 缩放 画面 画质 场景美术 视觉效果 | TerrainRenderCache WorldProp LandscapeArt ShoreArt | _update_camera wait_for_world | rendertest zoomtest | village | [渲染](技术方案.md#地图与性能边界) 检查滚轮近远景、离屏变更、静止复用与缓存预算。 |
| 光照 灯光 阴影 光影 层次 | LightVisibility LocalLights SunShadows SurfaceDetails | _update_night | depthtest rendertest | village | [光照](ART.md) 对比晨昏、夜间遮挡、室内外光源和地表细节。 |
| 性能 帧率 卡顿 掉帧 加载慢 启动慢 帧时间 卡死 FPS P95 perftest | World | _process _step_world | perftest | - | [开局采样](开发检查清单.md#五域窗口采样) 记录设备和冷加载，避免用开局代表所有场景。 |
| 多场景 跨区性能 perfscenes | TerrainRenderCache | _step_world | perfscenes zoomtest | - | [场景预算](开发检查清单.md#五域窗口采样) 逐场核对 FPS、P95、冷帧与滚轮峰值。 |
| 调试台 沙盒 控制台 F12 | DevConsole DevCatalog DevCommands DevProbe | in_debug_sandbox save_game | consoletest | - | [调试台](开发调试台.md) 核对只读权限、进入前保存、退出与角色隔离。 |
<!-- /ai-topics -->

## 复用范围与证据

`check` 使用 [check_game.py](../../tools/check_game.py) 的 `--reuse-imports`。只有导入成功、批次已完成且仍保留工程的副本可供复用。校对 Godot 版本、工程设置、插件、每张原图、对应的 `.import`、两份导入产物和编辑器资源索引的摘要。只在新测试副本中恢复匹配的二维纹理及其索引行。脚本和其他资源重新解析。索引无法识别时退回正常导入。所有批次都先运行无头导入，失败就停止该批游戏专项。给 `ai.py check` 加 `--cold` 或直接运行 `check_game.py` 不加复用参数可做全新导入。

任务基线文件位于 `.test-runs/ai/`，只存路径、函数名、内容摘要和起始改动列表。每批检查在自己的目录保存 `snapshot.json`、`report.json`、日志和可用的截图。快照在写入隔离配置前从副本读取，排除 Markdown、缓存与临时输出。多个批次可用 `--source-project` 指向同一份固定工程。历史结果和当前工作区不同或缺少输入记录时，以实际副本为限。

复盘只使用本轮 RUN 编号，不读取共享的 `latest.txt`。页面在 `.test-runs/ai/review-…/`，常规截图和日志直接指向批次目录。每批最多另存 40 MiB 临时专项截图，超出时在报告中提示仍依赖工程副本的图片数量。需要长期保留全部原图时按[副本保留规则](开发检查清单.md#测试副本自动清理)使用 `--keep-project`。只需终端判读时使用 `review 批次号 --no-html`。失败批次同样生成报告，命令返回非零。

同名图片可以并排看。窗口设置和图片尺寸相同才能滑动对比。随机出生地、时段和人物状态可能不同。点击图片放大，方向键切换，Esc 关闭。脚本错误显示首个有效位置，失败断言按原文在对应副本中查找。性能采样必须覆盖该专项要求的场景，配置、画质或采样时长不满足条件时不计算差值。

交付时写出实际执行的批次、可观察的结果、失败或未覆盖的范围。性能按同一设备、引擎、渲染器、窗口、视口、同步设置和采样条件对照。报告显示差值仅帮助定位回归，需要结合对应代码和重复采样判断原因。

## 维护工具

主题表对应 [索引](../../tools/ai_context.py)，[工作台](../../tools/ai_desk.py) 和命令行共用一份数据。[批次复盘](../../tools/ai_review.py) 读取隔离运行器的真实输出。更新表格后运行 `python -X utf8 tools/ai.py doctor` 和 `python -X utf8 tools/check_docs.py`。实测例子与边界见[验证记录](../../godot/VALIDATION.md)。

```powershell
python -X utf8 -m unittest discover -s tools -p "test_*.py"
python -X utf8 tools/ai.py desk
node tools/check_ai_pages.cjs .test-runs/ai/desk/index.html
```

最后一条为可选的离线浏览器验收，需 Node 20+、可载入的 `playwright-core` 和 Chromium。可以设置 `ATLAS_CHROMIUM` 指向现有浏览器，命令末尾再列若干复盘页路径可一起测试。工作台与报告平时打开无需 Node。
