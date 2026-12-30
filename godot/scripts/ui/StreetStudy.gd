class_name StreetStudy
extends Control

## 人物查看中的「近看」。预览只保留当前外貌、动作和手持物，绝不加入人口或战斗系统。
## 现实时间驱动预览的手势。街坊本人的钟、步幅、工时、好感和记忆都继续暂停。
class Figure extends WorldPerson:
	var job_pose:=false
	var walking:=false
	var package:=""
	var carried:=""
	var row:=0
	var poses:Dictionary={}

	func _process(_delta:float) -> void:
		pass

	func copy_from(person:Npc) -> void:
		poses.clear()
		game=person.game
		resident_id=person.resident_id
		appearance_id=person.get_appearance()
		settlement_id=person.settlement_id
		neighbor=StreetFolk.profile(resident_id)
		job_pose=person is WorldPerson and StreetGesture.active(person)
		walking=person is WorldPerson and person.animation.moving and person.animation.action=="idle"
		row=person.animation.facing_row() if walking else 0
		package=""
		carried=""
		route_index=0
		animation.restore_dead(false)
		animation.clock=person.animation.clock
		animation.walk_distance=person.animation.walk_distance
		animation.direction=[PI/2,PI,-PI/2,0][row]
		animation.moving=walking
		if person is WorldPerson:
			speed=person.speed
			activity=person.activity
			role=person.role
			route_index=person.route_index
			if not job_pose:
				package=StreetGesture.pack(person)
				carried=game.population.streets.keepsakes.carried(person)
		else:
			role=""
			activity=""
		texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		queue_redraw()

	func step(seconds:float) -> void:
		animation.clock+=seconds
		if walking: animation.walk_distance+=speed*seconds
		queue_redraw()

	func pose_texture(recipe:Dictionary,frame:int) -> Texture2D:
		if not poses.has(frame): poses[frame]=LayeredActor.study_pose(recipe,row,frame)
		return poses[frame]

	func _draw() -> void:
		if game==null or neighbor.is_empty(): return
		var recipe:=CharacterLibrary.parts(appearance_id)
		if recipe.is_empty(): return
		var frame:=animation.frame(false)
		var texture:=pose_texture(recipe,frame)
		var region:=Rect2(Vector2.ZERO,texture.get_size())
		var rect:=Rect2(-32,-52,64,64)
		var phase:=StreetGesture.phase(self) if job_pose else animation.clock*1.68
		var offset:=Vector2(0,-0.9*absf(sin(animation.walk_distance*PI/32.0)) if walking else 0.0)
		var shape:=StreetGesture.build(self)
		shape.y*=0.978 if job_pose else 1.0+0.009*sin(phase)
		var tilt:=sin(phase)*(0.036 if job_pose else 0.009)
		draw_set_transform(offset,tilt,shape)
		if job_pose:
			var alternate:=pose_texture(recipe,1) if recipe.costume==2 else null
			StreetGesture.torso(self,texture,rect,region,alternate)
			StreetGesture.draw(self,alternate if recipe.costume==2 else texture)
		else:
			if package!="": StreetGesture.draw_pack(self,package,row,frame,false)
			draw_texture_rect_region(texture,rect,region)
			if package!="": StreetGesture.draw_pack(self,package,row,frame,true)
			if carried!="": StreetGesture.draw_keepsake(self,carried,row,frame,package!="")
		draw_set_transform(Vector2.ZERO)

var figure:=Figure.new()
var painting:=PaintedPortrait.new()
var stage:=Control.new()
var place:=UIStyle.label("",15,UIStyle.JADE)
var subject:=UIStyle.title("",36)
var role:=UIStyle.label("",17)
var words:=UIStyle.label("",17,Color("f2e4c7"))
var work:=UIStyle.label("",16,UIStyle.GOLD)
var detail:=UIStyle.label("",14,UIStyle.DIM)
var possession:=UIStyle.label("",14,UIStyle.JADE)
var magnify:=UIStyle.quiet_button("拉近",_toggle)
var enlarged:=false
var region:="south"
var slot:=0
var elapsed:=0.0

