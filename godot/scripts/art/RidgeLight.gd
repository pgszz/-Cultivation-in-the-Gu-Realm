class_name RidgeLight
extends Node2D

## 把实际地层高度投影为连续的三角坡面。只构造视野内的非平地。
## 顶点保存平滑法线和高度，两侧邻格的差分在换区后仍指向同一个朝向。
var geometry:ArrayMesh
var peaks:Array[Dictionary]=[]
var summits:Dictionary={}
var peak_mat:=ShaderMaterial.new()
var peak_view:=Rect2()
var lit:=ShaderMaterial.new()
var light_level:=0.0

func _ready() -> void:
	lit.shader=preload("res://assets/landscape/ridge_light.gdshader")
	peak_mat.shader=preload("res://assets/landscape/summit.gdshader")
	material=lit

func animate(w:World) -> void:
	var view:=Rect2(w.camera_pos,w.view_size)
	if not peak_view.encloses(view):
		peak_view=view.grow(128)
		_update_peaks(w)
	if geometry==null and peaks.is_empty(): return
	var sun:=w.sun
	var length:=sun.ray.length()
	var to_sun:=Vector3(-sun.ray.x,-sun.ray.y,0.48+0.53*(1.0-minf(1.,length))).normalized()
	light_level=clampf((sun.density-0.07)/0.33,0.,1.)
	lit.set_shader_parameter("sun",to_sun)
	lit.set_shader_parameter("power",light_level)
	if not peaks.is_empty():
		peak_mat.set_shader_parameter("eye",view.get_center())
		peak_mat.set_shader_parameter("player",GroundPose.project(w,w.player_pos))
		peak_mat.set_shader_parameter("power",light_level)
		peak_mat.set_shader_parameter("sun",to_sun)
		var game:=w.get_parent()
		var focus:Node2D=game.player.capture_target if is_instance_valid(game.player.capture_target) else game.target_hint
		if game.vitals!=null and is_instance_valid(game.vitals.hovered): focus=game.vitals.hovered
		var point:=Vector3.ZERO
		if is_instance_valid(focus) and (focus is Enemy or focus is Npc) and focus.visible and not focus.dead and game.fog.can_see(focus.position):
			var at:Vector2=focus.visual_position()
			point=Vector3(at.x,at.y,focus.radius*1.4 if focus is Enemy else 24.)
		peak_mat.set_shader_parameter("focus",point)

# 仅收起被山体完全挡住的普通兽牌。瞄准、悬停、受伤和可收蛊提示优先保留。
# 用 Sprite2D 的透明轮廓测试三点，视差按顶点着色器的顶边偏移线性插值。
func covers_body(w:World,foot:Vector2,base:Vector2,radius:float) -> bool:
	if summits.is_empty() or base.distance_squared_to(GroundPose.project(w,w.player_pos))<40.*40.: return false
	var eye:=w.camera_pos+w.view_size*0.5
	for art:Sprite2D in summits.values():
		if art.position.y<=foot.y: continue
		var h:=art.texture.get_height()*art.scale.y
		var shift:=((art.position-eye)*0.043).clamp(Vector2(-18,-10),Vector2(18,10))*smoothstep(0.,220.,h)
		if absf(art.position.x-base.x)>art.texture.get_width()*art.scale.x*0.5+18.: continue
		var covered:=true
		for dx in [-1.,0.,1.]:
			var p:=base+Vector2(dx,-0.45)*radius-art.position
			p-=shift*clampf(-p.y/(h-shift.y),0.,1.)
			if not art.is_pixel_opaque(p/art.scale):
				covered=false
				break
		if covered: return true
	return false

