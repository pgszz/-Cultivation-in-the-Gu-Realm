extends RefCounted

const SouthArt := preload("res://scripts/art/SouthWildsArt.gd")
const North := preload("res://scripts/world/NorthTerrain.gd")
const FLAGS := {"tianchuan":Color("ae552f"),"mengqiu":Color("4e7182"),"yutian":Color("577049"),"caofu":Color("763e47")}

static func draw(w:Node2D,view:Rect2) -> void:
	if view.position.y>(North.PASS+3)*32: return
	var area:=Rect2i(TerrainLayers.cell_at(view.position)-Vector2i(2,2),Vector2i((view.size/32).ceil())+Vector2i(5,7))
	area=area.intersection(GameData.NORTH_RECT).intersection(GameData.MAP_RECT.grow(-1))
	var tiles:PackedByteArray=w.map
	for y in range(area.position.y,mini(area.end.y,North.SOUTH)):
		for x in range(area.position.x,area.end.x):
			var idx:=GameData.surface_index(x,y)
			if w.road_tiles.has(idx) or tiles[idx] in [GameData.T_TREE,GameData.T_ROCK]: continue
			var g:=posmod(x*2399 ^ y*2179 ^ x*y*17,997)
			var p:=TerrainLayers.center(Vector2i(x,y))
			if tiles[idx]==GameData.T_WATER:
				if g%4==0: w.draw_line(p-Vector2(7,1),p+Vector2(9,1),Color("d8f4d889"),1.4,true)
				continue
			var zone:int=w.north_terrain.at(x,y)
			if g%5!=0 and zone not in [North.GIANT,North.ONION,North.HAZE]: continue
			if w.blocks.walk_height(Vector2i(x,y))!=0: continue
			p+=Vector2(g%21-10,g%19-9)
			match zone:
				North.ICE:
					w.draw_polyline(PackedVector2Array([p-Vector2(18,3),p+Vector2(2,1),p+Vector2(22,-2)]),Color("effbffc0"),1.7,true)
				North.EMBER:
					if g%3==0: _seam(w,p,g)
				North.HAZE:
					if g%17==0: _mist(w,p,g)
					if g%4==0: _grass(w,p,16,2,g)
				North.GIANT:
					if g%6==0 and not w.road_tiles.has(idx-GameData.MAP_W*2):
						_grass(w,p,56+g%46,3,g)
					elif g%4==0: _grass(w,p,17,3,g)
				North.ONION:
					if g%3==0: _grass(w,p,21+g%9,1,g)
				_: _grass(w,p,23 if zone==North.PASTURE else 16,0,g)

static func _seam(w:Node2D,p:Vector2,g:int) -> void:
	var seam:=PackedVector2Array()
	var d:=Vector2.from_angle(g*0.35)
	for j in range(-3,4):
		seam.append(p+d*j*(3+g%6)+d.orthogonal()*sin(j*1.7+g)*4.2)
	w.draw_polyline(seam,Color("482a25a3"),5,true)
	w.draw_polyline(seam,Color("ff7921ba"),2,true)
	for j in [1,3,5]:
		w.draw_circle(seam[j],4,Color("ff7c273b"))
		w.draw_circle(seam[j],1.3,Color("ffda70"))

static func _mist(w:Node2D,p:Vector2,g:int) -> void:
	var center:=PackedVector2Array()
	for j in range(-6,7):
		center.append(p+Vector2(14*j,sin(j*0.45+g)*7+cos(g)*j*2))
	for j in range(5):
		var strip:=center.slice(j,13-j)
		w.draw_polyline(strip,Color("eacafa0b"),32.0-6*j,true)

