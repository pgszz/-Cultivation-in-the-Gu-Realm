extends RefCounted

const Geo:=preload("res://scripts/data/FiveRegions.gd")
const Town:=preload("res://scripts/data/TravelSettlements.gd")
var test:=CanonTests.new()
var game:Node
var world:World
var ui:MiniMapUI
var player:Player
var inv:Inventory
var shots:=0

func run(main:Node) -> void:
	game=main
	game.set_process(false)
	test.game=game
	await test.start_character(false)
	world=game.world
	player=game.player
	ui=game.minimap_ui
	inv=game.get_node("/root/Inv")
	var original:Dictionary=game._snapshot().duplicate(true)
	_instant_view()
	_layout()
	_colors()
	_borders()
	_guidance()
	await _chart()
	await _voyage()
	await _migrate(original)
	await _tour()
	await _towns()
	await _field()
	test.expect(game._load_save(original) and not game.visited_sites.has("c_bell") and not game.claimed_camps.has("e_sail") and not game.poi_cd.has("s_woods"),"loading another snapshot clears all remote activity")
	print("FIVE REGIONS shots=",shots," doorways=",World.HOUSE_DATA.size()," sites=",World.EXPLORATION_SITES.size()," towns=",Geo.TOWNS.size())
	print("FIVEREGIONSTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	game.get_tree().quit(0 if test.failures.is_empty() else 1)

func _shot(id:String) -> void:
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image:=game.get_viewport().get_texture().get_image()
	test.expect(image.save_png("res://shot_five_"+id+".png")==OK,"save "+id)
	shots+=1

func _look(place:String) -> void:
	_rest_pointer()
	game.logs.clear()
	game.reaction_events.clear()
	game.last_action_message=""
	game.zone_banner_text=place
	game.zone_banner_time=2
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.camera.force_update_scroll()
	game._update_camera(0)
	world.queue_redraw()
	player.queue_redraw()

func _instant_view() -> void:
	var start:=player.position
	var old_fog:Array=game.fog.explored_on(0).keys()
	var camera:Camera2D=game.camera
	for id:String in ["w_juling","e_xia","n_yin","s_trade"]:
		game.change_layer(0,TerrainLayers.center(Geo.destination(id)),false)
		var center:=camera.get_screen_center_position()
		test.expect(center.distance_to(player.position)<1.0 and (world.camera_pos+world.view_size*0.5).distance_to(center)<1.0,"first frame at arrival uses current camera bounds "+id)
	game.change_layer(0,start,false)
	game.fog.load_data(old_fog)

func _layout() -> void:
	var caption_width:float=game.hud.map_hitbox.size.x
	for layer in 3:
		var limits:=TerrainLayers.cells(layer)
		for at:Vector2i in [limits.position,limits.end-Vector2i.ONE,Vector2i(limits.end.x-1,limits.position.y),Vector2i(limits.position.x,limits.end.y-1)]:
			var caption:=HUD.nearby_caption(layer,at,caption_width)
			var extent:=ThemeDB.fallback_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,12)
			test.expect(caption.ends_with("(%d,%d)"%[at.x,at.y]) and extent.x<=caption_width,"minimap coordinates fit at "+str(at))
	var seen:={}
	var coords:={}
	var counts:={}
	var camps:={}
	for site in World.EXPLORATION_SITES:
		var region:=Geo.region_at(site.pos)
		counts[region]=counts.get(region,0)+1
		if site.kind=="camp": camps[region]=camps.get(region,0)+1
		var at:=TerrainLayers.center(site.pos)
		var frame:=RegionArt.site_frame(site)
		test.expect(frame>=0 and frame<RegionArt.FRAMES.size() and RegionArt.sprite(frame).get_width()>0,"valid illustration for "+site.id)
		test.expect(not seen.has(site.id) and not coords.has(site.pos) and not region.is_empty(),"unique site "+site.id)
		test.expect(not world.collides(at.x,at.y,12) and world.exploration_at(at).get("id")==site.id,"dry survey spot "+site.id)
		if site.has("region"):
			test.expect(region==site.region and site.pos==Geo.destination(site.id) and world.zone_name(world.zone_at(at)).begins_with(WorldLore.REGIONS[region].name),"regional geography "+site.id)
		seen[site.id]=true
		coords[site.pos]=true
	print("FIVE COUNTS regions=",counts," camps=",camps)
	test.expect(counts=={"west":29,"north":21,"south":96,"central":27,"east":30},"regional totals")
	test.expect(camps.size()==5 and Geo.TOWNS.size()==16 and World.HOUSE_DATA.size()==130,"five domains all have supply and shelter")
	for house in World.HOUSE_DATA:
		var pos:Vector2=house.pos+Vector2(0,50)
		test.expect(not seen.has(house.id) and not world.collides(pos.x,pos.y,12) and world.house_at(pos).get("id")==house.id,"real door "+house.id)
		seen[house.id]=true
		if not house.get("travel",false): continue
		var key:=TerrainLayers.cell_at(pos)
		var zone:String={"guyue":"village","bai":"bai","xiong":"xiong"}.get(house.clan,"market_"+house.clan)
		test.expect(Geo.region_at(key)==house.region and world.zone_at(pos)==zone and game.service_available(house.id),"shop has district, occupant, and open door "+house.id)
	for town in Geo.TOWNS:
		test.expect(not Town.connections(town).is_empty(),"real directions from "+town)
		for role in Town.ROLES:
			test.expect(not Town.near_service(town,role).is_empty(),"street "+town+" "+role)
	var central_links:=0
	var eastern_links:=0
	for key:String in CentralContinentData.SITES:
		if Geo.destination("c_"+key)!=Vector2i.MAX: central_links+=1
	for key:String in EasternSeaData.ENTRIES:
		if Geo.destination("e_"+key)!=Vector2i.MAX: eastern_links+=1
	test.expect(central_links==20 and eastern_links==19,"20 surface records in central and 19 in eastern sea")
	for key in Geo.NOTES: test.expect(Geo.EXTRA.has(key) and Geo.EXTRA[key].size()==5,"excerpt named "+key)
	for frame in RegionArt.FRAMES.size():
		var texture:=RegionArt.sprite(frame)
		test.expect(Rect2(Vector2.ZERO,texture.atlas.get_size()).encloses(texture.region) and texture.region.has_area(),"contained sprite "+str(frame))
	for id:String in RegionalTerrain.BAYS:
		var anchor:=Geo.destination(id)
		var clear:=true
		for dx in range(4,11):
			for dy in range(-3,3):
				var q:=anchor+Vector2i(dx,dy)
				var spot:=TerrainLayers.center(q)
				if not world.water_at(spot) or world.collides(spot.x,spot.y,12,true): clear=false
		test.expect(clear and not world.water_at(TerrainLayers.center(anchor)),"dry shore and open bay "+id)
	var rain:=Geo.destination("e_rainbow")
	var bands:={}
	for y in range(-39,40):
		var color:=world.regions.code_at(rain.x+17,rain.y+y)
		if color>=RegionalTerrain.IRIS: bands[color]=true
	test.expect(bands.size()==4,"distinct currents around Rainbow Island")
	test.expect(Geo.destination("c_gate").distance_to(Geo.destination("c_trench"))<65,"the exorcist sect sits near Anzu trench")
	var lake:=Geo.destination("c_longhu")
	test.expect(world.tile_at(lake.x,lake.y)!=GameData.T_WATER and world.tile_at(lake.x-26,lake.y-5)==GameData.T_WATER,"lake island stands out of water")
	var high:=0
	var p:=Geo.destination("c_tianti")
	for y in range(-48,0):
		for x in range(-30,31):
			high=maxi(high,world.blocks.height_at(p+Vector2i(x,y)))
	test.expect(high>=4,"central mountain rises above surrounding land")
	var wet:=0
	for y in range(-560,-480):
		if world.tile_at(767,y)==GameData.T_WATER and world.tile_at(768,y)==GameData.T_WATER: wet+=1
	test.expect(wet>0,"the Luo Tian river flows out of the playable central continent")
	var cotton:=0
	var grass:=0
	var han:=Geo.destination("w_han")
	for x in range(-57,57):
		for y in range(-65,66):
			var code:=world.regions.code_at(han.x+x,han.y+y)
			if x<0 and code==WesternDesertTerrain.COTTON: cotton+=1
			if x>0 and code==WesternDesertTerrain.GRASS: grass+=1
	test.expect(cotton>10 and grass>10,"wire cotton to the west, dagger grass to the east")
	for id:String in ["w_zendu","w_fengsun","w_qinggui","w_baoyue","w_shajing","w_shalang"]:
		var cell:=Geo.destination(id)
		var mark:Vector2i=WesternDesertData.SITES[id.substr(2)].pos
		test.expect(world.regions.code_at(cell.x,cell.y)==world.regions.desert.surface[mark.x+mark.y*WesternDesertTerrain.W],"same desert course on both maps "+id)
	test.expect(Geo.destination("s_woods").x<Geo.destination("huangjin").x and Geo.destination("s_trade").x<Geo.destination("s_woods").x,"merchant caravan heads west")

