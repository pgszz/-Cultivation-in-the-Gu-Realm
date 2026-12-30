class_name DevCatalog
extends RefCounted

## 从正式数据表生成调试可用的清单。命令行和选择器使用同一批 ID。
const GROUPS := {"give":"物品","gu":"蛊虫","goto":"地点","spawn":"生灵","weather":"天气"}
var entries := {"give":{},"gu":{},"goto":{},"spawn":{},"weather":{}}

func _init() -> void:
	entries.weather.auto={"name":"自动","title":"自动   ·   恢复五域预报"}
	for id in WeatherData.TYPES:
		var label:String=WeatherData.TYPES[id].name
		entries.weather[id]={"name":label,"title":label+"   ·   "+WeatherData.description(id)}
	for table in [Inventory.ITEM_INFO,FoodSystem.GRAINS]:
		for id in table:
			var title:String=table[id].name
			entries.give[id]={"name":title,"title":title.get_slice("（",0)}
	for id in GameData.GU_ORDER:
		var data:Dictionary=GameData.GU[id]
		entries.gu[id]={"name":data.name,"title":"%d 转   %s   ·   %s"%[data.rank,data.name,data.skill.name]}
	for house in World.HOUSE_DATA:
		_place(house,0,house.pos+Vector2(0,50))
	for site in World.EXPLORATION_SITES:
		_place(site,0,TerrainLayers.center(site.pos))
	for hole in TerrainLayers.ENTRANCES:
		_place(hole,0,hole.pos)
	for site in TerrainLayers.SITES:
		_place(site,site.layer,site.pos)
	for home in WildlifeSystem.HABITATS:
		_place(home,0,WildlifeSystem.center(home))
	for id in WildlifeSystem.SPECIES:
		var data:=WildlifeSystem.species_data(id)
		entries.spawn[id]={"name":data.name,"title":("妖兽" if data.is_monster else "动物")+"   ·   "+data.name}

func _place(row: Dictionary, layer: int, pos: Vector2) -> void:
	var area:String=["地表","地下一层","地下二层"][layer]
	entries.goto[row.id]={"name":row.name,"title":area+"   ·   "+row.name,"layer":layer,"pos":pos}

func match_ids(group: String, query: String) -> PackedStringArray:
	var matches:=PackedStringArray()
	if not entries.has(group): return matches
	for id in entries[group]:
		var entry:Dictionary=entries[group][id]
		if query=="" or query.to_lower() in id or query in entry.title or query in entry.name:
			matches.append(id)
	return matches

func resolve(group: String, key: String) -> String:
	var rows:Dictionary=entries[group]
	if rows.has(key.to_lower()): return key.to_lower()
	var found:=""
	for id in rows:
		if rows[id].name==key or rows[id].title==key:
			if found!="": return ""
			found=id
	return found
