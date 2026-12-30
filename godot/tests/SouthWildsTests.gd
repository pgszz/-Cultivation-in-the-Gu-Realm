extends RefCounted

## 隔离角色沿同一张地表逐格行走。使用已有道路寻路，只由 World.move_body 改变站位。
const South = preload("res://scripts/world/SouthWilds.gd")
const REGIONS := ["southland_huanglong","southland_baigu","southland_sancha"]
const LOWER_BANK := Rect2i(22,424,75,30)
const OLD_BEACH := Vector2i(74,427)
const BAR_BEND := Vector2i(94,440)
const WEST_FOOT := Rect2i(154,425,30,25)
const WOOD_EDGE := Vector2i(166,442)
var game:Node
var world:World
var player:Player
var inv:Inventory
var test:=CanonTests.new()
var steps:=0
var entrances:Dictionary={}
var returns:=0
var shots:Dictionary={}
var new_road_cells:Dictionary={}
var reclaimed:Dictionary={}

func _walk(dest:Vector2i) -> bool:
	var from:=TerrainLayers.cell_at(player.position)
	var navigation:AStarGrid2D=game.population.navigation
	var path:=navigation.get_id_path(from,dest)
	if path.is_empty():
		test.expect(false,"no overland path %s -> %s"%[from,dest])
		return false
	return _follow(path)

func _follow(path:Array,road_only:bool=false) -> bool:
	var from:=TerrainLayers.cell_at(player.position)
	for cell:Vector2i in path:
		if road_only and (not world.road_tiles.has(GameData.surface_index(cell.x,cell.y)) or world.blocks.walk_height(cell)!=0):
			test.expect(false,"route left the level road at "+str(cell))
			return false
		var target:=TerrainLayers.center(cell)
		var delta:=target-player.position
		if delta.length()>GameData.TILE+0.1 or world.water_at(target):
			test.expect(false,"path skipped a tile or requires swimming at "+str(cell))
			return false
		world.move_body(player,delta.x,delta.y,player.radius)
		if player.position.distance_to(target)>0.1:
			test.expect(false,"player collision stopped the route at %s -> %s"%[from,cell])
			return false
		if from.y<South.START_Y and cell.y>=South.START_Y: entrances[cell.x]=true
		if from.y>=South.START_Y and cell.y<South.START_Y: returns+=1
		from=cell
		steps+=1
		if steps%8==0: game.fog.reveal(player.position,game.fog.radius_world())
	game.fog.reveal(player.position,game.fog.radius_world())
	test.expect(world.on_surface() and not game.journal.visible and player.rank==0 and not player.dead,"independent mortal walked to "+str(path.back()))
	return true

