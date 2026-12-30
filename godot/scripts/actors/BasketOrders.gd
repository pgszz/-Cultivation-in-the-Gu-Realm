class_name BasketOrders
extends RefCounted

## 独立接活。完成收口的次日开始，按真正到工位的时间制作，到了茶楼还得当面交付。
const CLIENT:="neighbor_guyue_2"
const WORK_SECONDS:=10.0
const DESIGNS:=["rack","lining"]
const JOBS:=["给药篓编隔层","给药篓缝布衬","收好药篓等小苓"]
var start_day:=-1
var last_day:=-1
var progress:=0.0
var style:=""
var request:=""
var deferred:=false
var receipt:=""
var count:=0

static func today(game:Node) -> int:
	return floori(game.day_time/MountainJourney.DAY)

func title(id:String) -> String:
	return "双层药篓" if id=="rack" else "布衬药篓"

func available(p:WorldPerson) -> bool:
	var client:WorldPerson=p.game.population.actors.get(CLIENT)
	return p.resident_id==StreetLife.PUPIL and p.game.population.streets.lesson>=StreetLife.LESSON_TIME and client!=null and not client.dead and request=="" and not p.hostile and not p.dead

func ask(p:WorldPerson) -> String:
	if request!="":
		return "说好了，下一只给小苓编%s。她每天午后都到茶楼来，到时我亲手给她。"%title(request)
	if progress>=WORK_SECONDS: return "手里这只已经收口了，等在茶楼见了小苓就给她。下一只，倒想听听你的主意。"
	if progress>0: return "小苓说，雨天背回来的药草总是焐坏。底才刚起，你说是加层竹隔，还是缝一圈能拆洗的布衬？"
	return "小苓背回来的药根上全是泥，嫩叶子压在底下，一到家就黑了。你说，怎么改才好？"

func suggest(p:WorldPerson,choice:String) -> String:
	var game:Node=p.game
	var blocker:String=game.person_talk_blocker(p)
	if blocker!="": return blocker
	if not available(p) or choice not in DESIGNS: return "这单先不改了。"
	var before:=p.social.save_data(p)
	var old:=style
	request=choice
	deferred=progress>=WORK_SECONDS
	var current:=progress>0 and progress<WORK_SECONDS
	if current: style=choice
	var reward:=p.social.reward(p,"basket_order",2,true)
	p.social.record(p,"order","你替我想了个法子。给小苓做一只%s。"%title(choice),"player",reward)
	if not game.save_game():
		request=""
		deferred=false
		style=old
		p.social.load_data(p,before)
		return "未能保存，药篓的样式和好感已还原。"
	var reply:="嫩叶在上，泥根在下。隔板得能抽出来，回家好洗。" if choice=="rack" else "嗯！旧棉布先煮过，缝两根带子，湿了随手就能解下来。"
	return reply+("手里这只还能改。" if current else "下一只就这么做，午后我在茶楼交给她。")

func weave(p:WorldPerson,dt:float) -> void:
	var client:WorldPerson=p.game.population.actors.get(CLIENT)
	if client==null or client.dead: return
	var day:=today(p.game)
	if day<start_day or day==last_day: return
	if progress>=WORK_SECONDS:
		p.activity=JOBS[2]
		return
	if style.is_empty(): style=request if request!="" else DESIGNS[count%2]
	p.activity=JOBS[0] if style=="rack" else JOBS[1]
	progress=minf(progress+dt,WORK_SECONDS)
	if progress>=WORK_SECONDS:
		p.activity=JOBS[2]
		p.social.record(p,"woven","编好一只%s，午后带去茶楼。"%title(style),CLIENT)

func exchange(p:WorldPerson) -> void:
	if progress<WORK_SECONDS: return
	var client:WorldPerson=p.game.population.actors.get(CLIENT)
	if client==null or client.dead or client.ice_trapped() or client.impact.active or client.target!=null or client.flee_left>0 or client.hurt_timer>0 or client.arm_speed()<=0: return
	if p.arm_speed()<=0 or p.hostile or client.hostile or client.route_index!=2 or client.position.distance_to(client.route[2])>6: return
	if p.position.distance_to(client.position)>94 or not p.game.population.clear_line(p.position,client.position): return
	receipt=style
	count+=1
	last_day=today(p.game)
	var product:=title(style)
	if not deferred and request==style: request=""
	deferred=false
	progress=0
	style=""
	p.social.record(p,"handoff","在茶楼外把%s交给了小苓。"%product,CLIENT)
	client.social.record(client,"basket","阿箬亲手送来的%s，明早就背它上山。"%product,p.resident_id)
	if p.visible and p.game.world.on_surface() and p.game.player.position.distance_to(p.position)<300:
		p.game.bubbles._say(p.game,p,"小苓，背上试试！")
		p.game.add_log("茶楼外，阿箬把%s递给古月小苓。"%product,UIStyle.JADE)

func review() -> String:
	if receipt=="rack": return "阿箬这只药篓，中间有层能抽走的竹隔。你瞧，把沾泥的根压在底下，上头的嫩叶子一点也碰不着。"
	return "新药篓里这块布一解就能洗。我爹摸到那两根带子，说这回总算有个人记得我只有两只手。"

func save_data() -> Dictionary:
	return {"start":start_day,"last":last_day,"progress":progress,"style":style,"request":request,"deferred":deferred,"receipt":receipt,"count":count}

func restore(data:Variant) -> void:
	if not data is Dictionary: return
	for key in ["start","last","count","progress"]:
		var n:Variant=data.get(key,0)
		if not (n is int or n is float) or not is_finite(float(n)): return
	start_day=clampi(int(data.get("start",-1)),-1,1000000000)
	last_day=clampi(int(data.get("last",-1)),-1,1000000000)
	count=clampi(int(data.get("count",0)),0,1000000000)
	if data.get("receipt") in DESIGNS: receipt=data.receipt
	if data.get("request") in DESIGNS: request=data.request
	if data.get("style") in DESIGNS:
		style=data.style
		progress=clampf(float(data.get("progress",0)),0,WORK_SECONDS)
		deferred=progress>=WORK_SECONDS and request!="" and data.get("deferred")==true
