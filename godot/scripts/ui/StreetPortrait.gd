class_name StreetPortrait
extends VBoxContainer

## 交谈时在右侧保留话题列表。人物页把关系、当地手艺和经过放回本人名下。
var picture:=PaintedPortrait.new()
var place:=UIStyle.label("",14,UIStyle.DIM)
var vocation:=UIStyle.title("",26)
var bond:=UIStyle.label("",16,UIStyle.JADE)
var memory:=UIStyle.label("",15)
var fallback:=Control.new()
var actor:Npc
var area:="south"
var last_look:=""
var bust:Texture2D

func _init() -> void:
	custom_minimum_size.x=254
	mouse_filter=MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation",9)
	picture.highlight=true
	picture.custom_minimum_size.y=248
	picture.size_flags_vertical=SIZE_EXPAND_FILL
	add_child(picture)
	fallback.custom_minimum_size.y=248
	fallback.size_flags_vertical=SIZE_EXPAND_FILL
	fallback.mouse_filter=MOUSE_FILTER_IGNORE
	fallback.clip_contents=true
	fallback.texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	fallback.draw.connect(_actor)
	add_child(fallback)
	add_child(place)
	add_child(vocation)
	add_child(bond)
	add_child(HSeparator.new())
	memory.custom_minimum_size=Vector2(240,74)
	memory.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	memory.max_lines_visible=4
	memory.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(memory)
	hide()

func _actor() -> void:
	if not is_instance_valid(actor): return
	var r:=Rect2(Vector2.ZERO,fallback.size)
	var strip:=PortraitArt.scenery(area,StreetFolk.profile(actor.resident_id).slot,r.size.aspect())
	fallback.draw_texture_rect_region(RegionBanner.SCROLL,r,strip,Color("e2e0cd"))
	var fade:=Color("081d21ee")
	var top:=Color("10212222")
	fallback.draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(r.end.x,0),r.end,Vector2(0,r.end.y)]),PackedColorArray([top,top,fade,fade]))
	if bust!=null and not LimbArt.missing(actor.limbs):
		var h:=minf(bust.get_height(),bust.get_width()/r.size.aspect())
		var w:=h*r.size.aspect()
		var region:=Rect2((bust.get_width()-w)*0.5,0,w,h)
		fallback.draw_texture_rect_region(bust,Rect2(Vector2(-3,4),r.size),region,Color("10201b5a"))
		fallback.draw_texture_rect_region(bust,r,region)
		fallback.draw_polygon(PackedVector2Array([Vector2(0,r.end.y*0.74),Vector2(r.end.x,r.end.y*0.74),r.end,Vector2(0,r.end.y)]),PackedColorArray([Color.TRANSPARENT,Color.TRANSPARENT,fade,fade]))
		PaintedPortrait.border(fallback,r.size,true,false)
		return
	var side:=minf(r.size.x,r.size.y)*0.92
	var box:=Rect2(r.get_center()-Vector2.ONE*side*0.5+Vector2(0,10),Vector2.ONE*side)
	var look:=actor.get_appearance()
	var tex:=NpcAppearance.texture(look)
	var src:=NpcAppearance.region(look,0)
	fallback.draw_set_transform(box.get_center()+Vector2(0,side*0.42),0,Vector2(1,0.18))
	fallback.draw_circle(Vector2.ZERO,side*0.21,Color("07151599"))
	fallback.draw_set_transform(Vector2.ZERO)
	if LimbArt.missing(actor.limbs):
		LimbArt.draw(fallback,tex,box,src,Color.WHITE,actor.limbs,LimbArt.layout(look,0,0))
	else: fallback.draw_texture_rect_region(tex,box,src)
	fallback.draw_rect(r.grow(-1),UIStyle.GOLD,false,1)

func present(p:Npc) -> void:
	var info:=StreetFolk.profile(p.resident_id)
	visible=not info.is_empty()
	if not visible: return
	actor=p
	area=TravelSettlements.near_service(info.town,"tea").region
	picture.texture=PortraitArt.neighbour(p)
	picture.visible=picture.texture!=null
	fallback.visible=not picture.visible
	var key:=p.resident_id+"/"+p.get_appearance()
	if fallback.visible and last_look!=key:
		last_look=key
		bust=PortraitArt.close_up(p)
	fallback.queue_redraw()
	place.text=WorldLore.REGIONS[area].name+"   /   "+StreetFolk.district(info.town)
	vocation.text=info.job+"  ·  "+info.nature
	bond.text=StreetLife.mood(p)
	if p is WorldPerson:
		var friend:WorldPerson=p.game.population.streets.friend_of(p)
		if friend!=null: bond.text+="     "+info.bond+"  "+friend.npc_name+("（已故）" if StreetLife.knows_loss(p,friend) else "")
	else: bond.text+="     "+SettlementData.building(p.resident_id).name.get_slice(" · ",1)
	var note:=StreetLife.last_memory(p,["promise","made","given","received","revisit","work","learn","order","woven","basket","handoff","beast","rescue","loss","found","post","share","witness","gratitude","gift","care","visit","theft","assault","answer","heard","repaid"])
	if info.resident:
		var last:=StreetLife.last_memory(p,StreetServices.DEALINGS+["care","gift","theft"],"player")
		memory.text=last.text if not last.is_empty() else SettlementData.building(p.resident_id).hint
	elif p is WorldPerson and note.get("kind","") in ["given","received","revisit","visit"]:
		# 说话区保留完整原句，人物栏只摘要眼下的活动与物件去向。
		var gifts:Keepsakes=p.game.population.streets.keepsakes
		var design:=gifts.design_for(p)
		memory.text=p.activity+"  ·  "+p.route_names[p.route_index]
		var friend_name:String=StreetFolk.profile(info.friend).name
		if not design.is_empty() and gifts.plans[Keepsakes.maker(p)].day>=0:
			memory.text+="\n"+("送给%s的%s" if Keepsakes.is_maker(p) else "%s送来的%s")%[friend_name,design[1]]
		else: memory.text+="\n最近和"+friend_name+"在茶馆碰过面。"
	elif not note.is_empty(): memory.text=note.text
	elif p is WorldPerson: memory.text=p.activity+"\n"+p.route_names[p.route_index]
	else: memory.text=SettlementData.building(p.resident_id).hint
	memory.tooltip_text=memory.text
