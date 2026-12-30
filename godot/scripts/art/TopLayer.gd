class_name TopLayer
extends Node2D

## 画在最上层：弹道、捕获进度环。

var game: Node
var _had_content := false
var attacks:=AttackLayers.new()
var lettering:=Node2D.new()

func _ready() -> void:
	attacks.setup(self)
	lettering.name="CombatText"
	lettering.draw.connect(_draw_texts)
	add_child(lettering)

func _draw_texts() -> void:
	if game!=null: game.fx.draw_texts(lettering)

func _process(_delta: float) -> void:
	if game == null: return
	lettering.visible=not game.fx.texts.is_empty()
	if lettering.visible: lettering.queue_redraw()
	var has_content:bool=game.streams.gu!=null or game.streams.hero!=null or game.streams.rival!=null or not game.projectiles.is_empty() or not game.fx.clashes.bursts.is_empty() or game.player.capture_target!=null
	if has_content or _had_content:
		attacks.begin(game.fx.gu.clock)
		attacks.windup(game)
		attacks.streams(game.streams.hero,game.streams.rival,Vector2.UP*29,0.8,game.low_quality,game.world)
		for pr in game.projectiles:
			var id:String=pr.gu_id
			var d:=Vector2(pr.vel).normalized()
			var offset:=GuVfx.CAST_HEIGHT
			if id not in ["moon_blade","moon_glow"]:
				var kind:=GuSpellArt.motif(id)
				if kind not in ["thunder","fire"]: continue
				offset=GuSpellArt.flight_offset(d,pr.travel,kind)
			attacks.projectile(id,GroundPose.project(game.world,pr.pos)+offset,d,pr.r,pr.color,pr.travel,pr.r>6 or id=="moon_glow",game.low_quality)
		attacks.finish(game.fx.clashes,GuVfx.CAST_HEIGHT,0.68,game.low_quality,game.world)
		queue_redraw()
	_had_content=has_content

func _draw() -> void:
	if game == null:
		return
	for pr in game.projectiles:
		if GameData.is_utility_gu(pr.get("gu_id","")):
			GuSpellArt.projectile(self,GroundPose.effect(game.world,pr),game.low_quality)
			continue
		if pr.get("gu_id","") in ["moon_blade","moon_glow"]:
			continue
		var col: Color = pr["color"]
		var a: float = clampf(pr["life"] / pr["max_life"] + 0.3, 0.0, 1.0)
		# 无蛊虫模板的弹体沿原本的地面轨迹飞行。
		var point:=GroundPose.project(game.world,pr.pos)
		AttackArt.stamp(self,AttackArt.WATER,point,Vector2(5,4)*pr.r,fposmod(pr.travel*0.36,64.0),
			Vector2(pr.vel).angle(),Color(col.lightened(0.45),a))
		GuVfx._star(self,point,pr.r,Color(col,a),pr.travel*0.04)

	game.fx.clashes.draw(self,GuVfx.CAST_HEIGHT,0.68,game.low_quality,game.world)
	var p: Player = game.player
	if p != null and p.capture_target != null and is_instance_valid(p.capture_target):
		var t: Enemy = p.capture_target
		if not t.dead:
			var pct: float = clampf(p.capture_progress / 1.2, 0.0, 1.0)
			var foot:=t.visual_position()
			draw_arc(foot, t.radius + 10.0, -PI / 2.0, -PI / 2.0 + TAU * pct, 32, Color("#d9c46a"), 3.0)
			draw_string(ThemeDB.fallback_font, foot + Vector2(-40, -t.radius - 26),
				"收蛊中…", HORIZONTAL_ALIGNMENT_CENTER, 80, 11, Color("#d9c46a"))
