class_name WorldProp
extends Node2D

var world: Node
var object_id := ""
var art_id := ""
var hp := 100.0
var max_hp := 100.0
var broken := false
var kind := "tree"
var field_frame:=-1
var scenery:AtlasTexture
var canopy:=false
var root_uv:=Vector2(0.5,1.0)
var title := ""
# Legacy construction metadata; original art is selected by object identity.
var source := Rect2(0,96,64,48)
var draw_size := Vector2(128,96)
var opacity := 1.0
var tint := Color.WHITE
var stone_pillar:=false
var hit_time := 0.0
var wood_impact := 1
var collapse_elapsed := CollapseAnimation.DURATION
var structure: HouseStructure
var facade: HouseAnimation

func _ready() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_apply_material()

func _apply_material() -> void:
	if world==null or world.sun==null: return
	if canopy: material=world.sun.foliage if hp>=max_hp else null
	elif kind=="house": material=world.sun.nearby if hp>=max_hp else null

func sync_damage(health: float, animate: bool = false) -> void:
	var was_broken:=broken
	var was_hp:=hp
	hp=health
	broken=hp<=0
	if world!=null and world.sun!=null:
		world.sun.invalidate()
		_apply_material()
	if structure!=null:
		if facade==null: facade=HouseAnimation.new()
		facade.sync(structure,animate)
	if animate and hp<was_hp:
		hit_time=0.28
		if broken and not was_broken: collapse_elapsed=0.0
	else:
		hit_time=0.0
		collapse_elapsed=CollapseAnimation.DURATION
	queue_redraw()

func occludes_player() -> bool:
	if world==null or broken: return false
	var local: Vector2=world.player_pos-position
	return local.y<-12 and art_box(artwork()).has_point(local)

func art_box(texture:AtlasTexture) -> Rect2:
	var rect:=PaintedArt.fit(texture,Rect2(Vector2(-draw_size.x*0.5,-draw_size.y+8),draw_size))
	rect.position=Vector2(0,8)-rect.size*root_uv
	return rect

func advance_visual(delta: float) -> void:
	hit_time=maxf(0,hit_time-delta)
	if facade!=null: facade.elapsed=minf(HouseAnimation.FALL_TIME,facade.elapsed+delta)
	if broken: collapse_elapsed=minf(CollapseAnimation.DURATION,collapse_elapsed+delta)

func _process(delta: float) -> void:
	if world==null or not is_visible_in_tree(): return
	var game: Node=world.get_parent()
	var animating:=hit_time>0 or (broken and collapse_elapsed<CollapseAnimation.DURATION) or (facade!=null and facade.elapsed<HouseAnimation.FALL_TIME)
	var previous:=collapse_elapsed
	if not game.paused: advance_visual(delta)
	if not Rect2(world.camera_pos,world.view_size).grow(draw_size.y).has_point(position): return
	if structure!=null and previous<0.65 and collapse_elapsed>=0.65:
		game._play_tone(74,0.24,0.15)
		game.shake=maxf(game.shake,3.0)
	var target:=(0.84 if material!=null else 0.22) if occludes_player() else 1.0
	var next:=move_toward(opacity,target,delta*3.8)
	if absf(next-opacity)>0.001 or animating:
		opacity=next
		queue_redraw()

func artwork() -> AtlasTexture:
	if scenery!=null: return scenery
	return RegionArt.sprite(field_frame) if field_frame>=0 else PaintedArt.prop(kind,art_id if art_id!="" else object_id)

func _draw() -> void:
	var texture:=artwork()
	var rect:=art_box(texture)
	if kind in ["tree","bamboo"] and hp<max_hp:
		TimberDamage.tree(self,texture,rect,kind=="bamboo",wood_impact,hp/max_hp,hit_time,collapse_elapsed/CollapseAnimation.DURATION,opacity)
		if not broken:
			draw_rect(Rect2(-16,9,32,4),Color("263330"))
			draw_rect(Rect2(-16,9,32*hp/max_hp,4),UIStyle.RED if hp/max_hp<=0.3 else UIStyle.GOLD)
		return
	if structure!=null and hp<max_hp:
		_draw_house(texture,rect)
		if kind=="house" and not broken and world!=null: LandscapeArt.porch(self)
		return
	if broken:
		var p:=collapse_elapsed/CollapseAnimation.DURATION
		var debris:=PaintedArt.ruin(kind)
		var ruin_size:=Vector2(draw_size.x,maxf(30,draw_size.y*0.35))
		draw_texture_rect(debris,PaintedArt.fit(debris,Rect2(Vector2(-ruin_size.x*0.5,12-ruin_size.y),ruin_size)),false,Color(1,1,1,smoothstep(0.12,0.72,p)))
		if p<1: CollapseAnimation.draw(self,texture,rect,p)
		return
	if not canopy:
		draw_set_transform(Vector2(0,8),0,Vector2(1,0.22))
		draw_circle(Vector2.ZERO,draw_size.x*0.35,Color(0.05,0.12,0.09,0.23*opacity))
	draw_set_transform(Vector2(sin(hit_time*95)*hit_time*10,0),sin(hit_time*70)*hit_time*0.04)
	var color:=Color.WHITE.darkened((1.0-hp/max_hp)*0.22)
	color.a=opacity
	if stone_pillar: World.NorthArt.pillar(self,color)
	else: draw_texture_rect(texture,rect,false,color*tint)
	_draw_wear()
	draw_set_transform(Vector2.ZERO)
	if kind=="house" and world!=null: LandscapeArt.porch(self)

func _draw_house(texture: AtlasTexture, rect: Rect2) -> void:
	var p:=collapse_elapsed/CollapseAnimation.DURATION if broken else 0.0
	draw_set_transform(Vector2(0,8),0,Vector2(1,0.22))
	draw_circle(Vector2.ZERO,draw_size.x*0.35,Color(0.05,0.12,0.09,0.23*opacity))
	var recoil:=sin(hit_time*72)*hit_time
	draw_set_transform(Vector2(recoil*6,0),recoil*0.042)
	facade.draw(self,texture,rect,opacity,broken,p)
	draw_set_transform(Vector2.ZERO)

func _draw_wear() -> void:
	if hp>=max_hp: return
	var severe:=hp/max_hp<=0.3
	var width:=minf(draw_size.x*0.55,90)
	var height:=minf(draw_size.y*0.45,60)
	var crack:=PackedVector2Array([Vector2(-width*0.25,-height),Vector2(2,-height*0.65),Vector2(-8,-height*0.4),Vector2(width*0.24,-8)])
	draw_polyline(crack,Color(0.12,0.12,0.09,opacity),3 if severe else 2,true)
	if severe: draw_line(Vector2(-8,-height*0.4),Vector2(-width*0.45,-height*0.25),Color(0.12,0.12,0.09,opacity),3,true)
	if kind=="cave": return # 洞口耐久与名称一起绘制。
	draw_rect(Rect2(-28,10,56,4),Color("263330"))
	draw_rect(Rect2(-28,10,56*hp/max_hp,4),UIStyle.RED if severe else UIStyle.GOLD)
