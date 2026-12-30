extends RefCounted

var test:=CanonTests.new()
var game:Node
var w:World
var player:Player

func _shot(label:String) -> void:
	game._snap_camera()
	game.fog.reveal(player.position,game.fog.radius_world())
	for i in 4: await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var frame:Image=game.get_viewport().get_texture().get_image()
	test.expect(frame.save_png("res://shot_depth_"+label+".png")==OK,"capture "+label)

func _light(pos:Vector2,dir:Vector2) -> float:
	var cone:=LightVisibility.new(pos,185)
	cone.collect(game)
	return cone.reach_along(dir)

func _set_time(hour:float) -> void:
	game.timeline.dawn=hour*60/MountainJourney.MINUTES_PER_SECOND
	game.timeline.sync_clock()
	game.weather.sync(game)
	game.weather.preview(game,"clear")
	game._update_night(0)

func _maps() -> void:
	game.open_journal("map")
	var ui:MiniMapUI=game.minimap_ui
	var map:=ui.world_atlas
	var origin:=player.position
	var explored:int=game.fog.explored.size()
	await test.click(ui.nav_buttons.world)
	await _shot("atlas")
	test.expect(map.painted and map.regions.size()==5,"five domain scroll opens with five working titles")
	for region:String in ["central","south","north","west","east"]:
		await test.pointer(ui.territories[region].get_global_rect().get_center(),MOUSE_BUTTON_LEFT)
		await _shot("atlas_"+region)
		test.expect(map.painted and map.territory==region and map.selected==region and map.regions.has(region),"open scroll "+region)
		test.expect(map.hit_points.size()>4 and not map.hit_labels.is_empty(),"projected points and labels "+region)
		test.expect(map.hit_points.all(func(pin): return FiveRegions.region_at(pin.site.pos)==region and map.matches.has(pin.site.id)),"all point records in "+region)
		test.expect(game.get_viewport_rect().encloses(ui.book_panel.get_global_rect()) and ui.book_panel.position.x>=ui.map_panel.get_rect().end.x,"paper directory fits "+region)
		var anchor:=map.panel.get_center()+Vector2(42,21)
		var cell:=map._cell(anchor)
		await test.pointer(map.global_position+anchor,MOUSE_BUTTON_WHEEL_UP)
		test.expect(map.zoom>1.0 and map._cell(anchor).distance_to(cell)<0.1,"scroll zoom anchors cursor "+region)
		await test.pointer(map.global_position+anchor,MOUSE_BUTTON_RIGHT)
		test.expect(map.zoom==1 and map.territory==region,"right-click resets this scroll "+region)
	await test.pointer(ui.territories.south.get_global_rect().get_center(),MOUSE_BUTTON_LEFT)
	var directory:=ui.world_directory
	directory.search.text="商量山"
	directory.search.text_changed.emit(directory.search.text)
	await _shot("search")
	test.expect(map.painted and map.matches.has("shangliang"),"scroll search finds the actual merchant city")
	for pin in map.hit_points:
		if pin.site.id!="shangliang": continue
		await test.pointer(map.global_position+pin.at,MOUSE_BUTTON_LEFT)
		break
	await _shot("select")
	test.expect(map.chosen.get("id","")=="shangliang" and ui.site_street.is_visible_in_tree(),"painted market previews the real site and streets")
	test.expect(map.hit_labels.any(func(item): return item.site.id=="shangliang" and item.title=="商量山" and item.rect.size.y>=27 and map.panel.encloses(item.rect)),"selected site is legible inside the painted scroll")
	await test.pointer(ui.art_button.get_global_rect().get_center(),MOUSE_BUTTON_LEFT)
	test.expect(not map.painted and map.chosen.get("id","")=="shangliang","precise field retains selected landmark")
	test.expect(origin==player.position and explored==game.fog.explored.size(),"scroll browsing does not move or reveal")
	game.journal.close()

func _poses(canvas:Node2D) -> void:
	var rig:=HeroStride.new()
	canvas.draw_rect(Rect2(0,0,1440,736),Color("566b65"))
	for row in 4:
		var baseline:=row*184+166
		canvas.draw_line(Vector2(0,baseline),Vector2(1440,baseline),Color("c4d5aaa1"))
		for j in 10:
			rig.prepare(6.4*j,row,0.90,1.)
			rig.draw(canvas,Transform2D(0,Vector2.ONE*2.44,0,Vector2(72+144*j,baseline-8*2.44)))

