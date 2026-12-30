class_name DevCommands
extends RefCounted

## 白名单命令。解析、权限与数值校验都在这里完成，按钮没有独立的写入通道。
const READ := {
	"help":"查看命令和参数","stats":"角色与修行","body":"部位伤势与出血","where":"位置与脚下地形",
	"near":"附近人物和生灵","bag":"背包明细","owned":"蛊虫实例、居处与饱腹","perf":"运行与渲染统计",
	"hud on/off":"切换实时监视","probe on/off":"切换碰撞探针","clear":"清空本台记录","sandbox":"保存当前进度并进入临时沙盒",
}
const WRITE := {
	"heal":"重置伤势、气血与异常状态","fill":"补满真元与体力","rank 转数 小阶":"1–5 转，1–4 阶，凡人先开窍",
	"wall 百分比":"设置温养进度 0–100","stones 数量":"设置元石 0–999999","give 物品 数量":"增加物品 1–990",
	"gu 蛊虫":"获得已炼化实例","capture 蛊虫":"获得未炼化蛊","feed":"补满活蛊饱腹",
	"goto 地点":"前往指定地点","tp 层 X Y":"按格传送，地表 0，地下 1、2",
	"spawn 生灵":"在地表附近生成成年个体","despawn":"清除本台生成的生灵",
	"hurt 数值":"模拟一次受击 1–100","guard on/off":"免疫直接受击，旧伤仍生效",
	"cooldown":"清除攻击、疾步和蛊术冷却","speed 倍率":"0.25、0.5、1、2 或 4 倍速",
	"time 时刻":"早、中、晚、深夜或 HH:MM，只平移青茅历起点",
	"weather 天气":"锁定本域天气，auto 恢复预报。海啸仅限东海",
}
const SPEEDS := ["0.25","0.5","1","2","4"]
var game: Node
var sandbox := false
var guard := false
var watch := false
var probe := false
var catalog: DevCatalog
var usage := {}
var _original_speed := 1.0
var _serial := 0

func _init() -> void:
	for table in [READ,WRITE]:
		for syntax in table:
			usage[syntax.get_slice(" ",0)]=syntax

func setup(main: Node) -> void:
	game=main
	catalog=DevCatalog.new()

func restore_speed() -> void:
	if sandbox: Engine.time_scale=_original_speed

func _ok(message: String) -> Dictionary:
	return {"ok":true,"text":message}

func _error(message: String) -> Dictionary:
	return {"ok":false,"text":message}

func _integer(raw: String, low: int, high: int) -> bool:
	return raw.length()<=7 and raw.is_valid_int() and int(raw)>=low and int(raw)<=high

func _help() -> String:
	var lines:=PackedStringArray()
	for table in [READ,WRITE]:
		lines.append("查询与控制" if table==READ else "临时沙盒 · 参数支持中文全名或 ID")
		for syntax in table:
			lines.append("  "+syntax+"   "+table[syntax])
	return "\n".join(lines)