func _colors() -> void:
	var mismatches:=[]
	var samples:=0
	for i in range(0,GameData.MAP_W*GameData.MAP_H,349):
		var q:=GameData.surface_cell(i)
		var px:=world.minimap_image.get_pixel(q.x-GameData.MAP_MIN.x,q.y-GameData.MAP_MIN.y)
		var expected:=world._minimap_color(q.x,q.y)
		if absf(px.r-expected.r)>0.004 or absf(px.g-expected.g)>0.004 or absf(px.b-expected.b)>0.004:
			if mismatches.size()<10: mismatches.append(q)
		samples+=1
	test.expect(mismatches.is_empty() and samples>13000,"terrain overview and per-cell refresh agree "+str(mismatches))
	print("FIVE COLORS samples=",samples," mismatch=",mismatches)
	for bounds:Rect2i in [GameData.WEST_RECT,GameData.NORTH_RECT,GameData.EAST_RECT,GameData.CENTRAL_RECT]:
		var tones:={}
		for y in range(bounds.position.y,bounds.end.y,21):
			for x in range(bounds.position.x,bounds.end.x,18):
				tones[world.atlas_light[GameData.surface_index(x,y)]]=true
		test.expect(tones.size()>75,"atlas has graded relief, not just flat biomes at "+str(bounds.position))
		print("FIVE TONES ",bounds.position," shades=",tones.size())
	var sea:Image=world.ground_tiles[RegionalTerrain.FIRST+RegionalTerrain.DEEP]
	var seam:=0.0
	var inner:=0.0
	var n:=sea.get_width()
	for j in n:
		seam+=absf(sea.get_pixel(0,j).b-sea.get_pixel(n-1,j).b)+absf(sea.get_pixel(j,0).b-sea.get_pixel(j,n-1).b)
		for k in range(1,n,11):
			inner+=absf(sea.get_pixel(k,j).b-sea.get_pixel(k-1,j).b)+absf(sea.get_pixel(j,k).b-sea.get_pixel(j,k-1).b)
	var ratio:=seam*range(1,n,11).size()/maxf(0.001,inner)
	print("FIVE WATER seam_vs_sample=",ratio)
	test.expect(n==256 and inner>0 and ratio<1.75,"ocean tile boundary is continuous and textured")
	for special in [RegionArt.TETHER,RegionArt.FISH_RACK,RegionArt.SLED]:
		test.expect(RegionArt.sprite(special).atlas==RegionArt.NORTH_HOUSES,"northern camp furnishing "+str(special))
	for index in range(RegionArt.PRAIRIE_START,RegionArt.PRAIRIE_START+16):
		var sprite:=RegionArt.sprite(index)
		test.expect(sprite.atlas==RegionArt.PRAIRIE and Rect2(Vector2.ZERO,sprite.atlas.get_size()).encloses(sprite.region),"prairie frame inside sheet "+str(index))

func _river_views() -> void:
	var terrain:=world.south_terrain
	var tile:=GameData.TILE
	var base:=Image.create(tile,tile,false,Image.FORMAT_RGBA8)
	var saved_status:=player.status.duplicate()
	for junction in SouthTerrain.JUNCTIONS:
		var cell:Vector2i=junction.cell
		var red:=0
		var second:=0
		var chart:={}
		for y in range(-6,7):
			for x in range(-6,7):
				var at:=cell+Vector2i(x,y)
				if world.tile_at(at.x,at.y)!=GameData.T_WATER: continue
				chart[world.minimap_image.get_pixelv(at-GameData.MAP_MIN).to_rgba32()]=true
				base.fill(Color("4b9d88"))
				terrain.paint_water(base,Vector2i.ZERO,at)
				var c:=base.get_pixel(tile/2,tile/2)
				if c.r>c.g+0.10: red+=1
				if junction.mask==(SouthTerrain.RED|SouthTerrain.BLUE):
					if c.b>c.r+0.28: second+=1
				elif c.r>c.b+0.18 and c.g>=c.r-0.06: second+=1
		test.expect(chart.size()>8,"river junction has the same two streams and mixed shades on the chart "+str(cell))
		test.expect(red>8 and second>8,"two flowing river colors at "+str(cell)+" "+str([red,second]))
		var clear:=0
		var outside:=0
		var edge:int=junction.radius+12
		for dy in range(-edge,edge+1):
			for dx in range(-edge,edge+1):
				if maxi(absi(dx),absi(dy))<=int(junction.radius): continue
				var at:=cell+Vector2i(dx,dy)
				var flags:=terrain.rivers[GameData.surface_index(at.x,at.y)]
				if flags!=junction.mask or world.tile_at(at.x,at.y)!=GameData.T_WATER: continue
				base.fill(Color.TRANSPARENT)
				terrain.paint_water(base,Vector2i.ZERO,at)
				outside+=1
				if base.get_pixel(tile/2,tile/2).a<0.50: clear+=1
		test.expect(clear==0 and (cell.x<0 or outside>0),"no missing tint outside meeting pools "+str(cell)+" "+str([outside,clear]))
		player.position=TerrainLayers.center(cell)
		game.update_water_state(false)
		game.fog.reveal(player.position,game.fog.radius_world())
		_look("南疆 · 三江群山")
		await _shot("flow_blue" if cell.x<0 else "flow_yellow")
	player.status.merge(saved_status,true)

func _borders() -> void:
	var starts:={}
	for key:int in world.road_tiles:
		var c:=GameData.surface_cell(key)
		if c.x in [-384,768] or (c.y in [-896,-384] and c.x> -374 and c.x<758):
			var axis:=Vector2i.RIGHT if c.x in [-384,768] else Vector2i.DOWN
			var lhs:=Geo.region_at(c-axis)
			var rhs:=Geo.region_at(c)
			if lhs==rhs or starts.has(lhs+rhs): continue
			var clear:=true
			for offset in range(-3,4):
				var q:=TerrainLayers.center(c+axis*offset)
				if world.collides(q.x,q.y,12,true): clear=false
			if clear: starts[lhs+rhs]=[c,axis,lhs,rhs]
	test.expect(starts.size()==8,"all eight adjacent borders have a physical crossing "+str(starts.keys()))
	for step:Array in starts.values():
		var p:Vector2i=step[0]
		var axis:Vector2i=step[1]
		var ok:=true
		for rank_value in [0,1,2,3,4,5]:
			player.rank=rank_value
			for j in range(-3,4):
				var c:=p+axis*j
				player.position=TerrainLayers.center(c)
				var factors:Array=PlayerStatus.movement(game,Vector2(axis)).factors
				var wall:=factors.filter(func(f): return f[0].ends_with("界壁"))
				if absi(j)<=2:
					var name:String=WorldLore.REGIONS[step[2] if j<0 else step[3]].wall
					if wall.size()!=1 or wall[0][0]!=name or not is_equal_approx(wall[0][1],0.85-0.08*rank_value): ok=false
				elif not wall.is_empty(): ok=false
		player.rank=0
		player.position=TerrainLayers.center(p-3*axis)
		for dir in [1,-1]:
			for j in 6:
				world.move_body(player,32*dir*axis.x,32*dir*axis.y,player.radius)
			if not player.position.is_equal_approx(TerrainLayers.center(p+axis*3*dir)): ok=false
		test.expect(ok,"two-way physical crossing and a single rank penalty "+step[2]+" / "+step[3])

