class_name ResidentFrames
extends RefCounted

## 主线程按姿态组装街上人物。首次遇见只合成一格，组图不再阻塞整张地图。
## 头饰、服装与结果按部件编号共享，换角色/换城后缓存总量仍有上界。
const CELL:=LayeredActor.CELL
const FRAME_LIMIT:=384
const HEAD_LIMIT:=128
const CLOTH_LIMIT:=84
static var heads:Dictionary={}
static var belts:Dictionary={}
static var clothes:Dictionary={}
static var frames:Dictionary={}

static func _reserve(cache:Dictionary,key:Variant,part:Variant,limit:int) -> void:
	if cache.size()>=limit: cache.erase(cache.keys()[0])
	cache[key]=part

static func _cloth(suit:int,row:int,frame:int,mount:Dictionary) -> Image:
	var key:=Vector3i(suit,row,frame)
	if not clothes.has(key):
		_reserve(clothes,key,LayeredActor.clothing(suit,row,frame,mount),CLOTH_LIMIT)
	return clothes[key]

static func _head(d:Dictionary,row:int) -> Image:
	var key:=Vector3i(d.person,d.headdress,row)
	if not heads.has(key):
		_reserve(heads,key,LayeredActor.head(d.person,d.headdress,row).image,HEAD_LIMIT)
	return heads[key]

static func frame_texture(d:Dictionary,row:int,frame:int) -> Texture2D:
	var outfit:=Vector4i(d.person,d.costume,d.headdress,d.pendant)
	var key:=Vector3i(outfit.x*32+outfit.z,outfit.y*32+outfit.w,row*6+frame)
	if not frames.has(key):
		var mount:=LayeredActor.pose(d.costume,row,frame)
		var cell:=_cloth(d.costume,row,frame,mount).duplicate() as Image
		var belt:Image
		if d.pendant>0:
			if not belts.has(d.pendant): belts[d.pendant]=LayeredActor._ornament(LayeredActor.BELTS[d.pendant-1])
			belt=belts[d.pendant]
		LayeredActor.finish_cell(cell,d.costume,row,mount,_head(d,row),belt,CELL)
		_reserve(frames,key,ImageTexture.create_from_image(cell),FRAME_LIMIT)
	return frames[key]

# 世界生成同时分帧取贴图，避免首次进入街道时读回整套原画。原图仍供头像和大图使用。
static func sources() -> Array:
	var keys:=LayeredActor.OUTFITS.duplicate()
	for sheet:String in LayeredActor.HeadRig.SHEETS: keys.append(sheet)
	for item in LayeredActor.HATS+LayeredActor.BELTS:
		if not keys.has(item[0]): keys.append(item[0])
	return keys

## 加载画面持有这个实例。先按部件去重站姿，再按行程准备第一步与迎面动作。
## 每帧至多装配一格，生成世界结束就停止，不单独等待。留出缓存供战斗与换装使用。
const WARM_LIMIT:=FRAME_LIMIT-76
var _sheets:=sources()
var _image:Image
var _pixels:=PackedByteArray()
var _cursor:=0
var _poses:Array[Array]=[]

func prepare(people:Array[Dictionary]) -> void:
	var unique:Dictionary={}
	for config in people:
		var key:=NpcAppearance.restore(config.get("appearance"),config.id,config.role,config.get("clan",""))
		if unique.has(key): continue
		var parts:=CharacterLibrary.parts(key)
		_poses.append([key,parts,3,0])
		var route:Variant=config.route
		var start:int=int(config.get("index",0))%route.size()
		var row:=ActorAnimation.heading_row(route[(start+1)%route.size()]-route[start])
		unique[key]=[parts,row]
		if _poses.size()>=FRAME_LIMIT/3: break
	for pass_id in 3:
		for key:String in unique:
			var parts:Dictionary=unique[key][0]
			if parts.is_empty(): continue
			var row:int=unique[key][1]
			var stride:=CostumeStride.supports(parts.costume)
			if pass_id==0:
				if stride and row in [1,3]: _poses.append([key,parts,3,1])
				else: _poses.append([key,parts,row,0 if stride else 1])
			elif pass_id==1:
				if not stride or row!=0: _poses.append([key,parts,0,0])
			elif stride and row in [0,2]: _poses.append([key,parts,3,1])
			elif row!=2: _poses.append([key,parts,2,0])
			if _poses.size()>=WARM_LIMIT: return

func warm() -> void:
	if _sheets.is_empty():
		if _poses.is_empty(): return
		var pose:Array=_poses.pop_front()
		if pose[1].is_empty(): NpcAppearance.texture(pose[0])
		else: frame_texture(pose[1],pose[2],pose[3])
		return
	var name:String=_sheets[0]
	if LayeredActor._sources.has(name):
		_sheets.pop_front()
		_image=null
		_pixels=PackedByteArray()
		return
	if _image==null:
		_image=LayeredActor.read_sheet(name)
		if LayeredActor.COLUMN_EDGES.has(name):
			_pixels=_image.get_data()
			_cursor=0
	if not _pixels.is_empty():
		var end:=mini(_cursor+32768*4,_pixels.size())
		LayeredActor.clear_matte(_pixels,_cursor,end)
		_cursor=end
		if end<_pixels.size(): return
		_image.set_data(_image.get_width(),_image.get_height(),false,Image.FORMAT_RGBA8,_pixels)
		_pixels=PackedByteArray()
	LayeredActor._sources[name]=_image
	_image=null
	_sheets.pop_front()
