# 原创场景美术与动画

街坊的 57 个工作身份分为 12 组手势。短袖按卷边裁出小臂，宽袖保留披帛和袖摆，手掌跟随工件。近看从原始脸、发饰和衣装图集重新取样。交接时按两人的实际站位和身高换算掌心，灯光随灯芯移动。[工位近看](../screenshots/living_study_close.png) · [递灯动作](../screenshots/living_lantern_pass.png)

更新于 2026-12-29。[游玩说明](../../godot/README.md) · [素材来源](CREDITS.md) · [验证记录](../../godot/VALIDATION.md)。

人物、建筑和地图采用原创青绿山水与墨彩风格。七幅正式 PNG 由内置 image_gen 制作并原样复制到 [painted_world](../../godot/assets/painted_world)，每幅 1536×1024；生成提示、来源、SHA-256 和透明通道范围见 [SOURCE.json](../../godot/assets/painted_world/SOURCE.json)。建筑形制、服装、人物身份与五域轮廓是游戏美术表达，不宣称官方插画或原著精确复原。

## 五域行旅与街巷

[五域素材记录](../../godot/assets/regions/SOURCE.json)收录 30 张原创 PNG 和 3 张外部 CC0 纹理。28 张透明图集供 [RegionArt](../../godot/scripts/art/RegionArt.gd) 取用 363 个矩形，另外两张为横幅和加载插画。图集原文件保留，游戏按门牌、地物与用途选择区域。

| 图集 | 游戏内画面 |
| --- | --- |
| `wayside`、`landmarks`、`street` | 中洲屋宇、西漠石铺、东海高脚屋、北原毡帐、南疆竹楼，另有城门、木船、街摊与棕榈 |
| `scenery`、`wonders`、`province` | 落天河、天梯山、北部冰原、地渊、万像沙漠、外港、地沟、彩虹岛等实地景物 |
| `field`、`interiors` | 树石、岩层、棉地、贝壳与药柜、货架、地毯、茶案、船具 |
| `trail` | 南疆竹棚、行商帐、采集堆、山道石碑、渡口标志、北原幡与东海浮标 |
| `summits` | 万蛇山、大鹏山、万程山等十六处南疆山川 |
| `tides` | 照影海、双极海峡等十一处东海景物，另有悲风山脉、肠廊、罐河、真阳山脉和毛脚山 |
| `expanse` | 沙井绿洲、风隼沙漠等九处西漠景物与暖沼谷、龙象原、太丘等七处北原景物 |
| `outposts` | 匪猴山等四处南疆山峦，猛丘、玉田草场、草府及西漠的鸣沙坑、弦月盐湖 |
| `counters` | 各域茶桌、货柜、药柜各一组，十五件陈设用于 48 间行旅房屋、服务菜单与补给查询。三寨的同类柜台取 `interiors` 图集 |
| `prairie` | 北原十六种草丛和花穗。按地块取图，保留原有地貌与颜色 |
| `central_houses`、`west_houses`、`east_houses`、`north_houses` | 中洲、西漠、东海、北原各街区未在首批图集中出现的房屋，含拴马桩、鱼架与雪橇 |
| `bai_houses`、`xiong_houses` | 两寨各九座独立门面，含会客楼、元泉洞及两户民居 |
| `shang_houses` | 商家城五座商楼、南门、石狮、车与鼓。用于城内实景、商区图、查阅与引路 |
| `horizons` | 街市远景。选中地名可查看全镇，在街巷中分别绘制每座房屋 |
| `currents`、`ranges`、`forests`、`quarries`、`shelters` | 交汇、渡口、山谷、采集点、营地及两寨族旗。六张新增景物图集的格序见来源表 `order` |
| `banners`、`journey` | [地区横幅](../../godot/scripts/ui/RegionBanner.gd)与[五域行旅加载画面](../../godot/scripts/ui/WorldLoading.gd) |

地表 203 个地标、130 个入口和商家城 6 个去处各有独立识别图。柜台按地域与服务复用 33 种插图，合计导出 372 个图标。图集另外包含树石、灯饰和街具等地面物件，取图数和识别图数分开统计。来源表 `frames` 是原图对应的闭区间。安装 Pillow 的环境可执行 `py -3.11 -X utf8 tools/check_region_art.py`，核对文件、原图散列、纹理来源、导入记录、取图范围与透明度。[实机导出检查](../../godot/tests/AtlasExportTests.gd)另用 Godot 逐项比对 `AtlasTexture` 的实际图片和区域。

