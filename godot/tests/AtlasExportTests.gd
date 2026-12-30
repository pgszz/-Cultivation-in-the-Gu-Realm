extends SceneTree

# 从新建、无角色的隔离工程导出游戏初始地表。仅写公开地图字段，不触碰玩家存档。
const REGIONS:={"north":GameData.NORTH_RECT,"south":GameData.SOUTH_RECT,"central":GameData.CENTRAL_RECT,
	"west":GameData.WEST_RECT,"east":GameData.EAST_RECT}
var suite:=CanonTests.new()
var icons:Dictionary={}

func _initialize() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Gudao-QA-"):
		push_error("Atlas export requires a QA copy")
		quit(1)
		return
	_run.call_deferred()

func _art_sources() -> void:
	var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/regions/SOURCE.json"))
	var mapped:={}
	var sheets:=0
	for source in manifest.generated:
		if not source.has("frames"): continue
		sheets+=1
		for i in range(int(source.frames[0]),int(source.frames[1])+1):
			var tex:=RegionArt.sprite(i)
			var name:String=tex.atlas.resource_path.get_file()
			var valid:=Rect2(Vector2.ZERO,tex.atlas.get_size()).encloses(tex.region)
			suite.expect(not mapped.has(i) and name==source.file and valid and tex.region.has_area(),"original sheet and rectangle "+str(i)+" "+name)
			mapped[i]=true
	suite.expect(sheets==28 and mapped.size()==RegionArt.FRAMES.size() and mapped.size()==363,"complete regional art manifest")
	print("ATLAS sources=",sheets," regions=",mapped.size())

func _paths(lines:Array[PackedVector2Array]) -> Array:
	var paths:=[]
	for line in lines:
		var points:=[]
		for pt:Vector2 in line:
			suite.expect(GameData.MAP_RECT.has_point(Vector2i(pt.floor())),"path inside surface "+str(pt))
			points.append([pt.x,pt.y])
		suite.expect(points.size()>=2,"complete path")
		paths.append(points)
	return paths

func _icon(texture:AtlasTexture) -> int:
	var key:=texture.atlas.resource_path+str(texture.region)
	if not icons.has(key):
		var icon:=texture.get_image()
		if icon.is_compressed(): icon.decompress()
		var scale:=144.0/maxi(icon.get_width(),icon.get_height())
		icon.resize(roundi(icon.get_width()*scale),roundi(icon.get_height()*scale),Image.INTERPOLATE_LANCZOS)
		icons[key]=Marshalls.raw_to_base64(icon.save_webp_to_buffer(false,0.88))
	return icons.keys().find(key)

# 导出与实机相同的路格和通往门口的短路。独立行图可以离线计算任意两点的通路。
func _network(w:World,points:Array) -> String:
	var guide:=TravelGuide.new()
	guide._build(w)
	var mask:=PackedByteArray()
	mask.resize(GameData.MAP_W*GameData.MAP_H/8)
	for n in guide.road_count:
		var i:=guide._queue[n]
		mask[i>>3]|=1<<(i&7)
	for point:Dictionary in points:
		var start:=GameData.surface_index(point.x,point.y)
		var link:=guide._link(w.map,start)
		suite.expect(not link.is_empty() and guide._grid[link[-1]]==TravelGuide.LINKED,"connected to main roads "+point.id)
		for i in link: mask[i>>3]|=1<<(i&7)
	_validate_corridors(w,mask)
	print("ATLAS network=",guide.road_count," stops=",points.size()," icons=",icons.size())
	return Marshalls.raw_to_base64(mask)

# 检查实际导出的全部路格和门前短路，不以路格标记代替人物碰撞。
# 每条无向边仅检查一次。跨格除端点外还会经过边中点，须容纳半径为 12 的角色。
func _validate_corridors(w:World,mask:PackedByteArray) -> void:
	var cells:=0
	var edges:=0
	var hits:=0
	var small_sample:=[]
	var begin:=Time.get_ticks_msec()
	for index in mask.size():
		var bits:=mask[index]
		if bits==0: continue
		for bit in 8:
			if not (bits&(1<<bit)): continue
			var i:=index*8+bit
			var cell:=GameData.surface_cell(i)
			var p:=TerrainLayers.center(cell)
			var valid:=GameData.MAP_RECT.grow(-1).has_point(cell)
			cells+=1
			if not valid or w.collides(p.x,p.y,12,true) or (w.water_at(p) and not w.sailing_at(p)):
				hits+=1
				if small_sample.size()<8: small_sample.append(["cell",cell])
			if not valid: continue
			for delta in [1, GameData.MAP_W]:
				var j:int=i+delta
				if not (mask[j>>3]&(1<<(j&7))): continue
				var other:=GameData.surface_cell(j)
				var mid:=(p+TerrainLayers.center(other))*0.5
				edges+=1
				if w.collides(mid.x,mid.y,12,true) or not w.blocks.can_cross(cell,other) or not w.blocks.can_cross(other,cell):
					hits+=1
					if small_sample.size()<8: small_sample.append(["edge",cell,other])
	print("ATLAS collision cells=",cells," edges=",edges," blocked=",hits," ms=",Time.get_ticks_msec()-begin)
	suite.expect(cells>0 and edges>=cells-1 and hits==0,"walkable road centres and crossings "+str(small_sample))

