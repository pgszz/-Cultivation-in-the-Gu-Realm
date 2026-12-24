class_name TimberDamage
extends RefCounted

# Reuse the painted root below the cut. Only the crown pivots and rebounds.
static func tree(c: Node2D, tex: AtlasTexture, rect: Rect2, bamboo: bool, impact: int, health: float, hit_time: float, p: float, alpha: float) -> void:
	var side:=signi(impact)
	var burnt:=absi(impact)==2
	var wear:=1.0-health
	var cut:=0.865 if bamboo else 0.825
	var root:=Vector2(0,rect.position.y+rect.size.y*cut)
	var tint:=Color("684b39") if burnt else Color.WHITE.darkened(wear*0.13)
	tint.a=alpha
	var stump:=Rect2(rect.position.x,root.y,rect.size.x,rect.size.y*(1-cut))
	var src:=tex.region
	c.draw_texture_rect_region(tex.atlas,stump,Rect2(src.position+Vector2(0,src.size.y*cut),stump.size*src.size/rect.size),tint)
	var felled:=health<=0
	if felled:
		var wood:=Color("43352b") if burnt else Color("d7b17a")
		for i in (3 if bamboo else 1):
			var pos:=root+Vector2((i-1)*5 if bamboo else 0,2-i)
			c.draw_set_transform(pos,0,Vector2(1,0.46))
			c.draw_circle(Vector2.ZERO,3 if bamboo else 8,Color("44331c"))
			c.draw_circle(Vector2.ZERO,2 if bamboo else 6.5,wood)
			c.draw_arc(Vector2.ZERO,1.2 if bamboo else 4,0,TAU,12,Color("785233"),1)
		c.draw_set_transform(Vector2.ZERO)
		var remains:=PaintedArt.ruin("bamboo")
		var scrap:=Rect2(Vector2(26*side-30,-7),Vector2(60,19))
		var stain:=Color("554437") if burnt else (Color.WHITE if bamboo else Color("b9a08c"))
		stain.a=smoothstep(0.53,0.91,p)
		c.draw_texture_rect(remains,scrap,false,stain)
		if not bamboo and stain.a>0:
			var bark:=Color("3e3025") if burnt else Color("674328")
			bark.a=stain.a
			c.draw_set_transform(Vector2(29*side,1),-0.16*side)
			c.draw_line(Vector2(-16,0),Vector2(16,0),bark,6,true)
			c.draw_line(Vector2(-16,-1),Vector2(16,-1),bark.lightened(0.18),1,true)
			wood.a=stain.a
			c.draw_circle(Vector2(16*side,0),2.7,wood)
			c.draw_set_transform(Vector2.ZERO)
		if p>=1: return
	var fall:=clampf((p-0.045)/0.54,0,1) if felled else 0.0
	var angle:=wear*0.095+sin(hit_time*38)*hit_time*0.27
	if felled:
		angle=0.07+1.46*fall*fall-0.14*sin(smoothstep(0.585,0.79,p)*PI)
		tint.a*=1-smoothstep(0.62,0.96,p)
	var length:=rect.size.y*cut
	c.draw_set_transform(root,side*angle,Vector2(1-0.5*fall*fall,1))
	c.draw_texture_rect_region(tex.atlas,Rect2(-rect.size.x/2,-length,rect.size.x,length+0.8),Rect2(src.position,Vector2(src.size.x,src.size.y*cut)),tint)
	c.draw_set_transform(Vector2.ZERO)
	if not felled:
		var notch:=root+Vector2(-side*7,0)
		var tip:=notch+Vector2(side*(3+wear*10),1)
		c.draw_colored_polygon(PackedVector2Array([notch-Vector2(0,2+wear*5),tip,notch+Vector2(0,4)]),Color(0.15,0.09,0.055,alpha))
		c.draw_line(notch+Vector2(0,3),tip,Color(0.89,0.68,0.38,alpha),1.7,true)
	if hit_time<=0 and not felled: return
	var t:=p if felled else 1-hit_time/0.28
	for i in (15 if felled else 5):
		var u:=clampf(t*1.22-i%4*0.07,0,1)
		var pos:=root+Vector2(side*(u*length*0.78 if felled else u*12)+sin(i*17.3+u*4)*22,-length*(0.52+0.08*(i%5))*(1-u*u))
		var leaf:=Color("a7ad56") if i%2 else Color("50632d")
		if burnt: leaf=Color("bd7840")
		leaf.a=sin(u*PI)*alpha
		c.draw_line(pos,pos+Vector2.from_angle(i+u*6)*5,leaf,2,true)

