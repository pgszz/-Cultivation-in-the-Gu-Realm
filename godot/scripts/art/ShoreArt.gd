class_name ShoreArt
extends RefCounted

## 由水陆交界的九宫格插值出岸线。碰撞保留格心分界，海滩、河口和冰湖共用相邻格形状缓存。
const TILE:=32
const WIDTH:=GameData.MAP_W
const WET:=GameData.T_WATER
const OFFSETS:=[-1,1,-WIDTH,WIDTH,-WIDTH-1,-WIDTH+1,WIDTH-1,WIDTH+1]
static var pieces:Dictionary={}

static func stamp(img:Image,at:Vector2i,tiles:PackedByteArray,index:int,sand:bool) -> void:
	var shape:=256 if tiles[index] in [WET,GameData.T_GALE] else 0
	for bit in 8:
		if tiles[index+OFFSETS[bit]] in [WET,GameData.T_GALE]: shape|=1<<bit
	if shape in [0,511]: return
	var key:=shape+(512 if sand else 0)
	if not pieces.has(key): pieces[key]=_make(shape,sand)
	img.blend_rect(pieces[key],Rect2i(0,0,TILE,TILE),at)

static func _make(shape:int,sand:bool) -> Image:
	var patch:=Image.create(TILE,TILE,false,Image.FORMAT_RGBA8)
	var beach:=Color("eacb96") if sand else Color("979e70")
	var shore:=Color("95d8ca") if sand else Color("7eb6ad")
	var deep:=Color("29988f") if sand else Color("377d84")
	var wave:=Color("f9f4dc")
	var center:=float(shape>>8)
	for y in TILE:
		var dy:=(y-15.5)/32.0
		var v:=absf(dy)
		var sy:=1 if dy>0 else 0
		var m:=float((shape>>(2+sy))&1)
		for x in TILE:
			var dx:=(x-15.5)/32.0
			var u:=absf(dx)
			var sx:=1 if dx>0 else 0
			var side:=float((shape>>sx)&1)
			var corner:=float((shape>>(4+2*sy+sx))&1)
			var w:=lerpf(lerpf(center,side,u),lerpf(m,corner,u),v)
			if w<0.18 or w>0.87: continue
			var ripple:=sin((dx+dy)*TAU*2)*0.026+cos((dy-dx)*TAU*3)*0.012
			var f:=w+ripple
			var ink:=beach
			if f<0.475:
				ink.a=smoothstep(0.22,0.485,f)*0.94
			elif f<0.545:
				ink=wave
				ink.a=0.94
			else:
				ink=shore.lerp(deep,smoothstep(0.51,0.84,f))
				ink.a=1.0-smoothstep(0.53,0.86,f)
				if f>0.61 and f<0.64 and ripple>0.0: ink=Color(wave,0.65)
			patch.set_pixel(x,y,ink)
	return patch

# 在同一片陆地或海面柔化草沙、林地、浅礁等交界。只缓存用到的八邻形状，
# 碰撞、踏查、专题图仍读取地貌原值。跨水陆的格边交给浪花层。
static var masks:Dictionary={}
static var fades:Dictionary={}

static func feather(img:Image,at:Vector2i,surfaces:Dictionary,tiles:PackedByteArray,codes:PackedByteArray,index:int) -> void:
	var local:=codes[index]
	var sea:=tiles[index] in [WET,GameData.T_GALE]
	var first:=-1
	var shape:=0
	for j in 8:
		var other:int=index+OFFSETS[j]
		if codes[other]==local or (tiles[other] in [WET,GameData.T_GALE])!=sea: continue
		if first<0: first=codes[other]
		if first==codes[other]: shape|=1<<j
	if shape==0: return
	var key:=first*256+shape
	if not fades.has(key):
		if not masks.has(shape): masks[shape]=_soft_edge(shape)
		var mask:PackedByteArray=masks[shape]
		var ground:Image=surfaces[RegionalTerrain.FIRST+first]
		var sample:=ground.get_region(Rect2i(TILE*2,TILE*4,TILE,TILE))
		var data:=sample.get_data()
		for i in TILE*TILE: data[4*i+3]=mask[i]
		sample.set_data(TILE,TILE,false,Image.FORMAT_RGBA8,data)
		fades[key]=sample
	img.blend_rect(fades[key],Rect2i(0,0,TILE,TILE),at)

static func _soft_edge(shape:int) -> PackedByteArray:
	var alpha:=PackedByteArray()
	alpha.resize(TILE*TILE)
	for y in TILE:
		var sy:=int(y>=16)
		var v:=absf(y-15.5)/32.0
		var above:=float((shape>>(2+sy))&1)
		for x in TILE:
			var sx:=int(x>=16)
			var u:=absf(x-15.5)/32.0
			var next:=float((shape>>sx)&1)
			var corner:=float((shape>>(4+2*sy+sx))&1)
			var mix:=lerpf(u*next,lerpf(above,corner,u),v)
			if mix==0: continue
			var grain:=sin((x*3+y*5)*TAU/32)*0.043+sin((x*7-y*3)*TAU/32)*0.026
			alpha[y*TILE+x]=roundi(255.0*smoothstep(0.04,0.96,mix+grain))
	return alpha
