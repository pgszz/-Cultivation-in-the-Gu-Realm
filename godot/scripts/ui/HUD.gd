class_name HUD
extends Control

var game: Node
var quickbar: HBoxContainer
var minimal := false
var player_panel: PlayerHUD
var map_hitbox: Control
var _frame:=UIStyle.box(UIStyle.HUD_BG,UIStyle.HUD_EDGE,5)
var _notice:=UIStyle.box(Color("081b1fdf"),Color("294341b5"),4)
var _slot:=UIStyle.box(Color("183233"),Color("43615b"),4)
var _vacant:=UIStyle.box(Color("071619"),Color("1a3134"),4)
var _active:=UIStyle.box(Color.TRANSPARENT,UIStyle.JADE,4)
var _ready_art:=UIStyle.box(Color.TRANSPARENT,UIStyle.GOLD,4)
var _keycap:=UIStyle.box(Color("1b3536"),Color("526d65"),3)
const SouthArt := preload("res://scripts/art/SouthWildsArt.gd")
var _post_cursor:=Vector2.INF
var post_rect:=Rect2()
var post_foot:=SouthArt.NO_FOOT
# 旧行路观察器读取此范围。地块详情只在主动检查时由 VillageUI 显示。
var block_rect:Rect2:
	get: return Rect2()

func _input(event:InputEvent) -> void:
	if event is InputEventMouse: _post_cursor=event.position

func _notification(what:int) -> void:
	if what==NOTIFICATION_WM_MOUSE_EXIT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT or what==NOTIFICATION_VISIBILITY_CHANGED:
		_post_cursor=Vector2.INF
		post_rect=Rect2()
		post_foot=SouthArt.NO_FOOT

func _ready() -> void:
	UIStyle.fill(self)
	_active.set_border_width_all(2)
	_ready_art.set_border_width_all(2)
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	player_panel=PlayerHUD.new()
	player_panel.game=game
	player_panel.hud=self
	add_child(player_panel)
	quickbar=player_panel.quickbar
	map_hitbox=Control.new()
	add_child(map_hitbox)
	map_hitbox.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	map_hitbox.offset_left=-156
	map_hitbox.offset_right=-12
	map_hitbox.offset_top=12
	map_hitbox.offset_bottom=120
	map_hitbox.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	map_hitbox.mouse_force_pass_scroll_events=false
	map_hitbox.tooltip_text="点击查看所在位置 · M 山志"
	map_hitbox.gui_input.connect(_map_input)

func unobstructed() -> bool:
	return game!=null and game.running and not game.paused and not game.journal.visible and not game.village_ui.visible

func _show_world_ui() -> bool:
	if game==null or not game.running or game.player==null or game.player.dead: return false
	return not (game.journal.visible or game.village_ui.visible or game.pause_layer.visible
		or game.refine_layer.visible or game.compendium_ui.visible
		or game.settings_ui.visible or game.awakening_ui.visible or game.npc_inspect_ui.visible
		or (game.shang_city!=null and game.shang_city.ui.visible))

func _process(_delta: float) -> void:
	player_panel.visible=_show_world_ui()
	map_hitbox.visible=player_panel.visible and not minimal
	map_hitbox.tooltip_text="点击查看商家城指南 · M" if game.shang_city.active else "点击查看所在位置 · M 山志"
	queue_redraw()

func _map_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and game._can_act():
		map_hitbox.accept_event()
		game.open_journal("map")
		if not game.shang_city.active: game.minimap_ui.focus_player()

func _text(pos: Vector2,text: String,font_size: int=13,color: Color=UIStyle.INK,width: float=-1,align: int=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(ThemeDB.fallback_font,pos,text,align,int(width),font_size,color)

func _panel(rect: Rect2) -> void:
	draw_style_box(_frame,rect)

func _prompt(rect: Rect2, message: String, tint: Color) -> void:
	_panel(rect)
	var key:=message.left(1)
	var keyed:=key in ["E","F","G"] and message.substr(1,1)==" "
	var caption:=message.substr(1).strip_edges() if keyed else message
	var width:=rect.size.x-16
	var text_size:=14 if ThemeDB.fallback_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=width-(30 if keyed else 0) else 13
	var start:=rect.position+Vector2(8,rect.size.y*0.5+5)
	if keyed:
		var span:=ThemeDB.fallback_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size).x
		var inset:=maxf(0,floorf((width-span-30)*0.5))
		start.x+=inset
		var cap:=Rect2(start-Vector2(0,15),Vector2(22,20))
		draw_style_box(_keycap,cap)
		_text(start,key,14,tint,22,HORIZONTAL_ALIGNMENT_CENTER)
		start.x+=30
		width-=inset+30
	_text(start,caption,text_size,UIStyle.INK if keyed else tint,width,HORIZONTAL_ALIGNMENT_LEFT if keyed else HORIZONTAL_ALIGNMENT_CENTER)

