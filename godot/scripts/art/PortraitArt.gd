class_name PortraitArt
extends RefCounted

## 存档仅放外观键。第一套保留原有的两张主角动作图，其余使用四向分层原画。
const DEFAULT := "bamboo"
const KEYS := ["bamboo","magnolia","cloud","snow","straw","iris","bronze","jade","pine","moon","watch","berry"]
const HERO := {
	"bamboo":["竹影","竹簪青衣 · 金蝉扣",""],
	"magnolia":["玉兰","月白兰裙 · 白玉鱼佩","parts1/2/3/3/11/2"],
	"cloud":["云岫","靛蓝披风 · 云纹铜牌","parts1/0/4/17/9/0"],
	"snow":["绯雪","绛梅绒披裙 · 金凤梳","parts1/2/6/12/1/2"],
	"straw":["山雨","斗笠金蓑 · 竹编小篓","parts1/6/7/1/12/1"],
	"iris":["蝶梦","紫蝶绣裙 · 双穗如意结","parts1/8/8/15/10/2"],
	"bronze":["赤枫","绛红铜甲 · 绛红发带","parts1/1/2/4/4/1"],
	"jade":["翠羽","竹青行装 · 翠羽簪","parts1/8/1/19/8/2"],
	"pine":["松风","青玉方巾 · 竹筒","parts1/7/1/7/6/1"],
	"moon":["望舒","月白兰裙 · 银月冠","parts1/3/3/13/1/2"],
	"watch":["玄霜","玄铁云纹甲 · 白莲玉冠","parts1/5/9/17/9/1"],
	"berry":["晚照","绛紫行裙 · 朱果簪","parts1/11/8/20/7/2"]
}
## 图中双眼中点和头像取景宽度，各以原画的宽、高归一化。
const FOCUS:={
	"bamboo":Vector3(0.535,0.332,0.675),"magnolia":Vector3(0.397,0.315,0.666),
	"cloud":Vector3(0.524,0.178,0.59),"snow":Vector3(0.517,0.206,0.63),
	"straw":Vector3(0.566,0.276,0.63),"iris":Vector3(0.556,0.293,0.66),
	"bronze":Vector3(0.378,0.229,0.66),"jade":Vector3(0.519,0.292,0.635),
	"pine":Vector3(0.551,0.263,0.66),"moon":Vector3(0.51,0.263,0.66),
	"watch":Vector3(0.307,0.324,0.555),"berry":Vector3(0.526,0.274,0.638)
}
static var _sheets:Dictionary={}
static var _regions:Dictionary={}
static var _portraits:Dictionary={}
static var _landscapes:Image

static func safe(value:Variant) -> String:
	return value if value is String and HERO.has(value) else DEFAULT

static func atlas(key:String,index:int,grid:Vector2i=Vector2i(2,2)) -> AtlasTexture:
	var token:=key+"/"+str(index)
	if _regions.has(token): return _regions[token]
	if not _sheets.has(key): _sheets[key]=load("res://assets/living/"+key+".png")
	var sheet:Texture2D=_sheets[key]
	var cell:=sheet.get_size()/Vector2(grid)
	var thumb:=AtlasTexture.new()
	thumb.atlas=sheet
	thumb.region=Rect2(Vector2(index%grid.x,index/grid.x)*cell,cell).grow(-3)
	thumb.filter_clip=true
	_regions[token]=thumb
	return thumb

static func hero(key:String) -> AtlasTexture:
	var id:=safe(key)
	var art:=atlas("hero_"+id,0,Vector2i.ONE)
	if not art.has_meta("focus"): art.set_meta("focus",FOCUS[id])
	return art

static func crop(texture:AtlasTexture,aspect:float,close:bool) -> Rect2:
	var size:=texture.region.size
	var aim:Vector3=texture.get_meta("focus",Vector3(0.5,0.35,0.81))
	var width:=minf(size.x,size.y*aspect)
	if close: width=minf(width,size.x*aim.z)
	var area:=Vector2(width,width/aspect)
	var anchor:=Vector2(aim.x,aim.y)*size
	var corner:=(anchor-area*Vector2(0.5,0.454 if close else 0.31)).clamp(Vector2.ZERO,(size-area).max(Vector2.ZERO))
	# 分层半身像已经按实际冠帽留好顶空，二次取景只裁去下缘。
	if texture.has_meta("keep_crown"): corner.y=0.0
	return Rect2(texture.region.position+corner,area)

# 已有的单格肖像只给对应的人。手持锤子的旧稿不用于林正青。
const LOCAL_PORTRAITS := {
	"guyue":[["s_trade",5],["guyue",1],["guyue",2],["guyue",3],["guyue",4],["guyue",5],["guyue",6]],
	"e_sail":[["e_sail",0],["e_sail",1],["e_sail",2],["e_sail",3],["e_sail",4],["e_sail",5],["e_sail",6]],
	"s_trade":[["s_trade",0],["s_trade",1],["s_trade",2],["s_trade",3],[],["s_trade",7],["s_trade",6]]
}