func run(line: String) -> Dictionary:
	if not OS.is_debug_build() or game==null or not game.started or not game.running or game.player.dead:
		return _error("请在游玩中使用调试台。")
	var args:=line.strip_edges().replace("\t"," ").replace("　"," ").split(" ",false)
	if args.is_empty(): return _error("输入 help 查看命令。")
	var cmd:=args[0].to_lower()
	if not usage.has(cmd): return _error("未知命令。输入 help 查看列表。")
	var syntax:String=usage[cmd]
	if args.size()!=syntax.get_slice_count(" "): return _error("用法  "+syntax)
	if WRITE.has(syntax) and not sandbox: return _error("当前只读。请先保存并进入沙盒。")
	var p:Player=game.player
	var a:=p.aperture
	var key:=args[1] if args.size()>1 else ""
	var group:="gu" if cmd=="capture" else cmd
	if cmd=="weather" and key=="热": key="heat"
	if DevCatalog.GROUPS.has(group):
		key=catalog.resolve(group,key)
		if key=="": return _error("找不到唯一的%s，请在右侧检索名称或 ID。"%DevCatalog.GROUPS[group])
	if cmd in ["guard","hud","probe"] and key not in ["on","off"]: return _error("用法  "+syntax)
	match cmd:
		"help": return _ok(_help())
		"clear": return _ok("")
		"probe":
			probe=key=="on"
			return _ok("探针已开启。收起后移动鼠标，红格阻挡，绿格可站立。" if probe else "碰撞探针已关闭。")
		"hud":
			watch=key=="on"
			return _ok("实时监视"+("已打开，收起调试台后显示。" if watch else "已关闭。"))
		"sandbox":
			if sandbox: return _error("已在沙盒中。返回角色选择即可丢弃本次改动。")
			if game.shang_city.bout: return _error("请先结束演武，再保存并进入沙盒。")
			if not game.save_game(): return _error("进入失败，正式进度未能保存。"+game.character_saves.last_error)
			_original_speed=Engine.time_scale
			sandbox=true
			return _ok("已保存正式进度。之后的变更与死亡仅在本次沙盒中生效。")
		"stats": return _ok(stats())
		"body": return _ok(_body())
		"where": return _ok(location())
		"time":
			var value:String={"早":"08:00","早晨":"08:00","中":"12:00","中午":"12:00","晚":"18:30","傍晚":"18:30","深夜":"23:00"}.get(key,key)
			var parts:=value.split(":")
			if parts.size()!=2 or parts[0].length()!=2 or parts[1].length()!=2 or not _integer(parts[0],0,23) or not _integer(parts[1],0,59) or value!="%02d:%02d"%[int(parts[0]),int(parts[1])]:
				return _error("时刻须为早、中、晚、深夜或 00:00 至 23:59。")
			var t:MountainJourney=game.timeline
			var display:float=(int(parts[0])*60+int(parts[1]))/MountainJourney.MINUTES_PER_SECOND
			t.dawn=fposmod(display-t.clock,MountainJourney.DAY)
			t.sync_clock()
			game._update_night(0)
			return _ok("仅平移历法起点，纪事进度不变。\n"+location())
		"weather":
			if not game.weather.preview(game,key): return _error("海啸只出现在东海。先到东海再试。")
			game._update_night(0)
			return _ok(("天气已恢复自动变化。" if key=="auto" else "已锁定本域天气。weather auto 可解除。")+"\n"+location())
		"near": return _ok(_near())
		"perf": return _ok(performance())
		"bag": return _ok(_bag())
		"owned": return _ok(_owned())
		"rank":
			if not _integer(key,1,5) or not _integer(args[2],1,4):
				return _error("转数须为 1–5，小阶须为 1–4，最高五转巅峰。")
			return _rank(int(key),int(args[2])-1)
		"wall":
			if not a.is_open() or a.at_limit(): return _error("凡人和五转巅峰不能温养。")
			if not _integer(key,0,100): return _error("温养进度须为 0–100 的整数。")
			game.stop_meditation("")
			a.wall_progress=int(key)
			return _ok("窍壁温养 %d%%"%a.wall_progress)
		"heal":
			p.body.reset_full()
			p.hp=p.max_hp
			for effect in p.status: p.status[effect]=0.0
			p.injuries.clear()
			p.injury_time=0
			p.hurt_flash=0
			p.impact.clear()
			p.gu_effects.strain=0
			p.queue_redraw()
			return _ok("身体、气血和血液已恢复，已清除伤势、异常与拉伤负担。")
		"fill":
			p.gu_effects.stamina=GuEffects.MAX_STAMINA
			if a.is_open(): a.essence=maxf(0,a.capacity-a.refined_essence)
			return _ok("体力已满。"+("真元 "+a.amount_text() if a.is_open() else "凡人没有真元。"))
		"stones":
			if not _integer(key,0,999999): return _error("元石须为 0–999999 的整数。")
			p.crystals=int(key)
			return _ok("现有元石 %d 枚。"%p.crystals)
		"give":
			if not _integer(args[2],1,Inventory.MAX_STACK*10): return _error("数量须为 1–990 的整数。")
			var inv:Inventory=game.get_node("/root/Inv")
			var count:=int(args[2])
			if inv.room_for(key)<count: return _error("还能放下 %d 份，本批未发放。"%inv.room_for(key))
			inv.add_item(key,count)
			return _ok("%s  +%d   ·   共 %d 份"%[catalog.entries.give[key].title,count,inv.get_item_count(key)])
		"gu","capture": return _grant_gu(key,cmd=="gu")
		"feed":
			var hunger:HungerSystem=game.get_node("/root/Hunger")
			var count:=0
			for gu in game.get_node("/root/Gus").owned_gus:
				if not gu.dead and hunger.feed_gu(gu.id,100): count+=1
			return _ok("已为 %d 只活蛊补满饱腹。"%count)
		"goto":
			var place:Dictionary=catalog.entries.goto[key]
			return _travel(place.layer,place.pos)
		"tp":
			if not _integer(key,0,2): return _error("地层须为 0、1 或 2。")
			# 地表西北角可以是负坐标。这里仅校验整数，_travel 按实际地层判界。
			for raw in [args[2],args[3]]:
				if raw.length()>7 or not raw.is_valid_int(): return _error("X 和 Y 须为地图格整数。")
			return _travel(int(key),TerrainLayers.center(Vector2i(int(args[2]),int(args[3]))))
		"spawn": return _spawn(key)
		"despawn": return _despawn()
		"guard":
			guard=key=="on"
			return _ok("受击保护已开启，旧伤和非受击损耗仍会生效。" if guard else "受击保护已关闭。")
		"hurt":
			if not _integer(key,1,100): return _error("伤害须为 1–100 的整数。")
			if guard or p.iframes>0: return _error("受击保护或无敌时间内无法受击。")
			var before:=p.hp
			game.damage_player(int(key))
			return _ok("实际损失气血 %.1f"%[before-p.hp])
		"cooldown":
			p.atk_cd=0
			p.dash_cd=0
			game.combat.guard_cd=0
			p.gu_effects.leap_cd=0
			p.utility_gu.cooldowns.clear()
			p.body_gu.cooldowns.clear()
			for gu in game.get_node("/root/Gus").owned_gus: gu.cast_left=0
			return _ok("已清除普攻、架招、疾步、腾跃和蛊术冷却。")
		"speed":
			if key not in SPEEDS: return _error("可选倍率  "+" / ".join(SPEEDS))
			Engine.time_scale=float(key)
			return _ok("时间倍率 ×"+key)
	return _error("未实现的命令。")