func _bar(pos: Vector2,width: float,ratio: float,color: Color) -> void:
	draw_rect(Rect2(pos,Vector2(width,5)),Color("0b1c1a"))
	draw_rect(Rect2(pos,Vector2(width*clampf(ratio,0,1),5)),color)

func _draw() -> void:
	post_rect=Rect2()
	post_foot=SouthArt.NO_FOOT
	if not _show_world_ui(): return
	var p:Player=game.player
	var vp:=get_viewport_rect().size
	if not minimal:
		var location:String="商家城 · 演武进行中" if game.shang_city.active and game.shang_city.bout else ("商家城 · 商街" if game.shang_city.active else (game.current_house_name if game.world.in_interior else game.world.zone_name(game.world.zone_at(p.position))))
		if game.waypoint==Vector2.ZERO or game.shang_city.active:
			var extent:=maxf(120,ThemeDB.fallback_font.get_string_size(location,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+32)
			_panel(Rect2((vp.x-extent)*0.5,7,extent,29))
			_text(Vector2(0,27),location,15,UIStyle.GOLD,vp.x,HORIZONTAL_ALIGNMENT_CENTER)
		var map_rect:=map_hitbox.get_rect()
		_panel(Rect2(map_rect.position-Vector2(3,3),map_rect.size+Vector2(6,27)))
		if game.shang_city.active:
			game.shang_city.draw_map(self,map_rect)
			_text(map_rect.position+Vector2(0,125),"M 商家城指南",12,UIStyle.INK,map_rect.size.x,HORIZONTAL_ALIGNMENT_CENTER)
		else:
			_draw_nearby(map_rect)
		if p.aperture.is_open(): _draw_gu_bar(p,vp)
		_draw_logs(vp)
	if not minimal and not game.meditating and game.timeline.stage>=7 and game.timeline.stage<=8 and game.timeline.alive(MountainJourney.BAI):
		var left:int=ceili(game.timeline.due(9)-game.timeline.clock)
		var where:String=game.timeline.ice_place()
		var alert_y:float=waypoint_banner().end.y+6 if game.waypoint!=Vector2.ZERO else 42.0
		_panel(Rect2(vp.x*0.5-144,alert_y,288,28))
		_text(Vector2(vp.x*0.5-144,alert_y+19),"寒潮将至  ·  %s  ·  %d 秒  ·  L"%[where,left],14,Color("a1eaff"),288,HORIZONTAL_ALIGNMENT_CENTER)
	elif not minimal and not game.meditating and wolf_alert():
		var w:WolfTide=game.timeline.tide
		var alert_y:float=waypoint_banner().end.y+6 if game.waypoint!=Vector2.ZERO else 42.0
		var line:="东南山口  ·  第 %d 批  ·  余 %d 匹  ·  L 战报"%[w.wave,w.actors.size()]
		if w.actors.is_empty(): line="山口警哨  ·  下一批还有 %d 秒  ·  L 战报"%ceili(w.next_in())
		_panel(Rect2(vp.x*0.5-144,alert_y,288,28))
		_text(Vector2(vp.x*0.5-144,alert_y+19),line,14,Color("ffc688"),288,HORIZONTAL_ALIGNMENT_CENTER)
	if game.meditating:
		var rect:=Rect2(vp.x*0.5-167,42,334,43)
		_panel(rect)
		var crossing:=p.aperture.crossing
		_text(rect.position+Vector2(10,18),("冲窍 %.1f/30秒 · 真元 %s · J 中断"%[p.aperture.crossing_seconds,p.aperture.amount_text()]) if crossing else "打坐温养 %.1f%% · 真元 %s · J 收功"%[p.xiuwei,p.aperture.amount_text()],13,UIStyle.JADE)
		_bar(rect.position+Vector2(10,28),314,p.aperture.crossing_seconds/30.0 if crossing else p.xiuwei/p.xp_next,UIStyle.GOLD)
	var hint:String=game.world.interaction_prompt(p.position)
	if game.world.on_surface() and game.timeline.tide.fort_active() and game.world.house_at(p.position).get("id")=="home":
		hint="E  进入守寨竹楼 · 到案桌查看工料"
	if game.timeline.tide.at_post(): hint="E  查阅战功榜 · 交验狼眼 / 兑换物资"
	if hint=="" and game.world.on_surface() and not game.npc.dead and not game.npc.hostile and p.position.distance_to(game.npc.position)<80: hint="E  与寨中蛊师交谈"
	if hint!="":
		var rect:=Rect2(vp.x*0.5-196,vp.y-103,392,30)
		_prompt(rect,hint,UIStyle.GOLD)
	elif game.target_hint!=null and not game.world.in_interior and game.fog.can_see(game.target_hint.position):
		var target:Enemy=game.target_hint
		var rect:=Rect2(vp.x*0.5-180,vp.y-130,360,55)
		_panel(rect)
		var title:=target.display_name
		if target.is_creature(): title=("妖兽 · " if target.is_monster else "动物 · ")+title
		_text(rect.position+Vector2(8,17),title,13,UIStyle.RED if target.is_monster else UIStyle.GOLD)
		if not target.wildlife_slot.is_empty(): _text(rect.position+Vector2(8,34),target.life_description(),12,UIStyle.INK)
		var ratio:=target.hp/target.max_hp
		_text(rect.position+Vector2(8,17),"气血 "+VitalBar.amount(target.hp,target.max_hp),13,VitalBar.tint(ratio),344,HORIZONTAL_ALIGNMENT_RIGHT)
		VitalBar.draw_meter(self,Rect2(rect.position+Vector2(8,43),Vector2(344,6)),ratio,target.flash/0.12)
	var pickup:String=game.ground_drops.hint()
	if pickup.is_empty():
		var bandit:WorldPerson=game.combat.nearby_bandit()
		if bandit!=null: pickup="G  搜取%s的遗物"%bandit.npc_name
	if not minimal and game.combat.alert_left<=0 and not game.combat.danger() and hint.is_empty() and pickup.is_empty() and game.target_hint==null and not game.meditating:
		var controls:="E 交互   ·   F 检查   ·   Q 开窍指引"
		if p.aperture.is_open(): controls="F 检查   ·   Q 空窍   ·   R 炼化   ·   J 打坐"
		var span:=ThemeDB.fallback_font.get_string_size(controls,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+28
		_panel(Rect2((vp.x-span)*0.5,vp.y-43,span,29))
		_text(Vector2(0,vp.y-24),controls,13,UIStyle.INK,vp.x,HORIZONTAL_ALIGNMENT_CENTER)
	if not pickup.is_empty():
		var width:=clampf(ThemeDB.fallback_font.get_string_size(pickup,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+36,212,vp.x-28)
		var rect:=Rect2((vp.x-width)*0.5,vp.y-166 if hint!="" or game.target_hint!=null else vp.y-104,width,32)
		_prompt(rect,pickup,UIStyle.JADE)
	if minimal:
		var info:="F1 显示界面"
		if p.aperture.is_open() and p.gu_bar.page_count()>1:
			info+="     催蛊 %d / %d     Z / X 翻页    0 常用"%[p.gu_bar.page+1,p.gu_bar.page_count()]
		var span:=ThemeDB.fallback_font.get_string_size(info,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+20
		draw_style_box(_notice,Rect2(12,vp.y-39,span,27))
		_text(Vector2(22,vp.y-20),info,13,UIStyle.DIM)
	if not game.reaction_events.is_empty():
		var top:=maxf(164,game.npc_sight_ui.get_global_rect().end.y+6) if game.npc_sight_ui.visible else 164.0
		_panel(Rect2(vp.x*0.5-150,top,300,10+game.reaction_events.size()*20))
		for i in game.reaction_events.size():
			_text(Vector2(vp.x*0.5-140,top+18+i*20),game.reaction_events[i].title,13,UIStyle.GOLD,280,HORIZONTAL_ALIGNMENT_CENTER)
	var post:=_near_post()
	if not post.is_empty(): _draw_post(post,vp)
	_draw_waypoint()
	if not minimal and p.combo_hits>0 and p.combo_left>0:
		_draw_combo(p)
	CombatHUD.draw(self,vp)

func _draw_gu_bar(p: Player, vp: Vector2) -> void:
	var bar:=p.gu_bar
	var origin:=vp-Vector2(424,62)
	var pages:=bar.page_count()
	_panel(Rect2(origin-Vector2(5,29),Vector2(420,82)))
	var title:="常用" if bar.page==0 else "备选"
	_text(origin+Vector2(9,-12),"%s   %d / %d"%[title,bar.page+1,pages],13,UIStyle.GOLD)
	var hint:="Z / X  翻页     0  常用     Q  选蛊" if pages>1 else "1 – 9  催动     Q  选蛊与改键"
	if game.streams.hero!=null:
		hint="水火对波中  ·  松键收势" if game.streams.hero.joined else game.streams.gu.name+"  ·  鼠标转向，松键停止"
	elif game.streams.slot>=0:
		hint="按住蓄势  ·  仅持续喷射" if ElementJet.only(game.streams.gu.template_id) else "松键点射  ·  继续按住喷射"
	_text(origin+Vector2(106,-12),hint,13,UIStyle.DIM,295,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in GuBar.WIDTH:
		var rect:=Rect2(origin+Vector2(i*46,0),Vector2(42,48))
		var gu:GuVirtual=game.equipped_gu(bar.page*GuBar.WIDTH+i)
		draw_style_box(_slot if gu!=null else _vacant,rect)
		var pos:=rect.position
		if gu!=null:
			var tid:=gu.template_id
			draw_texture_rect(GuArt.texture(tid),GuArt.fitted_rect(tid,Rect2(pos+Vector2(4,9),Vector2(34,34))),false)
			var spraying:bool=game.streams.hero!=null and game.streams.gu==gu
			var active:=spraying or GuBar.active(p,gu)
			var delay:=maxf(gu.cast_left,maxf(p.utility_gu.cooldowns.get(tid,0.0),p.body_gu.cooldowns.get(tid,0.0)))
			var locked:=gu.rank>p.rank
			var sk:Dictionary=GameData.GU[tid].skill
			if sk.kind=="cricket_leap": delay=maxf(delay,p.gu_effects.leap_cd)
			var art:=p.utility_gu.ready_art(game,tid)
			var consumed:bool=sk.kind=="relic" or sk.get("consumed",false)
			if locked or (delay>0 and not spraying):
				draw_rect(rect,Color("031318be"))
				_text(pos+Vector2(0,32),"%d转"%gu.rank if locked else "%.1f"%delay,15,UIStyle.RED if locked else UIStyle.GOLD,42,HORIZONTAL_ALIGNMENT_CENTER)
			if active:
				draw_style_box(_active,rect)
				draw_circle(pos+Vector2(34,8),3,UIStyle.JADE)
			elif art!="" and not locked and delay<=0:
				draw_style_box(_ready_art,rect)
				_text(pos+Vector2(25,13),"合",12,UIStyle.GOLD)
			elif consumed:
				_text(pos+Vector2(25,13),"耗",11,UIStyle.RED)
			if rect.has_point(_post_cursor):
				var note:="%s  ·  %s  ·  %d 转"%[gu.name,sk.name,gu.rank]
				if sk.has("jet"): note+="  ·  仅长按" if ElementJet.only(tid) else "  ·  点按 / 长按"
				elif tid=="red_lotus_moth": note+="  ·  仅扇射"
				if active: note+="  ·  生效中"
				if consumed: note+="  ·  用后消耗"
				if art!="": note+="  ·  "+art
				_panel(Rect2(origin-Vector2(0,62),Vector2(410,30)))
				_text(origin+Vector2(8,-41),note,14,UIStyle.INK,394,HORIZONTAL_ALIGNMENT_CENTER)
		_text(pos+Vector2(4,14),str(i+1),13,UIStyle.GOLD if gu!=null else Color("829e9b"))

# 跟随脚下位置，缩放镜头时文字大小保持不变。倒计时与出拳判定共用游戏时钟。
func _draw_combo(p: Player) -> void:
	var feet:=p.get_global_transform_with_canvas().origin
	var origin:=(feet+Vector2(-45,18)).round()
	var ready:=p.combo_hits==2
	var tint:=UIStyle.GOLD if ready else UIStyle.JADE
	_panel(Rect2(origin,Vector2(90,25)))
	for i in 2:
		var center:=origin+Vector2(10+i*10,10)
		var points:=PackedVector2Array([center+Vector2.UP*4,center+Vector2.RIGHT*4,center+Vector2.DOWN*4,center+Vector2.LEFT*4])
		draw_colored_polygon(points,tint if i<p.combo_hits else Color("536866"))
	_text(origin+Vector2(26,15),"下拳加力" if ready else "连击中",12,tint,59,HORIZONTAL_ALIGNMENT_CENTER)
	draw_rect(Rect2(origin+Vector2(6,20),Vector2(78*p.combo_left/CombatBalance.COMBO_WINDOW,2)),tint)

func _near_post() -> Dictionary:
	if minimal or not game._can_act() or game.meditating or not is_visible_in_tree(): return {}
	if game.player.position.y<SouthArt.SOUTH.START_Y*GameData.TILE: return {}
	var cursor:=Vector2.INF
	if get_viewport_rect().has_point(_post_cursor) and get_viewport().gui_get_hovered_control()==null and not is_instance_valid(game.vitals.hovered):
		cursor=get_viewport().get_canvas_transform().affine_inverse()*_post_cursor
	return SouthArt.readable_post(game,cursor)

func _post_space(foot:Vector2,size:Vector2,vp:Vector2) -> Rect2:
	var zoom:float=game.camera.zoom.x
	var face:=foot-Vector2(0,44*zoom)
	var limit:=Rect2(Vector2(12,176),vp-Vector2(24,354))
	if game.npc_sight_ui.visible:
		var extra:=maxf(0,game.npc_sight_ui.get_global_rect().end.y+6-limit.position.y)
		limit.position.y+=extra
		limit.size.y-=extra
	if not game.reaction_events.is_empty():
		var extra:int=16+game.reaction_events.size()*20
		limit.position.y+=extra
		limit.size.y-=extra
	if size.x>limit.size.x or size.y>limit.size.y: return Rect2()
	var sign:=Rect2(foot-Vector2(39,91)*zoom,Vector2(78,97)*zoom)
	var flag:=Rect2()
	if game.waypoint!=Vector2.ZERO:
		var guide:=waypoint_indicator()
		if not guide.is_empty(): flag=Rect2(guide.screen-Vector2(66,22),Vector2(132,62))
	var side:=1 if face.x>vp.x*0.5 else -1
	var gap:=size.x*0.5+39*zoom+12
	var centers:=[face+Vector2(side*gap,0),face-Vector2(side*gap,0),
		Vector2(face.x,sign.position.y-size.y*0.5-10),Vector2(face.x,sign.end.y+size.y*0.5+10)]
	# 导航箭头可能恰在牌柱旁。在同一高度向外寻找下一处空隙。
	for offset in [48,112,184]:
		for sign_x:int in [side,-side]:
			centers.append(face+Vector2(sign_x*(gap+offset),0))
	for point:Vector2 in centers:
		var rect:=Rect2((point-size*0.5).clamp(limit.position,limit.end-size).round(),size)
		var margin:=rect.grow(5)
		if margin.intersects(sign) or game.vitals.overlaps(margin): continue
		if flag.has_area() and margin.intersects(flag): continue
		return rect
	return Rect2()

func _draw_post(post:Dictionary,vp:Vector2) -> void:
	var foot:Vector2=get_viewport().get_canvas_transform()*TerrainLayers.center(post.foot)
	var rect:=_post_space(foot,Vector2(176,38+post.arms.size()*24),vp)
	if not rect.has_area(): return
	post_rect=rect
	post_foot=post.foot
	var x:int=post.junction.x
	var dye:=Color("71d7c3") if x<160 else (Color("eed7ad") if x<320 else Color("ff9670"))
	var wood:=Color("172e29f5") if x<160 else (Color("332e25f5") if x<320 else Color("36231df5"))
	draw_style_box(UIStyle.box(wood,dye.darkened(0.34),5),rect)
	var title:=SouthArt.SOUTH.zone_name(SouthArt.SOUTH.zone_at(x,post.junction.y))+" · 路牌"
	_text(rect.position+Vector2(0,21),title,14,dye,rect.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	for dx in [11,rect.size.x-11]:
		draw_circle(rect.position+Vector2(dx,16),2,dye)
	draw_line(rect.position+Vector2(11,28),rect.position+Vector2(rect.size.x-11,28),Color(dye,0.4))
	for i in post.arms.size():
		var arm:Dictionary=post.arms[i]
		var origin:=rect.position+Vector2(19,44+i*24)
		var u:Vector2=arm.axis
		var a:=u.orthogonal()
		draw_line(origin-u*7,origin+u*4,dye,2,true)
		draw_colored_polygon(PackedVector2Array([origin+u*9,origin+u-a*4,origin+u+a*4]),dye)
		_text(origin+Vector2(18,5),arm.direction,14,dye)
		_text(origin+Vector2(60,5),arm.place,15,UIStyle.INK)

func _draw_logs(vp: Vector2) -> void:
	var width:=minf(510,vp.x*0.5-228)
	var bottom:=vp.y-14
	for i in mini(2,game.logs.size()):
		var entry:Dictionary=game.logs[game.logs.size()-1-i]
		if Time.get_ticks_msec()-int(entry.get("time",0))>6500: continue
		var font:=ThemeDB.fallback_font
		var extent:=font.get_multiline_string_size(entry.text,HORIZONTAL_ALIGNMENT_LEFT,width,13,2)
		var height:=extent.y
		bottom-=height+10
		var tint:Color=entry.get("color",UIStyle.INK)
		draw_style_box(_notice,Rect2(12,bottom,minf(width,extent.x)+18,height+8))
		draw_rect(Rect2(13,bottom+4,3,height),tint)
		draw_multiline_string(font,Vector2(22,bottom+4+font.get_ascent(13)),entry.text,HORIZONTAL_ALIGNMENT_LEFT,width,13,2,tint if i==0 else UIStyle.DIM)

func _draw_nearby(rect: Rect2) -> void:
	var layer:int=game.world.layer
	var pos:=MapPlaces.origin(game)/GameData.TILE
	# 地图和迷雾纹理都是每格一像素，边界处移动取景框而不拉伸地图。
	var span:=Vector2(48,36)
	var cells:=Rect2(TerrainLayers.cells(layer))
	var start:=(pos-span*0.5).clamp(cells.position,cells.end-span)
	var pixels:=Rect2(start-cells.position,span)
	var region:=Rect2(start,span)
	var scale_factor:=rect.size/span
	draw_texture_rect_region(game.world.map_texture(layer),rect,pixels)
	if layer==0: game.world.walls.draw_gate_marks(self,game.fog,rect,region)
	draw_texture_rect_region(game.fog.overlay,rect,pixels)
	var inner:=rect.grow(-4)
	if layer==0:
		for house in World.HOUSE_DATA:
			var door:Vector2=house.pos+Vector2(0,40)
			var point:Vector2=rect.position+(door/GameData.TILE-start)*scale_factor
			if not inner.has_point(point): continue
			if house.id in ["flower_cave","spring_cave"] and not game.fog.discovered(house.pos): continue
			draw_rect(Rect2(point-Vector2.ONE*3,Vector2.ONE*6),AtlasMap.DARK)
			draw_rect(Rect2(point-Vector2.ONE*2,Vector2.ONE*4),UIStyle.GOLD)
	for portal in game.world.blocks.portals(layer):
		var point:Vector2=rect.position+(portal.pos/GameData.TILE-start)*scale_factor
		if inner.has_point(point):
			draw_circle(point,4,AtlasMap.DARK)
			draw_circle(point,3,Color("91d7f2"))
	var player:=rect.position+(pos-start)*scale_factor
	var target:=MapPlaces.next_target(game)
	var route:TravelGuide=game.world.travel_guide
	if route.update(game):
		var points:=PackedVector2Array([player])
		for j in range(route.cursor,mini(route.path.size(),route.cursor+65)):
			var at:=rect.position+(route.path[j]/GameData.TILE-start)*scale_factor
			if not inner.has_point(at): break
			points.append(at)
		if points.size()>1:
			draw_polyline(points,AtlasMap.DARK,3.8,true)
			draw_polyline(points,AtlasMap.FLAG,1.8,true)
			draw_circle(points[-1],2.7,AtlasMap.FLAG)
	elif target!=Vector2.ZERO:
		var delta:=(target/GameData.TILE-pos)*scale_factor
		var point:=player+delta
		var safe:=rect.grow(-6)
		if not safe.has_point(point):
			var direction:=delta.normalized()
			var side:=direction.orthogonal()
			var origin:=player.clamp(safe.position,safe.end)
			var limit:=1.0
			for axis in 2:
				if delta[axis]!=0:
					var edge:=safe.end[axis] if delta[axis]>0 else safe.position[axis]
					limit=minf(limit,(edge-origin[axis])/delta[axis])
			point=origin+delta*limit
			draw_colored_polygon(PackedVector2Array([point+direction*5,point-direction*4+side*4,point-direction*4-side*4]),AtlasMap.FLAG)
		else:
			draw_arc(point,4,0,TAU,16,AtlasMap.FLAG,2,true)
		draw_line(player,point,Color(AtlasMap.FLAG,0.8),1.5,true)
	draw_circle(player,5,AtlasMap.DARK)
	draw_circle(player,3.5,Color.WHITE)
	var caption:=nearby_caption(layer,Vector2i(pos.floor()),rect.size.x)
	_text(rect.position+Vector2(0,125),caption,12,UIStyle.INK,rect.size.x,HORIZONTAL_ALIGNMENT_CENTER)

# 西北角两轴都可带负号和四位数。按当前字体保留完整坐标，短坐标仍显示山志入口。
static func nearby_caption(layer:int,cell:Vector2i,width:float) -> String:
	var level:="地表" if layer==0 else "地下%d层"%layer
	var coords:="(%d,%d)"%[cell.x,cell.y]
	var font:=ThemeDB.fallback_font
	var full:="M 山志 · %s %s"%[level,coords]
	if font.get_string_size(full,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x<=width: return full
	var compact:="M %s %s"%[level,coords]
	if font.get_string_size(compact,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x<=width: return compact
	return "M "+coords

func wolf_alert() -> bool:
	var w:WolfTide=game.timeline.tide
	return game.world.on_surface() and w.running() and (not w.actors.is_empty() or w.next_in()<=10)

func waypoint_indicator() -> Dictionary:
	var guide:Dictionary=game.waypoint_guidance()
	if guide.is_empty(): return {}
	var viewport_size:=get_viewport_rect().size
	var safe:=Rect2(Vector2(40,228),viewport_size-Vector2(80,376))
	var transform:=get_viewport().get_canvas_transform()
	var target:Vector2=transform*Vector2(guide.target)
	var origin:Vector2=(transform*game.player.position).clamp(safe.position+Vector2.ONE,safe.end-Vector2.ONE)
	var delta:=target-origin
	var factor:=1.0
	if delta.x>0: factor=minf(factor,(safe.end.x-origin.x)/delta.x)
	elif delta.x<0: factor=minf(factor,(safe.position.x-origin.x)/delta.x)
	if delta.y>0: factor=minf(factor,(safe.end.y-origin.y)/delta.y)
	elif delta.y<0: factor=minf(factor,(safe.position.y-origin.y)/delta.y)
	guide["screen"]=origin+delta*factor
	guide["offscreen"]=not safe.has_point(target)
	return guide

func waypoint_banner() -> Rect2:
	return Rect2(get_viewport_rect().size.x*0.5-205,94 if game.meditating else 10,410,56)

func _covers_readable_post(point:Vector2) -> bool:
	if post_foot==SouthArt.NO_FOOT: return false
	var transform:=get_viewport().get_canvas_transform()
	var sign:=transform*Rect2(TerrainLayers.center(post_foot)-Vector2(39,91),Vector2(78,97))
	var label:=Vector2(point.x-62,point.y+34).clamp(Vector2(8,160),get_viewport_rect().size-Vector2(132,106))
	return sign.intersects(Rect2(point-Vector2(20,20),Vector2(40,40))) or sign.intersects(Rect2(label-Vector2(0,14),Vector2(124,18)))

func _draw_trail() -> void:
	var route:TravelGuide=game.world.travel_guide
	var transform:=get_viewport().get_canvas_transform()
	var safe:=Rect2(Vector2(16,158),get_viewport_rect().size-Vector2(32,246))
	var start:Vector2=transform*game.player.position
	for j in range(route.cursor+1,mini(route.path.size(),route.cursor+25)):
		var at:Vector2=transform*route.path[j]
		if not safe.has_point(at): break
		if at.distance_squared_to(start)<25*25: continue
		if _covers_readable_post(at): continue
		var next:=mini(j+1,route.path.size()-1)
		var u:Vector2=(transform*route.path[next]-at).normalized()
		if j%4==0 and j<route.path.size()-1:
			var side:=u.orthogonal()
			var chevron:=PackedVector2Array([at-u*3-side*4,at+u*3,at-u*3+side*4])
			draw_polyline(chevron,AtlasMap.DARK,4.4,true)
			draw_polyline(chevron,AtlasMap.FLAG,2.0,true)
		else:
			draw_circle(at,3.3,AtlasMap.DARK)
			draw_circle(at,2,AtlasMap.FLAG)

func _draw_waypoint() -> void:
	var guide:=waypoint_indicator()
	if guide.is_empty(): return
	var vp:=get_viewport_rect().size
	var banner:=waypoint_banner()
	_panel(banner)
	_text(banner.position+Vector2(12,21),"⚑ "+game.waypoint_name,15,UIStyle.GOLD,386,HORIZONTAL_ALIGNMENT_CENTER)
	var detail:="已到达附近 · M 查看 / 取消"
	if guide.indoor_label!="": detail=guide.indoor_label+(" · E 交互" if guide.arrived else " · %s · %.0f 步"%[guide.direction,guide.steps])
	elif guide.indoors: detail="先到出口 · %s · %.0f 步 · E 离开"%[guide.direction,guide.steps]
	elif guide.transition!="": detail="先到%s · %.0f 步 · E"%[guide.transition,guide.steps]
	elif not guide.route.is_empty():
		var way:Dictionary=guide.route
		var via:String=" · 途经 "+way.via if way.via!="" and way.via!=game.waypoint_name else ""
		detail="%s · 沿路 %.0f 步%s · M 切换"%[way.direction,way.steps,via]
	elif not guide.arrived: detail="%s · 直线 %.0f 步 · M 查看 / 取消"%[guide.direction,guide.steps]
	_text(banner.position+Vector2(12,43),detail,12,UIStyle.INK,386,HORIZONTAL_ALIGNMENT_CENTER)
	# 案桌和洞窟的交互点就在角色脸旁，到达后只保留上方按键提示。
	if guide.arrived and guide.indoor_label!="": return
	# 屋内已能看到出口时，让开地板上的「出口 · E」。
	if guide.indoors and guide.indoor_label=="" and not guide.offscreen: return
	if not guide.route.is_empty():
		_draw_trail()
		if guide.offscreen: return
	var point:Vector2=guide.screen
	# 读牌时优先露出木牌箭头，方向仍在顶部和随行图上。保留画面内的实际目标。
	if guide.offscreen and _covers_readable_post(point): return
	var tint:=UIStyle.JADE if guide.arrived else UIStyle.GOLD
	if not guide.offscreen and not guide.indoors and guide.transition=="":
		# 防线在地面已有警戒圈，人物则用脚下两侧的金色短线，避免旗标遮脸。
		if game.waypoint_name==WolfTide.FRONT and game.wolf_signs.visible: return
		if game.waypoint_name.ends_with(" · 行踪") or game.waypoint_name.ends_with(" · 遗体"):
			for side in [-1,1]:
				var start:=point+Vector2(side*16,4)
				draw_line(start,start+Vector2(side*12,0),Color("102325"),5,true)
				draw_line(start,start+Vector2(side*12,0),tint,2,true)
			return
	draw_circle(point,19,Color(0.03,0.09,0.08,0.9))
	if guide.offscreen:
		var direction:Vector2=Vector2(guide.delta).normalized()
		var side:=Vector2(-direction.y,direction.x)
		draw_colored_polygon(PackedVector2Array([point+direction*13,point-direction*8+side*8,point-direction*3,point-direction*8-side*8]),tint)
	else:
		draw_arc(point,12,0,TAU,28,tint,2,true)
		draw_line(point+Vector2(0,7),point-Vector2(0,16),tint,2,true)
		draw_colored_polygon(PackedVector2Array([point+Vector2(0,-16),point+Vector2(12,-11),point+Vector2(0,-6)]),tint)
	if guide.offscreen:
		var label_pos:Vector2=Vector2(point.x-62,point.y+34).clamp(Vector2(8,160),vp-Vector2(132,106))
		_text(label_pos,"出口" if guide.indoors and guide.indoor_label=="" else "%.0f 步"%guide.steps,12,tint,124,HORIZONTAL_ALIGNMENT_CENTER)