func _guidance() -> void:
	var route:=world.travel_guide
	var destination:=TerrainLayers.center(Geo.destination("c_bell"))
	game.set_waypoint(destination,"铜铃关",false)
	var started:=Time.get_ticks_msec()
	var begin:=TerrainLayers.center(Geo.destination("e_horn"))
	player.position=begin
	var known:Array=game.fog.explored_on(0).keys()
	var ok:=route.update(game)
	print("FIVE GUIDE build_ms=",Time.get_ticks_msec()-started," network=",route.road_count," path=",route.path.size()," roads=",world.road_tiles.size())
	test.expect(ok and route.water_passage and route.path.size()>200 and route.path[0]==begin and route.path[-1]==destination,"remote sailing guide reaches the land crossing")
	var total:=0
	for site in World.EXPLORATION_SITES:
		if site.id=="c_bell": continue
		player.position=TerrainLayers.center(site.pos)
		ok=route.update(game)
		test.expect(ok and route.path[route.cursor].distance_to(player.position)<=54 and route.path[-1]==destination,"map route rejoins a connected crossing from "+site.id)
		if ok: total+=1
	print("FIVE GUIDE connections=",total," ms=",Time.get_ticks_msec()-started)
	for house in World.HOUSE_DATA:
		var door:=MapPlaces.doorway(house)
		player.position=door.target
		ok=route.update(game)
		test.expect(ok and route.path[route.cursor].distance_to(player.position)<=54 and route.path[-1]==destination,"linked from real door "+house.id)
	for pair in [["w_dawn","e_horn"],["w_moon","e_brocade"],["n_yin","s_trade"],["e_bumpy","e_grill"],["c_dijun","e_qi"]]:
		var target:=TerrainLayers.center(Geo.destination(pair[1]))
		game.set_waypoint(target,pair[1],false)
		player.position=TerrainLayers.center(Geo.destination(pair[0]))
		ok=route.update(game)
		var crossed_sea:=false
		if ok:
			var steps:=route.path.size()
			for j in range(1,steps):
				var d:=route.path[j]-player.position
				if d.length()>46:
					ok=false
					break
				world.move_body(player,d.x,d.y,player.radius)
				if player.position.distance_to(route.path[j])>0.1:
					print("FIVE GUIDE BLOCK ",pair," at=",TerrainLayers.cell_at(player.position)," to=",TerrainLayers.cell_at(route.path[j]))
					ok=false
					break
				if world.water_at(player.position):
					if not world.sailing_at(player.position):
						ok=false
						break
					crossed_sea=true
				if j%7==0 and j+12<steps and (not route.update(game) or absi(route.cursor-j)>1):
					ok=false
					break
			print("FIVE WALK ",pair," length=",steps," sailed=",crossed_sea)
		test.expect(ok and player.position.distance_to(target)<1 and not route.update(game) and game.waypoint_guidance().arrived,"every corridor step uses physical collision for "+str(pair))
	test.expect(game.fog.explored_on(0).keys()==known,"guidance does not reveal the map")
	game.clear_waypoint(false)
	test.expect(route.path.is_empty() and not route.update(game),"cancel clears active route")

func _rest_pointer() -> void:
	var motion:=InputEventMouseMotion.new()
	motion.position=game.get_viewport_rect().size-Vector2(6,6)
	game.get_viewport().push_input(motion,true)