static func furniture(c: CanvasItem, tex: AtlasTexture, r: Rect2, origin: Vector2, id: String, impact: int, health: float, elapsed: float) -> void:
	var side:=signi(impact)
	var base:=Vector2(r.get_center().x,r.end.y)-origin
	var wear:=1-health
	var p:=clampf(elapsed/0.85,0,1) if health<=0 else 0.0
	var split:=0.36 if id=="storage" else (0.75 if id=="desk" else 0.38)
	var shake:=sin(elapsed*65)*maxf(0,0.25-elapsed)*9
	# Keep a broken lid, tabletop or bed frame in the remains, sampled from its own artwork.
	if p>0.28:
		var settle:=smoothstep(0.28,0.86,p)
		var stain:=Color("795944") if absi(impact)==2 else Color("ccb697")
		stain.a=settle
		c.draw_set_transform(base,0,Vector2(1,0.2))
		c.draw_circle(Vector2(0,-12),r.size.x*0.49,Color(0.09,0.06,0.02,0.48*settle))
		for j in 4:
			var offset:=Vector2((j-1.5)*r.size.x*0.22,cos(j*4.5)*6-5)
			var part:=Vector2(r.size.x*0.28,clampf(r.size.y*0.18,9,18))
			var sample:=Vector2(j*0.23,0.18 if j%2 else 0.53)
			var src:=Rect2(tex.region.position+sample*tex.region.size,tex.region.size*Vector2(0.27,0.31))
			c.draw_set_transform(base+offset-Vector2(0,(1-settle)*12),side*sin(j*37.9+1)*0.41*settle)
			c.draw_texture_rect_region(tex.atlas,Rect2(-part*0.5,part),src,stain)
	for i in 2:
		var fraction:=split if i==0 else 1-split
		var h:=r.size.y*fraction
		var start:=0.0 if i==0 else split
		var t:=smoothstep(0.11 if i==0 else 0,0.79 if i==0 else 0.61,p)
		var pos:=base+Vector2(shake,0)
		var tilt:=0.0
		if i==0:
			pos.y-=r.size.y*(1-split)*(1-t*t)
			pos.x+=side*(t*16+wear*2)
			tilt=side*(wear*0.05+t*(0.72 if id=="storage" else 0.27))
			if id=="storage": pos.y-=sin(t*PI)*20
		else: tilt=-side*t*0.16
		c.draw_set_transform(pos,tilt,Vector2(1,1-t*(0.66 if i==0 else 0.84)))
		var tint:=Color("795944") if absi(impact)==2 else Color.WHITE.darkened(wear*0.15)
		tint.a=1-smoothstep(0.57,0.92,p)
		var src:=Rect2(tex.region.position+Vector2(0,tex.region.size.y*start),tex.region.size*Vector2(1,fraction))
		c.draw_texture_rect_region(tex.atlas,Rect2(-r.size.x/2,-h,r.size.x,h+0.4),src,tint)
	c.draw_set_transform(base)
	if health>0:
		var center:=Vector2(-side*r.size.x*0.18,-r.size.y*0.43)
		var path:=PackedVector2Array()
		for j in 8: path.append(center+Vector2(sin(j*2)*5+(j-4)*side*2,(j-4)*r.size.y*0.096)*(0.4+wear*0.64))
		c.draw_polyline(path,Color("d7b885"),2.6+wear*2,true)
		c.draw_polyline(path,Color("34221b"),1.5+wear*2,true)
		c.draw_rect(Rect2(-23,3,46,5),Color("263330"))
		c.draw_rect(Rect2(-22,4,44*health,3),UIStyle.RED if health<0.3 else UIStyle.GOLD)
	else:
		for i in 7:
			var pos:=Vector2(sin(i*13.8)*r.size.x*0.56*p,cos(i*32.1)*6-(1-p)*r.size.y*0.32-sin(p*PI)*(i+2)*3)
			var v:=Vector2.from_angle(i*7+p*4)*(5+i)
			c.draw_line(pos-v,pos+v,Color("382319"),3.3,true)
			c.draw_line(pos-v,pos+v,Color("644432") if absi(impact)==2 else Color("b38250"),1.2,true)
	c.draw_set_transform(Vector2.ZERO)