func _wardrobe_poses(canvas:Node2D) -> void:
	canvas.draw_rect(Rect2(0,0,1536,1560),Color("49605d"))
	var rig:=CostumeStride.new()
	for i in range(1,PortraitArt.KEYS.size()):
		var label:String=PortraitArt.KEYS[i]
		var parts:=CharacterLibrary.parts(PortraitArt.HERO[label][2])
		var y:=i*140-12
		canvas.draw_line(Vector2(0,y),Vector2(1536,y),Color("ddcea2aa"))
		for j in 14:
			var row:=3 if j<7 else (1 if j<8 else (0 if j<11 else 2))
			var frame:=ResidentFrames.frame_texture(parts,3,1) if row in [1,3] else ResidentFrames.frame_texture(parts,row,0)
			rig.dress(parts.costume,frame)
			rig.prepare(64.*(j/7. if j<8 else (j-8)/6.),row,0.84,1.)
			rig.draw(canvas,Transform2D(0,Vector2.ONE*2.18,0,Vector2(54+j*110,y-8*2.18)))

func _wardrobes() -> void:
	for i in range(1,PortraitArt.KEYS.size()):
		var label:String=PortraitArt.KEYS[i]
		var parts:=CharacterLibrary.parts(PortraitArt.HERO[label][2])
		test.expect(CostumeStride.supports(parts.costume),"wearable movement for "+label)
		var rig:=CostumeStride.new()
		rig.dress(parts.costume,ResidentFrames.frame_texture(parts,3,1))
		for part in rig._panels:
			var edge:PackedVector2Array=rig._panels[part][0]
			test.expect(not Geometry2D.triangulate_polygon(edge).is_empty(),label+" intact panel "+part)
		for row in 4:
			rig.prepare(0.,row,0.84,1.)
			var start:=rig._bones.duplicate()
			rig.prepare(10.,row,0.84,1.)
			test.expect(start.size()>3 and start!=rig._bones and rig._bones.all(func(bone):return bone.is_finite() and absf(bone.determinant())>0.28),"independent joints "+label+str(row))
			rig.prepare(64.,row,0.84,1.)
			test.expect(start==rig._bones,"seamless stride "+label+str(row))
	var target:=SubViewport.new()
	target.size=Vector2i(1536,1560)
	target.disable_3d=true
	target.render_target_update_mode=SubViewport.UPDATE_ONCE
	var painter:=Node2D.new()
	painter.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	painter.draw.connect(_wardrobe_poses.bind(painter))
	target.add_child(painter)
	game.add_child(target)
	await RenderingServer.frame_post_draw
	test.expect(target.get_texture().get_image().save_png("res://shot_depth_wardrobes.png")==OK,"layered character movement")
	target.queue_free()
	await _walk_in_costume()

func _walk_in_costume() -> void:
	# 经过正式的位移、玩家更新和 CanvasItem 绘制。换装时不能复用上一套衣装的贴图。
	var start:=Vector2(3344,4048)
	var before:=player.likeness
	var facing:=player.dir
	var active:=player.is_processing()
	var quality:bool=game.low_quality
	game.low_quality=false
	player.set_process(false)
	game.change_layer(0,start,false)
	game.set_camera_zoom(1.75)
	_set_time(8.38)
	game.logs.clear()
	var audio:MotionAudio=game.motion_audio
	var contacts:=audio._contact
	var outfits:=PortraitArt.KEYS.slice(1)
	outfits.append(PortraitArt.DEFAULT)
	for label:String in outfits:
		player.likeness=label
		player.position=start
		player._last_position=start
		player.dir=0.
		player.animation.restore_dead(false)
		for step in 12:
			w.move_body(player,2.4,0,player.radius)
			player._process(1./60.)
		await game.get_tree().process_frame
		await RenderingServer.frame_post_draw
		var body:=player.animation._stride
		test.expect(player.walking and is_equal_approx(player.animation._stride_distance,player.position.x-start.x) and player.position.x>start.x+28,"stride follows the real path "+label)
		if label==PortraitArt.DEFAULT:
			test.expect(body!=null and not body is CostumeStride,"restore the bamboo skeleton after changing attire")
		else:
			var parts:=CharacterLibrary.parts(player.attire)
			test.expect(body is CostumeStride and body.suit==parts.costume and body.sheet==ResidentFrames.frame_texture(parts,3,1),"wear the selected layers in the world "+label)
		if label in ["magnolia","watch"]: await _shot("stride_"+label)
	test.expect(audio._contact>contacts and not audio._material.is_empty() and audio.steps.bus=="SFX","real travel starts footsteps on the controllable sound bus")
	player.likeness=before
	player.dir=facing
	player.animation.restore_dead(false)
	player._process(0.)
	player.set_process(active)
	game.low_quality=quality

