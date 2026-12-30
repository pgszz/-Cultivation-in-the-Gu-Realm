# 当前检查与历史入口

更新：2026-12-29。[回归工作流](../SKILL.md) · [实际验证记录](../../../../godot/VALIDATION.md) · [截图索引](../../../../docs/screenshots/README.md)。

## 运行与判读

从根目录使用 `python -X utf8 tools/check_game.py --checks <入口> --resolution 1280x720 --timeout 240`，需要时加 `--godot`。运行器复制工程，并为每项检查设置独立用户数据命名空间；同一角色的重启检查保留对应测试命名空间。窗口测试顺序执行，尤其不能并行运行依赖鼠标或窗口切换的检查。

通过 `--source-project` 指定开发快照时要保留测试场景与脚本。只有运行文件的发行快照可单独执行空的 `--checks` 检查导入，运行行为专项请使用开发工程。截图检查要求在本次运行生成对应的 PNG 文件。

行为专项需同时满足退出正常、对应大写 `XXXTEST checked=非零 failures=[]` 且无 SCRIPT ERROR / Parse Error；数目含截图保存断言时应说明。界面变化检查 1280×720 与 960×540，打开图片核对，不以截图文件存在代替视觉验收。完整参数以 [check_game.py](../../../../tools/check_game.py) 的 CHECKS / SHOTS 为准。

## 行为专项

