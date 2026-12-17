class_name HouseInterior
extends Node2D

const ORIGIN := Vector2(GameData.MAP_W*GameData.TILE+2048,1024)
const BOUNDS := Rect2(-352,-224,704,448)
const CAVE_FOCUS := Vector2(0,-65)
const DESK_FOCUS := Vector2(180,-60)
const FIXTURES := {
	"bed":Rect2(-260,-140,88,138),
	"desk":Rect2(102,-132,172,64),
	"storage":Rect2(150,76,92,58),
	"wall_n":Rect2(-352,-224,704,40),
	"wall_w":Rect2(-352,-224,12,448),
	"wall_e":Rect2(340,-224,12,448),
	"wall_s_left":Rect2(-352,212,310,12),
	"wall_s_right":Rect2(42,212,310,12),
}
# 64px planks are registered per room, separate from walls and outdoor tiles.
const FLOOR := Rect2(-320,-176,640,384)

static func plank_id(room: String, cell: Vector2i) -> String:
	return "interior:%s:plank:%d:%d"%[room,cell.x,cell.y]

func plank_at(pos: Vector2) -> String:
	var point:=pos-ORIGIN
	if SettlementData.is_cave(house_id) or not FLOOR.has_point(point): return ""
	return plank_id(house_id,Vector2i((point-FLOOR.position)/64))

var house_id := ""
var house_name := ""
var game: Node
var fixture_effects: Dictionary = {}
var visual_revision := 0

func _ready() -> void:
	position = ORIGIN
	z_index = -10
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for id in ["bed","desk","storage"]:
		var visual:=InteriorFixtureVisual.new()
		visual.interior=self
		visual.fixture_id=id
		get_parent().add_child.call_deferred(visual)

func sync_fixture(id: String, health: float, animate: bool, opened: Array = []) -> void:
	if not id.begins_with("interior:"): return
	visual_revision+=1
	if not animate:
		fixture_effects.erase(id)
	else:
		# A follow-up strike must not finish or restart an earlier breach on this wall.
		var previous:Dictionary=fixture_effects.get(id,{})
		var ages:Dictionary=previous.get("ages",{})
		for i in ages: ages[i]+=previous.elapsed
		for i in opened: ages[i]=0.0
		fixture_effects[id]={"elapsed":0.0,"broken":health<=0.0,"ages":ages}
	queue_redraw()

func _process(delta: float) -> void:
	if game==null or game.paused or not visible or fixture_effects.is_empty(): return
	for id in fixture_effects.keys():
		fixture_effects[id].elapsed+=delta
		if fixture_effects[id].elapsed>=CollapseAnimation.DURATION: fixture_effects.erase(id)
	visual_revision+=1
	queue_redraw()

func _draw() -> void:
	if SettlementData.is_cave(house_id):
		_draw_cave()
		return
	draw_rect(Rect2(-1600,-1000,3200,2000),Color("0d1b20"))
	draw_rect(BOUNDS.grow(12),Color("263330"))
	for y in range(-224,224,64):
		for x in range(-352,352,64):
			draw_texture_rect_region(PaintedArt.TERRAIN,Rect2(x,y,64,64),Rect2(512,512,512,512),Color("b3ad96"))
	for id in FIXTURES:
		if id.begins_with("wall"): draw_fixture(id,self)
	draw_rect(Rect2(-40,192,80,32),Color("baa17b"))
	draw_string(ThemeDB.fallback_font,Vector2(-80,187),"出口 · E",HORIZONTAL_ALIGNMENT_CENTER,160,16,Color("fff0c6"))
	draw_rect(Rect2(-100,-80,170,140),Color("5c7470"))
	draw_rect(Rect2(-90,-70,150,120),Color("aab29a"),false,3)
	_draw_planks()

func _draw_planks() -> void:
	if game==null: return
	var d:DestructionSystem=game.world.destruction
	for y in 6:
		for x in 10:
			var id:=plank_id(house_id,Vector2i(x,y))
			if not d.objects.has(id): continue
			var obj:Dictionary=d.objects[id]
			if obj.hp>=obj.max_hp: continue
			var wear:float=1.0-float(obj.hp)/obj.max_hp
			var center:Vector2=obj.rect.get_center()-ORIGIN
			var t:=clampf(float(fixture_effects.get(id,{}).get("elapsed",1.0))/0.48,0,1)
			for i in 4:
				if wear<0.5 and i!=1: continue
				var top:=center+Vector2((i-2)*13,-26+(i%3)*5)
				var bottom:=top+Vector2(13,42)
				var snap:=top+Vector2(0,21+sin(i*3.7+x+y)*4)
				var line:=PackedVector2Array([snap,snap+Vector2(2,2+cos(i)*4),snap+Vector2(5,-3),snap+Vector2(7,4+sin(x+i)*3),snap+Vector2(10,2),snap+Vector2(13,-1)])
				if obj.hp<=0:
					var gap:=(8+sin(i*8.1)*4)*smoothstep(0,1,t)+0.7
					var upper:=line.duplicate()
					var lower:=line.duplicate()
					for j in line.size():
						upper[j].y=maxf(line[j].y-gap,top.y+1)
						lower[j].y=minf(line[j].y+gap,bottom.y-1)
					var hole:=upper.duplicate()
					hole.reverse()
					hole.append_array(lower)
					draw_colored_polygon(hole,Color("211912"))
					draw_polyline(upper,Color("39291b"),2.4,true)
					draw_polyline(lower,Color("bb905c"),1.6,true)
					draw_line(upper[2],top+Vector2(5,0),Color("362315"),1.1,true)
					draw_line(lower[3],bottom-Vector2(6,0),Color("51351e"),1,true)
				else:
					draw_polyline(line,Color("291b12"),1+wear*2,true)
					draw_line(top,snap,Color("46311d"),1.4,true)

