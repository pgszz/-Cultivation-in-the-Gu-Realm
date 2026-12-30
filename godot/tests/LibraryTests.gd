class_name LibraryTests
extends RefCounted

var test:=CanonTests.new()
var game:Node
const RAW := LayeredActor.RAW
const PIVOT := LayeredActor.HeadRig.PIVOT

func run(main: Node) -> void:
	game=main
	test.game=main
	main.set_process(false)
	await test.start_character()
	game.paused=true
	var roles:={}
	var looks:={}
	var sets:={}
	var faces:={}
	var hats:={}
	var belts:={}
	var moving:=0
	for person:WorldPerson in game.population.actors.values():
		var id:=person.resident_id
		var key:=person.get_appearance()
		if CanonPeople.has(id):
			test.expect(NpcAppearance.restore("parts1/0/1/1/0/0",id)==id,"dedicated identity "+id)
			continue
		if person.role in ["porter","gatherer"]:
			test.expect(NpcAppearance.STYLES.has(key),"dedicated work outfit "+id)
			continue
		var d:=CharacterLibrary.parts(key)
		test.expect(not d.is_empty(),"real generated NPC "+id)
		if d.is_empty(): continue
		moving+=1
		roles[person.role]=true
		faces[d.person]=true
		sets[d.costume]=true
		hats[d.headdress]=true
		belts[d.pendant]=true
		var signature:=NpcAppearance.description(key)
		test.expect(not looks.has(signature),"distinct physical recipe "+id+" / "+str(looks.get(signature,"")))
		looks[signature]=id
		test.expect(NpcAppearance.choose(id,person.role,person.settlement_id)==key,"stable identity "+id)
		var tex:=NpcAppearance.texture(key)
		test.expect(tex==NpcAppearance.texture(key) and tex.get_size()==Vector2(6,4)*LayeredActor.CELL,"shared atlas "+id)
		var pixels:=tex.get_image()
		if id in ["guyue_civil_3","caravan_merchant","bai_patrol_1","guyue_civil_1","guyue_civil_2","xiong_patrol_1"]:
			test.expect(pixels.save_png("res://shot_library_"+id+".png")==OK,"pose detail "+id)
		var complete:=true
		var poses:={}
		for row in 4:
			for column in 6:
				var rect:=Rect2i(NpcAppearance.region(key,column,row))
				var cell:=pixels.get_region(rect)
				complete=complete and cell.get_used_rect().get_area()>500 and cell.get_pixel(0,0).a<0.05
				poses[hash(cell.get_data())]=true
		test.expect(complete and poses.size()==24,"four directions, six painted poses "+id)
	test.expect(moving==104 and looks.has(NpcAppearance.description(game.population.actors[PopulationSystem.SOUTH_TRADER].get_appearance())) and roles.size()==6 and sets.size()==LayeredActor.OUTFITS.size() and faces.size()==LayeredActor.LABELS.person.size(),"actual population includes the southern trader and uses all face and clothing sheets")
	for i in LayeredActor.HATS.size(): test.expect(hats.has(i+1),"real use of hat "+str(i+1))
	for i in LayeredActor.BELTS.size(): test.expect(belts.has(i+1),"real use of belt "+str(i+1))
	for id in ["bai_clinic","xiong_clinic"]:
		var d:=CharacterLibrary.parts(game.residents[id].get_appearance())
		test.expect(d.get("pendant")==2,"healer has a medicine pouch "+id)
	for bad in ["parts1/0/0/0/0/8","parts1/-1/0/0/0/0","parts1/1/10/0/0/0","parts1/12/0/0/0/0","parts1/0/0/21/0/0","parts1/0/0/0/14/0","parts1/abc/1/0/1/2","parts1/2/2","parts1/2/2/2/2/2/2"]:
		test.expect(NpcAppearance.restore(bad,"bai_patrol_0","guard","bai")==game.population.actors.bai_patrol_0.get_appearance(),"safe fallback "+bad)
	var stranger:=NpcAppearance.choose("new_wayfarer","traveler")
	test.expect(not CharacterLibrary.parts(stranger).is_empty(),"new identities need no registered sheet")
	test.expect(LayeredActor.LABELS.pendant.size()==LayeredActor.BELTS.size()+1 and LayeredActor.LABELS.costume.size()==LayeredActor.OUTFITS.size(),"body asset indices")
	test.expect(CharacterLibrary.DEFAULT_MANNERS.size()==LayeredActor.LABELS.person.size(),"all faces have a default stance")
	var old_look:="parts1/5/1/14/5/2"
	game.population.actors.guyue_civil_2.appearance_id=old_look
	var new_look:="parts1/11/8/20/13/2"
	game.population.actors.bai_civil_3.appearance_id=new_look
	var subject:WorldPerson=game.population.actors.east_traveler
	subject.appearance_id=stranger
	game.save_game()
	CharacterLibrary._recipes.clear()
	game._load_save()
	test.expect(game.population.actors.east_traveler.get_appearance()==stranger,"saved parts survive cold decode and default changes")
	test.expect(game.population.actors.guyue_civil_2.get_appearance()==old_look and NpcAppearance.description(old_look)=="高束马尾 · 竹青行装 · 木簪垂玉 · 皮钱袋","existing appearance keeps its original parts")
	test.expect(game.population.actors.bai_civil_3.get_appearance()==new_look and NpcAppearance.description(new_look)=="乌发低髻 · 紫蝶绣裙 · 朱果簪 · 三钱串","expanded parts survive reload")
	for id in ["guyue_civil_2","bai_civil_3","east_traveler"]:
		var person:WorldPerson=game.population.actors[id]
		person.appearance_id=NpcAppearance.choose(id,person.role,person.settlement_id)
	check_head_fit()
	check_motion()
	await gallery()
	detail()
	expansion()
	profiles()
	print("LIBRARYTEST moving=%d unique=%d roles=%d" % [moving,looks.size(),roles.size()])
	print("LIBRARYTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	game.get_tree().quit(0 if test.failures.is_empty() else 1)

func check_motion() -> void:
	var atlas:=ActorAnimation.EXTRA.get_image()
	test.expect(atlas.get_size()==Vector2i(1536,1024),"four rows of six additional poses")
	for row in 4:
		var art:={}
		for pose in 6:
			var region:=atlas.get_region(Rect2i(256*pose,256*row,256,256))
			var bounds:=region.get_used_rect()
			art[hash(region.get_data())]=true
			test.expect(bounds.size.y>140 and region.get_pixel(0,0).a<0.04 and region.get_pixel(255,255).a<0.04,"transparent pose %d/%d"%[row,pose])
		test.expect(art.size()==6,"distinct running and combat drawings in row %d"%row)
	var gait:=ActorAnimation.new()
	gait.advance(0.1,true,0.0,16.0)
	test.expect(gait.extra_pose()==0,"knee rises during running stride")
	gait.advance(0.05,true,PI/2,8.0)
	test.expect(gait.extra_pose()==1 and gait.turn>0.0,"long stride carries turning momentum")
	gait.advance(0.02,false,PI/2,0.0)
	test.expect(gait.stop_left>0 and gait.frame()==0 and gait.extra_pose()==-1,"braking without a sliding step")
	gait.advance(0.2,false,PI/2,0.0)
	test.expect(gait.stop_left==0 and gait.walk_distance==0,"braking settles")
	for i in 7:
		gait.play("strike",0,0.38)
		test.expect(gait.beat==i%6,"player combo step %d"%i)
		gait.advance(0.4,false,0)
	gait.advance(1.7,false,0)
	gait.play("strike",0)
	test.expect(gait.beat==0,"opening move after combo timeout")
	var families:={}
	var anim:=ActorAnimation.new()
	for id in GameData.GU_ORDER:
		anim.cast(id,0,0.4)
		families[anim.form]=true
		test.expect(anim.cast_id==id and SkillLibrary.FORMS.has(anim.form),"cast family "+id)
	test.expect(families.size()==SkillLibrary.FORMS.size(),"all cast families are used")
	var gestures:={}
	for id in ["stream_gu","frost_midge","ember_moth","thunder_pupa","vine_spider","wind_shear","venom_gnat","stone_pellet","golden_splinter"]:
		anim.cast(id,0,0.4)
		var poses:=PackedInt32Array()
		for step in 10:
			anim.advance(0.04,false,0)
			poses.append(6+anim.extra_pose() if anim.extra_pose()>=0 else anim.frame())
		gestures[hash(poses)]=true
	test.expect(gestures.size()==9,"nine projectile families have distinct gesture sequences")
	var openers:={}
	for id in ["guyue_patrol_0","bai_patrol_0","xiong_patrol_0"]:
		var actor:WorldPerson=game.population.actors[id]
		var target:WorldPerson=game.population.actors.east_bandit_0
		target.position=actor.position+Vector2(0,8)
		actor.target=target
		game.population.update_person(actor,0.01)
		test.expect(actor.animation.action=="strike" and actor.strike_left==0.55 and actor.attack_timer==actor.interval,"actual combat starts "+id)
		openers[actor.animation.beat]=true
		var beats:={}
		for i in SkillLibrary.STRIKES.size():
			if i>0: actor.play_strike(0.55)
			beats[actor.animation.beat]=true
			actor.animation.advance(0.28,false,actor.facing)
			test.expect(actor.animation.frame()==(4 if actor.animation.beat in [1,3,5] else 3),"contact pose "+id)
			actor.animation.advance(1.02,false,actor.facing)
		test.expect(beats.size()==SkillLibrary.STRIKES.size(),"cycle six distinct attacks "+id)
	test.expect(openers.size()==3,"three fighting stances used in real patrol attacks")

# Only the test scene arranges people for a group portrait. Use the actual world renderer.
func gallery() -> void:
	var layer:=CanvasLayer.new()
	layer.layer=100
	game.add_child(layer)
	var size:Vector2=game.get_viewport_rect().size
	var background:=ColorRect.new()
	background.color=Color("152927")
	background.size=size
	layer.add_child(background)
	var ids:=["guyue_civil_0","guyue_civil_1","guyue_civil_2","guyue_civil_3","bai_civil_0","xiong_civil_2",
		"guyue_patrol_0","guyue_patrol_1","bai_patrol_0","bai_patrol_1","xiong_patrol_0","xiong_patrol_1",
		"bai_civil_1","bai_civil_2","bai_civil_3","caravan_guard_b","east_bandit_0","caravan_merchant"]
	var cell:=(size-Vector2(48,78))/Vector2(6,3)
	var actors:Array[Npc]=[]
	var title:=UIStyle.label("青茅山    /    寨民、巡卫与山路来客",23,Color("ecd29e"))
	title.position=Vector2(32,16)
	layer.add_child(title)
	for i in ids.size():
		var person:WorldPerson=game.population.actors[ids[i]]
		var top:=Vector2(24+(i%6)*cell.x,60+floori(i/6.0)*cell.y)
		var tile:=ColorRect.new()
		tile.position=top+Vector2(3,3)
		tile.size=cell-Vector2(6,6)
		tile.color=Color("283d38") if i%2==0 else Color("233732")
		layer.add_child(tile)
		var actor:=Npc.new()
		actor.appearance_id=person.get_appearance()
		actor.player_pos=Vector2.INF
		actor.npc_name=""
		actor.facing=PI/2
		actor.animation.advance(0,false,actor.facing)
		actor.scale=Vector2.ONE*minf((cell.y-49)/64,cell.x/76)
		actor.position=top+Vector2(cell.x/2,cell.y-43-actor.scale.y*12)
		actor.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		layer.add_child(actor)
		actor.set_process(false)
		actors.append(actor)
		var label:=UIStyle.label(person.npc_name,16,Color("e6d9bf"))
		label.position=top+Vector2(0,cell.y-34)
		label.size=Vector2(cell.x,24)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		layer.add_child(label)
	await shot("gallery")
	title.text="青茅山    /    步态与出手"
	for i in actors.size():
		var actor:=actors[i]
		actor.facing=PI if i%2 else 0.0
		if i<6 or i in [12,17]:
			actor.animation.advance(0.2,true,actor.facing,1 if i%2 else 33)
		else:
			actor.play_strike(0.55)
			actor.animation.advance(0.28,false,actor.facing)
		actor.queue_redraw()
	await shot("motion")
	layer.queue_free()

func shot(label: String) -> void:
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	test.expect(game.get_viewport().get_texture().get_image().save_png("res://shot_library_"+label+".png")==OK,"shot "+label)

# Inspect the original-scale assembly on a solid background, without world downsampling.
func detail() -> void:
	var ids:=["guyue_civil_3","caravan_merchant","guyue_civil_2"]
	var page:=Image.create(4*RAW,ids.size()*RAW,false,Image.FORMAT_RGBA8)
	page.fill(Color("162c2b"))
	for row in ids.size():
		var id:String=ids[row]
		var d:=CharacterLibrary.parts(game.population.actors[id].get_appearance())
		var raw:=LayeredActor.sheet(d,RAW)
		var bare:=d.duplicate()
		bare.pendant=0
		var uncluttered:=LayeredActor.sheet(bare,RAW)
		for facing in [1,3]:
			var profile:=Rect2i(0,RAW*facing,RAW*6,RAW)
			test.expect(raw.get_region(profile).get_data()==uncluttered.get_region(profile).get_data(),"wide sleeves cover the belt in profile "+id)
		for i in 4:
			var cell:Vector2i=[Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(0,2)][i]
			page.blend_rect(raw,Rect2i(cell*RAW,Vector2i(RAW,RAW)),Vector2i(i,row)*RAW)
		if row==0:
			# In the front idle pose the collar is centred and both shoulders must be present.
			var neck:Vector2i=LayeredActor.pose(d.costume,0,0).neck
			for x in [-22,22]: test.expect(raw.get_pixelv(neck+Vector2i(x,14)).a>0.9,"orchid shoulder "+str(x))
			for y in range(-10,15): test.expect(raw.get_pixelv(neck+Vector2i(0,y)).a>0.85,"continuous neck and collar at "+str(y))
	test.expect(page.save_png("res://shot_library_details.png")==OK,"original scale assembly")

# Compare the six new faces on real NPCs without the map's downsampling.
func expansion() -> void:
	var ids:=["guyue_civil_1","guyue_civil_2","xiong_patrol_1","bai_civil_1","bai_civil_2","bai_civil_3"]
	var width:=240
	var page:=Image.create(width*ids.size(),RAW*2,false,Image.FORMAT_RGBA8)
	for i in ids.size():
		var d:=CharacterLibrary.parts(game.population.actors[ids[i]].get_appearance())
		var raw:=LayeredActor.sheet(d,RAW)
		for j in 2:
			var tile:=Rect2i(i*width,j*RAW,width,RAW)
			page.fill_rect(tile,Color("243b37") if (i+j)%2 else Color("1b322e"))
			var pose:=Vector2i.ZERO if j==0 else Vector2i(1,3 if i<3 else 1)
			var centre:Vector2i=LayeredActor.pose(d.costume,pose.y,pose.x).waist
			# Leave room behind a step for trailing sleeves.
			if j==1: centre.x=128 if pose.y==3 else 152
			var start:=pose*RAW+Vector2i(centre.x-width/2,0)
			page.blend_rect(raw,Rect2i(start,tile.size),tile.position)
	test.expect(page.save_png("res://shot_library_expansion.png")==OK,"new NPCs front and walk")

# Any preset or cold-decoded recipe can use these parts. Sample the composited
# layers, including combinations not selected by the current village roster.
func check_head_fit() -> void:
	var people:int=LayeredActor.LABELS.person.size()
	var choices:int=LayeredActor.LABELS.headdress.size()
	test.expect(people==LayeredActor.HeadRig.FACES.size() and choices==LayeredActor.HATS.size()+1,"head asset indices")
	var sheet:=Image.create(choices*92,people*3*72,false,Image.FORMAT_RGBA8)
	var poses:=0
	for row in [0,3,2,1]:
		var mounts:Array[Dictionary]=[]
		for suit in LayeredActor.OUTFITS.size():
			for frame in 6:
				var mount:=LayeredActor.pose(suit,row,frame)
				mount.cloth=LayeredActor.clothing(suit,row,frame,mount)
				if LayeredActor.COLUMN_EDGES.has(LayeredActor.OUTFITS[suit]):
					var edges:Array=LayeredActor.COLUMN_EDGES[LayeredActor.OUTFITS[suit]]
					var cloth:=LayeredActor.source(LayeredActor.OUTFITS[suit])
					var border:=cloth.get_region(Rect2i(edges[frame],row*256,1,256))
					test.expect(border.is_invisible(),"no adjacent pose at cut "+str([suit,row,frame]))
				if row in [1,3] and frame<3:
					test.expect(over_shoulder(mount),"profile over shoulder "+str([suit,row,frame]))
				mounts.append(mount)
		for person in people:
			var bare:=LayeredActor.head(person,0,row)
			if row in [1,3]:
				var eye_line:Vector2i=bare.eyes.get_center()
				var height:=PIVOT.y-eye_line.y
				test.expect(height>=12 and height<=21,"profile eye-to-collar distance "+str([person,row,height]))
			for index in mounts.size():
				var mount:=mounts[index]
				test.expect(connected(bare.image,mount),"neck continuity face/row/suit/pose "+str([person,row,index/6,index%6]))
			for hat in choices:
				var rig:=LayeredActor.head(person,hat,row) if hat else bare
				var signature:=str([person,hat,row])
				var image:Image=rig.image
				var area:=image.get_used_rect()
				test.expect(Rect2i(1,1,image.get_width()-2,image.get_height()-2).encloses(area),"head layer bounds "+signature)
				if hat:
					test.expect(attached(rig.face,rig.gear),"gear touches hair "+signature)
					if row!=2:
						test.expect(eyes_clear(bare.image,image,bare.eyes),"eyes visible "+signature)
				if row==1:
					var other:Image=LayeredActor.head(person,hat,3).image
					other.flip_x()
					test.expect(image.get_data()==other.get_data(),"mirror whole profile "+signature)
				else:
					var pos:=Vector2i(hat*92,(person*3+[0,3,2].find(row))*72)
					sheet.fill_rect(Rect2i(pos,Vector2i(92,72)),Color("29413b") if (hat+person)%2 else Color("203632"))
					sheet.blend_rect(image,Rect2i(PIVOT-Vector2i(46,65),Vector2i(92,72)),pos)
				# Test the bounds of the actual rotated pixels, including stray feathers
				# or ribbons. Reuse the two orientations across all clothing poses.
				var fallen:=image.duplicate() as Image
				fallen.rotate_90(CLOCKWISE if row>=2 else COUNTERCLOCKWISE)
				var down:=fallen.get_used_rect()
				for index in mounts.size():
					var mount:=mounts[index]
					var box:=down if mount.roll else area
					box.position+=mount.neck-PIVOT
					test.expect(Rect2i(1,1,RAW-2,RAW-2).encloses(box),"head fits cell "+signature+str([index/6,index%6]))
					poses+=1
	test.expect(sheet.save_png("res://shot_library_heads.png")==OK,"headwear contact sheet")
	print("LIBRARYTEST heads=%d collars=%d placements=%d"%[people*choices*4,people*LayeredActor.OUTFITS.size()*24,poses])

func over_shoulder(mount: Dictionary) -> bool:
	# Look at the visible upper chest below the shoulder sampling line. A head
	# can touch the cloth but still be far in front of the supporting shoulder.
	var centre:Vector2i=mount.neck+Vector2i(0,20)
	var weight:=0.0
	var total:=0.0
	for x in range(-42,43):
		var alpha:float=mount.cloth.get_pixelv(centre+Vector2i(x,0)).a
		weight+=alpha*x
		total+=alpha
	return total>0.0 and absf(weight/total)<11.0

func connected(head: Image, mount: Dictionary) -> bool:
	var touch:=0
	for y in range(-5,6):
		for x in range(-7,8):
			var offset:=Vector2i(-y,x)*int(mount.roll) if mount.roll else Vector2i(x,y)
			var fabric:float=mount.cloth.get_pixelv(mount.neck+offset).a
			var skin:=head.get_pixelv(PIVOT+Vector2i(x,y)).a
			if skin>0.5 and fabric>0.5: touch+=1
			if absi(x)<4 and (1.0-skin)*(1.0-fabric)>0.35: return false
	return touch>=8

func attached(face: Image, gear: Image) -> bool:
	var touch:=0
	var area:=gear.get_used_rect()
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			if face.get_pixel(x,y).a>0.45 and gear.get_pixel(x,y).a>0.45: touch+=1
			if touch>=10: return true
	return false

func eyes_clear(bare: Image, dressed: Image, eyes: Rect2i) -> bool:
	for y in range(eyes.position.y,eyes.end.y):
		for x in range(eyes.position.x,eyes.end.x):
			var before:=bare.get_pixel(x,y)
			var after:=dressed.get_pixel(x,y)
			if after.a<before.a-0.1: return false
			if before.a>0.6 and color_rgb(before).distance_to(color_rgb(after))>0.13: return false
	return true

func color_rgb(pixel: Color) -> Vector3:
	return Vector3(pixel.r,pixel.g,pixel.b)

# Same standing, walking and casting frames that are used in the world.
func profiles() -> void:
	var page:=Image.create(5*120,3*124,false,Image.FORMAT_RGBA8)
	var people:=["guyue_civil_3","bai_civil_0","guyue_civil_2"]
	var poses:=[Vector2i(0,0),Vector2i(0,1),Vector2i(0,3),Vector2i(1,1),Vector2i(4,3)]
	for i in people.size():
		var d:=CharacterLibrary.parts(game.population.actors[people[i]].get_appearance())
		var raw:=LayeredActor.sheet(d,RAW)
		for j in poses.size():
			var frame:Vector2i=poses[j]
			var neck:Vector2i=LayeredActor.pose(d.costume,frame.y,frame.x).neck
			var slot:=Rect2i(j*120,i*124,120,124)
			page.fill_rect(slot,Color("243b37") if (i+j)%2 else Color("1b322e"))
			page.blend_rect(raw,Rect2i(frame*RAW+neck-Vector2i(60,61),slot.size),slot.position)
	page.resize(page.get_width()*2,page.get_height()*2,Image.INTERPOLATE_CUBIC)
	test.expect(page.save_png("res://shot_library_profiles.png")==OK,"front and profile posture")