static func available(person:Npc) -> bool:
	return is_instance_valid(person) and not person.dead and person.hp>=person.max_hp and not LimbArt.missing(person.limbs) and not StreetFolk.profile(person.resident_id).is_empty() and not CharacterLibrary.parts(person.get_appearance()).is_empty() and not person.hostile and not person.impact.active and person.animation.action=="idle"

func _ready() -> void:
	size_flags_vertical=SIZE_EXPAND_FILL
	custom_minimum_size.y=210
	mouse_filter=MOUSE_FILTER_IGNORE
	painting.highlight=true
	add_child(painting)
	stage.clip_contents=true
	stage.mouse_filter=MOUSE_FILTER_IGNORE
	stage.draw.connect(_scenery)
	add_child(stage)
	stage.add_child(figure)
	for label:Label in [place,subject,role,words,work,detail,possession]:
		add_child(label)
		label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		label.clip_text=true
	words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	words.max_lines_visible=3
	words.add_theme_constant_override("line_spacing",4)
	for label:Label in [words,work,detail,possession]: label.mouse_filter=MOUSE_FILTER_PASS
	add_child(magnify)
	resized.connect(_layout)
	hide()

func present(person:Npc) -> void:
	var info:=StreetFolk.profile(person.resident_id)
	if figure.resident_id!=person.resident_id: enlarged=false
	region=TravelSettlements.near_service(info.town,"tea").region
	slot=info.slot
	painting.texture=PortraitArt.framed(person)
	figure.copy_from(person)
	place.text=WorldLore.REGIONS[region].name+"     /     "+StreetFolk.district(info.town)
	subject.text=info.name
	role.text="%s    ·    %s    ·    %s"%[info.job,info.nature,StreetLife.mood(person)]
	words.text="「"+_quote(person,info)+"」"
	words.tooltip_text=words.text
	possession.text=""
	if person is WorldPerson:
		var here:=String(person.route_names[person.route_index]) if person.route_index>=0 and person.route_index<person.route_names.size() else ""
		work.text=person.activity
		if here!="" and not work.text.contains(here): work.text+="   ·   "+here
		var friend:WorldPerson=person.game.population.streets.friend_of(person)
		var relation:String="" if friend==null else info.bond+"  "+friend.npc_name
		if friend!=null and StreetLife.knows_loss(person,friend): relation+="（已故）"
		detail.text=relation
		if figure.carried!="": possession.text="随身带着"+figure.carried
		elif figure.package!="": possession.text="背着新编的药篓"
	else:
		var house:=SettlementData.building(person.resident_id)
		work.text=house.name.get_slice(" · ",1)
		detail.text=house.hint
	work.tooltip_text=work.text
	detail.tooltip_text=detail.text
	possession.visible=not possession.text.is_empty()
	show()
	_layout()

# 只引用正在耳边说的话，或双方已经参与的事。不能通过查看面板预读下一次谈话。
func _quote(person:Npc,info:Dictionary) -> String:
	var host:Node=person.game
	if person.speech_left>0 and host.bubbles.speaker==person and not person.speech.is_empty() and host.player.position.distance_to(person.position)<=200 and host.world.conversation_clear(host.player.position,person.position):
		return person.speech
	if not person is WorldPerson: return info.line
	var recent:=StreetLife.last_memory(person,["theft","care","post","gift","repaid","gratitude","loss","found","witness"])
	if not recent.is_empty() and (recent.actor=="player" or recent.kind in ["post","gratitude"]) and NpcSocial.now(person)-float(recent.time)<MountainJourney.DAY*2:
		match recent.kind:
			"care": return "上回你给我裹伤，绷带的结还打在外侧，没硌着。"
			"theft": return "说话归说话。我的包袱就放在我脚边。"
			"gift": return "上次你带来的东西，正合用。"
			"post": return "上次那封信，我看了好几遍。"
			"repaid": return "刚裹好的伤口别沾水。"
			"gratitude": return "上回你肯停下来替人裹伤，我记着呢。"
	return info.line