func draw_fixture(id: String, canvas: CanvasItem, origin: Vector2 = Vector2.ZERO) -> void:
	var full_id:="interior:"+house_id+":"+id
	if game==null or not game.world.destruction.objects.has(full_id): return
	var obj:Dictionary=game.world.destruction.objects[full_id]
	var effect:Dictionary=fixture_effects.get(full_id,{})
	var elapsed:=float(effect.get("elapsed",CollapseAnimation.DURATION))
	var r:Rect2=FIXTURES[id]
	if id.begins_with("wall"):
		_draw_wall(obj,r,effect,elapsed)
		return
	var index:int={"bed":4 if SettlementData.service(house_id) in ["home","clinic","inn"] else 7,"desk":5,"storage":6}[id]
	var texture:=PaintedArt.sprite("scenery",index)
	if id=="desk": r=Rect2(r.position-Vector2(0,55),r.size+Vector2(0,55))
	r=PaintedArt.fit(texture,r)
	if obj.hp>=obj.max_hp:
		canvas.draw_texture_rect(texture,Rect2(r.position-origin,r.size),false)
	else:
		var impact:=int(game.world.destruction.wood_impacts.get(full_id,1))
		TimberDamage.furniture(canvas,texture,r,origin,id,impact,obj.hp/obj.max_hp,elapsed)

func _draw_wall(obj: Dictionary, rect: Rect2, effect: Dictionary, elapsed: float) -> void:
	var structure:HouseStructure=obj.structure
	for i in structure.hp.size():
		var part:=structure.section_rect(rect,i)
		var vertical:=structure.vertical
		var width:=part.size.y if vertical else part.size.x
		var height:=part.size.x if vertical else part.size.y
		var wear:=1.0-structure.hp[i]/structure.capacity
		var jolt:=sin(elapsed*69)*maxf(0,0.24-elapsed)*8 if structure.last_hit==i else 0.0
		draw_set_transform(part.get_center()+Vector2(jolt,0),PI*0.5 if vertical else 0.0)
		var face:=Rect2(-width*0.5,-height*0.5,width,height)
		if structure.hp[i]>0:
			draw_texture_rect_region(PaintedArt.TERRAIN,face,Rect2(512,512,240,height*3),Color("b29c78").darkened(wear*0.38))
			draw_rect(face,Color("412f25"),false,1.5)
			draw_line(face.position,face.position+Vector2(width,0),Color("d5ba8c"),2)
			draw_rect(Rect2(-width*0.5,-height*0.5,5,height),Color("60422d"))
			if wear>0:
				var path:=PackedVector2Array([Vector2(-9,-height*0.5),Vector2(3,-height*0.18),Vector2(-3,0),Vector2(8,height*0.5)])
				draw_polyline(path,Color("281c19"),1+wear*4,true)
				VitalBar.draw_meter(self,Rect2(-19,-2,38,4),1-wear)
		else:
			var t:=clampf((elapsed+float(effect.get("ages",{}).get(i,0.7)))/0.7,0,1)
			for j in 12:
				var spread:=(j+0.5)/12.0-0.5
				var at:=Vector2(spread*width,cos(j*31.4+i+j)*height*0.35)
				at.y+=sin(PI*t)*(7+j%4*4)+t*(sin(j*12.4)*9)
				var length:=Vector2.from_angle(t*sin(j*4.2)*2)*(width/21 if j%3 else width/9)
				var thickness:=lerpf(height*0.73,3.2+j%3,t)
				draw_line(at-length,at+length,Color("503929") if j%3==0 else Color("726859"),thickness,true)
				draw_line(at-length,at+length,Color("c6ad83"),1.1,true)
				if t<1: draw_circle(at,6+t*9,Color(0.82,0.73,0.57,sin(PI*t)*0.22))
	draw_set_transform(Vector2.ZERO)