func _compare_south() -> void:
	# 使用相同的旧驿路、栖息地便道与分层山体，重建铺设支路之前的南境。
	var old:=World.new()
	old.map.resize(GameData.MAP_W*GameData.MAP_H)
	old.tile_var.resize(old.map.size())
	South._generate_mainland(old)
	old._prepare_habitats()
	old._complete_frontier()
	old.south_terrain.generate(old)
	old.blocks=TerrainLayers.new()
	old.blocks.setup(old)
	var lost_roads:=0
	var new_obstacles:=0
	var changed_elsewhere:=0
	var stone:=0
	var flowers:=0
	var forest:=0
	var bank:=0
	var sand:=0
	var pools:=0
	var changed_bridges:=0
	var old_roads:=0
	var west_cells:=0
	var west_damage:=0
	for idx in range(GameData.surface_index(0,South.START_Y),old.map.size()):
		var cell:=GameData.surface_cell(idx)
		if cell.y<South.START_Y or SouthTerrain.outside(cell.x,cell.y): continue
		var tile:=world.map[idx]
		var height:=world.blocks.heights[idx]
		if world.bridge_tiles.has(idx)!=old.bridge_tiles.has(idx): changed_bridges+=1
		if old.road_tiles.has(idx):
			old_roads+=1
			if not world.road_tiles.has(idx) or tile!=old.map[idx]: lost_roads+=1
		if (world.is_solid_tile(tile) and tile!=old.map[idx]) or height>old.blocks.heights[idx]:
			new_obstacles+=1
		if old.map[idx]==GameData.T_WATER and tile!=GameData.T_WATER: reclaimed[cell]=true
		if tile==GameData.T_WATER and LOWER_BANK.has_point(cell):
			var neighbors:=[idx-1,idx+1,idx-GameData.MAP_W,idx+GameData.MAP_W]
			if not neighbors.any(func(n): return world.map[n]==GameData.T_WATER): pools+=1
		if world.road_tiles.has(idx) and not old.road_tiles.has(idx):
			new_road_cells[cell]=old.blocks.heights[idx]
			if tile==GameData.T_DIRT and LOWER_BANK.has_point(cell): bank+=1
			elif tile==GameData.T_DIRT and WEST_FOOT.has_point(cell):
				west_cells+=1
				if old.map[idx] not in [GameData.T_GRASS,GameData.T_FLOWER] or old.blocks.heights[idx]!=0: west_damage+=1
			elif tile==GameData.T_RUIN and cell.x>=160 and cell.x<320: stone+=1
			elif tile==GameData.T_DIRT and cell.x>=320: forest+=1
			else: changed_elsewhere+=1
		elif old.map[idx]!=tile or old.blocks.heights[idx]!=height:
			if cell.x>=320 and tile==GameData.T_FLOWER and old.map[idx]==GameData.T_GRASS: flowers+=1
			elif LOWER_BANK.has_point(cell) and tile==GameData.T_DIRT and old.map[idx] in [GameData.T_GRASS,GameData.T_FLOWER,GameData.T_WATER]: sand+=1
			else: changed_elsewhere+=1
	test.expect(World.EXPLORATION_SITES.filter(func(site): return GameData.SOUTH_RECT.has_point(site.pos) and not site.has("region")).size()==85 and South.MAIN_ROUTES.size()==21 and old_roads>0 and lost_roads==0,"all old south roads, approaches and 85 southern sites remain")
	test.expect(new_obstacles==0 and changed_elsewhere==0,"no new solid tiles, raised ground or unrelated surface changes")
	test.expect(stone>100 and forest>80 and flowers>10,"distinct paved pass and flower shoulders")
	test.expect(west_cells>0 and west_damage==0,"west trail uses only existing clear ground without replacing trees, rock, water or hillside")
	test.expect(new_road_cells.has(WOOD_EDGE) and world.tile_at(166,444)==GameData.T_TREE and world.tile_at(167,444)==GameData.T_TREE,"walkable west trail bend beside the original tree line")
	test.expect(changed_bridges==0 and old.bridge_tiles.has(GameData.surface_index(80,452)),"original bridge surfaces including the lower western landing are unchanged")
	test.expect(old.tile_at(OLD_BEACH.x,OLD_BEACH.y)==GameData.T_DIRT and new_road_cells.has(OLD_BEACH),"old save fixture stands on accessible bank sand before adding the route")
	test.expect(sand>10 and reclaimed.has(BAR_BEND) and reclaimed.keys().all(func(c): return LOWER_BANK.has_point(c)),"new banks and sandbar only reclaim water at the downstream bend")
	# 主河道从洲南到下游桥北仍连通，沙洲西侧也保留一湾水。
	var channel_open:=true
	for y in range(425,451):
		if world.tile_at(97,y)!=GameData.T_WATER or world.tile_at(98,y)!=GameData.T_WATER: channel_open=false
	test.expect(channel_open and world.tile_at(91,440)==GameData.T_WATER,"water on both sides of the bend, no fourth dry crossing")
	test.expect(pools==0,"no isolated water cells on the lower bank")
	for habitat in WildlifeSystem.SOUTH_HABITATS:
		var clear:=true
		for cell:Vector2i in new_road_cells:
			if cell.distance_to(habitat.tile)*GameData.TILE<=habitat.radius: clear=false
		test.expect(clear,"road stays outside "+habitat.id)
	print("SOUTHWILDSGROUND old_roads=%d lost=%d new_obstacles=%d unrelated=%d stone=%d forest=%d flowers=%d"%[old_roads,lost_roads,new_obstacles,changed_elsewhere,stone,forest,flowers])
	print("SOUTHWILDSBANK road_cells=%d sand=%d former_water=%d changed_bridges=%d channel_open=%s pools=%d"%[bank,sand,reclaimed.size(),changed_bridges,channel_open,pools])
	print("SOUTHWILDSWEST road_cells=%d replaced_obstacles_or_slopes=%d"%[west_cells,west_damage])
	old.free()