| 入口 | 范围 |
| --- | --- |
| `depthtest` | 隔离窗口检查山坡脚点、遮挡、光影、城寨、步态、蛊术及五域画卷交互。截图保存计入断言。录制的帧率与实时性能分开报告。 |
| `consoletest` | [开发调试台](../../../../docs/development/开发调试台.md)窗口输入、只读权限、命令边界、跨层与临时生灵、存档失败、死亡隔离和重进角色。查看 `project/shot_console_readonly.png`、`shot_console_catalog.png` 和 `shot_console_monitor.png` |
| `uilayouttest` | 窗口模式。首页与 QQ 群号、弹窗焦点、导航遮挡、修行录九页切换时面板位置与页签等宽检查、15 处人像与标签点击、伤势显示、出血定位、包扎、再伤和痊愈、元石与蛊虫按钮、检索、图鉴关闭恢复操作和商铺。含截图与边界断言，分别检查 1280×720 和 960×540 的 `project/shot_ui_*.png` |
| `journeytest` | 新角色按 L、翻阅《人祖传》与书签、人物追踪和 E 传话、三批狼潮与巡卫包扎返岗、山口失守和跨层掉落、冰隙受困、塌方后进洞、酒虫归属与传话失败回滚、无人干预和改道与提前死亡、木魅与血幕、冰爆与回放、冻伤与避难、旧档和读档防重演。测试定点移动并推进游戏时间，含 `project/shot_journey_*.png` 截图断言 |
| `canontest` | 当前正式规则、真实 GUI 输入、战斗、用养炼、身体、委托、碰撞路线和保存；含山寨专项 |
| `awakeningtest` | 凡人创建、固定潜力、限制、Q 导航/E 花海、仪式完成/中断/死亡/离场、写盘失败回滚、旧档与希望蛊图鉴 |
| `charactertest` | 新建/选择/删除、多角色隔离、死亡锁、旧档一次迁入、旧版角色图片缺失时读写进度、损坏档和写盘失败；运行器追加 `characterrestart` |
| `guupgradetest` | 二转冲窍、材料多实例、实际合炼按钮、失败扣费、身份/快捷/口粮继承、月芒/白玉/月霓裳能力与保存；三档缩放下鼠标庇护、持续绘制与 NPC 真实减伤 |
| `utilitygutest` | 十三种用途蛊三寨购买、炼化、施法/治疗/控制/冷却/采集/视野及保存；全表专用口粮按实际总价采购，四种肉身口粮真实按钮、余额不足与伪造价格 |
| `sixtygutest` | 31 种原创蛊及此前名录，资源原子结算、转数门槛、互斥、弹道/中毒/环境/凿岩与保存 |
| `hundredgutest` | 40 种新增蛊、同转舍利各小阶消费、失败回滚、资质上限/中断/存档及一至五转修行 |
| `dueltest` | 商家城单人练习与双方独立输入。检查换边、同拍双倒、反击、位移、体力、双方配蛊、五套合催、全部弹道换边、固定步回放和正式角色隔离。查看 `project/shot_shang_training_loadout.png` 和 `project/shot_shang_training_clash.png`，实战弹道由 `guvfxtest` 覆盖。查看 `project/shot_shang_training_melee.png`、`project/shot_shang_training_moon.png`、`project/shot_shang_training_evade.png` 和 `project/shot_shang_training_review.png`。日志 `DUEL pressure` 对照五种固定操作，`DUEL set=` 对照十套预设互打，结果只代表本地脚本对局。 |
| `combattest` | 凡人实战、右键架招、时机与朝向、反击命中、追打、强盗遗物、妖兽猎获、濒危包扎和音效。核对 `project/shot_counter.png` 与 `project/shot_spoils.png` |
| `balancetest` | 凡人开局与开窍、三连拳、普通反击与突进预警、侧移与打断、月刃实伤、身份参数、建筑分段与东门、旧伤和破口换算。检查 `project/shot_rush.png` 和 `project/shot_combo.png` |
| `bodygutest` | 20 种肉身蛊、120 种总名录、永久改造/限时状态、实际部位伤害、禁止再生、费用预算/消费事务及保存 |
| `limbtest` | Shift 准星、定点拳击和刃击、拦截与对波、玩家及人员离断、包扎回滚、止血蛊、双臂收蛊、实际移动、读档兼容及倒地。检查 `project/shot_limb_*.png` 的瞄准、查看、身体、包扎、场景和倒地表现 |
| `fiveregionstest` | 五域全图、全境踏查、街巷与门前标记、203 处踏查与 73 处入口、8 组交界、沿路指引、实走与航海、48 处新增房屋和服务、旧图迁移及迷雾。查看 `shot_five_overview.png`、`shot_five_guided_chart.png`、`shot_five_door.png` 和各地实景 |
| `atlasexporttest` | 从无角色的隔离工程导出初始地表图、19 张街巷和目录，检查坐标与路网。加 `--keep-project` 并将批次目录传给 [离线行图工具](../../../../tools/build_atlas.py) |
| `northplainstest` | M → 五域全图 → 北原，核对地图地名和两处南疆起点、界壁、17 地采集与补给、标点和旧档迁移。冻结主循环，按四邻格调用角色移动碰撞。窗口保存 `shot_north_atlas.png`、`shot_north_visited.png` 和六处实地截图 |
| `southwildstest` | 凡人逐格行走，检查南境多个入口、过桥、采集、营地、防重复和存读档。全图截图临时揭示迷雾。长路线冻结主循环，西岸另测正常按键、停步和时钟，不评估全程生存时间 |
| `multigutest` | 旧三键迁移、九个常用位与自动分页、多蛊并用、跨页冷却、Q 定位同名实例、消耗及失败回滚。窗口截图在 `project/shot_multigu_*.png` |
| `gulocationsavetest` | 两只同名蛊绑定快捷位与变更居处，Q 和 I 原页重试、供养、辅光、冷却和读档 |
| `southapproachtest` | 四处入口揭雾、山志提示、E 踏查、木料和冷却、失败回滚与读档，远端迷雾保持 |
| `southlandmarktest` | 四座桥及四条支路的单格揭雾、图标、索引和导航。检查枯松径与枯松坳分别定位 |
| `southwayposttest` | 九处路牌的方向、两级路肩、下桥与北转、导航和迷雾遮挡、地面鼠标卡片隐藏 |
| `southcamptest` | 凡人进入三处南境营地，核对九条口述指路、返回与退出、可见范围及存档无副作用，保留旧营地操作 |
| `southordertest` | 南境三笔独立委托的踏查、商铺与学堂交付、奖励、容量、存读档和失败重试 |
| `pilgrimagetest` | 三域地名、纪年时钟、翻阅不改变人物与迷雾、五转巅峰保持 |
| `weathertest` | 早中晚深夜、全年五域预报与跨日预警、存档和沙盒、气象对移速/视野/气血/体力/湿身/海船的作用、避护和 SFX。窗口输出 `shot_weather_*.png`，复查 T 页、警示条及小窗口时分 |
| `centraltest` | 中洲详图，检查相对方向、水系、古派驻地、两处入口、点选缩放、检索、章节摘要和查阅隔离。窗口输出 `shot_central_map.png` 和 `shot_central_sect.png` |
| `westdeserttest` | M → 五域全图 → 西漠。独立地形复现、迁徙带与绿洲、商路逐格避水连通、点选检索、路线预览、缩放与查阅隔离。窗口输出 `shot_west_overview.png`、`shot_west_route.png`、`shot_west_village.png` |
| `eastseatest` | 东海舆图两处入口、三组方位、缩放与拖动、目录和关联地名、隐藏示意点、角色与导航隔离。窗口保存 `shot_east_chart.png`、`shot_east_qi.png`、`shot_east_relative.png` |
| `maptest` | 地图路线、地面缓存/离屏破坏、缩放/拖动/标点/取消/导航、旧址迁移；南疆目录/来源/检索和浏览隔离 |
| `villagetest` | 73 处入口登记、两寨逐屋 E 进出、交易/药堂/工坊、指路、敌对/死亡/毁屋与旧站位兼容 |
| `terraintest` | 四方向攻击/缩放、逐层 HP、唯一产料、遮挡/碎块暂停、两层路线/E 石阶/补给、地层隔离与旧山体迁移 |
| `adventuretest` | 攻击蛊开凿同高地板、首障碍、有限反应、三层游泳/上岸/读档、情境对话/包扎/记忆；固定 20/44/84/99 容量的满/半真元显示与施法瞄准坐标 |
| `shangtest` | 商区入口/E/M、商区街图 6 处和 30 条有向路线、地表预览和绕墙指引、场景隔离、赌石固定结果、交易回滚、建筑坍塌/修缮、订单、演武结算/弃权/死亡与返程 |
| `populationtest` | 35 名人员与路线、商队长期小步模拟、日程/暂停、E 交谈/购买、交战/补货/领队死亡和保存；非实际等待或性能采样 |
| `canonpeopletest` | 四位原著人物身份/专属外观、旧档补人、交谈/资料、兄弟关系、人物志标点、保存与死亡不复活 |
| `inspecttest` | 两档缩放下的人物悬停和离窗、Alt 点击查看与普通左键攻击、属性/关系/状态/物品、双向交易/搜刮、容量/余额/距离/敌对限制及旧库存迁移 |
| `socialtest` | 视距与头像分页、点击不穿透、场景隔离、好感防刷、真实关系/经历/目击死亡、角色切换与旧档 |
| `exchangetest` | 真实赠礼/盗窃、收礼条件/双边库存、失败不结算、防刷、2%/5% 反击及普通分支、实际攻击与保存 |
| `statustest` | 头像与快捷页、属性增减/持续条件、施法/移动/护盾、到期/断供/场景/昏迷/读档后的只读汇总 |
| `appearancetest` | 24 套人员形象、六格动作/透明边缘、同组差异、固定与移动人物保存/回退、查看与遗体一致性 |
| `arttest` | 人物攻击/受击/倒地、身体反馈、四向动作的受伤落点、包扎、暂停和地面血迹上限、建筑/家具坍塌/修复、动画暂停、读档终态与唯一产料 |
| `guvfxtest` | 蛊术命中与减伤、互斥、断供、移出、死亡、暂停和读档。两档画质下检查弹道与对波，逐层比较发光、扭曲、拖尾、火花和烟尘的像素。查看 `project/shot_guvfx_materials.png`、`project/shot_guvfx_materials_low.png` 和 `project/shot_guvfx_clash_fade.png`。含截图保存断言，需同时核对引擎绘制错误。 |
| `controltest` | 移动朝向/斜移/碰墙/攻击瞄准、设置、窗口切换/尺寸/F11 恢复、旧配置与重启 |
| `droptest` | 野外散落物资、背包放下与 G 拾取、满包余量、隔墙与场景隔离、长背包、存读档及失败回滚。窗口截图 `drops`、`itemtimber` |
| `wildlifetest` | 动物/妖兽身份、栖息地/安全刷新、成长与修炼中断/上限、掉落、暂停、保存和图鉴按钮 |
| `wildlifeanimtest` | 九物种真实动画、命中时刻/闪避/阻挡/打断、步态/暂停、死亡结算与保存；真实畅通路径上狼与两类妖兽追击、真实碰撞后停止迈步 |
| `rendertest` | 按镜头创建/释放地物、离屏破坏与读档废墟、预加载中途破坏、山体/洞层实际纹理更新、静止复用和缓存预算 |
| `worldquerytest` | 固定点计时，比较房屋与山脚全表结果、核对范围命中顺序和破损恢复，逐像素核对读档小地图。耗时用于同机对照，不设硬件门槛 |
| `zoomtest` | 古月山寨与五域街心的两轮滚轮缩放，检查画质、角色与已加载地块。每次事件后九帧的最大值单列，不与跨区跳图或稳定帧率混算 |
| `perftest` | 完整画质，开局预热 3 秒后采样 5 秒；`PERF_SUMMARY` 的均帧率 ≥55、P95 ≤22 ms 才满足当前 60 FPS 目标的窗口容差；缺数据失败 |
| `weatherperf` | 同一性能门槛，逐项采样晴昼、晴夜、雷雨、冰雹、北原暴风雪、西漠沙尘暴与东海海啸。检查七份 `PERF_SUMMARY` 和 `shot_perf_weather_*.png` |
| `perfscenes` | 同门槛检查开局、行走、180 px/s 跨区镜头移动、0.65 缩放、两层地下、室内、五域各一处有指引的街心、东海连续行船和短时生灵攻击。共 14 场，窗口需前台且串行执行，建议 timeout 300 |

