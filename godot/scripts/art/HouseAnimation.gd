class_name HouseAnimation
extends RefCounted

## Animation is local to the prop. It never awards salvage or changes collision.
const FALL_TIME := 0.64
const EAVES := [0.435,0.42,0.41,0.42,0.43,0.45,0.40]
var loss := Vector3.ZERO
var before := Vector3.ZERO
var elapsed := FALL_TIME
var struck := 1

func sync(structure: HouseStructure, animate: bool) -> void:
	before=loss
	struck=structure.last_hit
	for i in 3: loss[i]=clampf(1.0-structure.hp[i]/structure.capacity,0,1)
	elapsed=0.0 if animate else FALL_TIME
	if not animate: before=loss

func _sag(u: float, wear: Vector3) -> float:
	var weights:=Vector3((1-u)*(1-u),4*u*(1-u),u*u)
	var deflection:=wear*wear*Vector3(0.21,0.105,0.21)
	return weights.dot(deflection)

# Draw directly from the atlas, preserving the painted surfaces along broken edges.
func _piece(c: CanvasItem, tex: AtlasTexture, shape: PackedVector2Array, pts: PackedVector2Array, color: Color) -> void:
	var uv:=PackedVector2Array()
	for p in shape: uv.append((tex.region.position+tex.region.size*p)/tex.atlas.get_size())
	c.draw_polygon(pts,PackedColorArray([color]),uv,tex.atlas)

func _wall(c: CanvasItem, tex: AtlasTexture, rect: Rect2, eave: float, i: int, wear: Vector3, fall: float, alpha: float) -> void:
	var w:=rect.size.x/3
	var base:=Vector2((i-1)*w,rect.end.y)
	var h:=rect.size.y*(1-eave)
	var rubble:=PaintedArt.ruin("house")
	var chips:=maxf(smoothstep(0.24,0.95,wear[i])*0.84,fall)
	if chips>0:
		var size:=Vector2(w*(0.46+chips*0.64),w*(0.10+chips*0.34))
		c.draw_texture_rect(rubble,Rect2(base-Vector2(size.x*0.5,size.y-2),size),false,Color(0.82,0.8,0.74,alpha*chips))
	if fall>0.15:
		# A splintered post stays attached to the eaves above an open passage.
		var u:=(i+0.5)/3.0
		var joint:=Vector2(base.x,rect.position.y+rect.size.y*(eave+_sag(u,wear)-0.035))
		var end:=joint+Vector2((1 if i==0 else -1)*w*0.34,h*0.39*fall)
		var bark:=Color(0.23,0.14,0.09,alpha*fall)
		c.draw_line(joint,end,bark,6,true)
		c.draw_line(joint-Vector2(1,0),end-Vector2(1,0),Color(0.66,0.46,0.28,bark.a),2,true)
		c.draw_line(end,end+Vector2(3,5),bark,1.5,true)
	if fall>=1: return
	var left:=i/3.0
	var right:=(i+1)/3.0
	var top:=eave-0.025
	var a:=0.0 if i==0 else 0.023
	var b:=0.0 if i==2 else 0.023
	var shape:=PackedVector2Array([Vector2(left,top),Vector2(right,top),Vector2(right-b,0.63),Vector2(right+b,0.69),Vector2(right-b*0.55,0.83),Vector2(right,1),Vector2(left,1),Vector2(left-a*0.55,0.83),Vector2(left+a,0.69),Vector2(left-a,0.63)])
	var pts:=PackedVector2Array()
	var lean:=(1 if i==2 else -1)*(wear[i]*0.018+fall*0.92)
	for uv in shape:
		var pos:=rect.position+rect.size*uv
		pos.y+=_sag(uv.x,wear)*rect.size.y*(1-uv.y)/(1-top)
		var v:=pos-base
		v.y*=1.0-0.81*fall*fall
		pts.append(base+v.rotated(lean)+Vector2((i-1)*fall*6,0))
	var tint:=Color.WHITE.darkened(wear[i]*0.29+fall*0.15)
	tint.a=alpha*(1-smoothstep(0.58,1.0,fall))
	_piece(c,tex,shape,pts,tint)
	if wear[i]<=0.001 or fall>0.42: return
	var scale:=0.23+wear[i]*0.84
	var center:=base-Vector2((i-1)*w*0.08,h*0.5)
	var crack:=PackedVector2Array()
	var ink:=Color(0.14,0.085,0.055,alpha*0.94)
	var edge:=Color(0.91,0.74,0.53,alpha*0.65)
	var stroke:=1.1+wear[i]*1.5
	for j in 13:
		var x:=sin(j*1.77+i)*0.07+sin(j*0.62+i)*0.08
		crack.append(center+Vector2(x*w,(j-6)*0.072*h)*scale)
	c.draw_polyline(crack,edge,stroke+1.0,true)
	c.draw_polyline(crack,ink,stroke,true)
	if wear[i]>0.2:
		for j in [4,8]:
			var step:=Vector2(w*scale*(0.066 if j==4 else -0.065),h*scale*0.045)
			var start:=crack[j]
			var line:=PackedVector2Array([start,start+step,start+step*2-Vector2(0,3),start+step*3,start+step*4+Vector2(0,4)])
			c.draw_polyline(line,ink,1.25,true)
	if wear[i]>0.44:
		var hole:=PackedVector2Array([crack[3],center+Vector2(w*0.14,-6)*scale,center+Vector2(w*0.12,1)*scale,crack[9],center+Vector2(-w*0.16,5)*scale,center+Vector2(-w*0.12,-4)*scale])
		c.draw_colored_polygon(hole,ink)
		c.draw_line(center-Vector2(w*0.18,2)*scale,center+Vector2(w*0.08,3)*scale,Color(0.62,0.4,0.23,alpha),2,true)