# 沿指定折线按横纵单格走，避免寻路绕开待测路段。每个斜步拆成两个真实移动。
func _road_path(route:Array) -> Array[Vector2i]:
	var path:Array[Vector2i]=[route.front()]
	for i in range(1,route.size()):
		var a:=Vector2(route[i-1])
		var b:=Vector2(route[i])
		var span:=(b-a).abs()
		var n:=int(maxf(span.x,span.y))
		for j in range(1,n+1):
			var cell:=Vector2i(a.lerp(b,float(j)/n).round())
			var previous:Vector2i=path.back()
			if previous.x!=cell.x and previous.y!=cell.y: path.append(Vector2i(cell.x,previous.y))
			path.append(cell)
	return path

func _old_pass_save() -> void:
	# 旧角色曾在此横凿山体并放过图钉。新地表已开隘，原地板耐久和路旁山格仍应保留。
	var position:=player.position
	var cell:=TerrainLayers.cell_at(position)
	var side:=cell+Vector2i.UP*4
	var floor_id:=world.blocks.key(cell,0)
	var rock_id:=world.blocks.key(cell,0,1)
	var side_id:=world.blocks.key(side,0,1)
	test.expect(new_road_cells.get(cell,0)>1 and world.blocks.height_at(side)>0,"fixture crosses the former mountain next to a surviving slope")
	var data:Dictionary=game._snapshot().duplicate(true)
	data.terrain_layers.damage[rock_id]=0.0
	data.terrain_layers.damage[floor_id]=31.0
	data.terrain_layers.damage[side_id]=43.0
	data.map_pins=[{"x":position.x,"y":position.y,"name":"旧隘口"}]
	var supplies:=inv.items.duplicate(true)
	test.expect(game._load_save(data) and world.on_surface() and player.position.is_equal_approx(position),"old tunnel save resumes on the pass without relocation")
	test.expect(game.minimap_ui.save_pins()==data.map_pins and game.fog.discovered(position) and inv.items==supplies,"old pin, fog and supplies survive")
	test.expect(not world.blocks.damage.has(rock_id) and world.blocks.floor_hp(cell,0)==31.0 and world.blocks.damage.get(side_id)==43.0,"obsolete roof damage is discarded while floor and slope damage survive")

func _bank_reload() -> void:
	# 原有沙滩在旧档里可站立，图钉、导航、踏查和迷雾都按原坐标保存。
	var position:=player.position
	var fog:Dictionary=game.fog.explored.duplicate()
	var visited:Dictionary=game.visited_sites.duplicate()
	var pins:Array=game.minimap_ui.save_pins()
	pins.append({"x":position.x,"y":position.y,"name":"西岸沙滩"})
	game.minimap_ui.load_pins(pins)
	var target:=TerrainLayers.center(South.SITES[3].pos)
	test.expect(TerrainLayers.cell_at(position)==OLD_BEACH and game.set_waypoint(target,South.SITES[3].name),"save a route to the island from the original beach")
	game.clear_waypoint(false)
	game.minimap_ui.load_pins([])
	test.expect(game._load_save() and world.on_surface() and player.position.is_equal_approx(position),"restore the old west bank position without relocation")
	test.expect(game.minimap_ui.save_pins()==pins and game.waypoint==target and game.waypoint_name==South.SITES[3].name,"old pass pin, beach pin and island destination survive together")
	test.expect(game.fog.explored==fog and game.visited_sites==visited,"reload keeps exact fog and visits without revealing the rest of the bend")
	game.clear_waypoint(false)

func _bank_trip() -> bool:
	var bank:=_road_path(South.BANK_ROUTE)
	var old:=_road_path([Vector2i(24,436),Vector2i(36,452),Vector2i(78,452)])
	test.expect(bank.front()==old.front() and bank.back()==old.back() and not old.any(func(c): return new_road_cells.has(c)),"both entrances meet the unchanged west bank road")
	var added:=0
	var over_water:=0
	for cell in bank:
		if new_road_cells.has(cell): added+=1
		if reclaimed.has(cell): over_water+=1
	test.expect(added*4>bank.size()*3 and over_water>=20,"a distinct riverside walk spends at least 20 steps on former water")
	if not _walk(bank.front()): return false
	var beach:=bank.find(OLD_BEACH)
	var bend:=bank.find(BAR_BEND)
	if not _follow(bank.slice(0,beach+1),true): return false
	_bank_reload()
	await _field_photo("west_beach")
	if not _follow(bank.slice(beach+1,bend+1),true): return false
	await _field_photo("sandbar")
	if not _follow(bank.slice(bend+1),true): return false
	await _field_photo("lower_bridge")
	bank.reverse()
	if not _follow(bank,true) or not _follow(old,true): return false
	test.expect(TerrainLayers.cell_at(player.position)==South.BANK_ROUTE.back(),"walk back along the sandbar and close the loop at the lower bridge")
	print("SOUTHWILDSBANKTRIP scenic=%d new_steps=%d over_water=%d old=%d loop=%d"%[bank.size()-1,added,over_water,old.size()-1,bank.size()+old.size()-2])
	return true