func _draw_wear() -> void:
	if game==null: return
	for id in FIXTURES:
		var full_id:String="interior:"+house_id+":"+id
		if not game.world.destruction.objects.has(full_id): continue
		var obj:Dictionary=game.world.destruction.objects[full_id]
		if float(obj.hp)<=0 or float(obj.hp)>=float(obj.max_hp): continue
		var r:Rect2=FIXTURES[id]
		var ratio:=float(obj.hp)/float(obj.max_hp)
		var center:=r.get_center()
		var extent:=Vector2(minf(r.size.x*0.4,35),minf(r.size.y*0.4,30))
		draw_polyline(PackedVector2Array([center-extent,center+Vector2(4,-4),center+Vector2(-4,5),center+extent]),Color("302b25"),3 if ratio<=0.3 else 2,true)
		VitalBar.draw_meter(self,Rect2(center+Vector2(-22,10),Vector2(44,4)),ratio)

func interaction_at(pos: Vector2) -> String:
	var local := pos-ORIGIN
	if SettlementData.is_cave(house_id):
		if local.distance_to(Vector2(0,184))<65: return "exit"
		if local.distance_to(CAVE_FOCUS)<115: return house_id
		return ""
	if local.distance_to(Vector2(0,184))<65: return "exit"
	if not broken("bed") and local.distance_to(Vector2(-214,-62))<92:
		return "rest" if SettlementData.service(house_id) in ["home","clinic","inn"] else house_id
	if not broken("storage") and local.distance_to(Vector2(190,100))<75: return "storage"
	if local.distance_to(DESK_FOCUS)<105:
		return house_id
	return ""

func interaction_prompt(pos: Vector2) -> String:
	var action := interaction_at(pos)
	var building:=SettlementData.building(action)
	if not building.is_empty():
		if building.service!="spring" and not game.service_available(action): return "住民已死亡或敌对，无法交谈"
		return "E  "+building.hint
	if action in ["clinic","shop","archive"] and not game.service_available(action): return "住民已死亡或敌对，无法交谈"
	match action:
		"exit": return "E  离开房屋"
		"rest": return "E  在床榻休息"
		"storage": return "E  整理随身行囊"
		"clinic": return "E  与药师交谈 · 治疗伤势"
		"shop": return "E  与掌柜交易 · 购买物资"
		"archive": return "E  查阅寨中山志"
		"home":
			if game==null or not game.timeline.tide.fort_active(): return "E  查看修行札记"
			var reason:String=game.timeline.tide.kit_blocker()
			return "E  守寨竹楼 · "+("领取修缮工料" if reason.is_empty() else reason)
		"flower_cave": return "E  查看枯藤与酒香"
		"spring_cave": return "E  引动希望蛊 · 开窍" if game!=null and not game.player.aperture.is_open() else "E  查看开窍后的空窍"
		"bai","xiong","ancestral": return "E  查看此地说明"
	return "走近人物或家具按 E · J 打坐"

func broken(id: String) -> bool:
	return game!=null and game.world.destruction.broken("interior:"+house_id+":"+id)

func collides_at(pos: Vector2, radius: float) -> bool:
	var local := pos-ORIGIN
	for id in FIXTURES:
		if SettlementData.is_cave(house_id) and not id.begins_with("wall"): continue
		if game.world.destruction.structure_blocks("interior:"+house_id+":"+id,FIXTURES[id],local,radius): return true
	return false

func _draw_cave() -> void:
	draw_rect(Rect2(-1600,-1000,3200,2000),Color("0a1518"))
	draw_rect(BOUNDS.grow(12),Color("3e4c47"))
	draw_rect(BOUNDS.grow(-26),Color("59665b"))
	for id in FIXTURES:
		if id.begins_with("wall") and not broken(id): draw_rect(FIXTURES[id],Color("283b37"))
	if house_id=="spring_cave" or SettlementData.service(house_id)=="spring":
		draw_circle(Vector2(0,-70),65,Color("4b8997"))
		draw_circle(Vector2(0,-70),43,Color("78b5bb"))
		for i in (38 if house_id=="spring_cave" else 0):
			var x:float=-270+(i%13)*42
			var y:float=40+int(i/13)*38
			draw_line(Vector2(x,y),Vector2(x,y-20),Color("70a17d"),3)
			draw_circle(Vector2(x,y-20),6,Color("acc6ef"))
	else:
		for i in 14:
			draw_line(Vector2(-240+i*35,-150),Vector2(-220+i*29,-40),Color("84734c"),3)
		draw_circle(Vector2(0,-65),34,Color("756b52"))
		if game!=null and not game.cave_gu_claimed:
			draw_texture_rect(GuArt.texture("jiu_chong"),Rect2(-22,-88,44,44),false)
	draw_string(ThemeDB.fallback_font,Vector2(-180,-155),house_name+" · 家族资源" if house_id!="flower_cave" else "花酒行者留下的隐蔽密洞",HORIZONTAL_ALIGNMENT_CENTER,360,18,UIStyle.GOLD)
	draw_rect(Rect2(-40,192,80,32),Color("8c9878"))
	draw_string(ThemeDB.fallback_font,Vector2(-80,184),"出口 · E",HORIZONTAL_ALIGNMENT_CENTER,160,16,UIStyle.INK)
	_draw_wear()