func _chart() -> void:
	player.position=TerrainLayers.center(Vector2i(16,33))
	# 从外域试走回到古月寨，先结算脚下正常视野。打开山志不能额外探明任何格子。
	game.fog.reveal(player.position,game.fog.radius_world())
	var origin:=player.position
	var known:Array=game.fog.explored_on(0).keys()
	game.clear_waypoint(false)
	await test.key(KEY_M)
	await test.click(ui.nav_buttons.world)
	var chart:=ui.world_atlas
	var directory:=ui.world_directory
	for section in [["south",ui.southern,96],["north",ui.northern,21],["central",ui.central,27],["west",ui.western,29],["east",ui.eastern,30]]:
		ui.set_mode(section[0])
		var field:Button=section[1].find_child("FieldChart",true,false)
		await game.get_tree().process_frame
		test.expect(field.is_visible_in_tree() and game.get_viewport_rect().encloses(field.get_global_rect()),"territory chart button "+section[0])
		await test.click(field)
		var items:=directory.ordered.filter(func(button): return button.visible)
		test.expect(ui.mode=="world" and chart.selected==section[0] and items.size()==section[2] and items.all(func(button): return button.get_meta("entry").region==section[0]),"all landings reachable from "+section[0])
		if section[0]=="east":
			directory.category.select(WorldDirectory.UNSEEN)
			directory.refresh()
			test.expect(directory.ordered.filter(func(button): return button.visible).size()==30,"all thirty unvisited eastern destinations")
			directory.category.select(WorldDirectory.VISITED)
			directory.refresh()
			test.expect(directory.ordered.all(func(button): return not button.visible),"travel without E does not count")
		if section[0]=="central":
			_rest_pointer()
			await _shot("province")
	directory.category.select(WorldDirectory.ALL)
	await test.click(ui.chart_fit)
	chart.selected="south"
	ui.refresh()
	_rest_pointer()
	await _shot("overview")
	test.expect(chart.chart.size.x>300 and chart.region_counts.size()==5 and not chart.hit_points.is_empty(),"surface overview draws actual terrain and markers")
	await _map_filters(directory,chart)
	await test.click(ui.art_button)
	await _shot("painting")
	test.expect(chart.painted and chart.regions.size()==5,"painted alternative")
	await test.click(ui.art_button)
	await test.click(ui.route_switch)
	test.expect(not chart.routes,"optional route lines")
	await test.click(ui.route_switch)
	var anchor:=chart.panel.get_center()+Vector2(30,5)
	var cell:=chart._cell(anchor)
	await test.pointer(chart.global_position+anchor,MOUSE_BUTTON_WHEEL_UP)
	test.expect(chart.zoom>1 and chart._cell(anchor).distance_to(cell)<0.1,"overview zoom anchors cursor")
	await test.click(ui.chart_fit)
	var pressed:=false
	for point in chart.hit_points:
		if point.site.id!="w_shalang": continue
		await test.pointer(chart.global_position+point.at,MOUSE_BUTTON_LEFT)
		pressed=chart.chosen.get("id")=="w_shalang"
		break
	test.expect(pressed and ui.world_actions.is_visible_in_tree() and game.waypoint==Vector2.ZERO,"preview market before setting a waypoint")
	if pressed: await test.click(ui.site_close)
	await game.get_tree().process_frame
	var label_chosen:=false
	for label in chart.hit_labels:
		if label.site.id=="w_shalang": continue
		var wanted:String=label.site.id
		await test.pointer(chart.global_position+label.rect.get_center(),MOUSE_BUTTON_LEFT)
		label_chosen=chart.chosen.get("id")==wanted
		break
	test.expect(label_chosen,"printed map label is a click target")
	ui.set_mode("north")
	ui.set_mode("world")
	test.expect(chart.chosen.is_empty() and not ui.world_actions.visible and chart.selected=="north","regional charts clear stale point actions")
	await test.click(ui.chart_self)
	test.expect(chart.zoom>=3.0 and chart.focus.distance_to(player.position/GameData.TILE)<1.0,"find current position")
	var dir:=ui.world_directory
	var total:=dir.entries.filter(func(row): return row.site!="")
	test.expect(total.size()==World.EXPLORATION_SITES.size(),"each survey point indexed once")
	var indexed:={}
	for record in total: indexed[record.site]=true
	for site in World.EXPLORATION_SITES:
		var fact:=Geo.provenance(site)
		test.expect(indexed.has(site.id) and fact.size()==2 and not str(fact[0]).is_empty(),"geography excerpt and lookup "+site.id)
	print("FIVE DIRECTORY all=",dir.entries.size()," book=",dir.entries.filter(func(row): return row.kind!=WorldDirectory.GAME).size()," field=",indexed.size())
	for sample in [[WorldDirectory.MARKET,17,"香料铺","w_shalang"],[WorldDirectory.CAMP,28,"海棠渡","s_tide"],[WorldDirectory.SURVEY,203,"东麓竹坳","bamboo_hollow"]]:
		dir.category.select(sample[0])
		dir.search.clear()
		dir.refresh()
		test.expect(dir.ordered.filter(func(button): return button.visible).size()==sample[1],"field filter "+str(sample[0]))
		dir.search.text="沙狼城香料铺" if sample[2]=="香料铺" else sample[2]
		dir.refresh()
		dir.search.text_submitted.emit(dir.search.text)
		test.expect(chart.chosen.get("id")==sample[3],"locate by survey or storefront "+sample[3])
		if sample[0]==WorldDirectory.CAMP: await _shot("supplies")
	await _buildings(dir,chart)
	dir.search.clear()
	dir.category.select(WorldDirectory.ALL)
	for key:String in Geo.EXTRA:
		dir.search.text=Geo.EXTRA[key][0]
		dir.refresh()
		dir.search.text_submitted.emit(dir.search.text)
		test.expect(ui.mode=="world" and chart.chosen.get("id")==key and ui.info.text.contains(Geo.EXTRA[key][4] if Geo.EXTRA[key].size()==5 else "游戏原创"),"directory finds annotated location "+key)
	await _shot("route")
	test.expect(player.position==origin and game.fog.explored_on(0).keys()==known and game.waypoint==Vector2.ZERO,"chart never moves or reveals")
	await test.click(ui.site_mark)
	test.expect(ui.mode=="local" and game.waypoint==TerrainLayers.center(Geo.destination("e_horn")),"new site marker matches landing")
	var route:=world.travel_guide
	test.expect(route.update(game) and ui.guide_button.is_visible_in_tree() and ui.info.text.contains("沿路"),"regional flag starts surface guidance")
	await test.click(ui.guide_button)
	test.expect(not route.update(game) and ui.info.text.contains("直线"),"direct bearing remains available")
	await test.click(ui.guide_button)
	await test.click(ui.nav_buttons.world)
	await test.click(ui.chart_fit)
	_rest_pointer()
	await _shot("guided_chart")
	test.expect(route.update(game) and game.waypoint_guidance().route.steps>1000,"restoring the guide preserves the original landing")
	ui.focus_player()
	_rest_pointer()
	await _shot("guided_local")
	test.expect(game.fog.explored_on(0).keys()==known and player.position==origin,"guided chart and local view leave fog and player intact")
	game.journal.close()
	_look("沿途指引")
	await _shot("guided_walk")
	await test.key(KEY_M)
	for sample in [["c_dijun","central","dijun"],["c_longhu","central","dragon"],["w_shalang","west","shalang"],["e_xia","east","xia"],["e_mirror","east","mirror"]]:
		ui._open_entry(sample[1],sample[2])
		var button:Button={"central":ui.central.mark_button,"west":ui.western.mark_button,"east":ui.eastern.mark_button}[sample[1]]
		await game.get_tree().process_frame
		test.expect(button.is_visible_in_tree() and game.get_viewport_rect().encloses(button.get_global_rect()),"visible mark button "+sample[0])
		await _shot("atlas_"+sample[0])
		if sample[0]=="w_shalang":
			var previous:Vector2=game.waypoint
			var tmp:String=game.SAVE_PATH+".tmp"
			test.expect(DirAccess.make_dir_recursive_absolute(tmp)==OK,"isolate failure at temp save")
			await test.click(button)
			test.expect(ui.mode=="west" and ui.western.map.selected=="shalang" and game.waypoint==previous and game.journal.footer.text.contains("失败"),"failed mark keeps old navigation and view")
			DirAccess.remove_absolute(tmp)
		await test.click(button)
		test.expect(game.waypoint==TerrainLayers.center(Geo.destination(sample[0])) and game.waypoint_layer==0 and ui.mode=="local","chart marks "+sample[0])
	ui._open_entry("east","spring")
	test.expect(not ui.eastern.mark_button.visible,"no entry to unlocated blessed land")
	for key:String in CentralContinentData.SITES:
		if CentralContinentData.SITES[key].has("pos"): continue
		ui._open_entry("central",key)
		test.expect(not ui.central.mark_button.visible,"secret location stays secret")
	test.expect(game.fog.explored_on(0).keys()==known and player.position==origin,"five charts leave fog and player intact")
	game.journal.close()
	game.clear_waypoint(false)