func _west_reload() -> void:
	# 旧存档可在林缘站立。保留脚下地表损伤、北边山体的开凿记录以及原迷雾。
	var position:=player.position
	var fog:Dictionary=game.fog.explored.duplicate()
	var data:Dictionary=game._snapshot().duplicate(true)
	var floor_id:=world.blocks.key(WOOD_EDGE,0)
	var slope:=Vector2i(177,430)
	var rock_id:=world.blocks.key(slope,0,1)
	test.expect(TerrainLayers.cell_at(position)==WOOD_EDGE and world.blocks.height_at(slope)>0,"old west trail save stands below an existing mountain")
	data.terrain_layers.damage[floor_id]=29.0
	data.terrain_layers.damage[rock_id]=37.0
	data.map_pins.append({"x":position.x,"y":position.y,"name":"枯松径林缘"})
	test.expect(game._load_save(data) and player.position.is_equal_approx(position) and world.on_surface(),"old forest edge save resumes on the same tile")
	test.expect(world.blocks.floor_hp(WOOD_EDGE,0)==29.0 and world.blocks.damage.get(rock_id)==37.0,"west trail retains damaged ground and mountain blocks")
	test.expect(game.fog.explored==fog and game.minimap_ui.save_pins()==data.map_pins,"west trail load preserves exact fog and pins")

func _west_trip() -> bool:
	var path:=_road_path(South.WEST_GORGE_ROUTE)
	var detour:=_road_path([Vector2i(158,427),Vector2i(132,417),Vector2i(137,435),Vector2i(130,452),Vector2i(155,460),Vector2i(182,448)])
	var added:=path.filter(func(c): return new_road_cells.has(c)).size()
	test.expect(path.front()==detour.front() and path.back()==detour.back() and added*4>path.size()*3,"west branch connects the old east-bank turn to the timber site on distinct ground")
	test.expect(not detour.any(func(c): return new_road_cells.has(c)) and path.size()*2<detour.size(),"old shoal route remains independent and more than twice as long")
	var before:=inv.get_item_count("timber")
	var visits:Dictionary=game.visited_sites.duplicate()
	if not _walk(path.front()) or not _follow(detour,true): return false
	var back:=path.duplicate()
	back.reverse()
	if not _follow(back,true): return false
	await _field_photo("west_turn")
	var stop:=path.find(WOOD_EDGE)
	if not _follow(path.slice(0,stop+1),true): return false
	await _field_photo("pine_edge")
	_west_reload()
	if not _follow(path.slice(stop+1),true): return false
	test.expect(world.exploration_at(player.position).get("id")=="southland_drift" and game.fog.discovered(player.position),"west trail ends at the existing timber interaction")
	test.expect(game.visited_sites==visits and inv.get_item_count("timber")==before and not game.paused,"both directions remain optional with no automatic harvest or event")
	print("SOUTHWILDSPINE direct=%d new_steps=%d old_via_shoal=%d loop=%d"%[path.size()-1,added,detour.size()-1,path.size()+detour.size()-2])
	return true

