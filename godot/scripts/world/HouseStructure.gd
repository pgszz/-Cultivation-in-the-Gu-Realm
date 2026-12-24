class_name HouseStructure
extends RefCounted

## Exterior bays and individual stretches of interior wall share the original HP budget.
const NAMES := ["左墙", "门梁", "右墙"]
var capacity: float
var hp := PackedFloat64Array()
var vertical := false
var wall := false
var last_hit := 1

func _init(total: float, wall_rect: Rect2 = Rect2()) -> void:
	wall=wall_rect.has_area()
	vertical=wall_rect.size.y>wall_rect.size.x
	var count:=3
	if wall: count=2*floori(maxf(wall_rect.size.x,wall_rect.size.y)/144.0)+1
	hp.resize(maxi(3,count))
	capacity=total/hp.size()
	restore(total)

func restore(total: float, saved: Variant = null) -> void:
	hp.fill(total/hp.size())
	last_hit=1
	# Legacy saves only recorded the total. A corrupt split must not open a passage.
	if not saved is Array or saved.size()!=hp.size() or total<=0 or total>=capacity*hp.size(): return
	var sum:=0.0
	for value in saved:
		if not (value is float or value is int) or not is_finite(value) or value<0 or value>capacity+0.00001: return
		sum+=value
	if absf(sum-total)>0.00001: return
	hp=PackedFloat64Array(saved)

func breached() -> bool:
	return hp.has(0.0)

func section_name(i: int) -> String:
	return "第%d段"%(i+1) if wall else NAMES[i]

func summary() -> String:
	if wall:
		var gaps:=0
		for health in hp:
			if health<=0: gaps+=1
		return "墙体%s共 %d 段 · 已打穿 %d 段"%["从上至下" if vertical else "从左至右",hp.size(),gaps]
	var words:=PackedStringArray()
	for i in hp.size():
		words.append(NAMES[i]+(" 已破" if hp[i]<=0 else " %d%%"%clampi(roundi(hp[i]*100.0/capacity),1,100)))
	return "  ·  ".join(words)

static func bay(rect: Rect2, index: int) -> Rect2:
	var width:=rect.size.x/3.0
	return Rect2(rect.position+Vector2(width*index,0),Vector2(width,rect.size.y))

func section_rect(rect: Rect2, i: int) -> Rect2:
	if not wall: return bay(rect,i)
	var axis:=1 if vertical else 0
	var extent:=rect.size
	extent[axis]/=hp.size()
	var origin:=rect.position
	origin[axis]+=extent[axis]*i
	return Rect2(origin,extent)

func blocks(rect: Rect2, point: Vector2, radius: float) -> bool:
	if not breached(): return true # Caller already tested the whole footprint.
	for i in hp.size():
		if hp[i]>0 and section_rect(rect,i).grow(radius).has_point(point): return true
	return false

# Prefer the actual aim ray, then the nearest surviving section within the swing.
func contact(rect: Rect2, origin: Vector2, radius: float, direction: Vector2, cone: float) -> Dictionary:
	var best:Dictionary={}
	var score:=INF
	for i in hp.size():
		if hp[i]<=0: continue
		var area:=section_rect(rect,i)
		var point:=origin.clamp(area.position,area.end)
		var distance:=origin.distance_to(point)
		if distance>radius: continue
		var priority:=distance
		if not direction.is_zero_approx():
			var ray:=direction.normalized()
			var t:=0.0
			if not is_zero_approx(ray.x): t=maxf(t,(point.x-origin.x)/ray.x)
			if not is_zero_approx(ray.y): t=maxf(t,(point.y-origin.y)/ray.y)
			var aimed:=origin+ray*t
			if t<=radius and area.grow(0.001).has_point(aimed):
				point=aimed
				priority=t-radius-1.0
			elif distance>2 and (point-origin).normalized().dot(ray)<cone: continue
		if priority<score:
			score=priority
			best={"bay":i,"point":point}
	return best

func damage(index: int, amount: float) -> void:
	last_hit=index
	# Only the excess of a blow that breaks a section travels to the next support.
	for distance in hp.size():
		for i in [index-distance,index+distance]:
			if i<0 or i>=hp.size() or hp[i]<=0: continue
			var taken:=minf(amount,hp[i])
			hp[i]-=taken
			amount-=taken
			if hp[i]<0.000001: hp[i]=0.0
			if amount<=0: return

func remaining() -> float:
	var sum:=0.0
	for value in hp: sum+=value
	return sum