func _streets(w:World) -> Dictionary:
	var renderer:=StreetAtlas.new()
	var streets:={}
	var centers:=StreetAtlas.centers()
	var start:=Time.get_ticks_msec()
	for id in centers:
		var bounds:=Rect2i(centers[id]-StreetAtlas.TOWN_SIZE/2,StreetAtlas.TOWN_SIZE)
		var image:=renderer.bake(w,bounds)
		suite.expect(GameData.MAP_RECT.encloses(bounds) and image.get_size()==bounds.size*StreetAtlas.UNIT,"street view "+id)
		streets[id]={"bounds":[bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y],
			"src":Marshalls.raw_to_base64(image.save_webp_to_buffer(false,0.83))}
	print("ATLAS streets=",streets.size()," ms=",Time.get_ticks_msec()-start)
	return streets

func _records(directory:WorldDirectory,sites:Array,doors:Array) -> Array:
	directory.refresh()
	var records:=[]
	var references:={}
	var points:={}
	for p in sites+doors: points[p.id]=p
	for entry:Dictionary in directory.entries:
		var name:String=entry.region+"/"+entry.key
		if entry.site!="":
			suite.expect(points.has(entry.site),"linked record "+name)
			references[name]=entry.site
			var site:Dictionary=points[entry.site]
			site.book_name=entry.name
			site.placement=WorldDirectory.TITLES[entry.kind]
			site.book=entry.kind!=WorldDirectory.GAME
		else: references[name]="record:"+name
	for entry:Dictionary in directory.entries:
		if entry.site!="": continue
		var key:String=entry.key
		var prefix:String=entry.region+"/"
		var id:String=references[prefix+key]
		var related:=[]
		var sources:=PackedStringArray()
		var category:=""
		var item:Dictionary
		match entry.region:
			"south":
				item=SouthernBorderData.entry(key)
				category="家族" if key.begins_with("clan:") else "山川"
				for ref in item.sources: sources.append(SouthernBorderData.SOURCES[ref].title)
				for point in MapPlaces.APPROACHES.get(key,[]): related.append(point)
				if MapPlaces.CLAN_HALLS.has(item.id): related.append(MapPlaces.CLAN_HALLS[item.id])
				for field in ["site","related"]:
					if item.get(field,"")!="": related.append(references[prefix+item[field]])
			"central":
				var sect:=CentralContinentData.SECTS.has(key)
				item=CentralContinentData.SECTS[key] if sect else CentralContinentData.SITES[key]
				category="门派" if sect else "秘地"
				for ref in item.sources: sources.append(CentralContinentData.SOURCES[ref][0])
				if item.has("site"): related.append(references[prefix+item.site])
				for other in item.get("links",[]): related.append(references[prefix+other])
			"east":
				item=EasternSeaData.ENTRIES[key]
				category=item.type
				for ref in item.sources: sources.append(EasternSeaData.SOURCES[ref])
				for other in item.links: related.append(references[prefix+other])
		suite.expect(not category.is_empty() and not sources.is_empty(),"documented reference "+id)
		records.append({"id":id,"name":entry.name,"region":entry.region,"kind":"record",
			"category":category,"text":entry.fact,"fact":item.get("era",item.get("note","")),
			"source":"、".join(sources),"links":related,"book":true})
	suite.expect(records.size()==46 and directory.entries.size()==249,"complete geographic catalogue")
	for p in sites: suite.expect(p.has("book"),"site in directory "+p.id)
	return records