# 草丛共用一张纹理。分布和高低取自原地貌，四种朝向避免每格重复同一簇。
static func _grass(w:Node2D,p:Vector2,h:float,row:int,g:int) -> void:
	var variant:=(g/7+g/43)%4
	var tex:=RegionArt.sprite(RegionArt.PRAIRIE_START+row*4+variant)
	var height:=h*(0.88+0.03*(g%9))
	var width:=height*clampf(float(tex.get_width())/tex.get_height(),0.72,1.3)
	var root:float=[0.36,0.62,0.5,0.5][variant]
	var box:=Rect2((p-Vector2(width*root,height)).round(),Vector2(width,height).round())
	var ink:=0.80+0.025*(g%8)
	var alpha:=0.38 if h>40 and box.grow(4).has_point(w.player_pos) else (0.94 if h>15 else 0.75)
	w.draw_texture_rect(tex,box,false,Color(ink,ink,ink,alpha))

static func site(w:Node2D,p:Vector2,entry:Dictionary) -> void:
	if FLAGS.has(entry.id):
		for i in [-1,1]:
			SouthArt._banner(w,p+Vector2(i*98,-24),106,FLAGS[entry.id])
			SouthArt._banner(w,p+Vector2(i*141,-4),80,FLAGS[entry.id])
	if entry.kind!="camp": return
	# 毡帐立面、檐带和放射状系绳。
	p+=Vector2(0,-15)
	SouthArt._banner(w,p+Vector2(-74,-3),84,Color("4d6b7b"))
	w.draw_line(p-Vector2(52,0),p+Vector2(60,0),Color("2b302958"),13,true)
	w.draw_rect(Rect2(p+Vector2(-52,-43),Vector2(104,44)),Color("d3c5a2"))
	w.draw_rect(Rect2(p+Vector2(-52,-43),Vector2(24,44)),Color("b0a684"))
	for y in [-32,-9]:
		w.draw_line(p+Vector2(-52,y),p+Vector2(52,y),Color("804737"),4,true)
	var crown:=p+Vector2(0,-75)
	w.draw_colored_polygon(PackedVector2Array([p+Vector2(-61,-41),crown-Vector2(15,0),crown+Vector2(15,0),p+Vector2(61,-41)]),Color("ece4ca"))
	for k in range(-3,4):
		w.draw_line(crown+Vector2(k*4,0),p+Vector2(k*19,-41),Color("948569"),1.7,true)
	w.draw_line(crown-Vector2(14,0),crown+Vector2(14,0),Color("613a28"),6,true)
	w.draw_line(p+Vector2(-60,-41),p+Vector2(60,-41),Color("425965"),5,true)
	w.draw_rect(Rect2(p+Vector2(-15,-37),Vector2(30,39)),Color("81553b"))
	w.draw_rect(Rect2(p+Vector2(-11,-33),Vector2(22,35)),Color("293534"))
	for i in [-1,1]:
		w.draw_line(p+Vector2(55*i,-40),p+Vector2(65*i,4),Color("604736"),2,true)
		w.draw_circle(p+Vector2(65*i,4),3,Color("e0b774"))

static func pillar(prop:Node2D,color:Color) -> void:
	var h:float=prop.draw_size.y
	var c:Color=prop.tint*color
	var peak:=Vector2(sin(prop.position.x+prop.position.y)*5,-h)
	prop.draw_colored_polygon(PackedVector2Array([Vector2(-16,6),peak+Vector2(-7,9),peak,peak+Vector2(13,6),Vector2(15,3),Vector2(3,8)]),c)
	prop.draw_colored_polygon(PackedVector2Array([Vector2(2,7),peak+Vector2(6,11),peak+Vector2(13,6),Vector2(15,3)]),c.darkened(0.32))
	prop.draw_colored_polygon(PackedVector2Array([peak+Vector2(-7,9),peak,peak+Vector2(13,6),peak+Vector2(6,11)]),c.lightened(0.38))
	for i in range(1,7):
		var t:=0.13*i+0.06*sin(prop.position.y+i)
		var left:=Vector2(-16,6).lerp(peak+Vector2(-7,9),t)
		var right:=Vector2(2,7).lerp(peak+Vector2(6,11),t)
		prop.draw_line(left+Vector2(1,0),right-Vector2(1,3),c.darkened(0.13),1.3,true)
	prop.draw_line(Vector2(2,5),peak+Vector2(6,11),c.lightened(0.2),1.4,true)
