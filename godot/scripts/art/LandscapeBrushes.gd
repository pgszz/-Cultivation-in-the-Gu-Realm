class_name LandscapeBrushes
extends RefCounted

## 加载页按时间片准备可复用的纹理边缘。没有场景坐标、地表数据或游戏状态。
## 如果窗口帧率较低，剩余组合仍由 World 和 RoadShoulder 在首次用到时生成。
const PATTERNS:=[1,2,4,8,3,5,10,12,15,7,11,13,14,6,9]
const MATS:=[10,3,2]
const PAVING:=[7,10,6,11,RoadShoulder.SOFT_EARTH,12,8]
const SOURCE_COUNT:=13
const GROUND_COUNT:=64+2*16
const QUADS:=16*16
var mask_count:=GROUND_COUNT+QUADS*PAVING.size()
var index:=0
var next_source:=0
var mixed_index:=0
var blends:Array[Vector2i]=[]

func _init() -> void:
	# 同一个角的硬土、软土和草地共有 3^4 种排列。排除已在整路阶段准备的组合。
	for mask:int in PATTERNS:
		for hard in range(1,mask):
			if (mask&hard)==hard: blends.append(Vector2i(mask,hard))

func warm(w:World,deadline:int) -> void:
	if next_source<SOURCE_COUNT:
		w.prepare_ground_source(next_source)
		next_source+=1
		return
	while index<PATTERNS.size()*mask_count and Time.get_ticks_usec()<deadline:
		var mask:int=PATTERNS[index/mask_count]
		var local:=index%mask_count
		index+=1
		if local<GROUND_COUNT:
			for kind:int in MATS:
				var period:=8 if kind>=6 else 4
				if local<period*period:
					var cell:=Rect2i((local%period)*32,(local/period)*32,32,32)
					w.ground_edge(kind,cell,mask)
					break
				local-=period*period
		else:
			local-=GROUND_COUNT
			var pavement:int=PAVING[local/QUADS]
			var style:int=7 if pavement==RoadShoulder.SOFT_EARTH else pavement
			if mask==15 and style!=7: continue
			var quarter:=Vector2i(local%16,(local%QUADS)/16)
			w.shoulders._piece(w.ground_tiles[style],style,quarter,mask,mask if pavement==7 else 0)
	while mixed_index<blends.size()*64 and Time.get_ticks_usec()<deadline:
		var pair:=blends[mixed_index/64]
		var phase:=Vector2i(mixed_index&7,(mixed_index/8)&7)
		w.shoulders.opacity(7,phase,pair.x,pair.y)
		mixed_index+=1