func _rank(rank: int, stage: int) -> Dictionary:
	var p:Player=game.player
	var a:=p.aperture
	game.stop_meditation("")
	game.stop_gu_training("")
	if a.awaken(): _grant_gu("moon_blade",false)
	p.gu_effects.load_data(p.gu_effects.save_data())
	p.utility_gu.clear_active()
	p.body_gu.clear_active()
	p.jade_guard=false
	p.light_support_id=""
	a.rank=rank
	a.stage=stage
	a.wall_progress=0
	a.stone_reserve=0
	p.yuan=a.capacity
	p.body.rank=rank
	return _ok("已设为%s，真元已满，温养进度归零，持续蛊效已关闭。"%a.realm())

func _grant_gu(id: String, refined: bool) -> Dictionary:
	var p:Player=game.player
	var data:Dictionary=GameData.GU[id]
	if refined and not p.aperture.is_open(): return _error("凡人没有空窍。可先执行 rank 1 1，或选择未炼化蛊。")
	if not p.discovered.has(id): p.discovered.append(id)
	if not refined:
		p.captured.append({"id":id,"rank":data.rank,"quality":"normal","progress":0.0})
		return _ok("未炼化的%s已放入行囊。"%data.name)
	var gus:GuManager=game.get_node("/root/Gus")
	var gu:=gus.add_gu(id)
	game.register_refined_gu(gu)
	p.gu_bar.rebuild(p,gus)
	return _ok("%s已入窍%s   ·   %s"%[gu.name,"（本命）" if p.vital_gu_id==gu.id else "",GuBar.label(p.gu_bar.index_of(p,gu.id))])

