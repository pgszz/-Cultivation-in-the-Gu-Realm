class_name WindowLights
extends RefCounted

## 位置相对于实际裁出的门脸。灯笼依附屋檐，窗纸透光保留原画条棂。
## Vector3 为灯笼中心和半径，Vector4 为窗户中心、宽和高，均归一化到图框。
const LANTERNS:={
	557:[Vector3(0.087,0.62,0.045),Vector3(0.915,0.62,0.045)],
	558:[Vector3(0.119,0.32,0.048),Vector3(0.877,0.32,0.048),Vector3(0.060,0.59,0.042),Vector3(0.94,0.59,0.042)],
	561:[Vector3(0.108,0.62,0.044),Vector3(0.891,0.62,0.044)],
	0:[Vector3(0.23,0.37,0.032),Vector3(0.79,0.37,0.032),Vector3(0.115,0.639,0.034),Vector3(0.91,0.639,0.034),Vector3(0.393,0.704,0.036),Vector3(0.646,0.704,0.036)],
	1:[Vector3(0.325,0.54,0.034),Vector3(0.671,0.54,0.034)],
	2:[Vector3(0.061,0.66,0.031),Vector3(0.919,0.66,0.031)],
	3:[Vector3(0.376,0.71,0.03),Vector3(0.665,0.71,0.03)],
	6:[Vector3(0.09,0.573,0.036),Vector3(0.922,0.573,0.036)],
	48:[Vector3(0.39,0.68,0.04),Vector3(0.64,0.68,0.04)],
	500:[Vector3(0.19,0.393,0.039),Vector3(0.83,0.393,0.039),Vector3(0.31,0.654,0.033),Vector3(0.71,0.654,0.033)],
	503:[Vector3(0.161,0.393,0.038),Vector3(0.818,0.393,0.038),Vector3(0.32,0.66,0.032),Vector3(0.676,0.66,0.032)],
	506:[Vector3(0.328,0.59,0.039),Vector3(0.698,0.59,0.039)],
	204:[Vector3(0.37,0.715,0.04),Vector3(0.711,0.715,0.04)],
	207:[Vector3(0.25,0.646,0.04),Vector3(0.758,0.646,0.04)]
}
const PANES:={
	557:[Vector4(0.50,0.652,0.186,0.184)],
	558:[Vector4(0.50,0.665,0.164,0.192),Vector4(0.279,0.303,0.091,0.085),Vector4(0.72,0.303,0.091,0.085)],
	559:[Vector4(0.50,0.641,0.13,0.148),Vector4(0.29,0.59,0.129,0.12)],
	560:[Vector4(0.50,0.717,0.148,0.152)],
	561:[Vector4(0.28,0.672,0.10,0.158),Vector4(0.72,0.672,0.10,0.158)],
	0:[Vector4(0.50,0.395,0.36,0.078)],
	1:[Vector4(0.227,0.635,0.139,0.15),Vector4(0.783,0.635,0.139,0.15)],
	2:[Vector4(0.5,0.421,0.54,0.084)],
	6:[Vector4(0.233,0.607,0.147,0.12),Vector4(0.769,0.607,0.147,0.12)],
	500:[Vector4(0.5,0.697,0.137,0.146)],
	503:[Vector4(0.49,0.376,0.456,0.110),Vector4(0.494,0.71,0.10,0.119)]
}

static func frame(house:WorldProp) -> int:
	if house.field_frame>=0: return house.field_frame
	var id:=house.object_id.trim_prefix("house:")
	if StreetArt.ORIGINAL.has(id): return StreetArt.ORIGINAL[id]
	return int(SettlementData.building(id).get("art",-1))

static func alive(house:WorldProp,u:float) -> bool:
	if house.broken: return false
	if house.structure==null: return true
	return house.structure.hp[clampi(int(u*3.),0,2)]>0.

static func paint(layer:Node2D,house:WorldProp,t:float,power:float,low:bool) -> void:
	if power<0.02: return
	var idx:=frame(house)
	var rect:=house.art_box(house.artwork())
	var foot:=house.position
	var lean:=Vector2.ZERO
	if house.material!=null:
		lean=((foot-house.world.camera_pos-house.world.view_size*0.5)*0.023).clamp(Vector2(-10,-6),Vector2(10,6))*clampf(-rect.position.y/166.,0.,1.)
	var pulse:=0.95+0.044*sin(t*4.51+foot.x)+0.018*cos(t*7.83+foot.y)
	var opacity:=power*pulse
	for pane:Vector4 in PANES.get(idx,[]):
		if not alive(house,pane.x): continue
		var center:=foot+rect.position+rect.size*Vector2(pane.x,pane.y)+lean*(1.-pane.y)
		var extent:=Vector2(pane.z,pane.w)*rect.size
		layer._window(center,extent,opacity*0.89)
		layer._core(center,extent.length()*1.49,Color("ff973b"),opacity*0.21)
	if not PANES.has(idx) and alive(house,0.5):
		var door:=foot+rect.position+rect.size*Vector2(0.5,0.719)+lean*0.281
		layer._window(door,rect.size*Vector2(0.176,0.187),opacity*0.46)
		layer._core(door,47,Color("ffad57"),opacity*0.34)
	if low: return
	for lamp:Vector3 in LANTERNS.get(idx,[]):
		if not alive(house,lamp.x): continue
		var at:=foot+rect.position+rect.size*Vector2(lamp.x,lamp.y)+lean*(1.-lamp.y)
		var r:=lamp.z*rect.size.x
		layer._lantern(at,r,opacity)