func _voyage() -> void:
	for id:String in RegionalTerrain.BAYS:
		var start:=TerrainLayers.center(Geo.destination(id))
		player.position=start
		game.update_water_state(false)
		test.expect(not player.swimming and not world.sailing_at(start),"begin on dry beacon "+id)
		var max_error:=0.0
		for direction in [1,-1]:
			for step in 7:
				world.move_body(player,32*direction,0,player.radius)
				game.update_water_state(false)
				# 每步拆成数次浮点碰撞。逐格检查脚位，位置误差阈值与跨域试走一致。
				var offset:=step+1 if direction==1 else 6-step
				var expected:=start+Vector2(32*offset,0)
				var distance:=player.position.distance_to(expected)
				max_error=maxf(max_error,distance)
				var sailed:=offset>=4
				var tag:="%s dir=%d offset=%d"%[id,direction,offset]
				test.expect(distance<0.1 and TerrainLayers.cell_at(expected)==TerrainLayers.cell_at(player.position),"bay location "+tag)
				test.expect(world.sailing_at(player.position)==sailed and player.swimming==sailed and world.water_at(player.position)==sailed,"bay boarding "+tag)
		print("FIVE BAY ",id," max_offset_px=",max_error," returned=",TerrainLayers.cell_at(player.position)==Geo.destination(id))
	var eye:=Geo.destination("e_qi")+Vector2i(0,43)
	var air:=TerrainLayers.center(eye)
	test.expect(world.tile_at(eye.x,eye.y)==GameData.T_GALE and world.collides(air.x,air.y,12,true) and not world.water_at(air) and not world.sailing_at(air),"the Qi Sea vortex is air, a boat cannot enter it")
	var rim:=eye
	while world.tile_at(rim.x,rim.y)==GameData.T_GALE: rim+=Vector2i.UP
	player.position=TerrainLayers.center(rim)
	game.update_water_state(false)
	var before:=player.position
	world.move_body(player,0,32,player.radius)
	test.expect(world.sailing_at(before) and TerrainLayers.cell_at(player.position)==rim and world.interaction_prompt(player.position).contains("气流"),"ship stops at actual wind edge")
	game.fog.reveal(player.position,game.fog.radius_world())
	_look("东海 · 气海北缘")
	await _shot("qi_rim")
	var island:=Geo.destination("e_sail")
	var land:=Vector2i.MAX
	for x in range(island.x+3,island.x+130):
		if world.tile_at(x,island.y)==GameData.T_WATER and world.tile_at(x-1,island.y)==GameData.T_GRASS:
			land=Vector2i(x-1,island.y)
			break
	test.expect(land!=Vector2i.MAX,"exposed east beach")
	if land==Vector2i.MAX: return
	player.position=TerrainLayers.center(land)
	game.update_water_state(false)
	test.expect(not player.swimming and not world.sailing_at(player.position),"dry dock")
	player.status.burn=1.0
	player.status.wet=0.0
	world.move_body(player,32,0,12)
	game.update_water_state()
	test.expect(player.status.burn==1 and player.status.wet==0,"boarding a dry deck does not extinguish burns or add wet status")
	player.status.burn=0.0
	var here:=player.position
	var cell:=TerrainLayers.cell_at(here)
	var move:=PlayerStatus.movement(game,Vector2.RIGHT)
	test.expect(player.swimming and world.sailing_at(here) and move.factors.has(["东海行舟",1.65]) and not game.can_meditate(),"automatic vessel at waterline")
	game.fog.reveal(here,game.fog.radius_world())
	_look("东海 · 沿岸行舟")
	await _shot("coast")
	test.expect(game.save_game() and game._load_save() and player.position==here and player.swimming and world.sailing_at(here),"load returns to vessel")
	world.environment.react_cell(game,cell,{"gu_id":"frost_midge"})
	game.update_water_state(false)
	test.expect(not world.sailing_at(here) and not player.swimming and world.water_speed(here)==0.9,"ice cancels vessel")
	world.environment.load_data({})
	game.update_water_state(false)
	test.expect(world.sailing_at(here),"thaw restores vessel")
	world.move_body(player,-32,0,12)
	game.update_water_state()
	test.expect(not player.swimming and player.position==TerrainLayers.center(land),"actual shore exit")
	for x in range(0,100):
		var p:=TerrainLayers.center(Geo.destination("e_current")+Vector2i(10+x,0))
		if not world.sailing_at(p): continue
		player.position=p
		game.update_water_state(false)
		game.fog.reveal(p,game.fog.radius_world())
		player.dir=PI
		_look("东海 · 乱流海域")
		await _shot("ship")
		break
	player.dir=0

func _migrate(original:Dictionary) -> void:
	var fog:FogOfWar=game.fog
	var sample:=[]
	for i in range(0,20000,2):
		sample.append(i)
		sample.append(i+1)
	sample.append(29999)
	sample.append(FogOfWar.SURFACE_SIZE-1)
	fog.load_data(sample)
	var compressed:Dictionary=game._snapshot()
	test.expect(compressed.explored.is_empty() and compressed.explored_runs==[0,20000,29999,1,FogOfWar.SURFACE_SIZE-1,1],"large fog keeps exact disjoint runs")
	fog.load_data([])
	fog.load_surface(JSON.parse_string(JSON.stringify(compressed)))
	test.expect(fog.explored.keys()==sample and not fog.explored.has(20000),"compact fog survives JSON and does not fill a gap")
	test.expect(not FogOfWar.valid_runs([0,4,2,10]) and not FogOfWar.valid_runs([0,FogOfWar.SURFACE_SIZE+1]) and not FogOfWar.valid_runs([15]),"invalid runs are rejected")
	var source:=original.duplicate(true)
	var oldcell:Vector2i=RegionMigration.OLD_NORTH.position+NorthernPlainsData.SITES.yueya.at
	var north:=Geo.destination("yueya")
	var target:=TerrainLayers.center(north)
	var old:=TerrainLayers.center(oldcell)
	var north_id:Vector2i=NorthernPlainsData.SITES.yueya.at
	var south_id:=Vector2i(16,32)-RegionMigration.OLD_NORTH.position
	var original_key:="%d:%d:%d"%[0,oldcell.x,oldcell.y]
	var key:="%d:%d:%d"%[0,north.x,north.y]
	source.map_version=10
	source.map_width=1152
	source.position=[old.x+2,old.y+3]
	source.waypoint=[old.x,old.y]
	source.waypoint_name="月牙湖行营"
	source.waypoint_layer=0
	source.map_pins=[{"x":old.x,"y":old.y,"name":"湖畔"}]
	source.ground_drops=[{"area":"layer:0","x":old.x,"y":old.y,"items":{"timber":3}}]
	source.explored=[north_id.x+north_id.y*1152,south_id.x+south_id.y*1152,1152*1472]
	source.claimed_camps={"yueya":true}
	source.visited_sites={"yueya":true}
	source.environment={original_key:{"wet":4.0,"layer":0,"x":oldcell.x,"y":oldcell.y,"frost":0.0,"split":false,"rock":"","object":"","tick":0.0,"burn":0.0,"heat":0.0}}
	source.terrain_layers={"damage":{original_key+":0":38.0,"1:8:14:1":25.0}}
	var oldtile:="tile:%d:%d"%[oldcell.x,oldcell.y]
	var tile:="tile:%d:%d"%[north.x,north.y]
	source.world_damage={oldtile:42.0}
	source.world_salvaged=[oldtile]
	source.wood_impacts={oldtile:1}
	var converted:=RegionMigration.snapshot(source)
	test.expect(converted.world_damage.has(tile) and converted.world_salvaged==[tile] and converted.wood_impacts.has(tile) and converted.terrain_layers.damage.has(key+":0") and converted.terrain_layers.damage.has("1:8:14:1"),"surface breakage and tunnel keys migrate only on surface")
	test.expect(converted.environment.has(key) and converted.environment[key].y==north.y and source.environment.has(original_key) and source.position==[old.x+2,old.y+3],"migration is non-mutating")
	test.expect(game._load_save(source) and player.position==target+Vector2(2,3) and game.waypoint==target and game.claimed_camps.has("yueya"),"version ten northern traveler preserves progress")
	test.expect(game.fog.discovered(target) and not game.fog.discovered(old) and game.fog.discovered(TerrainLayers.center(Vector2i(16,32))),"fog has exact north and south coords")
	var pins:=ui.save_pins()
	test.expect(pins.size()==1 and Vector2(pins[0].x,pins[0].y)==target and game.ground_drops.piles().get(target,{}).get("timber")==3 and world.environment.cells.has(key),"v10 personal pin, loose cargo, and weather")
	test.expect(game.save_game() and game._load_save() and player.position==target+Vector2(2,3) and game.waypoint==target and not game.claim_camp_supplies("yueya"),"current snapshot cannot double-shift or duplicate supply")
	var indoor:=Vector2(1152*32+2048,1024)+Vector2(0,104)
	source.position=[indoor.x,indoor.y]
	source.house_id="home"
	source.ground_drops=[{"area":"house:home","x":indoor.x,"y":indoor.y,"items":{"timber":3}}]
	var shifted:=HouseInterior.ORIGIN+Vector2(0,104)
	test.expect(game._load_save(source) and world.in_interior and player.position==shifted and game.ground_drops.piles().get(shifted,{}).get("timber")==3,"old indoor position and items share a room-local offset")
	test.expect(game._load_save(original) and not world.in_interior,"restore initial profile")