func _riverbank() -> void:
	var edge:=w.details.banks
	var dry:=Vector2i.ZERO
	for y in range(121,141):
		for x in range(86,117):
			if w.tile_at(x,y) not in [GameData.T_GRASS,GameData.T_DIRT]: continue
			var north:=w.tile_at(x,y-1)==GameData.T_WATER
			var south:=w.tile_at(x,y+1)==GameData.T_WATER
			var east:=w.tile_at(x+1,y)==GameData.T_WATER
			var west:=w.tile_at(x-1,y)==GameData.T_WATER
			if (north or south) and (west or east) and not w.collides(x*32+16,y*32+16,player.radius):
				dry=Vector2i(x,y)
				break
		if dry!=Vector2i.ZERO: break
	test.expect(dry!=Vector2i.ZERO,"a natural corner on the river bend")
	if dry==Vector2i.ZERO: return
	game.change_layer(0,TerrainLayers.center(dry),false)
	_set_time(8.65)
	game.set_camera_zoom(1.68)
	await _shot("riverbank")
	test.expect(edge.mesh!=null and edge.points.size()>4 and edge.triangles.size()*2==edge.points.size()*3,"lit shoreline quads")
	var valid:=true
	for j in range(0,edge.points.size(),4):
		var origin:=TerrainLayers.cell_at(edge.points[j])
		var packed:=roundi(edge.info[j].a*255)
		for bit in 4:
			var q:=origin+Vector2i(bit%2,bit/2)
			var ix:=GameData.surface_index(q.x,q.y)
			if bool(packed&(1<<bit))!=(w.map[ix]==GameData.T_WATER) or bool(packed&(16<<bit))!=w.bridge_tiles.has(ix): valid=false
	test.expect(valid,"the foam field and deck cutouts follow the real grid")
	var old_mesh:=edge.mesh
	w.refresh_terrain_tile(dry)
	w.flush_terrain_changes()
	for i in 2: await game.get_tree().process_frame
	test.expect(edge.mesh!=old_mesh and edge.mesh!=null,"the shore is refreshed after a terrain edit")

func _residents() -> void:
	for key:String in ["parts1/2/3/3/2/0","parts1/5/9/6/4/0","parts1/4/5/0/0/0"]:
		var parts:=CharacterLibrary.parts(key)
		var atlas:=NpcAppearance.texture(key).get_image()
		for row in 4:
			for frame in 6:
				var src:=Rect2i(NpcAppearance.region(key,frame,row))
				var single:=ResidentFrames.frame_texture(parts,row,frame)
				test.expect(single==ResidentFrames.frame_texture(parts,row,frame),"pose reused "+key)
				test.expect(single.get_image().get_data()==atlas.get_region(src).get_data(),"same pixels as full sheet %s %d/%d"%[key,row,frame])
	test.expect(ResidentFrames.frames.size()<=ResidentFrames.FRAME_LIMIT and ResidentFrames.heads.size()<=ResidentFrames.HEAD_LIMIT and ResidentFrames.clothes.size()<=ResidentFrames.CLOTH_LIMIT,"component caches stay bounded")

func _resident_walk() -> void:
	var person:=Npc.new()
	person.game=game
	person.position=player.position+Vector2(78,8)
	person.appearance_id="parts1/2/3/3/2/0"
	w.props.add_child(person)
	person.set_process(false)
	person._last_position=person.position
	var anim:=person.animation
	var quality:bool=game.low_quality
	game.low_quality=false
	for row in 4:
		person.facing=[PI*0.5,PI,-PI*0.5,0.0][row]
		person.position+=Vector2.from_angle(person.facing)*8.0
		person._process(0.12)
		await game.get_tree().process_frame
		await RenderingServer.frame_post_draw
		test.expect(anim._stride is CostumeStride and anim._stride.suit==3 and anim.facing_row()==row and is_equal_approx(anim._stride_distance,8.*(row+1)),"nearby resident uses walking joints %d (row=%d, distance=%.3f, outfit=%s)"%[row,anim.facing_row(),anim._stride_distance,person.get_appearance()])
	anim._stride=null
	person.hp=person.max_hp-1.
	person.queue_redraw()
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	test.expect(anim._stride==null,"wounded residents keep the individual injury pose")
	person.hp=person.max_hp
	game.low_quality=true
	person.queue_redraw()
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	test.expect(anim._stride==null,"low quality keeps the flat walking frames")
	person.queue_free()
	game.low_quality=quality

func _wheel() -> void:
	var here:=player.position
	game.set_camera_zoom(1.)
	game.set_camera_zoom(0.9,true)
	game._update_camera(1./60.)
	var first:float=game.camera.zoom.x
	test.expect(first>0.9 and first<1. and game.zoom_level==0.9,"wheel eases in rather than jumping")
	game.set_camera_zoom(0.8,true)
	var prior:=first
	for i in 8:
		game._update_camera(1./60.)
		var shown:float=game.camera.zoom.x
		test.expect(shown<=prior and shown>=0.79999 and w.view_size.is_equal_approx(game.get_viewport_rect().size/shown),"continuous displayed view "+str(i))
		prior=shown
	test.expect(is_equal_approx(prior,0.8) and here==player.position,"retargeted wheel reaches the intended view")
	game.set_camera_zoom(1.1,true)
	game._snap_camera()
	test.expect(game.camera.zoom.is_equal_approx(Vector2.ONE*1.1),"travelling directly places the camera at saved zoom")