# 独立商区有自己的像素坐标。附图取自同一个街图控件，并导出五座商楼和南门间的可走路径。
func _commercial_district(city:ShangCity) -> Dictionary:
	var view:=SubViewport.new()
	view.size=Vector2i(2000,1400)
	view.size_2d_override=Vector2i(800,560)
	view.size_2d_override_stretch=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var city_map:=ShangCityMap.new()
	city_map.city=city
	city_map.text_scale=float(view.size.x)/view.size_2d_override.x
	view.add_child(city_map)
	city_map.size=Vector2(view.size_2d_override)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=view.get_texture().get_image()
	suite.expect(image.get_size()==view.size and image.save_png("res://shot_five_shang.png")==OK,"city plate from the real guide")
	var places:=[]
	var routes:=[]
	for id:String in ShangCityData.SERVICES:
		var start:=ShangCityData.destination(id)
		var hit:Rect2=city_map.targets[id]
		var ref:Vector2=ShangCityData.GATE if id=="gate" else Vector2(ShangCityData.building(id).pos)
		suite.expect(hit.grow(1).has_point(ref/ShangCityData.SIZE*city_map.size),"city map matches district position "+id)
		var loc:=start-ShangCityData.ORIGIN
		places.append({"id":id,"icon":_icon(ShangCityData.illustration(id)),"name":ShangCityData.place_name(id),"service":ShangCityData.SERVICES[id],
			"x":loc.x,"y":loc.y,"bounds":[roundi(hit.position.x*city_map.text_scale),roundi(hit.position.y*city_map.text_scale),roundi(hit.size.x*city_map.text_scale),roundi(hit.size.y*city_map.text_scale)]})
		for target:String in ShangCityData.SERVICES:
			if target==id: continue
			var path:=city.streets.path(city,start,target)
			var points:=[]
			for pos:Vector2 in path: points.append([pos.x-ShangCityData.ORIGIN.x,pos.y-ShangCityData.ORIGIN.y])
			suite.expect(path.size()>=2 and path[0]==start and path[-1]==ShangCityData.destination(target),"district path "+id+" to "+target)
			routes.append({"from":id,"to":target,"points":points})
	view.queue_free()
	print("ATLAS shang courtyard=",places.size()," routes=",routes.size()," plate=",image.get_size())
	return {"entry":"shangliang","width":image.get_width(),"height":image.get_height(),"places":places,"routes":routes,
		"src":Marshalls.raw_to_base64(image.save_webp_to_buffer(false,0.93))}