山水中的寨楼、龙象、风隼等用于辨认地名。可进的房屋有单独的门牌，生灵由野生生态系统管理。东海九处侧湾把海景画在水面，踏查牌留在岸上。[行旅室内](../../godot/scripts/world/HouseInterior.gd)的北墙画与灯饰依附各自的墙面，墙体受损时撤下对应装饰。柜台复用家具的伤害、遮挡与修缮。

[StreetAtlas](../../godot/scripts/art/StreetAtlas.gd) 复用地面绘制和固定陈设，放大时显示门牌及服务。近景图在内存中只驻留最近一幅，收起地图即释放。外海岸线由 [ShoreArt](../../godot/scripts/art/ShoreArt.gd) 按水陆相邻格绘制，沙滩、砾地和桥板使用 [Poly Haven 材质](CREDITS.md#五域地表素材)。[BridgeArt](../../godot/scripts/art/BridgeArt.gd) 按相邻桥格决定铺板方向，仅在临水一侧加护边。203 处踏查点均由 `RegionArt.site_frame` 选取识别图，游戏和离线行图共用。

## 已接入的画面

| 图集 | 实际使用 |
| --- | --- |
| [ui/meridian_figure.png](../../godot/assets/ui/SOURCE.json) | 身体页使用统一正面人像，金色经脉是美术装饰。点击范围按原画比例和透明度换算，选中引线在伤处留空。 |
| [ui/injury_decals.png](../../godot/assets/ui/SOURCE.json) | 1536×1024 六格水彩贴花。[InjuryArt](../../godot/scripts/art/InjuryArt.gd) 分格后生成缩略层，按部位叠加擦痕、淤青、裂布、血斑、流血和包扎布。[ActorInjuries](../../godot/scripts/actors/ActorInjuries.gd) 标注内置角色四朝向共 44 个活动姿势的落点。 |
| [ui/moon_valley.png](../../godot/assets/ui/SOURCE.json) | 首页背景按比例铺满窗口。修行录与图鉴共用[题头着色器](../../godot/assets/ui/journal_header.gdshader)，按题头宽高比截取月色与山脊，四周渐隐，给标题和信息留出暗底。 |
| character.png | 主角四朝向；每向站立、两步行走、出拳、催蛊和倒地，共 24 格；选角、头像、人物页和开窍画面共用青衣主角原画 |
| [hero_motion.png](../../godot/assets/painted_world/hero_motion.png) | 默认主角的第二套 24 格，按正面、左侧、背面、右侧分行，每行依次为提膝、跨跑、沉身、挑拳、扫地掌和结印 |
| residents_clean.png | 寨中蛊师、药师、掌柜、学堂长者四套外观；每套站立、两步行走、出拳、受击和倒地，共 24 格；左右朝向镜像，未另画背面 |
| people/villagers.png | 赭衣青年、围裙妇人、斗笠老翁、长辫女子四套寨民外观 |
| people/workers.png | 背篓采竹人、壮实石工、蓝巾挑夫、银辫行脚人四套外观 |
| people/guards.png | 青甲守卫、浅蓝女巡卫、棕袄壮卫、深蓝镖师四套外观 |
| people/wayfarers.png | 紫衣女商、方帽掌柜、灰兜强盗、红巾强盗四套外观 |
| buildings.png | 九款基础建筑或洞口与三类废墟，共 12 格。古月寨与洞口沿用基础造型，白家、熊家及行旅街区另有对应图集 |
| scenery.png | 竹林、树、山峰、岩石、床、桌、储物箱和置物架，共 8 格；室内家具与人物按脚底位置排序 |
| terrain.png / shang_city 地面 | 原六种基础材质与商家城批次八种新材质按区域取用；真实网格烘焙、接边羽化，保留碰撞、路网与分块缓存 |
| atlas.png | M → [五域全图](../screenshots/five_regions.png) → 山水画卷的方位插画。域名用深色底，选中项带青色竖线。右侧可查看地理说明和设置步行标记。 |

青茅山可缩放地图按真实世界坐标绘制地形与迷雾，五域画卷另作方位参考。地表按真实层高抬升坡面和脚点，水帘、梯田、篝火等结合图集与程序绘制，界面和人体伤势引线仍由代码绘制。详见[山水光影与动作](山水光影与动作.md)。

人物动作由原画格和程序变换共同表现，行走有抬步，普攻有前倾与收势，催蛊抬掌，受击后仰，疾步带残影。主角四朝向跟随实际移动，攻击时锁定鼠标方向。步态按实际行走距离推进，停步、撞墙收步，进出屋及读档位移不计为行走。死亡倒地过渡为 0.72 秒，玩家死亡立即停止玩法结算并锁定角色存档，倒地结束后显示返回角色选择界面。该角色不能复活。

## 界面视觉层级

[UIStyle](../../godot/scripts/ui/UIStyle.gd) 集中定义界面主题。大标题优先使用系统楷体，详情标题用 22 号金字，分区标题用 19 号浅色字。正文与辅助说明用不同亮度。战斗中加粗气血条，真元和体力保留数值与各自的颜色。

主操作用金底，当前页签用金色底线，列表选中项用青玉色左边线，按钮的键盘焦点用浅蓝描边。删除等危险操作用朱红色并保留明确的动作文字。各控件通过主题变体切换状态，见[两种窗口尺寸的实拍](../screenshots/README.md#界面视觉层级--2026-12-29)。

## 四肢离断与包扎

[LimbArt](../../godot/scripts/art/LimbArt.gd) 按胸口、袖口和双膝的格内坐标裁切原有图集。场景、玩家头像、人物页和人员查看页共用四肢状态，固定形象按镜像换侧，四向图集按实际朝向换侧。主角侧面站姿借用背面衣料补齐原先被手掌遮挡的腰部。双腿离断时身形降低，倒地使用裁过的正面格旋转至终态。不同服装的宽袖、交手或侧身遮挡处仍可能有局部裁切误差。

[BodyDiagram](../../godot/scripts/ui/BodyDiagram.gd) 在经脉原画中保留缺失部位的淡轮廓，标记和绷带移到断口。首次离断时 [Fx](../../godot/scripts/art/Fx.gd) 复用原图的局部纹理绘制飞出和落地，2.4 秒后消退。飞出物随菜单暂停，读档时清空，不参与伤害或掉落结算。状态规则见[四肢命中与离断](../design/人体结构系统设计.md#四肢命中与离断)。

## 人物立绘与街坊

[人物及街巷来源](../../godot/assets/living/SOURCE.json)记录十二幅单人主角立绘、三张街坊图集、七张街巷图集和一张柜台图集。每幅主角立绘在 [PortraitArt](../../godot/scripts/art/PortraitArt.gd) 记录眼睛中点和近景宽度。人物卡保留手边道具，小头像靠近双眼并为发饰留出空间。竹影有专用动作，另外十一套将分层衣装接入移动、出手和开窍。十二套均不改变资质。

三张街坊图集按最终构图取用二十幅，具体分配见 `assigned_cells`。例如林正青取持有编织物的画格。其余 113 位新身份使用现有面貌、衣装和发饰原图按正侧姿态拼接。对话、查看、驿站、往来簿和寻访按人物取景，以本地山水为底，近景按身份与服装缓存至多 24 组。角色受伤时，查看页优先保留身体伤势。分层服装取自行走素材，大幅显示时细节有限。

19 个街区各自错开七人的面貌。新档的 133 套面貌、衣装与发饰组合互不重复。旧档已有的有效穿着继续使用。分层人物按人物和工种选正侧面、肩位，五官与发饰以四倍动作格精度从原图取样。用本人颈根的颜色衔接交领，素麻高领选正面肩位。衣襟保留原衣褶，在 [ornaments.png](../../godot/assets/character_library/ornaments.png) 药囊无绣花的上部取细纹。适合系在交领上的玉扣、盘结和铃来自本人佩饰。缩略图从上沿取景，给高帽留出顶空。上述处理只在游戏运行时合成，原始图集不改动。

[StreetGesture](../../godot/scripts/art/StreetGesture.gd) 按实际工作与交付状态安排手边物件。篓子从师徒工位带到茶楼，交货后随采药人移动。录入新街坊时同步看远景轮廓、工位遮挡、朝向和头像，不要只看原图。

听潮港两对亲友的四款灯用 Godot 绘制提杆、透光纸面、灯芯和穗子，随身体摆动，入夜有暖光。其余 70 件心意沿用饰物图集的包袱，交付后只在收礼人身上保留到当日结束。出招、逃跑、倒地或肢伤时可暂时隐藏。显示状态与交换、记忆分开结算。可对照[听潮港和宝月绿洲的实机图](../screenshots/README.md#街坊往来与山野生态--2026-12-30)。

## 人员服装与外貌

[NpcInjuries](../../godot/scripts/actors/NpcInjuries.gd) 在人物动作变换内绘制衣襟和下摆的贴花。固定形象按六个动作格定位，分层形象按服装、朝向和动作读取衣领与腰带位置。人物查看复用站姿或倒地姿势，原图保持不变。玩家与 NPC 各自使用 [BloodTrail](../../godot/scripts/art/BloodTrail.gd) 记录地面血迹，每人最多 12 处，约 4 秒消退。

在原四套居民外观之外，新增十六套人物，共二十套通用外观；另有下方四位原著人物专属形象，固定图集合计 24 套。新增四张图集位于 [people](../../godot/assets/people)，每张六列、四行，每套有站立、两步行走、出拳、受伤、倒地六格。男女、年龄、身材、发型、帽子、围裙、长短衣、背篓与行囊形成轮廓差异，不依赖全图换色。完整生成提示词与来源见 [SOURCE.json](../../godot/assets/people/SOURCE.json)。

[NpcAppearance.gd](../../godot/scripts/actors/NpcAppearance.gd) 按固定身份和职业分配形象：同寨四名移动寨民不同，巡卫两人不同，商队四人不同，两个强盗营地各自两人不同；两寨住户、掌柜、工匠和守寨人也接入对应服装。地图、查看页及遗体共用同一外观与动作区域。`appearance` 随人物保存；旧档缺字段、非法标识都按身份稳定回退，不随机换脸。

这些 NPC 的衣服、护甲和行囊是角色美术，没有新增 NPC 装备数值、换装菜单或武器伤害。固定图集使用左右镜像。普通人员也可使用下方的四向组合外观。

![二十套人物外观](../screenshots/people_idle.png)

实际动作、商队和人物查看页见 [截图索引](../screenshots/README.md#人员服装与外貌--2026-11-18)。

## NPC 分层素材库

[角色库](../../godot/scripts/ui/CharacterLibrary.gd) 供程序生成 NPC 使用。新人物在 [PopulationSystem](../../godot/scripts/actors/PopulationSystem.gd) 的 `definitions()` 提供唯一 `id`、职业 `role`、家族 `clan` 和正常路线。[NpcAppearance](../../godot/scripts/actors/NpcAppearance.gd) 先保留原著人物和指定职业的专用图，再由 `POOLS` 选择适配的面貌和服装、头饰及腰饰。`CLANS` 给同寨小组安排不同轮廓。要让某人有标志性特征，可在 `INDIVIDUALS` 只指定部分槽。例如 `"guyue_civil_3":{"headdress":3,"pendant":7}` 给古月织户配玉兰花簪和绣花香囊。

[素材目录](../../godot/assets/character_library) 包含 12 组头部、10 套衣装（含素衣）、20 件头饰和 13 件腰饰。素材表和名称在 [LayeredActor](../../godot/scripts/art/LayeredActor.gd)。本次扩充沿用旧部件编号，在各表末尾追加以下原创美术。

| 部件 | 新编号 | 新增素材 |
| --- | --- | --- |
| 衣装 | 7–9 | [金蓑短衣](../../godot/assets/character_library/straw.png)、[紫蝶绣裙](../../godot/assets/character_library/iris.png)、[玄铁云纹甲](../../godot/assets/character_library/watch.png) |
| [头部三视图](../../godot/assets/character_library/highlands.png) | 6–11 | 乱发山客、细髯文士、齐眉双髻、光头壮汉、银发老妪、乌发低髻 |
| [头饰](../../godot/assets/character_library/trinkets.png) | 15–20 | 紫蝶珠梳、金桂花簪、白莲玉冠、嵌宝角扣、翠羽簪、朱果簪 |
| [腰饰](../../godot/assets/character_library/trinkets.png) | 8–13 | 青瓷药瓶、云纹铜牌、双穗如意结、白玉鱼佩、竹编小篓、三钱串 |

![六种新面貌的正面与迈步](../screenshots/npc_library_expansion.png)

新增服装按正、左、背、右四行绘制，每行依次为站立、两步、出手、抬掌和倒地，单格 256×256。将衣装名、文件名和各格颈腰中心坐标追加到 `LABELS.costume`、`OUTFITS`、`ANCHORS`，再加入职业池。三套新衣的衣袖或倒地姿势跨过标准格线，`COLUMN_EDGES` 在透明留白处分列，颈腰仍按原格定位。`WIDE_SLEEVES` 中的裙装在侧身时遮住腰饰。腰饰追加到 `BELTS`，保留既有编号。兰裙正面使用自然肩线和腰前交手。人物受击时后仰，倒地时头部和饰物随身体转向。

[头部拼装](../../godot/scripts/art/NpcHeadRig.gd) 按部件保存锚点。`SHEETS` 记录图集列距、横向起点、裁切宽度及正、右、背各行的起点与高度。新增面貌时在 `FACES` 末尾填写图集、列号、显示宽度与每个方向的锚点，并追加 `LABELS.person` 和 `CharacterLibrary.DEFAULT_MANNERS` 中的对应身法。正背面用颈根定位，侧面用耳朵所在竖线与下颌底边定位。站立与迈步时根据衣装肩线修正侧身位置，领口内衬只填两侧衣襟之间的空隙。盘发、霜鬓与马尾三个编号读取 [女性三视图](../../godot/assets/character_library/women.png)。

头饰按编号追加到 `HATS` 与 `LABELS.headdress`。填写图集、裁切区域、相对宽度、佩戴类型和接触点在图中的比例。斗笠、发带、方巾、缠头、毡帽和暖帽使用 [分朝向图集](../../godot/assets/character_library/headwear.png) 的前三行，冠、簪、梳等使用独立裁片。拼装时按眼线、发髻或鬓边定位，保护眼睛区域。左侧镜像整组头部，倒地时绕颈根转动。合成画格先留出帽顶与倒地的空间，再缩放到游戏尺寸。新增部件后用下方专项复核 [侧身与出手](../screenshots/npc_library_profiles.png) 和 [头饰搭配](../screenshots/npc_library_more_heads.png)。

存档中的 `appearance` 以 `parts1/面貌/衣装/头饰/腰饰/身法` 保存组合，头饰和腰饰 0 表示留空。旧图集 ID 继续生效。缺失和非法值按身份重新选取。图集在需要时生成，场景、头像、查验与遗体共用，缓存上限 40 张，每格 160×160。不要把素材序号重排或用作掉落和装备数据。

[动作与技能库](../../godot/scripts/data/SkillLibrary.gd) 为三种身法编排直拳、拂掌、沉肩、挑拳、扫地掌、踏步推掌。距上次出手满 1.65 秒，从该身法的起手式重新开始。[人物动画](../../godot/scripts/art/ActorAnimation.gd) 使用角色自己的图集和[重心、出手轨迹](../../godot/scripts/actors/ActorMotion.gd)。默认主角陆地跑动的速度阈值为 128 像素/秒，按位移交替落脚，转向和急停有短时倾身。NPC 使用各自的动作图集。步态、身法和连招都不改变实际位置、伤害或命中时刻。

120 种正式蛊按用途映射至 10 类催动动作。成功催动的 22 种常规投射蛊由 [GuSpellArt](../../godot/scripts/art/GuSpellArt.gd) 按水、冰、火、雷、藤、风、毒、土、金九类绘制。九类投射蛊分别编排催动动作，例如焰星抬膝上挑、剪风跨步、碧毒蚋结印、崩石沉身。弹道读取真实位置和有长度上限的轨迹，命中人物、地物或飞抵目标点时由原结算入口发出特效，地面和障碍物另有接触波纹。月光、月芒使用独立月牙着色器。低画质缩短尾迹并减少碎片和掌心细节。见[攻击特效演示](../screenshots/README.md#攻击特效--2026-12-29)。

![组装后的织户与行商](../screenshots/npc_library_details.png)

使用 `python -X utf8 tools/check_game.py --checks librarytest appearancetest --timeout 180` 在隔离工程复查。更多图见 [人员合影和动作](../screenshots/README.md#npc-分层外观与动作--2026-12-14)。

## 攻击序列图与专用着色器

[AttackArt](../../godot/scripts/art/AttackArt.gd) 读取 26 张透明序列图，每张按 8×8 从左到右、从上到下取帧。挥拳、拂掌和扫地掌等轨迹跟随动作进度。命中、反击与格挡读取实际交手事件，挥空只播放出手。野兽保留蓄势预警，进入攻击阶段后显示爪痕、交叉咬痕或突刺。素材与许可见[署名](CREDITS.md#攻击特效--2026-12-29)。

[TopLayer](../../godot/scripts/art/TopLayer.gd) 与[演武场](../../godot/scripts/ui/DuelPractice.gd) 共用 [AttackLayers](../../godot/scripts/art/AttackLayers.gd)。主场景将弹体从地面坐标投影到出手高度，火球、冰锥、金箭和毒弹还沿飞行方向校准图格内的弹头。演武场使用场内坐标，按飞行距离生成渐细的拖尾。五个专用着色器分别处理以下画面。

| 画面 | 驱动与画质 |
| --- | --- |
| 月牙 | 刃缘随弹体半径变化，强化后增厚并带金色内刃，两档画质均保留 |
| 雷电 | 沿实际飞行方向向后放电，分岔随行程变化，低画质保留弹头和基础拖尾 |
| [持续喷射](../../godot/assets/fx/attacks/jet.gdshader) | 沿当前真实起点和截断位置绘制。火流有黄白焰心、卷动火舌，水流有蓝白水线、泡沫和浪尖 |
| [水火交点](../../godot/assets/fx/attacks/steam.gdshader) | 在两束共用的交点绘制亮核、放射光和上升蒸汽。低画质保留喷射和亮核，省略次级噪声、蒸汽和飞溅 |
| 弹体对波 | 沿交汇方向扩散，按碰撞事件的年龄淡出。低画质保留双方色彩、弧光和碎片，关闭额外扩散环 |

## 战斗特效材质

[观看窗口录制](../screenshots/fx_materials.mp4) · [四段关键帧与录制条件](../screenshots/README.md#战斗特效材质--2026-12-29)

[Fx](../../godot/scripts/art/Fx.gd) 在主场景里创建 [FxMaterials](../../godot/scripts/art/FxMaterials.gd)。每种材质共用一个绘制节点，绘制顺序如下。月牙、各系弹体、命中序列图和飘字绘制在上方。单人对练复用其中的拖尾材质。

| 材质 | 触发与绘制 |
| --- | --- |
| [局部扭曲](../../godot/assets/fx/distortion.gdshader) | 破防、重击、对波和部分蛊术落点产生向外扩散的折射环。按屏幕像素偏移背景采样，先于其余四层绘制 |
| [烟尘](../../godot/assets/fx/smoke.gdshader) | 火、土系落点及地物碎裂处使用两层噪声，随事件进度向上飘散 |
| [拖尾](../../godot/assets/fx/trail.gdshader) | `GuSpellArt.flight_path` 按历史位置生成元素弹的光带，末端与弹头共用 `flight_offset`。月刃随掌高，普通弹沿地面 |
| [发光](../../godot/assets/fx/glow.gdshader) | 叠加掌心小光、弹头、扩散圆环和碰撞点的柔光 |
| [火花](../../godot/assets/fx/sparks.gdshader) | 月刃、金火雷、护体受击、对波和地物冲击产生向外散射并下坠的碎光 |

着色器使用事件剩余寿命和蛊术时钟。菜单暂停时光带和烟尘停在原处，切换场景时随 `Fx.clear_transients()` 清空。标准画质最多为最近 24 枚弹体添加基础发光和拖尾，低画质为 12 枚，并关闭扭曲和烟尘、减少火花。所有弹体仍由 [TopLayer](../../godot/scripts/art/TopLayer.gd) 绘制，材质不参与判定、随机掉落或存档。

这五个着色器均为本项目编写，材质本身无须下载贴图或插件。实现时查阅了 Godot 4.3 的 [CanvasItem 着色器](https://docs.godotengine.org/en/4.3/tutorials/shaders/shader_reference/canvas_item_shader.html)和[屏幕读取与背景缓冲](https://docs.godotengine.org/en/4.3/tutorials/shaders/screen-reading_shaders.html)。在标准画质下，同帧重叠的扭曲环共享背景采样，不叠加多次折射。

## 击飞与落地

[ActorImpact](../../godot/scripts/actors/ActorImpact.gd) 以脚下位置计算碰撞。[ActorAnimation](../../godot/scripts/art/ActorAnimation.gd) 让躯干随高度倾斜，衣物和伤痕跟随同一变换，地面投影随高度缩小。名牌和鼠标查看位置跟随离地高度。标准画质显示短拖线，撞击有碎屑、冲击环和近距离震动，落地时屈身并扬尘或溅水。

## 破坏生命周期

[HouseAnimation](../../godot/scripts/art/HouseAnimation.gd) 从原建筑图集取样，沿不规则边缘绘制三段墙和两片屋顶。受击墙段开裂、掉瓦，失去支撑后倾倒，保留断木和瓦砾。屋檐弯曲随各段损伤变化。局部受击动画持续 0.64 秒，整栋坍塌持续 1.15 秒，先倒墙再折落屋顶，落地时有扬尘、低音和轻震。碰撞及材料按命中结果立即结算。岩石等普通地物继续使用十二块下坠动画。

[GroundDamage](../../godot/scripts/world/GroundDamage.gd) 用地格和层号固定裂纹形状，四向相邻的浅坑共享坑底，受损后刷新地形缓存。[TimberDamage](../../godot/scripts/world/TimberDamage.gd) 在树根处分开树冠与断桩，受击出现切口、落叶，倒下时树冠旋转触地并回弹。家具从原画分出箱盖、桌面或床架，塌落后保留对应的木片。室内墙段按各自的击穿时间落下碎屑。地板沿破口分开，修缮后恢复原纹理。

普通菜单暂停人物、居民和破坏动画。读档直接恢复死亡/废墟终态，清除临时晃动；修缮重置外观，恢复碰撞后可再次播放倒塌，但首次产料标记不会重置。原来的 F 检查、材料不足不扣款、原址占用检查和 NPC 服务状态保留。

## 开发与复查

[PaintedArt.gd](../../godot/scripts/art/PaintedArt.gd) 统一提供纹理区域，[ATLAS.json](../../godot/assets/painted_world/ATLAS.json) 保存按透明轮廓测得的地物裁切框；生成 PNG 未做离线像素修改。角色保持等大的格子与脚底基线，防止动作切换忽大忽小。居民第一版残留浅色背景，已用 image_gen 去底后改用 residents_clean.png；SOURCE 保留替换说明。

[ActorAnimation.gd](../../godot/scripts/art/ActorAnimation.gd) 管人物动作，[CollapseAnimation.gd](../../godot/scripts/art/CollapseAnimation.gd) 管碎片，[WorldProp.gd](../../godot/scripts/art/WorldProp.gd) 与 [HouseInterior.gd](../../godot/scripts/world/HouseInterior.gd) 接收实际破坏通知。[InteriorFixtureVisual.gd](../../godot/scripts/art/InteriorFixtureVisual.gd) 让家具与人物共享 Y 排序。

```powershell
python -X utf8 tools/check_game.py --checks arttest canontest --screenshots village interior worldmap character repair damageinterior --resolution 1280x720 --timeout 120
python -X utf8 tools/check_game.py --checks appearancetest inspecttest populationtest --screenshots population caravan bandits --resolution 1280x720 --timeout 180
```

`arttest` 在隔离存档中检查真实攻击触发、暂停、伤势、倒塌、重建、读档终态和唯一产料，并保存分阶段截图。连续倒塌帧按固定模拟时间采样，仅用于复查表现，不冒充桌面人工操作录像。最终通过情况及失败快照单独记入 VALIDATION。

山体与地下洞网改为程序绘制的分层格子，顶面、断面、石纹、青苔、裂纹和玉脉由几何生成；不再用整山插画作为可碰撞山体。强力击碎方块有抛物、旋转和反弹碎块，暂停和切层行为见 TerrainTests。

## 原著关键人物 · 2026-11-19

在 20 套通用外观之外，新增方源、方正、白凝冰与青书四套独立动作形象，合计 24 套。透明六列四行图集 [qing_mao.png](../../godot/assets/people/canon/qing_mao.png) 包含每人的站立、两步行走、出手、受击、倒地；场景、头像、查看及遗体使用同一来源。方正略矮于方源，青书略高；左右朝向仍为镜像，未制作背面或 3D 模型。

人物特点、原著与美术补充的界线见 [关键人物说明](../design/青茅山关键人物.md)；内置 image_gen 的完整提示词、哈希和原图信息见 [SOURCE](../../godot/assets/people/canon/SOURCE.json)。图集像素原样保留。M → 青茅人物可以浏览、查看依据和标记此刻的位置；独立人物不会替换玩家或普通居民。

![青茅山四位关键人物](../screenshots/canon_people_gallery.png)


## 天色、天气与声响

[WeatherView](../../godot/scripts/art/WeatherView.gd) 和 [weather_sky](../../godot/assets/fx/weather_sky.gdshader) 按青茅历的时刻、角色位置和当地气象绘制晨光、夕色、屋檐灯火、阴云雾带、风沙、热浪、雨雪与冰雹。闪电只有单次渐亮和消退，低画质关闭。海啸的泡沫和推力读同一浪峰进度。画面在迷雾下方，绘制本身不改变探图、移动或伤害。

[WeatherClock](../../godot/scripts/ui/WeatherClock.gd) 绘制日月与山景刻度。[WeatherIcon](../../godot/scripts/ui/WeatherIcon.gd) 使用 [Pixelarticons 的九个原始图标](CREDITS.md#天气像素图标)，在 24 格网格上取透明轮廓着色，按整数倍居中。小雨和大雨区分雨线数量，毒雨用青绿，冰雹为方粒。近景雪花与预报共用同一张雪花图。

地面效果采用[晚上做游戏的天气拆解](https://www.douyin.com/video/7719842450851826978)和[不吃鱼的俯视像素雨演示](https://www.douyin.com/video/7706560481443532059)中的思路。两个视频仅供观察，未提取视频帧、音乐或脚本。先看同一机位的云量、日照和雨量，再分别核对落点、地表湿度、倒影与人物脚步。

- 近处的雨线有固定世界落点，雨雾随离人物的距离增厚。落点在地表层溅起，树、房屋和人物覆盖其后的水花。进入房间、地下、洞顶或商区后关闭室外效果。
- [WeatherSurface](../../godot/scripts/art/WeatherSurface.gd) 只缓存角色附近 56 × 56 格的露天地面。石板、草地和山坡积水深浅有别。[地面着色器](../../godot/assets/fx/weather_ground.gdshader) 和脚步查询共用地格权重、世界采样坐标和一张可平铺的低洼分布图。完整房屋的图集在水洼内翻映并随波扭动。雨停后，倒影会跟着积水一起缩小。
- 雪、冰雹、风沙、热流和浪花使用[批量粒子着色器](../../godot/assets/fx/weather_particles.gdshader)，交界前后各用一组 MultiMesh。着色器读取游戏时间，暂停不走动。F2 减少实例并停用闪电、倒影和雨滴落点细节，保持同一套数值。
- [WeatherAudio](../../godot/scripts/art/WeatherAudio.gd) 在本机合成六条循环音轨，风、雨、冰雹、夜虫、雷声和浪声均经 SFX 总线，不占用攻击音效池。未引入外部录音。

## 青茅纪事的程序绘制

[山道和血幕](../../godot/scripts/world/MountainSigns.gd)根据交锋双方位置、分歧和纪事时间绘制树藤、寒锋与赤色帷幕。仅实际发生木魅结局的路线保留树迹。[地表冰场](../../godot/scripts/art/IceField.gd)与[独立留影](../../godot/scripts/art/IceMemory.gd)共用[冰爆绘制](../../godot/scripts/art/IceBloom.gd)。冰裂、晶棱和雾气按时钟生成，低画质减少绘制数量，读档按原中心与时间恢复。余霜结束后保留静态冰面。

人物沿用已有青茅山图集，纪事页与留影复用山谷背景。参见[窗口实拍](../screenshots/README.md#青茅纪事与冰爆--2026-12-14)。