func _east_gate() -> void:
	var walls:=w.walls
	var intact:=walls.save_data()
	test.expect(not game.vitals.gate_plate.has_area(),"distant intact east gate has no repair plaque")
	test.expect(walls.towers.size()>12 and walls.towers.all(func(tower):return tower.get_parent()==w.props and tower.material==w.sun.nearby),"watchtowers share the world depth order")
	game.change_layer(0,SettlementWalls.GATE-Vector2(52,0),false)
	game.set_camera_zoom(1.48)
	_set_time(17.2)
	await _shot("east_gate")
	test.expect(game.vitals.gate_plate.size.y==24 and walls.within_reach(game),"read the gate at the actual interaction range")
	walls.hit_gate(SettlementWalls.MAX_HP*0.7)
	_set_time(21.3)
	await _shot("east_gate_damaged")
	test.expect(game.vitals.gate_plate.size.y==31 and not w.collides(SettlementWalls.GATE.x,SettlementWalls.GATE.y,player.radius),"damage shows the meter without closing the passage")
	walls.restore(intact)

func _ascent() -> void:
	var start:=Vector2(1008,1132)
	var end:=Vector2(1152,988)
	var peak:=TerrainLayers.center(Vector2i(35,29))
	var hill:=w.blocks.walk_height(TerrainLayers.cell_at(peak))
	test.expect(hill>1 and is_equal_approx(GroundPose.lift_at(w,peak),hill*GroundPose.RISE),"height agrees with the relief mesh at a vertex")
	var flat:={"pos":start,"trail":[start]}
	test.expect(is_same(flat,GroundPose.effect(w,flat)),"no allocation for a level trajectory")
	var shot:={"pos":end,"from":peak,"trail":[peak,end,start]}
	var before:=shot.duplicate(true)
	var traced:=GroundPose.effect(w,shot)
	test.expect(shot==before and traced.pos==GroundPose.project(w,end) and traced.from==GroundPose.project(w,peak) and traced.trail==[traced.from,traced.pos,start],"visual projection leaves the collision trace intact")
	var tail:=GroundPose.effect(w,{"pos":start,"trail":[peak,start]})
	test.expect(tail.pos==start and tail.trail[0]==traced.from,"raised wake when the projectile reaches flat land")
	var a:=GroundPose.cast_basis(Vector2(0.8,-0.001),start)
	var b:=GroundPose.cast_basis(Vector2(0.8,0.001),start)
	test.expect(a.x.distance_to(b.x)<0.01 and a.determinant()*b.determinant()>0.,"crossing a torch does not flip the silhouette")
	game.enter_house(World.HOUSE_DATA[3])
	test.expect(w.in_interior and GroundPose.lift_at(w,peak)==0.,"house floor ignores surface elevation")
	game.change_layer(1,TerrainLayers.ENTRANCES[0].landing,false)
	test.expect(w.layer==1 and GroundPose.lift_at(w,peak)==0.,"underground floor ignores surface elevation")
	game.change_layer(0,start,false)
	var height:=GroundPose.lift_at(w,start)
	test.expect(height==0 and player.position==start and not w.collides(start.x,start.y,player.radius),"rock-free approach at the foot of the slope")
	for i in 72:
		w.move_body(player,2,-2,player.radius)
		var next:=GroundPose.lift_at(w,player.position)
		test.expect(absf(next-height)<=1.0,"continuous elevation over the diagonal at step "+str(i))
		height=next
	test.expect(player.position==end and height>14.,"continuous unassisted ascent")
	# 角色、护体与出掌一起升高，喷流终点和目标仍用真实地格判断。
	var rank:=player.rank
	var slots:=player.skill_slots.duplicate()
	var skin:GuVirtual=game.get_node("/root/Gus").add_gu("jade_skin")
	var water:GuVirtual=game.get_node("/root/Gus").add_gu("stream_gu")
	player.rank=4
	player.yuan=44
	player.skill_slots[0]=skin.id
	player.skill_slots[1]=water.id
	game.cast_skill(0,end+Vector2.RIGHT*180)
	game.fx._process(0.32)
	game.streams.press(game,1)
	for i in 36: game.streams.tick(game,1./60.,end+Vector2(190,53))
	game.fx._process(0.)
	game.set_camera_zoom(1.75)
	_set_time(9.2)
	var animal:Enemy=game._make_host("deer",end-Vector2(72,15))
	game.enemies_root.add_child(animal)
	animal.player_pos=end
	await _shot("ascent")
	test.expect(player.material is ShaderMaterial and is_equal_approx(player.material.get_shader_parameter("lift"),height),"material lifts the actor without moving the body")
	var shell:GuardSurface=game.fx.gu.shell
	test.expect(is_instance_valid(shell) and shell.visible and shell.position.is_equal_approx(GuardSurface.CENTER+Vector2.UP*height),"raised jade skin shares the player's foot")
	var stream:ElementJet=game.streams.hero
	var knots:Array=game.top.attacks.layers.knot.quads
	test.expect(stream!=null and stream.start==end and not knots.is_empty(),"jet fires from real ground coordinate")
	if stream!=null and not knots.is_empty():
		var palm:=GroundPose.project(w,end)+Vector2.UP*29+AttackLayers.palm(stream,false)
		test.expect(palm.is_equal_approx((knots[0][0]+knots[0][2])*0.5),"energy knot is centered on the elevated palm")
	var motion:=animal.wildlife_animation
	var rise:=GroundPose.lift_at(w,animal.position)
	test.expect(rise>0. and animal.visual_position().y==animal.position.y-rise and motion.rig.position.y==motion._body_offset.y-rise,"deer and its nameplate stay on sloped ground")
	test.expect(motion.silhouette.visible and motion.silhouette.material==motion.rig.material and motion.shadow.position.y==motion._paw.y-rise,"deer casts the animated silhouette from its hooves")
	animal.queue_free()
	game.streams.release(game,1)
	player.jade_guard=false
	player.rank=rank
	player.skill_slots=slots
	game.change_layer(0,start,false)
	game.fx._process(0.)
	for i in 2: await game.get_tree().process_frame
	test.expect(player.material==null and not shell.visible and game.top.attacks.layers.knot.quads.is_empty(),"no lingering lift, shell or jet after returning to the valley")