func _backroad_trip(route:Array,detour:Array,label:String,second:Array=[]) -> bool:
	var direct:=_road_path(route)
	var old:=_road_path(detour)
	if not _walk(direct.front()): return false
	var added:=0
	var cut:=0
	for cell in direct:
		if new_road_cells.has(cell): added+=1
		if new_road_cells.get(cell,0)>0: cut+=1
	test.expect(added*4>direct.size()*3 and cut>0,"new route crosses former slopes away from the old roads "+label)
	test.expect(old.front()==direct.front() and old.back()==direct.back() and not old.any(func(c): return new_road_cells.has(c)),"independent old route joins the same endpoints "+label)
	var split:=direct.find(route[3])
	if not _follow(direct.slice(0,split+1),true): return false
	await _field_photo(label)
	if label=="pass": _old_pass_save()
	if not _follow(direct.slice(split+1),true): return false
	direct.reverse()
	if not _follow(direct,true) or not _follow(old,true): return false
	var back:=direct
	if not second.is_empty():
		back=_road_path(second)
		back.reverse()
		test.expect(back.front()==direct.front() and back.back()==direct.back() and not back.any(func(c): return new_road_cells.has(c)),"southern detour stays intact")
		test.expect((direct.size()-1)*4<mini(old.size()-1,back.size()-1)*3,"pass cuts over a quarter of both old road distances")
	if not _follow(back,true): return false
	test.expect(TerrainLayers.cell_at(player.position)==route.front(),"walked the closed loop back to the fork "+label)
	print("SOUTHWILDSBRANCH %s direct=%d new_steps=%d former_slope=%d detour=%d return=%d"%[label,direct.size()-1,added,cut,old.size()-1,back.size()-1])
	return true

func _photo(label:String) -> void:
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var viewport:Viewport=game.get_viewport()
	var ok:=viewport.get_texture().get_image().save_png("res://shot_southwilds_"+label+".png")==OK
	test.expect(ok,"capture "+label)
	if ok: shots[label]=true

func _field_photo(label:String) -> void:
	game.logs.clear()
	game.last_action_message=""
	game.last_zone=world.zone_at(player.position)
	game.zone_banner_text=world.zone_name(game.last_zone)
	game.zone_banner_time=1.8
	game._update_camera(0.0)
	game.camera.reset_smoothing()
	game.camera.force_update_scroll()
	game._update_camera(0.0)
	world.queue_redraw()
	player.queue_redraw()
	await _photo(label)
	test.expect(game.camera.get_screen_center_position().distance_to(player.position)<2.0 and not game.journal.visible,"gameplay camera follows player "+label)

func _near_bridge(y:int) -> bool:
	var row:Array[int]=[]
	for x in range(1,160):
		if world.bridge_tiles.has(GameData.surface_index(x,y)): row.append(x)
	test.expect(not row.is_empty(),"river crossing on row "+str(y))
	if row.is_empty(): return false
	var midpoint:=Vector2i(row[row.size()/2],y)
	if not _walk(midpoint): return false
	test.expect(not world.water_at(player.position) and world.road_tiles.has(GameData.surface_index(midpoint.x,y)),"river bridge remains dry "+str(y))
	if y==417:
		var water:=false
		for offset in range(-6,7):
			if world.water_at(TerrainLayers.center(midpoint+Vector2i(0,offset))): water=true
		test.expect(water,"midstream bridge overlooks actual water")
		await _field_photo("huanglong")
	return true

func _known(id:String) -> bool:
	for place in MapPlaces.known(game,0):
		if place.has("site") and place.site.id==id: return true
	return false

func _visit(i:int) -> bool:
	var site:Dictionary=South.SITES[i]
	var cell:Vector2i=site.pos
	if not _walk(cell): return false
	var zone:String=REGIONS[i/4]
	test.expect(world.zone_at(player.position)==zone and South.zone_at(cell.x,cell.y)==zone,"surface zone "+site.id)
	test.expect(world.exploration_at(player.position).get("id")==site.id,"surface interaction target "+site.id)
	test.expect(game.fog.discovered(player.position) and _known(site.id),"walking reveals "+site.id)
	test.expect(not game.visited_sites.has(site.id),"discovery alone does not claim "+site.id)
	var before:=inv.get_item_count(site.kind)
	var bandages:=inv.get_item_count("bandage")
	var wine:=inv.get_item_count("bamboo_wine")
	await test.key(KEY_E)
	test.expect(game.visited_sites.has(site.id),"E surveys "+site.id)
	if site.kind=="camp":
		var claim:Button=game.village_ui.camp_claim
		var ready:=is_instance_valid(claim) and claim.is_visible_in_tree() and not claim.disabled
		test.expect(ready,"camp menu and claim button "+site.id)
		if ready: await test.click(claim)
		test.expect(game.claimed_camps.has(site.id) and inv.get_item_count("bandage")==bandages+2 and inv.get_item_count("bamboo_wine")==wine+1,"camp grants one complete pack "+site.id)
		test.expect(not game.claim_camp_supplies(site.id) and inv.get_item_count("bandage")==bandages+2,"cannot repeat a camp claim "+site.id)
		game.village_ui.close()
	elif site.kind in ["timber","rubble"]:
		test.expect(inv.get_item_count(site.kind)==before+3 and game.poi_cd.get(site.id,0)>0,"field harvest "+site.id)
		await test.key(KEY_E)
		test.expect(inv.get_item_count(site.kind)==before+3,"immediate second harvest is blocked "+site.id)
	return true