func _travel(layer: int, pos: Vector2) -> Dictionary:
	if game.shang_city.active: return _error("请先从商家城返程。")
	var world:World=game.world
	if not world.blocks.valid(TerrainLayers.cell_at(pos),layer): return _error("目标不在地图内。")
	game.change_layer(layer,pos,false)
	game._update_night(0)
	var moved:bool=game.player.position!=pos
	return _ok(("落点有阻挡，已调整。\n" if moved else "已抵达。\n")+location())

func _spawn(id: String) -> Dictionary:
	if not game.world.on_surface(): return _error("请先回到地表。")
	var origin:Vector2=game.player.position
	if game.wildlife.is_safe_area(origin): return _error("安全区内无法引兽。可先执行 goto ridge_wolf。")
	var count:=0
	for actor in game.enemies:
		if actor.has_meta("temporary_habitat"): count+=1
	if count>=24: return _error("临时生灵已达 24 只，可执行 despawn 清除。")
	var data:=WildlifeSystem.species_data(id)
	for i in 48:
		var at:=origin+Vector2.from_angle(game.player.dir+TAU*i/16.0)*(96+48*(i/16))
		if game.world.collides(at.x,at.y,data.radius+3) or game.wildlife.is_safe_area(at): continue
		var busy:=false
		for actor in game.enemies:
			if actor.position.distance_to(at)<actor.radius+data.radius+4:
				busy=true
				break
		if busy: continue
		var actor:Enemy=game._make_host(id,at)
		_serial+=1
		actor.wildlife_slot="temporary_%d"%_serial
		actor.set_meta("temporary_habitat",{"tile":TerrainLayers.cell_at(at),"radius":210.0})
		actor.age_seconds=data.mature
		actor.player_pos=origin
		actor.refresh_growth()
		game.enemies_root.add_child(actor)
		game.enemies.append(actor)
		return _ok("生成%s   ·   格 %s"%[actor.display_name,TerrainLayers.cell_at(at)])
	return _error("附近没有安全落点，请换到空旷地带。")

func _despawn() -> Dictionary:
	var count:=0
	for actor in game.enemies.duplicate():
		if not actor.has_meta("temporary_habitat"): continue
		if game.target_hint==actor: game.target_hint=null
		if game.player.capture_target==actor:
			game.player.capture_target=null
			game.player.capture_progress=0
		game.enemies.erase(actor)
		actor.queue_free()
		count+=1
	return _ok("已清除 %d 只临时生灵。"%count)

func stats() -> String:
	var p:Player=game.player
	var a:=p.aperture
	var lines:=PackedStringArray(["%s   ·   %s   ·   元石 %d"%[game.character_name,a.realm(),p.crystals],
		"气血 %.1f / %.0f    体力 %.1f    血液 %.1f    意识 %.1f"%[p.hp,p.max_hp,p.gu_effects.stamina,p.body.blood,p.body.consciousness]])
	if a.is_open():
		lines.append("%s   真元 %s   精炼 %.2f   温养 %.1f%%"%[a.aptitude(),a.amount_text(),a.refined_essence,a.wall_progress])
	lines.append("击杀 %d    已炼化 %d    未炼化 %d    游玩 %.1f 秒"%[game.kills,p.owned.size(),p.captured.size(),game.play_time])
	return "\n".join(lines)