func _behind_peak(slopes:RidgeLight) -> void:
	var nearest:Dictionary={}
	var distance:=INF
	for peak in slopes.peaks:
		var d:float=peak.foot.distance_to(player.position)
		if d<distance:
			distance=d
			nearest=peak
	test.expect(not nearest.is_empty(),"a live foreground peak for occlusion")
	if nearest.is_empty(): return
	var at:Vector2=nearest.foot-Vector2(0,nearest.height*0.29)
	var rabbit:Enemy=game._make_host("rabbit",at)
	rabbit.player_pos=player.position
	game.enemies_root.add_child(rabbit)
	game.enemies.append(rabbit)
	game.vitals._pointer=Vector2.INF
	await _shot("hidden")
	test.expect(slopes.covers_body(w,at,rabbit.visual_position(),rabbit.radius) and not game.vitals.plates.has(rabbit),"peak hides an ordinary rabbit and its label")
	test.expect(not slopes.covers_body(w,nearest.foot+Vector2.DOWN,at,rabbit.radius),"a body that sorts in front stays legible")
	game.target_hint=rabbit
	await _shot("focus")
	var focus:Vector3=slopes.peak_mat.get_shader_parameter("focus")
	test.expect(Vector2(focus.x,focus.y).is_equal_approx(rabbit.visual_position()) and focus.z>0 and game.vitals.plates.has(rabbit),"aiming restores the label and opens a local cutaway")
	game.target_hint=null
	game.enemies.erase(rabbit)
	rabbit.queue_free()

func _chips(peak:Vector2i) -> void:
	var fx:Fx=game.fx
	fx.eject_blocks(TerrainLayers.center(peak),Vector2(-0.3,-1).normalized(),50.,Color("b9a892"))
	var count:=fx.chunks.size()
	test.expect(count==3 and fx.chunks.all(func(block):return block.axis.is_normalized()),"faceted fragments have independent axes")
	fx._process(0.12)
	var height:float=fx.chunks[0].z
	test.expect(height>8. and fx.chunks[1].z<height,"chips rise to different heights")
	await _shot("chips")
	for i in 90: fx._process(1./60.)
	test.expect(fx.chunks.is_empty(),"debris clears after its last bounce")