static func neighbour(person:Npc) -> AtlasTexture:
	var info:=StreetFolk.profile(person.resident_id)
	if info.is_empty() or not LOCAL_PORTRAITS.has(info.town) or person.get_appearance()!=info.look: return null
	var entry:Array=LOCAL_PORTRAITS[info.town][info.slot]
	if entry.is_empty(): return null
	return atlas("neighbors_"+entry[0],entry[1],Vector2i(3,3))

static func outfit(key:String) -> String:
	return HERO[safe(key)][2]

static func scenery(area:String,slot:int,aspect:float) -> Rect2:
	var strip:=RegionBanner.strip(area)
	var part:float=[0.64,0.33,0.71,0.51,0.17,0.42,0.80][slot]
	strip.position.x+=(strip.size.x-strip.size.y*aspect)*part
	strip.size.x=strip.size.y*aspect
	return strip

# 同一张近景供对话、人物查看、名册使用。小幅肖像以街区山水衬底，避免透明发髻融进深色面板。
# 取景逐街确定。0/1/2 是三种正面肩位，3/4/5 是面向交谈区的侧身。
# 同街的相邻角色错开姿态，工作装与术士披肩的侧领分别选择合适角度。
const SITTINGS:={
	"bai":[0,3,1,4,0,3,1],"xiong":[4,1,0,3,2,0,1],"s_trade":[1,1,1,1,0,1,1],
	"c_dijun":[0,1,3,3,0,4,1],"c_yuanyang":[4,0,1,3,0,4,2],
	"c_feishuang":[4,1,3,0,2,3,1],"c_wude":[3,2,0,4,1,0,3],
	"ge_camp":[4,0,2,3,1,0,3],"yueya":[4,2,1,0,3,4,1],"tianchuan":[4,1,0,3,1,0,2],
	"w_shalang":[3,2,0,4,1,0,4],"w_han":[4,3,0,2,1,4,1],"w_baoyue":[0,1,3,4,1,4,0],
	"w_juling":[0,3,2,3,1,0,3],"e_village":[4,3,1,0,2,0,3],"e_xia":[3,1,0,4,1,0,3],
	"e_lantern":[0,4,2,3,0,4,1]
}

static func _sitting(person:Npc) -> Dictionary:
	var look:=person.get_appearance()
	var info:=StreetFolk.profile(person.resident_id)
	if info.is_empty(): return {}
	var sitting:int=SITTINGS[info.town][info.slot] if SITTINGS.has(info.town) else 1
	var key:=person.resident_id+"/"+look
	if _portraits.has(key): return _portraits[key]
	var parts:=CharacterLibrary.parts(look)
	if parts.is_empty(): return {}
	if _portraits.size()>=24: _portraits.erase(_portraits.keys()[0])
	var cloth:=LayeredActor.close_up(parts,sitting)
	if _landscapes==null:
		_landscapes=RegionBanner.SCROLL.get_image()
		_landscapes.convert(Image.FORMAT_RGBA8)
	var area:String=TravelSettlements.near_service(info.town,"tea").region
	var backdrop:=scenery(area,info.slot,Vector2(cloth.get_size()).aspect())
	var scene:=_landscapes.get_region(Rect2i(backdrop))
	# 保持人物的线条清晰，山色留在第二层。
	scene.resize(132,174,Image.INTERPOLATE_BILINEAR)
	var wash:=Image.create(1,2,false,Image.FORMAT_RGBA8)
	wash.set_pixel(0,0,Color("e1ce9b45"))
	wash.set_pixel(0,1,Color("102829d0"))
	wash.resize(132,174,Image.INTERPOLATE_BILINEAR)
	scene.blend_rect(wash,Rect2i(Vector2i.ZERO,wash.get_size()),Vector2i.ZERO)
	scene.resize(cloth.get_width(),cloth.get_height(),Image.INTERPOLATE_BILINEAR)
	scene.blend_rect(cloth,Rect2i(Vector2i.ZERO,cloth.get_size()),Vector2i.ZERO)
	scene.generate_mipmaps()
	cloth.generate_mipmaps()
	var card:=AtlasTexture.new()
	card.atlas=ImageTexture.create_from_image(scene)
	card.region=Rect2(Vector2.ZERO,Vector2(scene.get_size()))
	card.filter_clip=true
	card.set_meta("focus",Vector3(0.5,0.335,1.0))
	card.set_meta("keep_crown",true)
	_portraits[key]={"bust":ImageTexture.create_from_image(cloth),"card":card}
	return _portraits[key]

static func close_up(person:Npc) -> Texture2D:
	return _sitting(person).get("bust")

static func framed(person:Npc) -> AtlasTexture:
	var painting:=neighbour(person)
	if painting!=null: return painting
	return _sitting(person).get("card")

# 行图、驿站、往来簿都从交谈肖像取近景。保留头饰高度，避免把整套动作表放进小图。
static func icon(person:Npc) -> AtlasTexture:
	var portrait:=framed(person)
	return face(portrait) if portrait!=null else NpcAppearance.headshot(person.get_appearance())

static func face(texture:AtlasTexture) -> AtlasTexture:
	var icon:=AtlasTexture.new()
	icon.atlas=texture.atlas
	icon.region=crop(texture,1.0,true)
	icon.filter_clip=true
	return icon