func _reload() -> void:
	var position:=player.position
	var known:int=game.fog.explored.size()
	var amounts:Dictionary={}
	for id in ["timber","rubble","bandage","bamboo_wine"]: amounts[id]=inv.get_item_count(id)
	test.expect(game.save_game(),"save deep in the south")
	var persisted:Dictionary=game.character_saves.load_character(game.character_id)
	test.expect(persisted.get("map_width")==GameData.MAP_W and persisted.get("map_height")==GameData.MAP_H and persisted.get("map_version")==GameData.MAP_VERSION,"saved map dimensions and version")
	var cell:=TerrainLayers.cell_at(position)
	var key:=GameData.surface_index(cell.x,cell.y)
	var stored:bool=persisted.get("explored",[]).has(float(key))
	var runs:Array=persisted.get("explored_runs",[])
	for i in range(0,runs.size()-1,2):
		if key>=runs[i] and key<runs[i]+runs[i+1]: stored=true
	test.expect(cell.y>=360 and stored and FogOfWar.valid_runs(runs),"saved fog includes southern rows beyond the previous map")
	test.expect(game._load_save() and player.position.distance_to(position)<1 and world.on_surface(),"restore exact southern position on the surface")
	test.expect(game.fog.explored.size()==known and player.rank==0 and player.vital_gu_id=="","restore fog without altering mortal status")
	for id in amounts: test.expect(inv.get_item_count(id)==amounts[id],"restore inventory "+id)
	for site in South.SITES:
		test.expect(game.visited_sites.has(site.id) and game.fog.discovered(TerrainLayers.center(site.pos)),"restore discovery and visit "+site.id)
		if site.kind=="camp": test.expect(game.claimed_camps.has(site.id),"restore camp claim "+site.id)
		if site.kind in ["timber","rubble"]: test.expect(game.poi_cd.get(site.id,0)>0,"restore cooldown "+site.id)

func _marker_state() -> Array:
	return [game.waypoint,game.waypoint_name,game.waypoint_layer,game.waypoint_notified]

func _waypoint_retry() -> void:
	var cave:Dictionary=TerrainLayers.SITES[4]
	var ferry:Dictionary=South.SITES[2]
	var target:=TerrainLayers.center(ferry.pos)
	var original:String=game.character_id
	var path:String=game.character_saves.path_for(original)
	test.expect(game.set_waypoint(cave.pos,cave.name,true,cave.layer),"save a destination on a different layer")
	game.waypoint_notified=true
	var prior:=[cave.pos,cave.name,cave.layer,true]
	var saved:=FileAccess.get_sha256(path)
	game.character_id="missing_profile"
	test.expect(game.set_waypoint(target,ferry.name)==false and _marker_state()==prior,"failed replacement keeps the previous location, name, layer and arrival notice")
	test.expect(game.clear_waypoint()==false and _marker_state()==prior,"failed cancellation preserves the entire marker")
	game.character_id=original
	test.expect(not saved.is_empty() and FileAccess.get_sha256(path)==saved,"both failed writes leave the character file unchanged")
	var replacement:=[target,ferry.name,0,false]
	var empty:=[Vector2.ZERO,"",0,false]
	test.expect(game.set_waypoint(target,ferry.name) and _marker_state()==replacement,"retry replaces the cave marker and resets its arrival notice")
	saved=FileAccess.get_sha256(path)
	test.expect(game.clear_waypoint(false) and _marker_state()==empty and FileAccess.get_sha256(path)==saved,"temporary clear changes memory only")
	test.expect(game._load_save() and _marker_state()==replacement,"reload restores the saved southern ferry marker")
	test.expect(game.clear_waypoint() and _marker_state()==empty,"retry cancels the marker")
	saved=FileAccess.get_sha256(path)
	test.expect(game.set_waypoint(cave.pos,cave.name,false,cave.layer) and _marker_state()==[cave.pos,cave.name,cave.layer,false] and FileAccess.get_sha256(path)==saved,"temporary cross-layer marker does not write the save")
	test.expect(game._load_save() and _marker_state()==empty,"reload discards the temporary marker with no stale destination")

