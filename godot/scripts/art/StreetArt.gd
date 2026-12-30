class_name StreetArt
extends RefCounted

## 57 间新店与五处旧寨正面。边界随每幅画的瓦檐和台阶手调，避免露出相邻门脸。
const BASE:=500
const ORIGINAL:={"clinic":557,"shop":558,"home":559,"archive":560,"ancestral":561}
const TABLES:=600
const REGION_ROW:={"south":0,"central":1,"north":2,"west":3,"east":4}
const WORK:={"tea":0,"atelier":1,"post":2}
const SHEETS:=["streets_a","streets_b","streets_c","streets_d","streets_e","streets_f","streets_g"]
const BOXES:=[
	Rect2(12,0,394,406),Rect2(415,103,431,304),Rect2(866,0,374,406),
	Rect2(1,411,405,417),Rect2(411,490,463,338),Rect2(878,412,371,418),
	Rect2(5,831,407,411),Rect2(418,913,444,330),Rect2(876,834,375,408),
	Rect2(10,0,398,409),Rect2(414,85,430,321),Rect2(856,0,389,410),
	Rect2(2,420,414,401),Rect2(420,446,425,372),Rect2(861,413,380,408),
	Rect2(8,829,406,421),Rect2(415,891,429,361),Rect2(860,827,383,427),
	Rect2(15,20,384,376),Rect2(414,85,427,313),Rect2(880,6,349,391),
	Rect2(4,426,400,386),Rect2(411,504,432,306),Rect2(889,422,337,393),
	Rect2(6,848,398,386),Rect2(408,892,432,343),Rect2(883,843,338,390),
	Rect2(6,13,402,394),Rect2(411,64,432,336),Rect2(848,0,399,410),
	Rect2(0,414,418,409),Rect2(422,507,420,314),Rect2(848,415,406,409),
	Rect2(1,833,412,407),Rect2(414,892,426,350),Rect2(846,834,405,412),
	Rect2(3,6,411,383),Rect2(417,70,429,320),Rect2(867,0,380,390),
	Rect2(5,400,409,402),Rect2(417,462,439,340),Rect2(860,394,387,409),
	Rect2(8,813,405,428),Rect2(416,879,440,362),Rect2(861,809,392,433),
	Rect2(21,6,385,389),Rect2(411,56,425,321),Rect2(874,0,373,395),
	Rect2(6,408,402,411),Rect2(411,471,455,330),Rect2(875,404,377,407),
	Rect2(5,833,407,413),Rect2(413,905,450,327),Rect2(879,816,374,432),
	Rect2(1,21,409,386),Rect2(413,19,428,375),Rect2(849,0,400,406),
	Rect2(7,427,404,363),Rect2(414,415,427,378),Rect2(844,424,410,370),
	Rect2(0,818,405,416),Rect2(408,802,446,423),Rect2(902,804,352,433)
]
static var _atlas:Dictionary={}
static var _views:Dictionary={}

static func sprite(frame:int) -> AtlasTexture:
	if not _views.has(frame):
		var i:=frame-BASE
		var file:String=SHEETS[i/9] if frame<TABLES else "counters"
		if not _atlas.has(file): _atlas[file]=load("res://assets/living/"+file+".png")
		var view:=AtlasTexture.new()
		view.atlas=_atlas[file]
		if frame<TABLES: view.region=BOXES[i]
		else:
			var unit:=view.atlas.get_size()/Vector2(3,5)
			var entry:=frame-TABLES
			view.region=Rect2(unit*Vector2(entry%3,entry/3),unit).grow(-3)
		view.filter_clip=true
		_views[frame]=view
	return _views[frame]
