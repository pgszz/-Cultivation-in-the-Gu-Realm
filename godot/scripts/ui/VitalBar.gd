class_name VitalBar
extends RefCounted

## 气血和耐久共用色阶。保持正值可见，避免活着的目标被取整为零。
const JADE := Color("68d6b0")
const AMBER := Color("f2b65c")
const VERMILION := Color("fa7265")
const BRASS := Color("c7aa72")
const INK := Color("0b1819")

static func tint(ratio: float) -> Color:
	return VERMILION if ratio<=0.3 else (AMBER if ratio<0.6 else JADE)

static func amount(hp: float, maximum: float) -> String:
	var current:="<1" if hp>0 and hp<1 else str(roundi(hp))
	return current+" / "+str(roundi(maximum))

# 战斗界面和身体页都读角色气血。BodyComponent.blood 只表示血液余量。
static func sync_player_hp(p: Player, bar: ProgressBar, label: Label) -> void:
	bar.step=0.0
	bar.max_value=p.max_hp
	bar.value=p.hp
	label.text=amount(p.hp,p.max_hp)

static func draw_meter(canvas: CanvasItem, rect: Rect2, ratio: float, flash: float = 0.0) -> void:
	canvas.draw_rect(rect.grow(1),INK)
	canvas.draw_rect(rect,Color("3c4744"))
	if ratio<=0: return
	var fill:=rect
	fill.size.x=clampf(roundf(rect.size.x*ratio),1,rect.size.x)
	var color:=tint(ratio).lerp(Color("fff6d8"),clampf(flash,0,1)*0.6)
	canvas.draw_rect(fill,color)
	canvas.draw_rect(Rect2(fill.position,Vector2(fill.size.x,1)),color.lightened(0.45))
	canvas.draw_rect(Rect2(fill.position.x,fill.end.y-1,fill.size.x,1),color.darkened(0.28))
	if rect.size.x>=80:
		for i in range(1,4):
			var x:=roundf(rect.position.x+rect.size.x*i*0.25)
			canvas.draw_rect(Rect2(x,rect.position.y,1,rect.size.y),Color(INK,0.48))