func _east_key(pressed:bool) -> void:
	var event:=InputEventKey.new()
	event.keycode=KEY_D
	event.physical_keycode=KEY_D
	event.pressed=pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _live_walk() -> void:
	# 柳林东侧是连续的三格宽横路。先让镜头落稳，再交给主循环处理方向键。
	game._update_camera(0.0)
	game.camera.reset_smoothing()
	game.camera.force_update_scroll()
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	var start:=player.position
	var clock:float=game.timeline.clock
	var day:float=game.day_time
	var play_time:float=game.play_time
	game.set_process(true)
	_east_key(true)
	for frame in 8:
		await game.get_tree().process_frame
		if player.position.x-start.x>=16.0: break
	_east_key(false)
	var stopped:=player.position
	for frame in 3: await game.get_tree().process_frame
	game.set_process(false)
	test.expect(stopped.x>start.x and is_equal_approx(stopped.y,start.y),"D walks east on the real surface during gameplay")
	test.expect(not Input.is_key_pressed(KEY_D) and stopped.is_equal_approx(player.position),"releasing D stops the player")
	test.expect(game.play_time>play_time and game.timeline.clock>clock and game.day_time>day and is_equal_approx(game.day_time,game.timeline.dawn+game.timeline.clock),"live gameplay advances the mountain calendar and daylight together")
	var screen_center:Vector2=game.camera.get_screen_center_position()
	test.expect(game.camera.position==player.position,"camera keeps the player's subpixel position")
	test.expect(screen_center.x>start.x and screen_center.x<=stopped.x+0.1,"smoothed view advances along the eastbound walk")
	test.expect(world.player_pos==player.position,"terrain uses the live player position")
	test.expect((world.camera_pos+world.view_size*0.5).distance_to(screen_center)<1.0,"terrain view follows the camera including smoothing")
	test.expect(game.last_zone==South.RIVER and world.zone_at(player.position)==South.RIVER and world.on_surface() and not world.water_at(player.position) and not game.paused and player.rank==0,"normal gameplay remains on the western riverbank as a mortal")
	print("SOUTHWILDSLIVE dx=%.2f camera=%.2f view=%.2f clock=%.3f zone=%s"%[stopped.x-start.x,game.camera.position.x-start.x,screen_center.x-start.x,game.timeline.clock-clock,game.last_zone])