六十蛊、百蛊专项保留各自批次行为，不独自声明当前总数仍是 60 或 100。凡人开局后的玩法测试必须使用明确已开窍夹具，不能改变正式创建流程以迎合旧断言。

## 截图与演示

专项可自行输出 `shot_*.png`，例如开窍、商区、人物、百蛊和肉身蛊；通常不需要另加截图参数。通用 `--screenshots` 可选入口：

| 参数组 | 用途 |
| --- | --- |
| `aperture bag journal map worldmap` | 空窍、背包、身体/修行录、地图 |
| `atlasfull mapzoom mapguide maparrival mapexit mapfrontier` | 全图、缩放、边缘箭头、到达、室内出口与桥梁 |
| `baivillage xiongvillage baidistrict xiongdistrict baishop xiongclinic villagedirections clanspring villagemap` | 新寨口、两寨街区、服务、指路、元泉和寨内地图 |
| `blockmountain underground deepcave layermap blockimpact` | 山体、浅/深层洞网、分层地图和飞块 |
| `vitals vitalswide` | 人物、野狼与分段房屋耐久同屏，分别使用 125% 和 65% 镜头，远景隐藏 HUD |
| `population caravan bandits caravantrade populationmotion` | 日常人员、商队/强盗、交易及连续 AI 演示 |
| `npcinspect npcrelations npcstatus npcdead npcitems npcsell npcloot` | 人物查看、伤亡、交易与搜刮 |
| `village interior occlusion waterfall cave repair destruction damageinterior` | 环境、室内、遮挡、检查修缮与受损 |
| `comp gujade guliquor gulight guwhite gublack refine` | 基础蛊插画、图鉴与炼化 |
| `commissions camp notes` | 委托、营地与游历记录 |
| `wildlife wildlifebeasts wildlifefield wildlifecultivate wildlifemotion` | 两类图鉴、成长/修炼场景和九物种连续动作 |

图鉴/地图演示可能预置发现、迷雾、资质、伤势与资金，不代表正常开局。`populationmotion` 为 90 帧/15 fps/6 秒的固定小步 AI 演示，其他生态暂停；`wildlifemotion` 也使用固定阶段驱动，并非人工战斗录像。保留最终截图和编码演示，源帧留在 `.test-runs/`。

## 历史入口

旧生态场景、通用元素矩阵、固定首领与杀怪经验等退役测试已移除。对应记录仅保留历史意义。当前测试由 `godot/tests/TestMain.gd` 或独立 SceneTree 脚本启动。

`shotrefine` 使用当前 `GU_ORDER`，`shotbag` 使用正式物品，`shotreaction` 显示具体蛊效说明。文档静态检查为 `python -X utf8 tools/check_docs.py`，要求 errors=0，但不替代语义、游戏或视觉验收。
