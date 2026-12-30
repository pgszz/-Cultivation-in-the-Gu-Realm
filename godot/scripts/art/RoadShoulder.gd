class_name RoadShoulder
extends RefCounted

# 在邻格中心之间插值铺面覆盖率。每个 16 像素角仅依赖四个真实地格，
# 跨块共用世界像素相位。烘焙结果按纹理角与四位轮廓缓存。
const TILE:=GameData.TILE
const HALF:=TILE/2
const STRIDE:=GameData.MAP_W
const DIRT:=GameData.T_DIRT
var pieces:Dictionary={}
var _weights:Dictionary={}
var _grain:=PackedFloat32Array()
var soil:=FastNoiseLite.new()

func _weight(mask:int) -> PackedFloat32Array:
	if _weights.has(mask): return _weights[mask]
	var field:=PackedFloat32Array()
	field.resize(HALF*HALF)
	for y in HALF:
		var fy:=(HALF-0.5-y)/TILE
		for x in HALF:
			var fx:=(HALF-0.5-x)/TILE
			var a:=lerpf(float(mask&1),float((mask>>1)&1),fx)
			var b:=lerpf(float((mask>>2)&1),float((mask>>3)&1),fx)
			field[y*HALF+x]=lerpf(a,b,fy)
	_weights[mask]=field
	return field

func _init() -> void:
	soil.seed=20261116
	soil.frequency=0.068
	soil.fractal_octaves=3
	# 两侧使用同相位的细小凹口，避免按整格重复描边。
	_grain.resize(128*128)
	for y in 128:
		for x in 128:
			var a:=x*TAU/128
			var b:=y*TAU/128
			var texture:=sin(3*a+5*b)*0.047+sin(8*a-4*b)*0.034+cos(11*b+2*a)*0.021
			var grit:=float(posmod(x*37217^y*27953^x*y*911,257))/256.0-0.5
			_grain[y*128+x]=texture+grit*0.146

# 沿路与小院都可能是泥地。单独插值踩实程度，避免同种材料在整格边线上骤变。
const SOFT_EARTH:=9
var paving:Dictionary={}

func _type(w:World,index:int,x:int,y:int) -> int:
	if w.map[index]!=DIRT: return 0
	if paving.has(index): return paving[index]
	if paving.size()>=8192: paving.clear()
	var style:=w.paving_at(x,y)
	if style==7 and not w.road_tiles.has(index) and not w.surface_zone_at(Vector2(x*TILE,y*TILE)).begins_with("market_"):
		style=SOFT_EARTH
	paving[index]=style
	return style

# 石缝、自然土、土路、地貌四种羽化规则。原画每 256px 循环一次，颗粒相位每 128px
# 已经相同，三种地貌底纹也使用同一组透明度。混合泥土硬度同样按这 8×8 个相位复用。
var _opacity:Dictionary={}

func opacity(style:int,cell:Vector2i,mask:int,hard:int) -> PackedByteArray:
	var group:=10 if style>=10 else style
	var key:=(((group*64+(cell.y&7)*8+(cell.x&7))*16+mask)*16+hard)
	if _opacity.has(key): return _opacity[key]
	var values:=PackedByteArray()
	values.resize(HALF*HALF)
	if mask==15 and (style!=7 or hard==0 or hard==15):
		values.fill(255 if style!=7 else (117 if hard==0 else 199))
		_opacity[key]=values
		return values
	var field:=_weight(mask)
	var paving_weight:=_weight(hard)
	var variation:=0.54 if style>=10 else (0.7 if style==6 else 1.0)
	var low:=0.12 if style>=10 else 0.23
	var high:=0.88 if style>=10 else 0.76
	var step:=1 if cell.x%2==0 else -1
	var offset:=(cell.x&7)*HALF
	for y in HALF:
		var sy:=y if cell.y%2==0 else HALF-1-y
		var row:=((cell.y&7)*HALF+y)*128+offset
		var i:=sy*HALF+(0 if step>0 else HALF-1)
		for x in HALF:
			var w:=smoothstep(low,high,field[i]+_grain[row+x]*variation)
			if style==7: w*=0.46+0.32*smoothstep(0.0,0.93,paving_weight[i])
			values[y*HALF+x]=roundi(w*255.0)
			i+=step
	_opacity[key]=values
	return values

