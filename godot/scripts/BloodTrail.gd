class_name BloodTrail
extends RefCounted

## 短时血迹由每个人物独立持有。只有脚下的落点留在世界坐标中。
const MAX_SPOTS := 12
const LIFETIME := 4.0
var spots: Array[Vector3] = []
var phase := 0.0
var _drop_x := 0.0

func clear() -> void:
	spots.clear()
	phase=0.0
	_drop_x=0.0

func advance_trail(delta: float, at: Vector2, frequency: float, swimming: bool = false) -> void:
	for i in range(spots.size()-1,-1,-1):
		spots[i].z-=delta
		if spots[i].z<=0: spots.remove_at(i)
	if frequency<=0:
		phase=0.0
		return
	phase+=delta*frequency
	if phase<1: return
	phase=fposmod(phase,1.0)
	if swimming: return
	if spots.size()>=MAX_SPOTS: spots.pop_front()
	spots.append(Vector3(at.x+_drop_x,at.y+8,LIFETIME))

func draw_ground(canvas: Node2D) -> void:
	for spot in spots:
		var at:=Vector2(spot.x,spot.y)-canvas.position
		var fade:=smoothstep(0,2.8,spot.z)
		InjuryArt.stamp(canvas,InjuryArt.STAIN,at,Vector2(15,8),Color(0.82,0.53,0.45,fade))
		InjuryArt.stamp(canvas,InjuryArt.STAIN,at+Vector2(6,-1),Vector2(4,3),Color(0.85,0.5,0.5,fade))

func draw_falling_drop(canvas: CanvasItem, origin: Vector2) -> void:
	_drop_x=origin.x
	InjuryArt.draw_drop(canvas,origin.lerp(Vector2(origin.x,8),phase*phase),phase)
