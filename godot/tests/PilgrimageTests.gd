extends RefCounted

const Guide = preload("res://scripts/ui/PilgrimageUI.gd")
const Records = preload("res://scripts/data/PilgrimageRecords.gd")

var game:Node
var test:=CanonTests.new()
var ui:Control
var inv:Inventory

func shot(label:String) -> void:
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var viewport:Viewport=game.get_viewport()
	test.expect(viewport.get_texture().get_image().save_png("res://shot_pilgrimage_"+label+".png")==OK,"capture "+label)

func _possessions() -> Dictionary:
	var p:Player=game.player
	var amounts:Dictionary={}
	for id in inv.items: amounts[id]=inv.get_item_count(id)
	return {"rank":p.rank,"vital":p.vital_gu_id,"items":amounts,
		"captured":p.captured.duplicate(true),"owned":p.owned.duplicate(),
		"instances":game.get_node("/root/Gus").owned_gus.size(),"stones":p.crystals,
		"aperture":p.aperture.save_data(),"slots":p.skill_slots.duplicate(),"discovered":p.discovered.duplicate()}

func _clock_checks() -> void:
	var simulated:=MountainJourney.new()
	for owner in ["yuan","player"]:
		simulated.wine=owner
		for stage in 10:
			simulated.stage=stage
			simulated.clock=simulated.due(stage)
			test.expect(Guide.bookmark(simulated)==[0,1,1,1,1,1,1,1,2,3][stage],"bookmark follows active mountain stage "+str(stage))
		for index in range(4,Records.ENTRIES.size()):
			simulated.clock=simulated.due(9)+(index-3)*45-0.01
			test.expect(Guide.bookmark(simulated)==index-1,"before boundary "+str(index))
			simulated.clock+=0.02
			test.expect(Guide.bookmark(simulated)==index,"at boundary "+str(index))
		simulated.clock+=3600
		test.expect(Guide.bookmark(simulated)==34,"last entry remains the last one")

func _button(button:Button, label:String) -> bool:
	var ok:=is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled
	test.expect(ok,label+" is available")
	if ok: await test.click(button)
	return ok

func _reading_checks() -> void:
	var history:Dictionary=game.timeline.save_data().duplicate(true)
	var original:=_possessions()
	var now:int=Guide.bookmark(game.timeline)
	test.expect(ui.page_index==now,"opening the record shows the current bookmark")
	var buttons:=[ui.next_button,ui.prev_button,ui.next_button,ui.now_button]
	for i in buttons.size():
		var title:String=["next","previous","next again","return to current"][i]
		if not await _button(buttons[i],title): return
		test.expect(ui.page_index==now+(1 if i%2==0 else 0),"read "+title)
		test.expect(history==game.timeline.save_data() and original==_possessions(),"browsing changes neither time nor possessions "+title)

func _click_point(control:Control,point:Vector2) -> void:
	var at:=control.get_global_transform_with_canvas()*point
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=at
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=pressed
		game.get_viewport().push_input(event,true)
	await game.get_tree().process_frame

func run(main:Node) -> void:
	game=main
	test.game=main
	game.set_process(false)
	await test.start_character(false)
	inv=game.get_node("/root/Inv")
	_clock_checks()
	var original:=_possessions()
	var location:Vector2=game.player.position
	# 首次自然揭雾独立于暂停页的开关时刻，先记录同一视野下的基线。
	game.fog.reveal(location,game.fog.radius_world())
	var fog:Array=game.fog.explored_on(0).keys()
	var visits:Dictionary=game.visited_sites.duplicate()
	test.expect(original.rank==0 and original.vital=="" and not game._snapshot().has("pilgrimage"),"mortal has no separate travel state")
	await test.key(KEY_P)
	ui=game.journal.pages.pilgrimage
	test.expect(ui.is_visible_in_tree() and game.paused,"P opens optional geography")
	await shot("map")
	await _reading_checks()
	test.expect(ui.atlas.STOPS.size()==13 and Records.ENTRIES.size()==35,"geographical index")
	for stop in ui.atlas.STOPS:
		var point:Vector2=ui.atlas.marker_position(stop[0])
		test.expect(ui.atlas.site_at(point)==stop[0],"readable map target "+stop[0])
		await _click_point(ui.atlas,point)
		test.expect(Records.ENTRIES[ui.page_index].site==stop[0],"marker only selects reading "+stop[0])
		test.expect(original==_possessions() and location==game.player.position and visits==game.visited_sites,"reading cannot grant items or move player "+stop[0])
	await test.key(KEY_P)
	test.expect(not game.journal.visible and not game.paused,"P resumes the same world")
	test.expect(game.fog.explored_on(0).keys()==fog,"reading cannot reveal distant places")
	game.player.aperture.load_data({"rank":5,"stage":3,"capacity":80,"essence":60})
	var peak:=_possessions()
	await test.key(KEY_P)
	for i in 40: ui._step(1)
	test.expect(ui.page_index==34 and ui.next_button.disabled and peak==_possessions(),"last page leaves rank-five peak and possessions unchanged")
	await test.key(KEY_ESCAPE)
	print("PILGRIMAGETEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	game.get_tree().quit(0 if test.failures.is_empty() else 1)