func _run() -> void:
	var game:Node=load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await process_frame
	await RenderingServer.frame_post_draw
	var loading:=root.get_texture().get_image()
	suite.expect(loading.save_png("res://shot_five_loading.png")==OK,"loading capture")
	await game.wait_for_world()
	game.set_process(false)
	var world:World=game.world
	var atlas:WorldAtlas=game.minimap_ui.world_atlas
	_art_sources()
	atlas.prepare()
	var sites:=[]
	var buildings:=[]
	var facades:={}
	var regions:={}
	var counts:={}
	var ids:={}
	var camps:=0
	for key:String in REGIONS:
		var rect:Rect2i=REGIONS[key]
		var lore:Dictionary=WorldLore.REGIONS[key]
		regions[key]={"name":lore.name,"wall":lore.wall,"text":lore.text,"color":"#"+lore.color.to_html(false),
			"bounds":[rect.position.x,rect.position.y,rect.size.x,rect.size.y]}
		counts[key]=0
	for site in World.EXPLORATION_SITES:
		var cell:Vector2i=site.pos
		var region:=FiveRegions.region_at(cell)
		var source:=FiveRegions.provenance(site)
		suite.expect(not ids.has(site.id) and REGIONS.has(region) and not String(site.name).is_empty(),"unique site "+site.id)
		suite.expect(REGIONS[region].has_point(cell) and not String(source[0]).is_empty(),"placed and documented "+site.id)
		ids[site.id]=true
		counts[region]+=1
		if site.kind=="camp": camps+=1
		var picture:=RegionArt.site_frame(site)
		suite.expect(picture>=0 and picture<RegionArt.FRAMES.size(),"painted site "+site.id)
		sites.append({"icon":_icon(RegionArt.sprite(picture)),"id":site.id,"name":site.name,"x":cell.x,"y":cell.y,"kind":site.kind,"region":region,
			"text":site.text,"source":source[0],"fact":source[1],"town":FiveRegions.TOWNS.has(site.id)})
	for house in World.HOUSE_DATA:
		var door:=MapPlaces.doorway(house)
		var cell:Vector2i=door.pos
		var region:=FiveRegions.region_at(cell)
		var clan:String=house.get("clan","guyue")
		var district:String=door.district
		var center:=TerrainLayers.center(cell)
		suite.expect(world.house_at(center).get("id")==house.id and not world.collides(center.x,center.y,12),"walkable doorway "+house.id)
		suite.expect(not ids.has("house:"+house.id) and REGIONS.has(region) and district!="","distinct door "+house.id)
		ids["house:"+house.id]=true
		var supplies:=SettlementData.supplies(house.id,root.get_node("Inv"))
		var service:=SettlementData.service(house.id)
		var counter:=-1
		if (not supplies.is_empty() and RegionArt.FURNITURE.has(service)) or StreetArt.WORK.has(service):
			counter=_icon(RegionArt.counter(house.get("region",""),service))
		var actual:=SettlementData.stock(house.id)
		var matches:=supplies.size()==actual.size()
		for goods in supplies:
			if goods.name.is_empty() or goods.price!=actual.get(goods.id,-1) or goods.count<1: matches=false
		suite.expect(matches,"initial supply names and prices "+house.id)
		var facade:=PaintedArt.prop(String(house.get("kind","house")),door.id)
		var icon:=_icon(facade)
		suite.expect(not facades.has(icon) and Rect2(Vector2.ZERO,facade.atlas.get_size()).encloses(facade.region),"unique complete doorway engraving "+house.id)
		facades[icon]=house.id
		buildings.append({"id":"house:"+house.id,"name":house.name,"x":cell.x,"y":cell.y,"kind":"house","region":region,
			"text":house.hint,"district":district,"resident":house.get("resident",""),"clan":clan,
			"service":door.label,"supplies":supplies,"counter":counter,"cave":house.get("kind","")=="cave","hidden":house.id in ["flower_cave","spring_cave"],
			"icon":icon})
		if service in ["tea","atelier","post"]:
			var venue:Dictionary=buildings.back()
			venue.street_service=service
			venue.service_note={
				"tea":"一碗%s花费 %d 元石，常沏恢复 %d 体力，缓解 %d 蛮力负担。清饮偏重体力，浓煎多缓解负担。掌茶人记得你上次在这里喝的茶。"%[StreetServices.TEAS[region],StreetServices.COST,StreetServices.REFILL,StreetServices.RELIEF],
				"atelier":"带猎获到柜前接工单，可换绷带、木料或竹酒。所需材料和行囊余量会在柜台列出。",
				"post":"按姓名询问行踪，也可捎一封亲笔信。街坊会走动，进游戏后到驿站寻访。"
			}[service]
			if service=="post":
				venue.neighbours=[]
				for id in StreetFolk.locals(clan):
					var who:=StreetFolk.profile(id)
					venue.neighbours.append({"name":who.name,"job":who.job})
				suite.expect(venue.neighbours.size()==4,"post has four neighbours "+house.id)
	var pictures:={}
	for point in sites+buildings:
		suite.expect(not pictures.has(point.icon),"independent illustration "+point.id)
		pictures[point.icon]=true
	suite.expect(buildings.filter(func(h):return not h.supplies.is_empty()).size()==58,"all 58 fixed supply counters")
	suite.expect(counts=={"south":96,"north":21,"central":27,"west":29,"east":30} and camps==28,"region totals")
	suite.expect(sites.size()==203 and buildings.size()==130,"all sites and entrances")
	suite.expect(world.minimap_image.get_size()==GameData.MAP_RECT.size,"one pixel per cell")
	suite.expect(world.minimap_image.save_png("res://shot_five_surface.png")==OK,"surface capture")
	var district_atlas:Dictionary=await _commercial_district(game.shang_city)
	for point in district_atlas.places:
		suite.expect(not pictures.has(point.icon),"independent market illustration "+point.id)
		pictures[point.icon]=true
	suite.expect(pictures.size()==339 and icons.size()==372,"203 stops, 130 doors, 6 city places, 33 counters")
	var payload:={"city":district_atlas,"version":GameData.MAP_VERSION,"origin":[GameData.MAP_MIN.x,GameData.MAP_MIN.y],
		"width":GameData.MAP_W,"height":GameData.MAP_H,"regions":regions,"sites":sites,"buildings":buildings,
		"records":_records(game.minimap_ui.world_directory,sites,buildings),
		"network":_network(world,sites+buildings),"icons":icons.values(),"streets":_streets(world),
		"land":_paths(atlas.land_paths),"sea":_paths(atlas.sea_paths)}
	var file:=FileAccess.open("res://atlas_data.json",FileAccess.WRITE)
	suite.expect(file!=null,"atlas data file")
	if file!=null:
		file.store_string(JSON.stringify(payload))
		file.close()
		var parsed:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://atlas_data.json"))
		suite.expect(parsed.sites.size()==sites.size() and parsed.buildings.size()==buildings.size(),"round trip")
	print("ATLAS sites=",counts," buildings=",buildings.size()," paths=",payload.land.size(),"/",payload.sea.size())
	print("ATLASEXPORTTEST checked=%d failures=%s"%[suite.checked,suite.failures])
	quit(0 if suite.failures.is_empty() else 1)