# 大山峰的脚点可能在画面下方。与近景草叶的范围分开，拉远后已探索的山仍然在。
func _update_peaks(w:World) -> void:
	var area:=Rect2i(TerrainLayers.cell_at(peak_view.position)-Vector2i.ONE,Vector2i((peak_view.size/32).ceil())+Vector2i(3,3))
	var span:=MountainRelief.peak_contributors(area)
	var keep:Dictionary={}
	var blocks:=w.blocks
	if blocks.heights.is_empty(): return
	peaks.clear()
	var visible_cells:=span.grow(8)
	var wear:=blocks.surface_wear(visible_cells)
	var padded:=span.grow(MountainRelief.CREST_SPACING)
	var heights:=MountainRelief.ridge_heights(blocks,padded,wear)
	for y in range(span.position.y,span.end.y):
		var start:=(y-padded.position.y)*padded.size.x-padded.position.x
		for x in range(span.position.x,span.end.x):
			var h:=heights[start+x]
			if h<3: continue
			var cell:=Vector2i(x,y)
			if not MountainRelief.crest(heights,padded.size.x,start+x,cell): continue
			var outline:=MountainRelief.peak(cell,h)
			peaks.append(outline)
			keep[cell]=true
			var art:Sprite2D=summits.get(cell)
			if art==null:
				art=Sprite2D.new()
				art.material=peak_mat
				art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
				art.texture=LandscapeArt.frame(LandscapeArt.CRAGS,outline.index)
				art.flip_h=outline.flip
				art.offset.y=-art.texture.get_height()*0.5
				art.position=outline.foot
				w.props.add_child(art)
				summits[cell]=art
			art.scale=Vector2(outline.width,outline.height)/art.texture.get_size()
			art.self_modulate=Color("ffca8d") if GameData.WEST_RECT.has_point(cell) else Color.WHITE.lerp(MountainRelief._slope(blocks,cell,h),0.11)
	for cell:Vector2i in summits.keys():
		if keep.has(cell): continue
		summits[cell].hide()
		summits[cell].queue_free()
		summits.erase(cell)
	if peaks.is_empty(): return
	var mask:Image
	for cell:Vector2i in wear:
		if mask==null: mask=Image.create(visible_cells.size.x*2,visible_cells.size.y*2,false,Image.FORMAT_L8)
		mask.fill_rect(Rect2i((cell-visible_cells.position)*2,Vector2i.ONE*2),Color.WHITE)
	if mask==null:
		peak_mat.set_shader_parameter("cut_area",Vector4.ZERO)
	else:
		peak_mat.set_shader_parameter("cut_area",Vector4(visible_cells.position.x,visible_cells.position.y,visible_cells.size.x,visible_cells.size.y)*32.)
		peak_mat.set_shader_parameter("cuts",ImageTexture.create_from_image(mask))

func rebuild(w:World,area:Rect2i) -> void:
	geometry=null
	queue_redraw()
	var blocks:=w.blocks
	var raw:=blocks.heights
	if raw.is_empty(): return
	var span:=area.grow(1).intersection(GameData.MAP_RECT.grow(-1))
	var origin:=span.position
	var cols:=span.size.x
	if not span.has_area(): return
	var heights:=PackedByteArray()
	var zero:=PackedByteArray()
	zero.resize(cols)
	var raised:=false
	for j in span.size.y:
		var src:=GameData.surface_index(origin.x,origin.y+j)
		var row:=raw.slice(src,src+cols)
		heights.append_array(row)
		raised=raised or row!=zero
	if not raised: return
	for cell:Vector2i in blocks.surface_wear(span):
		heights[(cell.y-origin.y)*cols+cell.x-origin.x]=maxi(0,blocks.walk_height(cell))
	var points:=PackedVector2Array()
	var colors:=PackedColorArray()
	var indices:=PackedInt32Array()
	var numbers:=PackedInt32Array()
	numbers.resize(heights.size())
	numbers.fill(-1)
	for j in range(1,span.size.y-1):
		for i in range(1,cols-1):
			var k:=j*cols+i
			var h:=heights[k]
			if h==0 and heights[k-1]+heights[k+1]+heights[k-cols]+heights[k+cols]+heights[k-cols-1]+heights[k+cols-1]+heights[k+cols+1]+heights[k-cols+1]==0: continue
			var cell:=origin+Vector2i(i,j)
			var slope:=Vector3(heights[k-1]-heights[k+1],heights[k-cols]-heights[k+cols],2.35).normalized()
			var light:=Color(slope.x*0.5+0.5,slope.y*0.5+0.5,slope.z,h/5.0)
			numbers[k]=points.size()
			points.append(TerrainLayers.center(cell)-Vector2(0,GroundPose.RISE*h))
			colors.append(light)
			var nw:=numbers[k-cols-1]
			var ne:=numbers[k-cols]
			var sw:=numbers[k-1]
			if nw<0 or ne<0 or sw<0: continue
			if heights[k]+heights[k-cols]+heights[k-1]+heights[k-cols-1]==0: continue
			if absi(h-heights[k-cols-1])<absi(heights[k-cols]-heights[k-1]):
				indices.append_array(PackedInt32Array([nw,ne,numbers[k],nw,numbers[k],sw]))
			else:
				indices.append_array(PackedInt32Array([nw,ne,sw,sw,ne,numbers[k]]))
	if indices.is_empty(): return
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	geometry=ArrayMesh.new()
	geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	animate(w)

func _draw() -> void:
	if geometry!=null: draw_mesh(geometry,null)

func cast_shadows(w:World) -> void:
	if peaks.is_empty() or light_level<=0.1 or w.get_parent().low_quality: return
	for peak in peaks:
		var box:=Rect2(Vector2(-peak.width*0.5,-peak.height),Vector2(peak.width,peak.height))
		if peak.flip: box.size.x*=-1
		w.draw_set_transform_matrix(Transform2D(Vector2.RIGHT,-w.sun.ray*0.87,peak.foot))
		w.draw_texture_rect(LandscapeArt.frame(LandscapeArt.CRAGS,peak.index),box,false,Color(0.065,0.13,0.16,0.39*light_level))
	w.draw_set_transform(Vector2.ZERO)