func _roof(c: CanvasItem, tex: AtlasTexture, rect: Rect2, eave: float, wear: Vector3, p: float, alpha: float) -> void:
	# Both slopes share a bent ridge until the last supports fail. Gravity then
	# drops the struck half first, with the broken ends rotating towards the rubble.
	for side in 2:
		var edge:=float(side)
		var t:=clampf((p-0.105-0.065*absf(2*edge-struck))/0.47,0,1)
		if t>=1: continue
		var shape:=PackedVector2Array([Vector2(edge,0),Vector2(0.5,0),Vector2(0.475,eave*0.37),Vector2(0.526,eave*0.57),Vector2(0.49,eave),Vector2(lerpf(0.49,edge,0.5),eave),Vector2(edge,eave)])
		var pts:=PackedVector2Array()
		var pivot:=rect.position+rect.size*Vector2(0.25+edge*0.5,eave)
		var tilt:=(1-2*edge)*t*0.43
		for uv in shape:
			var pos:=rect.position+rect.size*uv
			pos.y+=_sag(uv.x,wear)*rect.size.y
			pts.append(pivot+(pos-pivot).rotated(tilt)+Vector2((edge-0.5)*t*18,t*t*rect.size.y*0.53))
		var tint:=Color.WHITE.darkened(0.12*wear[side*2]+t*0.18)
		tint.a=alpha*(1-smoothstep(0.68,1,t))
		_piece(c,tex,shape,pts,tint)

func _debris(c: CanvasItem, origin: Vector2, w: float, t: float, heavy: bool, alpha: float) -> void:
	if t<=0 or t>=1: return
	for i in (14 if heavy else 5):
		var u:=clampf((t-i%4*0.045)*1.36,0,1)
		if u<=0 or u>=1: continue
		var x:=sin(i*17.9+2)*w*(0.18+u*0.72)
		var y:=lerpf(origin.y,6,u*u)-sin(u*PI)*(5+i%4*4)
		var pos:=Vector2(origin.x+x,y)
		var axis:=Vector2.from_angle(i*2.4+u*(i%3-1)*5)*(3+i%4)
		var wood:=i%3==0
		var shade:=Color("805333") if wood else Color("4e534c")
		shade.a=alpha*(1-smoothstep(0.8,1,u))
		c.draw_line(pos-axis,pos+axis,shade,3 if wood else 4,true)
		c.draw_line(pos-axis-Vector2.DOWN,pos+axis-Vector2.DOWN,shade.lightened(0.45),1,true)
	var dust:=smoothstep(0.30,1.0,t)
	if dust<=0: return
	for i in (13 if heavy else 5):
		var spread:=sin(i*21.4+3.3)
		var pos:=Vector2(origin.x+spread*w*(0.2+dust),1-dust*(12+i%5*6))
		var radius:=(5+i%3*3+dust*13)*(1.1 if heavy else 0.6)
		for j in 3:
			c.draw_circle(pos,radius*(1.25-j*0.26),Color(0.81,0.73,0.58,sin(dust*PI)*alpha*0.105))

func draw(c: CanvasItem, tex: AtlasTexture, rect: Rect2, alpha: float, broken: bool, p: float) -> void:
	var eave:=0.46
	for i in EAVES.size():
		if tex==PaintedArt.sprite("buildings",i):
			eave=EAVES[i]
			break
	var t:=elapsed/FALL_TIME
	var wear:=before.lerp(loss,smoothstep(0,0.66,t)) if not broken else before
	var fade:=1.0-smoothstep(0.35,0.61,p)
	if broken:
		var ruin:=PaintedArt.ruin("house")
		var size:=Vector2(rect.size.x*1.04,rect.size.y*0.49)
		c.draw_texture_rect(ruin,Rect2(-size.x/2,12-size.y,size.x,size.y),false,Color(1,1,1,smoothstep(0.4,0.65,p)))
		if p>=1: return
	for i in 3:
		var fall:=0.0
		if loss[i]>=1:
			fall=1.0 if before[i]>=1 else smoothstep(0,0.64,t)
			if broken and before[i]<1: fall=smoothstep(0.08+abs(i-struck)*0.055,0.55+abs(i-struck)*0.055,p)
		_wall(c,tex,rect,eave,i,wear,fall,alpha*fade)
	_roof(c,tex,rect,eave,wear,p,alpha)
	if broken:
		_debris(c,Vector2(0,rect.position.y*0.64),rect.size.x*0.62,p,true,alpha)
	else:
		_debris(c,Vector2((struck-1)*rect.size.x/3,rect.position.y*0.49),rect.size.x*0.23,t,loss[struck]>=1,alpha)