func _stream_light() -> void:
	# 在远离原点、无其他灯芯的林缘，验证渲染器没有把整张光照网格裁掉。
	var at:=Vector2(3504,3952)
	game.change_layer(0,at,false)
	game.set_camera_zoom(1.75)
	_set_time(21.1)
	game.fog.reveal(at,game.fog.radius_world())
	game._snap_camera()
	var item:GuVirtual=game.get_node("/root/Gus").add_gu("sun_ember_scarab")
	var old_rank:=player.rank
	player.rank=4
	player.yuan=44
	player.skill_slots[0]=item.id
	game.streams.press(game,0)
	for i in 36: game.streams.tick(game,1./60.,at+Vector2(250,-60))
	game.fx._process(0.)
	game._update_night(0.)
	await _shot("fire")
	var spirit:JetSpirit=game.top.attacks.spirits[0]
	test.expect(spirit.front.visible and spirit.back.visible and spirit.source=="sun_ember_scarab" and spirit.span>170,"molten shell and wings over an active long stream")
	test.expect(spirit.front.get_index()>game.top.attacks.layers.jet.get_index() and spirit.back.get_index()<game.top.attacks.layers.jet.get_index(),"shell and wings lie on opposite sides of the actual stream")
	test.expect(spirit.front.mesh.get_surface_count()==1 and spirit.back.mesh.get_surface_count()==1 and spirit.front.material==spirit.back.material,"one rig and shared animation clock")
	var audio:MotionAudio=game.motion_audio
	var jet:ElementJet=game.streams.hero
	var voice:=audio.jets[0]
	test.expect(voice.stream==MotionAudio.clip("fire") and voice.position.is_equal_approx(jet.start.lerp(jet.tip,0.48)) and audio.levels[0]>0.,"jet sound follows the clipped segment")
	game.paused=true
	audio._process(0.2)
	test.expect(voice.stream_paused,"menu pauses the continuous jet")
	game.paused=false
	audio._process(1./60.)
	test.expect(not voice.stream_paused,"jet resumes with the world")
	var lights:LocalLights=game.weather_view.lights
	test.expect(lights._moving.has("source") and lights._moving.has("reflected") and lights._moving.has("jet"),"fire lights at palm, middle and impact")
	var screen:Viewport=game.get_viewport()
	var sample:=Vector2i(screen.get_canvas_transform()*(at+Vector2(10,45)))
	var warm:=screen.get_texture().get_image().get_pixelv(sample)
	test.expect(game.top.get_global_transform_with_canvas().is_equal_approx(screen.get_canvas_transform()),"emissive layer follows the camera exactly")
	lights.hide()
	await RenderingServer.frame_post_draw
	var dark:=screen.get_texture().get_image().get_pixelv(sample)
	test.expect(warm.r-dark.r>0.1,"jet warms actual distant ground pixels")
	game.streams.release(game,0)
	audio._process(0.2)
	test.expect(not voice.playing and audio.levels[0]==0.,"jet sound stops after release")
	player.rank=old_rank
	player.skill_slots[0]=""
	game._update_night(0.)
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	test.expect(not lights._moving.has("jet") and not lights._moving.has("source"),"release removes moving light")
	test.expect(not spirit.front.visible and not spirit.back.visible and spirit.source=="","release leaves no wings or shell on the map")

func _stride_sheet() -> void:
	for pace in [0.,0.55,1.]:
		var rest:=HeroStride.foot(0.1,pace)
		var next:=HeroStride.foot(0.20,pace)
		test.expect(is_equal_approx(rest.x-next.x,6.4) and is_zero_approx(next.y),"planted foot stays on ground at pace "+str(pace))
		test.expect(HeroStride.foot(0.63,pace).y< -2 and HeroStride.foot(0,pace).distance_to(HeroStride.foot(1,pace))<0.01,"ankle recovers continuously "+str(pace))
	var target:=SubViewport.new()
	target.size=Vector2i(1440,736)
	target.disable_3d=true
	target.render_target_update_mode=SubViewport.UPDATE_ONCE
	var painter:=Node2D.new()
	painter.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	painter.draw.connect(_poses.bind(painter))
	target.add_child(painter)
	game.add_child(target)
	await RenderingServer.frame_post_draw
	test.expect(target.get_texture().get_image().save_png("res://shot_depth_stride.png")==OK,"four directions of articulated travel")
	target.queue_free()

