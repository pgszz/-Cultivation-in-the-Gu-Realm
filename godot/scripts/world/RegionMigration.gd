class_name RegionMigration
extends RefCounted

## 地图 v10 → v11 只北移旧北原，保留青茅山坐标和旧中洲南口。迷雾按原行宽由 FogOfWar 另行重排。
const OLD_NORTH := Rect2i(-384,-896,1152,448)
const OFFSET := GameData.NORTH_RECT.position-OLD_NORTH.position

static func from_v10(cell:Vector2i) -> Vector2i:
	return cell+OFFSET if OLD_NORTH.has_point(cell) else cell

static func _shift(pos:Vector2) -> Vector2:
	if not pos.is_finite(): return pos
	var cell:=TerrainLayers.cell_at(pos)
	return pos+Vector2(from_v10(cell)-cell)*GameData.TILE

static func _pair(data:Dictionary,key:String) -> void:
	var pair:Variant=data.get(key)
	if pair is Array and pair.size()==2 and _number(pair[0]) and _number(pair[1]):
		var pos:=_shift(Vector2(pair[0],pair[1]))
		data[key]=[pos.x,pos.y]

static func _number(value:Variant) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(value))

static func _key(id:String) -> String:
	var parts:=id.split(":")
	if parts.size()<3 or parts[0] not in ["0","tile"]: return id
	if not parts[1].is_valid_int() or not parts[2].is_valid_int(): return id
	var cell:=from_v10(Vector2i(parts[1].to_int(),parts[2].to_int()))
	parts[2]=str(cell.y)
	return ":".join(parts)

static func _keys(data:Dictionary,field:String) -> void:
	if not data.get(field) is Dictionary: return
	var entries:Dictionary={}
	for id in data[field]:
		if id is String: entries[_key(id)]=data[field][id]
	data[field]=entries

static func snapshot(source:Dictionary) -> Dictionary:
	if int(source.get("map_version",0))!=10 or int(source.get("map_width",0))!=1152:
		return NorthTerrain.migrate_snapshot(source)
	var d:=source.duplicate(true)
	if d.get("house_id","")=="" and int(d.get("world_layer",0))==0: _pair(d,"position")
	if int(d.get("waypoint_layer",0))==0: _pair(d,"waypoint")
	if d.get("shang_city") is Dictionary: _pair(d.shang_city,"return_pos")
	for field in ["map_pins","ground_drops"]:
		if not d.get(field) is Array: continue
		for row in d[field]:
			if not row is Dictionary or row.get("area","layer:0")!="layer:0" or row.get("layer",0)!=0: continue
			if not _number(row.get("x")) or not _number(row.get("y")): continue
			var pos:=_shift(Vector2(row.x,row.y))
			row.x=pos.x
			row.y=pos.y
	for field in ["world_damage","wood_impacts","environment"]: _keys(d,field)
	if d.get("world_salvaged") is Array:
		for i in d.world_salvaged.size():
			if d.world_salvaged[i] is String: d.world_salvaged[i]=_key(d.world_salvaged[i])
	if d.get("terrain_layers") is Dictionary: _keys(d.terrain_layers,"damage")
	if d.get("environment") is Dictionary:
		for state in d.environment.values():
			if not state is Dictionary or state.get("layer",-1)!=0: continue
			if not _number(state.get("x")) or not _number(state.get("y")): continue
			state.y=from_v10(Vector2i(state.x,state.y)).y
			for field in ["rock","object"]:
				if state.get(field) is String: state[field]=_key(state[field])
	return d