func _tour() -> void:
	var tmp:String=game.SAVE_PATH+".tmp"
	var log_count:=0
	for site in World.EXPLORATION_SITES:
		if not site.has("region"): continue
		player.position=TerrainLayers.center(site.pos)
		game.update_water_state(false)
		var id:String=site.id
		var supplies:bool=site.kind in ["timber","rubble"]
		var before:=inv.get_item_count(site.kind) if supplies else 0
		if id=="s_woods":
			test.expect(DirAccess.make_dir_recursive_absolute(tmp)==OK,"block collection save")
			game._try_poi_interact()
			test.expect(not game.visited_sites.has(id) and not game.poi_cd.has(id) and inv.get_item_count(site.kind)==before,"failed harvest keeps amount and discovery unchanged")
			DirAccess.remove_absolute(tmp)
		await test.key(KEY_E)
		test.expect(game.visited_sites.has(id),"survey via E "+id)
		if supplies:
			test.expect(game.poi_cd.get(id,0)>0 and inv.get_item_count(site.kind)==before+3,"harvest "+id)
			game._try_poi_interact()
			test.expect(inv.get_item_count(site.kind)==before+3,"no double harvest "+id)
		if site.kind=="camp":
			var panel:VillageUI=game.village_ui
			test.expect(panel.visible and panel.banner.visible and panel.camp_claim!=null and panel.banner.icon==RegionArt.sprite(RegionArt.site_frame(site)),"discover travel camp "+id)
			if not panel.visible: continue
			if id=="e_sail":
				test.expect(DirAccess.make_dir_recursive_absolute(tmp)==OK,"block camp save")
				test.expect(not game.claim_camp_supplies(id) and not game.claimed_camps.has(id),"failed camp claim can be retried")
				DirAccess.remove_absolute(tmp)
				await _shot("harbour_camp")
			await test.click(panel.camp_claim)
			test.expect(game.claimed_camps.has(id) and not game.claim_camp_supplies(id),"one pack per camp "+id)
			panel.close()
		log_count+=1
	test.expect(log_count==Geo.sites().size() and game._load_save() and game.claimed_camps.has("e_sail") and game.poi_cd.get("s_woods",0)>0 and game.visited_sites.has("w_moon"),"all new stops retained on disk")

func _towns() -> void:
	var panel:VillageUI=game.village_ui
	var failure_path:String=game.SAVE_PATH+".tmp"
	player.crystals=200
	inv.items={}
	var rooms:=0
	var fixtures:={}
	var buildings:={}
	for house:Dictionary in Town.by_id().values():
		var facade:=PaintedArt.prop("house","house:"+house.id)
		var key:=facade.atlas.resource_path+str(facade.region)
		test.expect(not buildings.has(key) and facade==RegionArt.sprite(house.art) and Rect2(Vector2.ZERO,facade.atlas.get_size()).encloses(facade.region),"distinct facade for district and service "+house.id)
		buildings[key]=house.id
		var outside:Vector2=house.pos+Vector2(0,50)
		player.position=outside
		await test.key(KEY_E)
		test.expect(world.in_interior and game.current_house_id==house.id and game.residents[house.id].visible,"enter using E "+house.id)
		if not world.in_interior: continue
		rooms+=1
		test.expect(game.camera.get_screen_center_position().distance_to(HouseInterior.ORIGIN)<1,"camera inside "+house.id)
		player.position=HouseInterior.ORIGIN+Vector2(144,-36)
		var counter:=RegionArt.counter(house.region,house.service)
		var first:=not fixtures.has(counter)
		fixtures[counter]=true
		if first or house.id in ["road_w_shalang_shop","road_e_sail_inn"]:
			_look(house.name)
			await _shot("room_"+house.id)
		await test.key(KEY_E)
		test.expect(panel.visible and panel.mode==house.id and panel.banner.visible and panel.banner.region==house.region and panel.travel_tools.visible,"at the correct counter "+house.id)
		var expected:Texture2D=load("res://assets/living/counters.png") if house.get("annex",false) else RegionArt.COUNTERS
		test.expect(panel.banner.icon==counter and counter.atlas==expected,"counter illustration follows the street, room and service "+house.id)
		if first: await _shot("counter_"+house.region+"_"+house.service)
		if not panel.visible:
			game.exit_house(false)
			continue
		await game.get_tree().process_frame
		test.expect(game.get_viewport_rect().encloses(panel.panel.get_global_rect()),"service fits "+house.id)
		var price:=player.crystals
		if house.service=="shop":
			var count:=inv.get_item_count("moon_petals")
			var stock:=Town.stock(house.id)
			var goods:Button=panel.supply_buttons.moon_petals
			test.expect(panel.gu_buttons.is_empty() and not panel.shop_filter.visible and panel.supply_buttons.size()==stock.size() and goods.text.contains("×10"),"local supply filter "+house.id)
			if house.id=="road_e_sail_shop":
				for q in ["碎石","碎石髓","炭蜜","寒露"]:
					panel.supplies_search.text=q
					panel.supplies_search.text_changed.emit(q)
					var results:=panel.actions.get_children().filter(func(row):return row.visible)
					if q=="碎石": test.expect(results.is_empty() and panel.no_goods.visible,"fish market has Gu feed but no rubble")
					else: test.expect(results.size()==1 and results[0].get_meta("supply_name").begins_with(q),"item match "+q)
			panel.supplies_search.text="月兰花瓣"
			panel.supplies_search.text_changed.emit("月兰花瓣")
			if house.id=="road_w_shalang_shop":
				test.expect(DirAccess.make_dir_recursive_absolute(failure_path)==OK,"block purchase save")
				await test.click(goods)
				test.expect(player.crystals==price and inv.get_item_count("moon_petals")==count and panel.message.text.contains("失败"),"purchase refund after failed save")
				DirAccess.remove_absolute(failure_path)
			await test.click(goods)
			test.expect(player.crystals==price-1 and inv.get_item_count("moon_petals")==count+10 and not game.buy_supply("moon_petals",0),"honest pack size and charge "+house.id)
			inv.remove_item("moon_petals",10)
			panel.supplies_search.clear()
			panel.supplies_search.text_changed.emit("")
			if house.id=="road_w_shalang_shop":
				await _shot("shop")
				var resident:Npc=game.residents[house.id]
				resident.hostile=true
				test.expect(not game.service_available(house.id) and not game.buy_supply("bandage",1),"hostility denies service")
				resident.hostile=false
			if house.id=="road_e_xia_shop":
				test.expect(game.save_game() and game._load_save() and game.current_house_id==house.id and player.position==HouseInterior.ORIGIN+Vector2(144,-36),"restore remote indoor position from disk")
		elif house.service=="clinic":
			player.body.reset_full()
			player.body.apply_hit("eye_l",100)
			await test.click(panel.clinic_button)
			test.expect(player.crystals==price-2 and player.body.total_bleed_rate()==0 and player.body.parts.eye_l.destroyed,"bandage without instant regrowth "+house.id)
			player.body.reset_full()
		elif house.service=="inn":
			test.expect(not panel.supplies_search.visible and panel.supply_buttons.has("bandage"),"inn supplies "+house.id)
		await test.click(panel.local_roads)
		var target:=Town.near_service(house.clan,"atelier" if house.service=="tea" else "tea")
		test.expect(panel.mode=="directions" and panel.direction_buttons.has(target.id) and panel.direction_buttons.size()>3,"all local and outgoing options "+house.id)
		if panel.direction_buttons.has(target.id):
			if house.id=="road_e_sail_inn": await _shot("directions")
			await game.get_tree().process_frame
			panel.action_scroll.ensure_control_visible(panel.direction_buttons[target.id])
			await RenderingServer.frame_post_draw
			panel.action_scroll.ensure_control_visible(panel.direction_buttons[target.id])
			await test.click(panel.direction_buttons[target.id])
			test.expect(game.waypoint==target.pos+Vector2(0,40),"street points to real door "+house.id)
		panel.close()
		if house.id=="road_e_sail_shop": await _repair_counter()
		player.position=HouseInterior.ORIGIN+Vector2(0,174)
		await test.key(KEY_E)
		test.expect(not world.in_interior and player.position==outside and game.camera.get_screen_center_position().distance_to(outside)<1,"return to original approach and camera "+house.id)
		if world.in_interior: game.exit_house(false)
	test.expect(rooms==105 and fixtures.size()==30,"every new room was visited and all regional counters shown")
	game.clear_waypoint(false)
	var remote:=Town.near_service("e_sail","shop")
	var owner:Npc=game.residents[remote.id]
	owner.dead=true
	test.expect(not game.service_available(remote.id) and game.service_available("road_e_lantern_shop"),"death affects one market only")
	var wall:=Town.near_service("w_han","inn")
	var damage_id:String="house:"+wall.id
	game.strike_world(wall.pos,180,99999,"none",Vector2.ZERO,-1,false,damage_id,false)
	test.expect(world.destruction.broken(damage_id) and not world.entrance_open(wall.id) and game.save_game() and game._load_save() and not game.service_available(remote.id) and not world.entrance_open(wall.id),"distant building damage and death persist independently")