func _journey() -> void:
	game.fog.load_data([])
	game.change_layer(0,TerrainLayers.center(Vector2i(16,32)),false)
	var start:=TerrainLayers.cell_at(player.position)
	_compare_south()
	test.expect(GameData.SOUTH_RECT.size==Vector2i(1152,960) and South.SITES.size()==12,"1152 by 960 southern surface includes twelve new sites")
	test.expect(start.y<South.START_Y and player.rank==0 and game.running,"mortal starts north of the former edge")
	var initial_clock:float=game.timeline.clock
	for site in South.SITES:
		test.expect(not game.fog.discovered(TerrainLayers.center(site.pos)) and not _known(site.id),"unseen place is hidden "+site.id)
	# 沿东、中、西三处旧路分别南下，先到三叉山，再到白骨山，最后到黄龙江。
	if not _walk(Vector2i(392,294)): return
	for i in [8,10,9,11]:
		if not await _visit(i): return
		if i==8:
			if not _walk(Vector2i(374,402)): return
			await _field_photo("sancha")
		if i==10:
			if not await _backroad_trip(South.FOREST_ROUTE,[Vector2i(422,417),Vector2i(446,421),Vector2i(455,391)],"forest_loop"): return
		if i==11:
			if not _walk(Vector2i(332,438)): return
			await _field_photo("ridge_fork")
	if not _walk(Vector2i(218,336)): return
	for i in [5,6,7,4]:
		if i==4 and not await _west_trip(): return
		if not await _visit(i): return
		if i==5:
			if not _walk(Vector2i(237,400)): return
			await _field_photo("baigu")
		if i==6:
			var southern:=[South.SITES[6].pos]+South.MAIN_ROUTES[15]
			if not await _backroad_trip(South.PASS_ROUTE,South.MAIN_ROUTES[14],"pass",southern): return
		if i==7:
			# 固定东石门南一格的出生视野，覆盖远坐标下的细骨片绘制。
			if not _walk(South.SITES[i].pos+Vector2i.DOWN): return
			await _field_photo("east_gate")
			if not _walk(Vector2i(226,440)): return
			await _field_photo("gorge_fork")
	if not _walk(Vector2i(160,292)): return
	if not await _visit(2): return
	if not await _near_bridge(385): return
	if not await _visit(0): return
	if not await _near_bridge(417): return
	if not _walk(Vector2i(40,417)): return
	await _field_photo("river_fork")
	if not await _visit(3): return
	if not await _bank_trip(): return
	if not await _near_bridge(452): return
	if not await _visit(1): return
	test.expect(entrances.size()>=3 and returns>=2,"multiple distinct crossings of the former south edge")
	test.expect(game.timeline.clock==initial_clock and not game.journal.visible,"no time or journal progression needed")
	_reload()
	var rubble:=inv.get_item_count("rubble")
	await test.key(KEY_E)
	test.expect(inv.get_item_count("rubble")==rubble,"reload cannot bypass harvest cooldown")
	if not _walk(Vector2i(34,385)): return
	await _live_walk()
	# 西线穿过旧图最后一行，再向南回走一格，验证这条接入道也可双向通过。
	var previous_returns:=returns
	for point:Vector2i in [Vector2i(30,365),Vector2i(33,359),Vector2i(33,358),Vector2i(33,359),Vector2i(33,358),Vector2i(55,321)]:
		if not _walk(point): return
	test.expect(entrances.has(33) and entrances.size()>=4 and returns>=previous_returns+2,"fourth western entrance crosses the former boundary in both directions")
	if not _walk(Vector2i(88,260)) or not _walk(start): return
	test.expect(returns>=3 and player.rank==0 and TerrainLayers.cell_at(player.position)==start,"walk all the way back to the starting village")
	print("SOUTHWILDSROUTE steps=%d entrances=%s returns=%d"%[steps,str(entrances.keys()),returns])
	# 全图截图仅临时揭示视野，所有实地测试与读档均已在正常视野下完成。
	var old_fog:Array=game.fog.explored.keys()
	game.fog.reveal(TerrainLayers.bounds(0).get_center(),TerrainLayers.extent(0).length())
	await test.key(KEY_M)
	game.minimap_ui.set_mode("local")
	game.minimap_ui.atlas.fit_world()
	test.expect(game.journal.visible and game.minimap_ui.atlas.extent()==Vector2(GameData.MAP_RECT.size)*GameData.TILE,"full surface atlas fits the expanded world")
	await _photo("map")
	game.journal.close()
	game.fog.load_data(old_fog)
	test.expect(shots.size()==15 and shots.has("east_gate"),"three regional landscapes, east gate, three junctions, two mountain paths, three riverside views, west turn and forest edge, and the full atlas")

func _check_birth() -> void:
	var birth:=player.position
	var saved:Dictionary=game.character_saves.load_character(game.character_id)
	var cell:=TerrainLayers.cell_at(birth)
	test.expect(not saved.get("fresh",false) and Vector2(saved.position[0],saved.position[1])==birth,"initial save records the selected birthplace")
	test.expect(player.rank==0 and not world.water_at(birth) and not world.exploration_at(birth).is_empty() and game.fog.discovered(birth),"new mortal stands beside an accessible surface site with local visibility")
	test.expect(game._load_save() and player.position==birth,"the initial save never rerolls the birthplace")
	print("BIRTH cell=",cell)

func _walk_southern_ranges() -> void:
	var start_steps:=steps
	for id in ["feilai","red_river","huangjin","shangliang","blue_river","shihuang","red_yellow","yanshou","red_blue","dazhai","dapeng","guibei","xuanming","huangguo","wuyi"]:
		var cell:=SouthTerrain.destination(id)
		if not _walk(cell): return
		test.expect(world.exploration_at(player.position).get("id")==id,"arrived on foot at "+id)
		if id in ["red_blue","red_yellow","wuyi"]: await _field_photo(id)
	test.expect(player.rank==0 and world.on_surface(),"mortal crossed Southern Border on foot")
	print("SOUTHERN RANGES steps=",steps-start_steps)

func run(main:Node) -> void:
	game=main
	test.game=game
	game.set_process(false)
	await test.start_character(false)
	world=game.world
	player=game.player
	inv=game.get_node("/root/Inv")
	_check_birth()
	await _journey()
	await _walk_southern_ranges()
	_waypoint_retry()
	print("SOUTHWILDSTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	game.get_tree().quit(0 if test.failures.is_empty() else 1)