func run(main:Node) -> void:
	game=main
	test.game=game
	game.set_process(false)
	game.start_game()
	CanonTests.prepare_cultivator(game)
	player=game.player
	w=game.world
	var rng_state:int=game._rng.state
	for id:String in MotionAudio.CLIPS:
		var clip:=MotionAudio.clip(id)
		var pcm:=clip.data
		var energy:=0
		for i in range(0,pcm.size(),32): energy+=absi(pcm.decode_s16(i))
		test.expect(energy>10000 and pcm.decode_s16(0)==0 and pcm.decode_s16(pcm.size()-2)==0,"audible clip with quiet edges "+id)
		test.expect(clip==MotionAudio.clip(id) and (clip.loop_mode==AudioStreamWAV.LOOP_FORWARD)==(id in ["water","fire"]),"only sustained jets loop "+id)
	test.expect(game._rng.state==rng_state,"audio does not consume game randomness")
	_residents()
	_wheel()
	await _stride_sheet()
	game.logs.clear()
	game.dev_console.open()
	test.expect(game.dev_console.commands.run("sandbox").ok,"isolated visual sandbox")
	game.dev_console.close()
	await _wardrobes()
	await _riverbank()
	game.change_layer(0,Vector2(506,1030),false)
	game.set_camera_zoom(1.22)
	_set_time(8.0)
	await _shot("morning")
	var before:=w.sun.ray
	_set_time(17.35)
	await _shot("evening")
	test.expect(w.sun.ray.x*before.x<0 and SunShadows.direction(12.25).length()<before.length(),"sun crosses roofs and shortens near noon")
	game.set_camera_zoom(0.65)
	await _shot("far")
	game.set_camera_zoom(1.22)
	_set_time(22.0)
	await _shot("night")
	test.expect(not game.weather_view.lights._fixed.is_empty(),"visible lamps use occlusion meshes at night")
	var lanterns:LocalLights=game.weather_view.lights
	var west:=lanterns.shadow_at(GameData.BONFIRE+Vector2(-35,0))
	var east:=lanterns.shadow_at(GameData.BONFIRE+Vector2(35,0))
	test.expect(west.z>0.08 and east.z>0.08 and west.x<0 and east.x>0,"walking past a bonfire reverses the cast silhouette")
	var fog_size:int=game.fog.explored.size()
	var light:GuVirtual=game.get_node("/root/Gus").add_gu("little_light")
	player.skill_slots[0]=light.id
	game.cast_skill(0,player.position+Vector2.UP*80)
	game._update_night(0)
	for i in 2: await game.get_tree().process_frame
	test.expect(game.active_light_gu()==light and game.weather_view.lights._moving.has("palm"),"little light uses the live equipped instance")
	test.expect(game.fog.explored.size()==fog_size,"dynamic lights do not discover cells")
	var obj:Dictionary=w.destruction.objects["house:archive"]
	var source:Vector2=World.HOUSE_DATA[3].pos+Vector2(0,54)
	player.position=source
	game.set_camera_zoom(1.52)
	await _shot("closed")
	test.expect(is_equal_approx(_light(source,Vector2.UP),48.0),"intact lintel clips on its south face")
	var old_mesh:Mesh=game.weather_view.lights._moving.get("palm",{}).get("shape")
	var structure:HouseStructure=obj.structure
	structure.damage(1,structure.capacity)
	obj.hp=structure.remaining()
	w.destruction._sync_visual(obj)
	await _shot("breach")
	var house:WorldProp=obj.visual
	var facade:=house.get_global_transform_with_canvas()*house.art_box(house.artwork())
	var tag:Rect2=game.vitals.plates.get(house,Rect2())
	test.expect(tag.has_area() and not tag.intersects(facade) and game.vitals.amounts.has(house),"full durability stays clear of the exposed entrance")
	var gap:=HouseStructure.bay(facade,1)
	gap.position.y+=gap.size.y*0.4
	gap.size.y*=0.6
	test.expect(game.vitals.plates.values().all(func(box): return not box.intersects(gap)),"actor plates also leave the broken bay open")
	test.expect(_light(source,Vector2.UP)>151 and _light(source,Vector2(0.7,-1).normalized())<85,"opening transmits light while both side walls remain solid")
	test.expect(old_mesh!=game.weather_view.lights._moving.get("palm",{}).get("shape"),"breach invalidates even a stationary source")
	player.position+=Vector2(45,0)
	await _shot("moved")
	test.expect(_light(player.position,Vector2.UP)<55,"moving to the intact bay restores the shadow")
	player.position=source
	obj.hp=obj.max_hp
	structure.restore(obj.hp)
	w.destruction._sync_visual(obj)
	await _shot("repaired")
	test.expect(is_equal_approx(_light(source,Vector2.UP),48.0),"repair closes the gap")
	var gate:=TerrainLayers.center(Vector2i(28,35))
	test.expect(_light(gate-Vector2(40,0),Vector2.RIGHT)>70,"gate leaves the road open")
	test.expect(_light(TerrainLayers.center(Vector2i(27,32)),Vector2.RIGHT)<32,"gate jamb casts a shadow")
	player.light_support_id=""
	game.logs.clear()
	await _east_gate()
	await _ascent()
	game.logs.clear()
	_set_time(9.2)
	game.change_layer(0,Vector2(1152,988),false)
	game.set_camera_zoom(1.35)
	await _shot("summit")
	var slopes:=w.details.relief
	test.expect(slopes.geometry!=null and not slopes.peaks.is_empty(),"summit casts its own silhouette from live height data")
	test.expect(slopes.summits.size()==slopes.peaks.size() and slopes.summits.values().all(func(item): return item.get_parent()==w.props and item.material==slopes.peak_mat),"foreground peaks share foot sorting with actors")
	await _behind_peak(slopes)
	var before_slope:=slopes.geometry
	var angle:Vector3=slopes.lit.get_shader_parameter("sun")
	_set_time(17.64)
	await _shot("sunset")
	var low_sun:Vector3=slopes.lit.get_shader_parameter("sun")
	test.expect(before_slope==slopes.geometry and angle.x*low_sun.x<0,"slope lighting changes side without rebuilding the mesh")
	_set_time(9.2)
	var peak:=Vector2i(35,29)
	var old_height:=w.blocks.height_at(peak)
	var builds:=w.blocks.render_cache.rebuilds
	w.blocks.hit(peak,0,999.0,true)
	await _shot("tunnel")
	test.expect(before_slope!=slopes.geometry,"opening the foot of the hill rebuilds the 3D slope normals")
	test.expect(slopes.peak_mat.get_shader_parameter("cut_area").z>0.0,"damage stays visible when a foreground peak overlaps")
	test.expect(old_height>1 and w.blocks.walk_height(peak)==0 and w.blocks.render_cache.rebuilds>builds,"tunnel rebakes the visible summit and opens the lower tile")
	test.expect(GroundPose.lift_at(w,TerrainLayers.center(peak))==0.,"walk through the open tunnel at floor level")
	test.expect(w.blocks.surface_wear(Rect2i(peak,Vector2i.ONE))==[peak] and w.blocks.surface_wear(Rect2i(peak+Vector2i(64,0),Vector2i.ONE)).is_empty(),"only visible surface damage is read for the mask")
	await _chips(peak)
	game.change_layer(0,Vector2(1376,1326),false)
	await _shot("gate")
	test.expect(w.trail_gate.get_parent()==w.props and w.trail_gate.visible,"gate sorted with travelers")
	var trail:=player.position
	test.expect(not w.collides(trail.x,trail.y,player.radius),"clear approach to the mountain gate")
	for i in 40: w.move_body(player,0,-2,player.radius)
	test.expect(player.position.is_equal_approx(trail+Vector2.UP*80) and player.position.y<w.trail_gate.position.y,"walk under the mountain gate")
	await _shot("under_gate")
	for i in 30: w.move_body(player,0,-2,player.radius)
	test.expect(player.position.is_equal_approx(trail+Vector2.UP*140),"leave the gate on foot, clear of the northern bamboo")
	game.change_layer(0,Vector2(774,1544),false)
	await _shot("terrace")
	var rails:=w.details.crossing.rails
	test.expect(not rails.is_empty(),"raised rails by the terrace")
	for key:Vector3i in rails:
		var i:=GameData.surface_index(key.x,key.y)
		var n:int=i+CrossingDetails.STEP[key.z]
		test.expect(w.bridge_tiles.has(i) and not w.bridge_tiles.has(n) and w.map[n]==GameData.T_WATER,"no railing crosses a walking route")
		test.expect(MotionAudio.surface(w,TerrainLayers.center(Vector2i(key.x,key.y)))=="plank" and MotionAudio.surface(w,TerrainLayers.center(GameData.surface_cell(n)))=="wet","shore sounds respect bridge surfaces")
	var edge:=Vector2(24,45)*32+Vector2(89,6)
	test.expect(w.poi_at(edge).get("type","")=="marsh" and w.house_at(edge).is_empty() and not w.collides(edge.x,edge.y,player.radius),"terrace can be approached beside the post house")
	game.change_layer(0,edge,false)
	await _shot("terrace_edge")
	game.change_layer(0,TerrainLayers.center(FiveRegions.destination("c_dijun")+Vector2i.DOWN),false)
	game.set_camera_zoom(1.13)
	_set_time(17.94)
	await _shot("market")
	await _resident_walk()
	test.expect(w.street_props.has("c_dijun") and w.street_props.c_dijun.size()==RegionArt.street_items("c_dijun").size(),"draw each market fixture once, aligned with the street atlas")
	test.expect(w.street_props.c_dijun.all(func(item): return item.get_parent()==w.props and item.material==w.sun.nearby),"stalls share foot ordering and player cutaway")
	_set_time(21.94)
	await _shot("market_night")
	test.expect(game.weather_view.lights._fixed.keys().any(func(k): return k.begins_with("street:")),"street lanterns give off light")
	test.expect(game.weather_view.lights._fixed.keys().any(func(k): return k.begins_with("stall:")),"lit awning in the night market")
	await _stream_light()
	_set_time(9.2)
	game.change_layer(0,Vector2(4205,4370),false)
	game.set_camera_zoom(1.23)
	await _shot("forest")
	test.expect(w.street_props.is_empty(),"leave the market without retaining fixtures")
	var canopies:=0
	for plant:WorldProp in w.active_props.values():
		if not plant.canopy: continue
		canopies+=1
		var twin:=WorldProp.new()
		twin.world=w
		twin.kind=plant.kind
		LandscapeArt.select(twin,w.destruction.objects[plant.object_id].tile)
		test.expect(twin.scenery==plant.scenery and twin.draw_size==plant.draw_size,"tree stable across streaming")
		var box:=plant.art_box(plant.artwork())
		test.expect((box.position+box.size*plant.root_uv).is_equal_approx(Vector2(0,8)),"canopy and trunk use same local foot")
		twin.free()
	test.expect(canopies>0,"real forest props use the painted atlas")
	await _maps()
	print("DEPTHTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	game.get_tree().quit(0 if test.failures.is_empty() else 1)
