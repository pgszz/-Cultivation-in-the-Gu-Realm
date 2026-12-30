class_name ElementJet
extends RefCounted

## 只有名录中单独声明 jet 的蛊能维持射流。先截断到首个障碍或生灵，再比较两股实际射流。
const HOLD:=0.28
const INTERVAL:=0.2
const RADIUS:=7.0
var id:String
var school:String
var start:Vector2
var tip:Vector2
var direction:Vector2
var obstacle:Dictionary={}
var target:Variant
var joined:=false

static func supports(template:String) -> bool:
	return GameData.GU.get(template,{}).get("skill",{}).has("jet")

static func only(template:String) -> bool:
	return GameData.GU.get(template,{}).get("skill",{}).get("kind","")=="utility_stream"

func _init(template:String, origin:Vector2, aim:Vector2, reach:float) -> void:
	id=template
	school=GameData.GU[id].skill.element
	start=origin
	direction=aim.normalized()
	tip=start+direction*reach

func clip_actor(actor:Variant, pos:Vector2, radius:float) -> void:
	var fraction:=GuClash.contact(start-pos,tip-start,radius+RADIUS)
	if fraction>=1.0: return
	tip=start.lerp(tip,fraction)
	target=actor
	obstacle={}

# 在两束夹角的平分轴上取共同覆盖区间。正对时水势逐渐前推，斜交只在交点附近接触。
static func meet(a:ElementJet,b:ElementJet,seconds:float) -> bool:
	if a==null or b==null or a.school==b.school or a.direction.dot(b.direction)>0.001: return false
	var axis:=(a.direction-b.direction).normalized()
	var cosine:=axis.dot(a.direction)
	var gap:=(b.start-a.start).dot(axis)
	var low:=maxf(1.0,(b.tip-a.start).dot(axis))
	var high:=minf(gap-1.0,(a.tip-a.start).dot(axis))
	if high<low: return false
	var center:=(high+low)*0.5
	var edge:=GuClash.edge(a.school,b.school)
	var x:=center+(high-low)*edge*0.29*clampf(seconds/1.6,0,1)
	var slope:=(a.direction+b.direction)/cosine
	var offset:=a.start-b.start-b.direction*(gap/cosine)
	if slope.length_squared()>0.00001:
		var crossing:=-offset.dot(slope)/slope.length_squared()
		var margin:=RADIUS/slope.length()
		x=clampf(clampf(x,crossing-margin,crossing+margin),low,high)
	var left:=a.start+a.direction*(x/cosine)
	var right:=b.start+b.direction*((gap-x)/cosine)
	if left.distance_to(right)>RADIUS*2: return false
	a.tip=(left+right)*0.5
	b.tip=a.tip
	a.joined=true
	b.joined=true
	return true
