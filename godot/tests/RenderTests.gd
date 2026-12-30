class_name RenderTests
extends RefCounted

var game: Node
var test := CanonTests.new()

func run(main: Node) -> void:
	game=main
	test.game=game
	game.set_process(false)
	game.start_game()
	game.paused=true
	await _settle()
	var world:World=game.world
	_compare_shoulders(world)
	_compare_ridges(world.blocks,Rect2i(26,20,21,19))
	_compare_ridges(world.blocks,Rect2i(GameData.MAP_MIN,Vector2i(8,8)))
	test.expect(world.prop_regions.size()>100 and world.active_props.size()<300,"full map keeps prop records while only nearby visuals exist")
	test.expect(world.destruction.objects.size()>9000,"streaming retains remote durability records")
	var id:String=world.active_props.keys()[0]
	var obj:Dictionary=world.destruction.objects[id]
	var position:Vector2=obj.visual.position
	var tile:Vector2i=obj.tile
	world.destruction.hit_area(position,40,15,1,"",Vector2.ZERO,-1,id)
	var hp:float=obj.hp
	test.expect(world.destruction.save_data(false)==world.destruction.save_data(),"partial hit matches a full durability scan")
	game.player.position=Vector2(11000,8000)
	await _settle()
	test.expect(not world.active_props.has(id) and obj.visual==null and obj.hp==hp,"leaving releases visuals without losing damage")
	world.destruction.hit_area(position,40,9999,1,"",Vector2.ZERO,-1,id)
	test.expect(obj.hp==0 and world.tile_at(tile.x,tile.y)==GameData.T_GRASS,"offscreen destruction still clears collision")
	var saved:Dictionary=world.destruction.save_data(false)
	test.expect(saved.has(id) and saved[id]==0 and saved==world.destruction.save_data(),"remote collapse updates the damage index")
	world.destruction.load_data(saved,world.destruction.salvaged.keys())
	test.expect(world.destruction.save_data(false)==saved,"loading rebuilds the sparse durability snapshot")
	game.player.position=position
	await _settle()
	test.expect(world.active_props.has(id) and obj.visual.broken and obj.visual.collapse_elapsed==CollapseAnimation.DURATION,"return after save/load creates the ruined final appearance")
	test.expect(world.destruction.salvage_yield(id).is_empty(),"streamed ruin cannot grant salvage twice")
	# Damage during a partial prefetch must not publish stale terrain later.
	var remote_key:=Vector2i(10,8)
	var remote_cell:=remote_key*World.CHUNK_TILES+Vector2i(4,4)
	var tile_index:=world._idx(remote_cell.x,remote_cell.y)
	world.terrain_chunks.erase(remote_key)
	var job:Dictionary=world._terrain_job(remote_key)
	while job.next<5*World.CHUNK_TILES: world._paint_chunk_step(job)
	world.terrain_prefetch[remote_key]=job
	world.map[tile_index]=GameData.T_DIRT
	world.refresh_terrain_tile(remote_cell)
	world.flush_terrain_changes()
	world._ensure_terrain(Rect2(Vector2(remote_cell)*32,Vector2(32,32)))
	var expected:=Image.create(32,32,false,Image.FORMAT_RGBA8)
	world._paint_tile(expected,remote_cell.x,remote_cell.y,remote_cell*32)
	var actual:Image=world.terrain_chunks[remote_key].texture.get_image().get_region(Rect2i(Vector2i(4,4)*32,Vector2i(32,32)))
	test.expect(actual.get_data()==expected.get_data(),"terrain changed during prefetch is repainted before publishing")
	test.expect(not world.terrain_prefetch.has(remote_key),"demand loading consumes or invalidates a partial prefetch")
	_water_edge(world)
	game.enter_house(World.HOUSE_DATA[2])
	await _settle()
	test.expect(world.active_props.is_empty(),"indoors releases outdoor prop visuals")
	game.exit_house(false)
	await _settle()
	test.expect(not world.active_props.is_empty(),"leaving a room restores nearby visuals")
	# A boundary column changes its own raster and invalidates adjacent faces.
	var cell:=Vector2i.ZERO
	for candidate:Vector2i in world.blocks.mountain_cells["0"]:
		if candidate.x%TerrainRenderCache.CHUNK_TILES==0 and world.blocks.height_at(candidate)>0:
			cell=candidate
			break
	test.expect(cell!=Vector2i.ZERO,"mountain fixture straddles the render cache boundary")
	game.change_layer(0,TerrainLayers.center(cell),false)
	await _settle()
	var cache:TerrainRenderCache=world.blocks.render_cache
	var key:=Vector3i(cell.x/TerrainRenderCache.CHUNK_TILES,cell.y/TerrainRenderCache.CHUNK_TILES,0)
	var before:Image=cache.chunks[key].viewport.get_texture().get_image()
	var rebuilds:=cache.rebuilds
	for i in 4:
		world.queue_redraw()
		await _settle()
	test.expect(cache.rebuilds==rebuilds,"animated world redraws reuse unchanged mountain rasters")
	world.blocks.hit(cell,0,9999)
	await _settle()
	var after:Image=cache.chunks[key].viewport.get_texture().get_image()
	test.expect(before.get_data()!=after.get_data(),"breaking a cached mountain visibly updates its actual texture")
	test.expect(cache.rebuilds>rebuilds and cache.rebuilds<=rebuilds+3,"boundary damage rebuilds only affected cached chunks")
	world.blocks.load_data({})
	test.expect(cache.chunks.is_empty(),"load invalidates all old block rasters")
	await _settle()
	for layer in [1,2]:
		game.change_layer(layer,Vector2(1424,528),false)
		await _settle()
		var floor:=TerrainLayers.cell_at(game.player.position)
		key=Vector3i(floor.x/TerrainRenderCache.CHUNK_TILES,floor.y/TerrainRenderCache.CHUNK_TILES,layer)
		before=cache.chunks[key].viewport.get_texture().get_image()
		world.blocks.hit(floor,layer,12)
		await _settle()
		after=cache.chunks[key].viewport.get_texture().get_image()
		test.expect(before.get_data()!=after.get_data(),"underground damage updates the current layer raster "+str(layer))
		game.set_camera_zoom(0.65)
		await _settle()
		test.expect(cache.chunks.size()<=TerrainRenderCache.MAX_CHUNKS,"zoomed underground view respects the render cache budget")
	game.set_camera_zoom(1.0)
	game.change_layer(0,Vector2(512,1040),false)
	for i in 12:
		game.player.position=Vector2(800+i*1024,1600+(i%3)*1024)
		await _settle()
	test.expect(cache.chunks.size()<=TerrainRenderCache.MAX_CHUNKS and world.terrain_chunks.size()<=World.MAX_TERRAIN_CHUNKS,"travel evicts both raster caches within their budgets")
	test.expect(world.active_props.size()<400,"travel does not accumulate prop nodes")
	game.player.position=Vector2(512,1040)
	await _settle()
	game.get_viewport().get_texture().get_image().save_png("res://shot_render_opening.png")
	print("RENDERTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	game.get_tree().quit(0 if test.failures.is_empty() else 1)

func _compare_shoulders(world:World) -> void:
	# 按旧版的 256px 原画坐标直接求参考值，对照所有硬路与软土组合。
	var brush:=world.shoulders
	for style:int in [6,7,8,10,11,12]:
		var matches:=true
		for mask in range(1,16):
			for hard in range(16 if style==7 else 1):
				if (mask&hard)!=hard: continue
				var cell:=Vector2i((style*3+mask+hard)%16,(style+mask*7+hard)%16)
				var img:=brush._piece(world.ground_tiles[style],style,cell,mask,hard)
				var original:Image=world.ground_tiles[style].get_region(Rect2i(cell*16,Vector2i(16,16)))
				var alpha:=brush.opacity(style,Vector2i(cell.x^8,cell.y^8),mask,hard)
				var field:=brush._weight(mask)
				var paving:=brush._weight(hard)
				for y in 16:
					for x in 16:
						var i:=(y if cell.y%2==0 else 15-y)*16+(x if cell.x%2==0 else 15-x)
						var grain:=brush._grain[((cell.y*16+y)&127)*128+((cell.x*16+x)&127)]*(0.7 if style==6 else 1.0)
						var weight:=smoothstep(0.12,0.88,field[i]+grain*0.54) if style>=10 else smoothstep(0.23,0.76,field[i]+grain)
						if style==7: weight*=0.46+0.32*smoothstep(0.0,0.93,paving[i])
						var pixel:=img.get_pixel(x,y)
						var base:=original.get_pixel(x,y)
						if pixel.a8!=roundi(weight*255.) or pixel.a8!=alpha[y*16+x] or pixel.r!=base.r or pixel.g!=base.g or pixel.b!=base.b:
							matches=false
		test.expect(matches,"shared opacity preserves the source and feathered edge "+str(style))

func _compare_ridges(blocks:TerrainLayers,span:Rect2i) -> void:
	var area:=span.grow(MountainRelief.CREST_SPACING)
	var heights:=MountainRelief.ridge_heights(blocks,area,blocks.surface_wear(area))
	var ok:=true
	for y in range(span.position.y,span.end.y):
		for x in range(span.position.x,span.end.x):
			var cell:=Vector2i(x,y)
			var k:=(y-area.position.y)*area.size.x+x-area.position.x
			var h:=blocks.walk_height(cell)
			if heights[k]!=maxi(0,h): ok=false
			if h<3: continue
			var expected:=true
			for a in range(x-2,x+3):
				for b in range(y-2,y+3):
					var other:=Vector2i(a,b)
					var height:=blocks.walk_height(other)
					if height>h or height==h and (LandscapeArt.variety(other)>LandscapeArt.variety(cell) or LandscapeArt.variety(other)==LandscapeArt.variety(cell) and other<cell):
						expected=false
			if MountainRelief.crest(heights,area.size.x,k,cell)!=expected: ok=false
	test.expect(ok,"peak selection matches neighboring walk heights "+str(span))

func _water_edge(world:World) -> void:
	# 在四块地面的交界处增减一格水。邻水的土色也参与下一格四角的插值。
	var site:=Vector2i.ZERO
	for y in range(1,6):
		for x in range(1,7):
			var q:=Vector2i(x,y)*World.CHUNK_TILES
			var ix:=GameData.surface_index(q.x,q.y)
			if world.map[ix]!=GameData.T_GRASS or world.bridge_tiles.has(ix): continue
			if world._ground_material(q.x-1,q.y)==12 or world._ground_material(q.x,q.y-1)==12: continue
			site=q
			break
		if site!=Vector2i.ZERO: break
	test.expect(site!=Vector2i.ZERO,"find a dry corner for a temporary pool")
	if site==Vector2i.ZERO: return
	var index:=GameData.surface_index(site.x,site.y)
	var keys:=world._ensure_terrain(Rect2(Vector2(site)*32-Vector2(96,96),Vector2(192,192)))
	test.expect(keys.size()==4,"the shoreline test spans four texture caches")
	var initial:=world._materials[index-1]
	var sample:=Image.create(32,32,false,Image.FORMAT_RGBA8)
	for tile:int in [GameData.T_WATER,GameData.T_GRASS]:
		world.map[index]=tile
		world.refresh_terrain_tile(site)
		world.flush_terrain_changes()
		test.expect(world._materials[index-1]==(12 if tile==GameData.T_WATER else initial),"water and restored bank update adjacent base materials "+str(tile))
		var copies:={}
		for key in keys: copies[key]=world.terrain_chunks[key].texture.get_image()
		for dy in range(-2,3):
			for dx in range(-2,3):
				var cell:=site+Vector2i(dx,dy)
				var key:=cell/World.CHUNK_TILES
				world._paint_tile(sample,cell.x,cell.y,cell*32)
				var readback:Image=copies[key].get_region(Rect2i((cell-key*World.CHUNK_TILES)*32,Vector2i(32,32)))
				test.expect(readback.get_data()==sample.get_data(),"shoreline matches independent tile raster %s/%d"%[str(cell),tile])

func _settle() -> void:
	game._update_camera(0)
	game.camera.reset_smoothing()
	for i in 3: await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