func clear() -> void:
	hide()
	figure.game=null
	figure.resident_id=""
	figure.poses.clear()
	figure.queue_redraw()
	painting.texture=null
	enlarged=false
	elapsed=0.0

func _process(delta:float) -> void:
	if not is_visible_in_tree() or figure.game==null: return
	elapsed+=delta
	if elapsed<1./30.: return
	figure.step(minf(elapsed,0.08))
	elapsed=0.0

func _toggle() -> void:
	enlarged=not enlarged
	_layout()

func _box(node:Control,x:float,y:float,w:float,h:float) -> void:
	node.position=Vector2(roundf(x),roundf(y))
	node.size=Vector2(roundf(w),roundf(h))

func _layout() -> void:
	if size.y<100 or size.x<460: return
	var h:=size.y
	var compact:=h<285
	var face:=minf(h*0.80,size.x*0.31)
	var width:=minf(h*0.91,size.x*0.32)
	var x:=face+width+32.
	var space:=size.x-x-6
	_box(painting,0,0,face,h)
	_box(stage,face+10,0,width,h)
	var lamp:=figure.carried.ends_with("灯")
	var ratio:=minf(width/((46. if enlarged else 53.) if lamp else (35.8 if enlarged else 48.)),h/(39.0 if enlarged else 66.0))
	figure.scale=Vector2.ONE*ratio
	var center:=width*0.5
	if lamp: center+=(4.6 if figure.row in [0,1] else -4.6)*ratio
	figure.position=Vector2(center,(h*0.54+21.5*ratio) if enlarged else (h*0.5+20.0*ratio))
	magnify.text="看全身" if enlarged else "拉近"
	_box(magnify,size.x-87,4,84,32)
	subject.add_theme_font_size_override("font_size",31 if compact else 38)
	role.add_theme_font_size_override("font_size",16 if compact else 17)
	words.add_theme_font_size_override("font_size",16 if compact else 18)
	words.add_theme_constant_override("line_spacing",2 if compact else 4)
	var name_y:=35. if compact else 46.
	var role_y:=name_y+(38 if compact else 46)
	var words_y:=role_y+(30 if compact else 37)
	var work_y:=h-(73. if possession.visible else 57.)
	_box(place,x,7,space-93,23)
	_box(subject,x,name_y,space,role_y-name_y)
	_box(role,x,role_y,space,25)
	_box(words,x,words_y,space,work_y-words_y-12)
	_box(work,x,work_y,space,25)
	_box(detail,x,work_y+26,space,22)
	_box(possession,x,work_y+48,space,23)
	stage.queue_redraw()
	queue_redraw()

func _scenery() -> void:
	if stage.size.x<4 or stage.size.y<4: return
	var box:=Rect2(Vector2.ZERO,stage.size)
	var top:=Color("10262270")
	var shade:=Color("0a1919d8")
	stage.draw_texture_rect_region(RegionBanner.SCROLL,box,PortraitArt.scenery(region,slot,stage.size.aspect()),Color("b6c1ae"))
	stage.draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(box.end.x,0),box.end,Vector2(0,box.end.y)]),PackedColorArray([top,top,shade,shade]))
	if not enlarged:
		stage.draw_set_transform(figure.position+Vector2(0,figure.scale.y*8.8),0,Vector2(1,0.19))
		stage.draw_circle(Vector2.ZERO,12.8*figure.scale.x,Color("081917a8"),true,-1,true)
		stage.draw_set_transform(Vector2.ZERO)
	PaintedPortrait.border(stage,stage.size,false,false)

func _draw() -> void:
	var x:=place.position.x
	var y:=work.position.y-10
	draw_line(Vector2(x,y),Vector2(size.x-6,y),Color("57776c"),1)
	draw_circle(Vector2(x+2,y),2.4,Color("cba265"),true,-1,true)