func _repair_counter() -> void:
	var inside:HouseInterior=world.interior
	var owner:="interior:road_e_sail_shop:"
	var desk:=owner+"desk"
	var north:=owner+"wall_n"
	var neighbour:="interior:road_e_sail_clinic:desk"
	var d:=world.destruction
	var desk_at:=HouseInterior.ORIGIN+HouseInterior.FIXTURES.desk.get_center()
	var gap:=HouseInterior.ORIGIN+Vector2(0,-204)
	var nearby_hp:=d.health(neighbour)
	test.expect(inside.collides_at(desk_at,12) and inside.collides_at(gap,12),"fish counter and mural wall are solid")
	game.strike_world(desk_at,1,9999,"none",Vector2.ZERO,-1,false,desk,false)
	game.strike_world(gap,1,258,"none",Vector2.ZERO,-1,false,north,false)
	game.fx.clear_transients()
	for effect in inside.fixture_effects.values(): effect.elapsed=1.0
	inside.visual_revision+=1
	inside.queue_redraw()
	test.expect(d.broken(desk) and not inside.collides_at(desk_at,12) and not inside.collides_at(gap,12) and nearby_hp==d.health(neighbour),"lost desk and wall do not leave collision or damage next door")
	_look("归帆埠 · 鱼市")
	await _shot("damaged_market")
	inv.items.timber=20
	inv.items.rubble=20
	player.position=HouseInterior.ORIGIN+Vector2(180,-36)
	test.expect(game.repair_world_object(desk) and inside.collides_at(desk_at,12),"repair restores the fish counter")
	player.position=HouseInterior.ORIGIN+Vector2(0,-140)
	test.expect(game.repair_world_object(north) and inside.collides_at(gap,12),"repair restores the mural wall")
	player.position=HouseInterior.ORIGIN+Vector2(144,-36)
	game.fx.clear_transients()
	_look("归帆埠 · 鱼市")
	await _shot("repaired_market")

func _field() -> void:
	game.set_camera_zoom(1.0)
	await _river_views()
	for id:String in ["ge_camp","tianchuan","yueya","e_lantern","w_baoyue","w_juling","c_yuanyang","c_wude","c_dijun","c_luotian","c_tianti","c_longhu","c_feihe","w_shalang","w_fan","w_han","s_trade","n_bone","e_xia","e_coral","e_sail","c_anchor","w_qinggui","c_diyuan","c_shangui","c_feishuang","w_tianlu","w_wanxiang","e_grill","e_horn","n_light","icefield","e_merfolk","e_village","s_ziyou","s_blood","s_shadow","e_qi","e_honey","c_gate","n_yin","w_glimmer","w_mine","e_rainbow","e_flower","blue_river","c_outlet","w_langmo","e_poem","caofu","wanshe","dapeng","guishou","huangguo","wuyi","shihuang","huangjin","wancheng","feihou","lengzhan","e_bumpy","e_current","e_mirror","e_light","e_rose","e_fish","e_yellow","e_shark","e_strait","w_zendu","w_moon","w_yiwei","hongyan","dufu","longxiang","taiqiu","c_beifeng","c_guan","c_wugong","red_blue","red_yellow","e_wall","w_glass","n_wind","shangliang","c_bell","c_reed","s_bride","s_tide","s_void","w_evil","s_woods","w_oak"]:
		var cell:=Geo.destination(id)
		player.position=TerrainLayers.center(cell+Vector2i(0,1))
		game.update_water_state(false)
		game.fog.reveal(player.position,game.fog.radius_world())
		_look(world.zone_name(world.zone_at(player.position)))
		await _shot(id)

	for district in SettlementData.DISTRICTS:
		player.position=district.pos+Vector2(0,92)
		game.update_water_state(false)
		game.fog.reveal(player.position,game.fog.radius_world())
		_look(district.name)
		await _shot(district.id+"_hall")
		game.village_ui.show_directions(district.id,district.name)
		await _shot(district.id+"_doors")
		game.village_ui.close()

	for site in World.EXPLORATION_SITES:
		if site.id not in ["bamboo_hollow","southland_scree","old_camp","southland_ferry","trail_camp","east_camp","southland_ledge","south_grove","north_bamboo_gate","white_stream","cloud_bridge","moon_shadow_marsh","eagle_pass","southland_gate","high_ridge","southland_overlook","southland_willow","east_cold_spring","southland_isle","cedar_pool"]: continue
		player.position=TerrainLayers.center(site.pos+Vector2i.DOWN)
		game.update_water_state(false)
		game.fog.reveal(player.position,game.fog.radius_world())
		_look(site.name)
		await _shot(site.id)

func _map_filters(dir:WorldDirectory,chart:WorldAtlas) -> void:
	var printed:={}
	for label in chart.hit_labels:
		if label.has("title"): printed[label.title]=label
	print("FIVE HEADINGS ",printed.keys())
	for key:String in MapPlaces.APPROACHES:
		var title:String=SouthernBorderData.site(key).name
		test.expect(printed.has(title) and printed[title].site.id==MapPlaces.APPROACHES[key][0],"overview landmark links to a real approach "+title)
	if printed.has("青茅山"):
		await test.pointer(chart.global_position+printed["青茅山"].rect.get_center(),MOUSE_BUTTON_LEFT)
		test.expect(chart.chosen.get("id")=="house:home" and chart.zoom>=12 and ui.site_mark.text=="标记门前","Qing Mao opens the playable Gu Yue street")
		await test.click(ui.site_close)
		await test.click(ui.chart_fit)
	for item in [[WorldDirectory.CAMP,28],[WorldDirectory.MARKET,17],[WorldDirectory.GAME,85],[WorldDirectory.SURVEY,203]]:
		dir.category.select(item[0])
		dir.category.item_selected.emit(item[0])
		await game.get_tree().process_frame
		await RenderingServer.frame_post_draw
		test.expect(chart.filtered and chart.matches.size()==item[1] and chart.hit_points.all(func(p):return chart.matches.has(p.site.id)),"visible markers follow category "+str(item[0]))
		if item[0]==WorldDirectory.CAMP: await _shot("all_camps")
	dir.category.select(WorldDirectory.SUPPLIES)
	dir.search.text="月兰花瓣"
	dir.search.text_changed.emit(dir.search.text)
	_rest_pointer()
	await _shot("petals")
	test.expect(chart.matches.size()==17 and chart.hit_points.size()==17 and chart.hit_points.all(func(p): return p.site.has("house") and dir.offers.has(p.site.id)),"petals shown only at the seventeen real market doors")
	var far_port:=chart.hit_labels.filter(func(label): return label.site.id=="house:road_e_sail_shop")
	if not far_port.is_empty():
		await test.pointer(chart.global_position+far_port[0].rect.get_center(),MOUSE_BUTTON_LEFT)
		test.expect(chart.zoom>=12.0 and chart.chosen.id=="house:road_e_sail_shop" and ui.info.text.contains("月兰花瓣 ×10"),"clickable offer on the world view opens that exact shop")
	dir.category.select(WorldDirectory.ALL)
	dir.search.text="万龙坞"
	dir.search.text_changed.emit(dir.search.text)
	test.expect(chart.matches.has("c_longhu") and chart.chosen.is_empty() and not ui.world_actions.visible,"changing search clears the old price and points to Dragon Lake")
	dir.search.text="不存在的地名"
	dir.search.text_changed.emit(dir.search.text)
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	test.expect(chart.matches.is_empty() and chart.hit_labels.is_empty() and chart.hit_points.is_empty(),"no fake destination on an empty filter")
	dir.search.clear()
	dir.refresh()
	await test.click(ui.chart_fit)
	chart.selected="south"
	ui.refresh()
	_rest_pointer()