func area() -> String:
	if game.shang_city.active: return "商家城"
	if game.world.in_interior: return game.current_house_name
	if game.world.layer>0: return TerrainLayers.NAMES[game.world.layer]
	return game.world.zone_name(game.world.zone_at(game.player.position))

func location() -> String:
	var pos:Vector2=game.player.position
	var cell:=TerrainLayers.cell_at(pos)
	var line:="%s   ·   格 %s   ·   像素 (%d, %d)"%[area(),cell,pos.x,pos.y]
	if not game.shang_city.active and not game.world.in_interior:
		var tile:Dictionary=game.world.blocks.info(cell,game.world.layer)
		if not tile.is_empty():
			line+="\n%s   高度 %d   耐久 %.1f / %.0f   硬度 %.1f"%[tile.name,tile.height,tile.hp,tile.max_hp,tile.hardness]
		elif game.world.water_at(pos): line+="   ·   水域"
	return line+"\n青茅历 "+game.timeline.date_at(game.timeline.clock)+"  ·  "+game.weather.period+"  ·  "+game.weather.title()+"  "+game.weather.protection()

func performance() -> String:
	return "%d FPS   ·   绘制 %d 次   ·   节点 %d   ·   对象 %d\n弹道 %d   待结算近战 %d   地表缓存 %d 块   倍速 ×%s"%[
		Engine.get_frames_per_second(),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),Performance.get_monitor(Performance.OBJECT_COUNT),
		game.projectiles.size(),game.pending_melee.size(),game.world.terrain_chunks.size(),Engine.time_scale]

func _near() -> String:
	var rows:=PackedStringArray()
	for actor in game.active_npcs()+game.active_enemies():
		var dist:float=actor.position.distance_to(game.player.position)
		if dist>480 or actor.dead: continue
		var title:String=actor.display_name if actor is Enemy else actor.npc_name
		var state:String=actor.state if actor is Enemy else ("敌对" if actor.hostile else "中立")
		rows.append("%s   %s   气血 %.0f / %.0f   距离 %.1f 格"%[title,state,actor.hp,actor.max_hp,dist/GameData.TILE])
	return "15 格内没有存活的人物或生灵。" if rows.is_empty() else "\n".join(rows)

func _body() -> String:
	var b:BodyComponent=game.player.body
	var lines:=PackedStringArray(["出血 %.2f / 秒   疼痛 %.1f   意识 %.1f"%[b.total_bleed_rate(),b.pain,b.consciousness]])
	for part in b.parts.values():
		lines.append("%s   %s   %.1f / %.0f   %s"%[part.name,part.id,part.hp,part.max_hp,b.part_status(part.id)])
	return "\n".join(lines)

func _bag() -> String:
	var inv:Inventory=game.get_node("/root/Inv")
	var lines:=PackedStringArray(["元石 ×%d"%game.player.crystals])
	for id in inv.items:
		var title:String=catalog.entries.give.get(id,{}).get("title",id)
		lines.append("%s   %s   ×%d"%[title,id,inv.items[id]])
	return "\n".join(lines)

func _owned() -> String:
	var hunger:HungerSystem=game.get_node("/root/Hunger")
	var lines:=PackedStringArray()
	for gu in game.get_node("/root/Gus").owned_gus:
		var state:="死亡" if gu.dead else "饱腹 %.1f%%   冷却 %.1f 秒"%[hunger.get_hunger(gu.id),gu.cast_left]
		lines.append("%s%s   %s   %s\n  %s"%[gu.name,"（本命）" if gu.id==game.player.vital_gu_id else "",gu.location,state,gu.id])
	for gu in game.player.captured:
		lines.append("%s   未炼化   %.1f%%"%[GameData.GU[gu.id].name,gu.get("progress",0)])
	return "尚未持有蛊虫。" if lines.is_empty() else "\n".join(lines)