func _piece(source:Image,style:int,cell:Vector2i,mask:int,hard:int) -> Image:
	var key:=(((style*256+cell.y*16+cell.x)*16+mask)*16+hard)
	if pieces.has(key): return pieces[key]
	var img:=source.get_region(Rect2i(cell*HALF,Vector2i(HALF,HALF)))
	if mask!=15 or style==7:
		var alpha:=opacity(style,cell,mask,hard)
		var pixels:=img.get_data()
		for i in HALF*HALF: pixels[i*4+3]=alpha[i]
		img.set_data(HALF,HALF,false,Image.FORMAT_RGBA8,pixels)
	pieces[key]=img
	return img

# 地表的四角都用真实的相邻底纹混合。相交处由同一块土壤起笔，避免不同
# 类型都羽化回草黄底色造成的亮线。地格中心保持原始材质，路、水、树稍后覆盖。
func soil_edge(w:World,img:Image,p:Vector2i,x:int,y:int,base:int,left:int,right:int,up:int,down:int) -> void:
	var phase:=Vector2i(posmod(x,8),posmod(y,8))*2
	var i:=GameData.surface_index(x,y)
	for j in 4:
		var dx:=j&1
		var dy:=j>>1
		var a:=left if dx==0 else right
		var b:=up if dy==0 else down
		var c:=w._materials[i+dx*2-1+(dy*2-1)*STRIDE]
		if a==base and b==base and c==base: continue
		if a>12 or b>12 or c>12: continue
		var quad:=Vector2i(dx,dy)
		var low:=mini(mini(base,a),mini(b,c))
		var high:=maxi(maxi(base,a),maxi(b,c))
		var at:=p+quad*HALF
		if low!=base:
			img.blit_rect(w.ground_tiles[low],Rect2i((phase+quad)*HALF,Vector2i(HALF,HALF)),at)
		for style in range(low+1,high+1):
			var mask:=int(base==style)+2*int(a==style)+4*int(b==style)+8*int(c==style)
			if mask==0: continue
			var ink:=_piece(w.ground_tiles[style],style,phase+quad,mask,0)
			img.blend_rect(ink,Rect2i(0,0,HALF,HALF),at)

func paint(w:World,img:Image,p:Vector2i,x:int,y:int) -> void:
	var grid:=w.map
	var i:=GameData.surface_index(x,y)
	if grid[i]!=DIRT and grid[i-1]!=DIRT and grid[i+1]!=DIRT and grid[i-STRIDE]!=DIRT and grid[i+STRIDE]!=DIRT and grid[i-STRIDE-1]!=DIRT and grid[i-STRIDE+1]!=DIRT and grid[i+STRIDE-1]!=DIRT and grid[i+STRIDE+1]!=DIRT: return
	var cell:=Vector2i(posmod(x,8),posmod(y,8))*2
	var center:=_type(w,i,x,y)
	var left:=_type(w,i-1,x-1,y)
	var right:=_type(w,i+1,x+1,y)
	var up:=_type(w,i-STRIDE,x,y-1)
	var down:=_type(w,i+STRIDE,x,y+1)
	# 整块条石或院砖直接复制，只有接缝或掺泥的地面需要透明混合。
	if center in [6,8] and left==center and right==center and up==center and down==center:
		if _type(w,i-STRIDE-1,x-1,y-1)==center and _type(w,i-STRIDE+1,x+1,y-1)==center and _type(w,i+STRIDE-1,x-1,y+1)==center and _type(w,i+STRIDE+1,x+1,y+1)==center:
			img.blit_rect(w.ground_tiles[center],Rect2i(cell*HALF,Vector2i(TILE,TILE)),p)
			return
	for j in 4:
		var dx:=j&1
		var dy:=j>>1
		var diagonal:=i+(dx*2-1)+(dy*2-1)*STRIDE
		var a:=left if dx==0 else right
		var b:=up if dy==0 else down
		var c:=_type(w,diagonal,x+dx*2-1,y+dy*2-1)
		var quad:=Vector2i(dx,dy)
		if center+a+b+c==0: continue
		if center in [6,8] and a==center and b==center and c==center:
			img.blit_rect(w.ground_tiles[center],Rect2i((cell+quad)*HALF,Vector2i(HALF,HALF)),p+quad*HALF)
			continue
		# 材料顺序在边线两侧相同。泥路、条石、院砖也可平顺相接。
		for style in range(6,9):
			var mask:=int(center==style)+2*int(a==style)+4*int(b==style)+8*int(c==style)
			var hard:=0
			if style==7:
				hard=mask
				mask+=int(center==SOFT_EARTH)+2*int(a==SOFT_EARTH)+4*int(b==SOFT_EARTH)+8*int(c==SOFT_EARTH)
			if mask==0: continue
			var piece:=_piece(w.ground_tiles[style],style,cell+quad,mask,hard)
			img.blend_rect(piece,Rect2i(0,0,HALF,HALF),p+quad*HALF)