func _buildings(dir:WorldDirectory,chart:WorldAtlas) -> void:
	var origin:=player.position
	var known:Array=game.fog.explored_on(0).keys()
	dir.category.select(WorldDirectory.DOORS)
	dir.search.clear()
	dir.refresh()
	var visible:=dir.ordered.filter(func(button): return button.visible)
	var public_count:=World.HOUSE_DATA.filter(func(h): return MapPlaces.known_house(game,h)).size()
	test.expect(dir.doors.size()==130 and visible.size()==public_count and public_count>=128,"street directory respects hidden caves")
	for h in World.HOUSE_DATA:
		var door:Dictionary=dir.doors["house:"+h.id]
		test.expect(world.house_at(door.target).get("id")==h.id and not world.collides(door.target.x,door.target.y,12),"actual doorstep "+h.id)
	dir.category.select(WorldDirectory.ALL)
	dir.search.text="赌石坊"
	dir.refresh()
	dir.search.text_submitted.emit(dir.search.text)
	await game.get_tree().process_frame
	test.expect(chart.chosen.get("id")=="shangliang" and ui.site_street.is_visible_in_tree() and ui.site_street.text=="商区街图","merchant venue search shows the real city approach")
	if ui.site_street.is_visible_in_tree():
		await test.click(ui.site_street)
		await _shot("shang_preview")
		test.expect(game.shang_city.ui.visible and game.shang_city.ui.street_map.targets.size()==6 and not game.shang_city.active and player.position==origin,"city map preview does not take the caravan")
		game.shang_city.ui.close()
		game.open_journal("map")
		ui.set_mode("world")
	dir.category.select(WorldDirectory.MARKET)
	dir.search.text="归帆埠"
	dir.refresh()
	dir.search.text_submitted.emit(dir.search.text)
	await game.get_tree().process_frame
	test.expect(ui.site_street.is_visible_in_tree() and chart.chosen.id=="e_sail","market offers a street view")
	await test.click(ui.site_street)
	_rest_pointer()
	await _shot("street")
	test.expect(chart.streets.texture!=null and chart.streets.bounds.has_point(Geo.destination("e_sail")),"street scale uses actual ground")
	var shops:=dir.ordered.filter(func(button): return button.visible)
	test.expect(shops.size()==6 and chart.zoom>=18 and chart.hit_points.filter(func(p): return p.site.has("house")).size()==6,"six actual harbour doors on map and in search")
	var h:Dictionary=Town.near_service("e_sail","clinic")
	var door:Dictionary=dir.doors["house:"+h.id]
	for point in chart.hit_points:
		if point.site.id==door.id:
			await test.pointer(chart.global_position+point.at,MOUSE_BUTTON_LEFT)
			break
	_rest_pointer()
	await _shot("door")
	test.expect(chart.chosen.get("id")==door.id and ui.site_art.visible and ui.info.text.contains(h.resident) and ui.site_mark.text=="标记门前","click house map icon to inspect counter")
	await test.click(ui.site_mark)
	test.expect(ui.mode=="local" and game.waypoint==door.target and game.waypoint_name==h.name and world.travel_guide.update(game),"door pin routes to actual entrance")
	game.clear_waypoint(false)
	await test.click(ui.nav_buttons.world)
	dir.category.select(WorldDirectory.ALL)
	dir.search.text="沙狼城香料铺"
	dir.refresh()
	dir.search.text_submitted.emit(dir.search.text)
	test.expect(chart.chosen.get("id")=="house:road_w_shalang_shop" and ui.info.text.contains("交易"),"search exact shop name across all domains")
	await _supply_search(dir,chart)
	test.expect(player.position==origin and known==game.fog.explored_on(0).keys(),"magnifying streets leaves the player and fog alone")
	chart.fit()

func _supply_search(dir:WorldDirectory,chart:WorldAtlas) -> void:
	dir.category.select(WorldDirectory.SUPPLIES)
	dir.search.clear()
	dir.set_scope("")
	var open:=dir.ordered.filter(func(row): return row.visible)
	test.expect(open.size()==58,"initial supply vendors across all five regions")
	var previous:=-1.0
	var sorted:=true
	for row in dir.rows.get_children():
		if not row.visible: continue
		var entry:Dictionary=row.get_meta("entry")
		var door:Dictionary=dir.doors[entry.key]
		var distance:=player.position.distance_squared_to(door.target)
		if distance<previous or not game.service_available(door.house.id): sorted=false
		previous=distance
	test.expect(sorted,"active counters from nearest to farthest")
	dir.search.text="绷带"
	dir.refresh()
	test.expect(dir.offers.size()==56 and dir.offers.values().all(func(goods):return goods.price==1 and goods.count==1),"bandage supply list matches clinics shops and inns")
	dir.search.text="碎石"
	dir.refresh()
	test.expect(dir.offers.size()==11 and dir.offers.values().all(func(goods): return goods.id=="rubble"),"rubble is distinct from Gu feed with a similar name")
	dir.search.text="碎石髓"
	dir.refresh()
	test.expect(not dir.offers.is_empty() and dir.offers.values().all(func(goods):return goods.id=="stone_pellet_care"),"exact feed name may omit serving unit")
	dir.search.text="月兰花瓣"
	dir.refresh()
	test.expect(dir.offers.size()==17,"petals appear only at the actual merchants")
	dir.set_scope("east")
	var stall:="house:road_e_sail_shop"
	var resident:Npc=game.residents.road_e_sail_shop
	test.expect(dir.offers.size()==4 and dir.offers.has(stall),"four eastern fish markets sell petals")
	resident.hostile=true
	dir.refresh()
	test.expect(dir.offers.size()==3 and not dir.offers.has(stall),"no inactive merchant under current stock")
	resident.hostile=false
	dir.refresh()
	dir.search.text_submitted.emit(dir.search.text)
	test.expect(dir.offers.has(chart.chosen.id) and ui.info.text.contains("月兰花瓣 ×10 · 1 元石") and ui.site_art.texture==RegionArt.counter("east","shop"),"select stock for real price quantity and shop art")
	_rest_pointer()
	await _shot("supply_search")
	test.expect(chart.nearby_facades==5 and chart.hit_points.size()==1 and chart.hit_points[0].site.id==chart.chosen.id and chart.hit_labels.all(func(label): return label.site.id==chart.chosen.id),"dim the five neighbouring houses without making them matches or click targets")
	dir.set_scope("")
	dir.category.select(WorldDirectory.ALL)
	dir.search.text="绷带"
	dir.refresh()
	dir.search.text_submitted.emit(dir.search.text)
	test.expect(chart.chosen.has("house") and dir.offers.has(chart.chosen.id) and ui.info.text.contains("绷带 ×1 · 1 元石"),"offer search also works in the all-items index")
