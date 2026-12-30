class_name WeatherData
extends RefCounted

## 青茅历每四小时预报一次。每半天选一组有来有去的天气，五域分别取样。
## 频率、时令和效果为自由探索参数。recovery 是每游玩秒实际恢复的体力。
const SLOT := MountainJourney.DAY/6.0
const REGIONS := ["south","central","north","west","east"]
const TYPES := {
	"clear":{"name":"晴","tip":"天朗气清，适合赶路、踏查和远眺。"},
	"clouds":{"name":"多云","tip":"云影掠过山野，行路如常。"},
	"overcast":{"name":"阴","sight":0.96,"tip":"云层压低，远处稍暗。出行前留意下一场雨。"},
	"drizzle":{"name":"小雨","sight":0.94,"rain":true,"tip":"雨水会浇灭明火。淋湿的对手更怕霜针。"},
	"rain":{"name":"大雨","sight":0.82,"pace":0.93,"rain":true,"tip":"雨幕挡路。雨能灭火，霜针能冻住淋湿的对手。"},
	"storm":{"name":"暴风雨","sight":0.70,"pace":0.81,"rain":true,"danger":true,"alert":"暴风雨  ·  视野 −30%  ·  移动 −19%  ·  湿身灭火","tip":"雷雨中难辨道路。沿近处路标走，进屋可避风雨。"},
	"flurries":{"name":"小雪","sight":0.92,"pace":0.97,"tip":"雪花遮眼，赶路稍慢。留意山口的风向。"},
	"snow":{"name":"大雪","sight":0.78,"pace":0.86,"tip":"雪幕渐厚。路远时可用视野蛊辨认前路。"},
	"blizzard":{"name":"暴风雪","sight":0.62,"pace":0.70,"recovery":5.0,"danger":true,"alert":"暴风雪  ·  视野与脚程受限，进屋可避风雪","tip":"风雪妨碍赶路和调息。进屋或走有洞顶的山道。"},
	"hail":{"name":"冰雹","sight":0.84,"pace":0.88,"recovery":-2.0,"danger":true,"alert":"冰雹  ·  体力每秒减少 2 点，进屋可避险","tip":"冰粒不断消耗体力。留足架招所需的体力，尽快避入屋内。"},
	"toxic":{"name":"毒雨","sight":0.83,"recovery":4.0,"rain":true,"danger":true,"alert":"毒雨  ·  气血每秒 −0.6，最低至 25，入屋即止","tip":"雨毒侵蚀气血，每秒损失 0.6 点，最低降至 25 点。进屋或入洞即止。"},
	"heat":{"name":"酷热","recovery":3.0,"tip":"烈日下体力恢复慢，湿衣干得快。别连续疾步耗尽体力。"},
	"sandstorm":{"name":"沙尘暴","sight":0.58,"pace":0.76,"recovery":5.0,"danger":true,"alert":"沙尘暴  ·  视野与脚程受限，沿车辙寻找屋舍","tip":"风沙封眼。看好脚下车辙，顺路标寻一处屋舍。"},
	"tsunami":{"name":"海啸","danger":true,"alert":"海啸  ·  浪峰向西推船，尽快登岸","tip":"海面大浪向西推船，航速降低 45%。尽快登岸，陆地不受冲击。"},
	"fog":{"name":"浓雾","sight":0.60,"tip":"雾里只能看清近处。催动萤瞳蛊或远睛蛊可看得更远。"},
	"wind":{"name":"大风","pace":0.92,"tip":"劲风拖慢脚步，来回都要多留些时间。"},
}

# 前三项为子夜至上午，后三项为正午至夜间。整组只取所需的半日。
const FRONTS := {
	"fair":["clear","clear","clouds", "clear","clouds","clear"],
	"sun":["clouds","clear","clear", "clouds","clear","clear"],
	"cloud":["clouds","overcast","clouds", "clouds","overcast","wind"],
	"mist":["clouds","fog","clouds", "overcast","clouds","fog"],
	"damp":["overcast","drizzle","fog", "clouds","drizzle","overcast"],
	"rain":["drizzle","rain","overcast", "drizzle","rain","drizzle"],
	"storm":["rain","storm","drizzle", "overcast","storm","rain"],
	"hail":["overcast","hail","clouds", "wind","hail","overcast"],
	"toxic":["overcast","toxic","fog", "overcast","toxic","drizzle"],
	"wind":["clear","wind","clouds", "wind","clouds","wind"],
	"heat":["clear","clouds","clear", "heat","clear","wind"],
	"dust":["wind","sandstorm","wind", "wind","sandstorm","overcast"],
	"wave":["wind","tsunami","clouds", "wind","tsunami","overcast"],
	"cold":["clouds","flurries","overcast", "overcast","flurries","clouds"],
	"snow":["flurries","snow","flurries", "flurries","snow","overcast"],
	"whiteout":["snow","blizzard","flurries", "snow","blizzard","snow"],
}
const CLIMATE := {
	"south":{"sun":3,"cloud":2,"mist":2,"damp":3,"rain":3,"storm":2,"toxic":1,"wind":1,"hail":1},
	"central":{"fair":3,"cloud":2,"mist":2,"wind":2,"rain":2,"storm":1,"hail":1,"damp":2},
	"north":{"fair":2,"cloud":2,"wind":3,"cold":4,"snow":3,"whiteout":2,"hail":1,"mist":1},
	"west":{"fair":3,"sun":2,"dust":4,"wind":3,"heat":5,"cloud":1},
	"east":{"sun":3,"cloud":2,"mist":2,"wind":2,"rain":3,"storm":3,"wave":1,"damp":2},
}

static func front(region:String,half_day:int,world_seed:int) -> Array:
	# 使用局部随机源。点预报和换域都不消耗战斗或掉落的随机序列。
	var rng:=RandomNumberGenerator.new()
	rng.seed=("%d/%s/%d"%[world_seed,region,half_day]).hash()
	var weights:Dictionary=CLIMATE[region].duplicate()
	match MountainJourney.season(half_day*MountainJourney.DAY*0.5):
		"春":
			if region in ["south","central","east"]: weights.damp+=2
		"夏":
			if region!="north": weights.heat=weights.get("heat",0)+4
			if region in ["south","east"]: weights.storm+=2
		"秋":
			weights.wind+=2
			weights.fair=weights.get("fair",0)+3
		"冬":
			if region in ["north","central","south"]:
				weights.cold=weights.get("cold",0)+3
				weights.snow=weights.get("snow",0)+2
			if region=="north": weights.whiteout+=2
			weights.erase("heat")
	var total:=0
	for weight:int in weights.values(): total+=weight
	var pick:=rng.randi_range(0,total-1)
	for key in weights:
		pick-=int(weights[key])
		if pick<0: return FRONTS[key]
	return FRONTS.fair

static func at_slot(region:String,slot:int,world_seed:int) -> String:
	# 新角色从元年正月初一早八点的晴日出发。
	if slot==2: return "clear"
	return front(region,slot/3,world_seed)[slot%6]

static func description(id:String) -> String:
	var data:Dictionary=TYPES[id]
	var parts:=PackedStringArray()
	if data.has("sight"): parts.append("视野 −%.0f%%"%[(1.0-data.sight)*100])
	if data.has("pace"): parts.append("移动 −%.0f%%"%[(1.0-data.pace)*100])
	if data.has("recovery"): parts.append("体力 %+.0f/秒"%data.recovery)
	if data.get("rain",false): parts.append("湿身灭火")
	if id=="tsunami": parts.append("仅东海行舟")
	return "  ·  ".join(parts) if not parts.is_empty() else "通行如常"
