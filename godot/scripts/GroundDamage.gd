class_name GroundDamage
extends RefCounted

# Cached alongside terrain. Shared edges stay open when two excavations meet.
static func draw(c: Node2D, blocks: TerrainLayers, cell: Vector2i, layer: int, health: float) -> void:
	var mid:=TerrainLayers.center(cell)
	var rng:=RandomNumberGenerator.new()
	rng.seed=cell.x*769+cell.y*31+layer*170013
	var wear:=1.0-health/48.0
	var earth:=Color("835637") if layer==0 and not blocks.tunnel_at(cell) else Color("565449")
	var dark:=earth.darkened(0.64)
	if health>0:
		var impact:=mid+Vector2(rng.randf_range(-3,3),rng.randf_range(-3,3))
		for i in 6:
			var dir:=Vector2.from_angle(i*TAU/6+rng.randf_range(-0.24,0.24))
			var reach:=dir*(3+wear*rng.randf_range(7,12))
			var kink:=impact+reach*0.57+dir.orthogonal()*rng.randf_range(-2.5,2.5)
			var line:=PackedVector2Array([impact,kink,impact+reach])
			c.draw_polyline(line,earth.lightened(0.46),1.8+wear,true)
			c.draw_polyline(line,dark,0.95+wear,true)
			if wear>0.55: c.draw_line(kink,kink+reach.rotated(1.2)*0.44,dark,1,true)
		c.draw_circle(impact,1+wear*6,earth.darkened(0.26))
		c.draw_circle(impact,wear*5,dark)
		return
	var bed:=earth.lightened(0.17)
	var texture:=PaintedArt.TERRAIN
	var uv_center:=(Vector2(posmod(cell.x,4),posmod(cell.y,4))*128+Vector2(64,576))/texture.get_size()
	var uv_scale:=Vector2(4,4)/texture.get_size()
	for dir:Vector2i in [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]:
		var normal:=Vector2(dir)
		var tangent:=normal.orthogonal()
		var edge:=mid+normal*16
		var joined:=blocks.floor_hp(cell+dir,layer)==0
		var depth:=6.0 if dir==Vector2i.UP else (2.0 if dir==Vector2i.DOWN else 4.0)
		var a:=edge-tangent*16
		var prev:=a if joined else a.lerp(mid,0.23)
		for i in range(1,6):
			var b:=edge+tangent*(-16+i*6.4)
			var next:=b if joined else (b.lerp(mid,0.23) if i==5 else b-normal*rng.randf_range(0.4,3.5))
			var uv:=PackedVector2Array([uv_center,uv_center+(prev-mid)*uv_scale,uv_center+(next-mid)*uv_scale])
			c.draw_colored_polygon(PackedVector2Array([mid,prev,next]),bed,uv,texture)
			if not joined:
				var inside:=depth/16.0
				c.draw_colored_polygon(PackedVector2Array([prev,next,next.lerp(mid,inside),prev.lerp(mid,inside)]),earth.darkened(rng.randf_range(0.03,0.26)))
				c.draw_line(prev.lerp(mid,inside),next.lerp(mid,inside),dark,1.6,true)
				c.draw_line(prev,next,earth.lightened(rng.randf_range(0.22,0.51)),1.6,true)
			prev=next
	for i in 16:
		var pos:=mid+Vector2(rng.randf_range(-12,12),rng.randf_range(-10,12))
		var size:=rng.randf_range(0.45,1.45)
		c.draw_circle(pos+Vector2.DOWN,size,dark)
		c.draw_line(pos,pos+Vector2(size,0),earth.lightened(rng.randf_range(0.04,0.4)),size,true)
