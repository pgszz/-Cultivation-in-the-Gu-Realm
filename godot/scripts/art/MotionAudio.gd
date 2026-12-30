class_name MotionAudio
extends Node

## 凭脚底位移、地表材质和射流的实际线段发声。只读模拟结果，不推进运动或战斗时钟。
## 音频在加载页分帧准备，固定的局部噪声种子与世界生成、战斗和掉落完全分开。
const RATE:=16000
const CLIPS:=["grass","slab","plank","wet","chip","break","fire","water"]
const STEPS:=HeroStride.STEP*0.5
static var clips:Dictionary={}
var game:Node
var jets:Array[AudioStreamPlayer2D]=[]
var levels:=[0.,0.]
var steps:AudioStreamPlayer2D
var impacts:Array[AudioStreamPlayer2D]=[]
var _next:=0
var _travel:=0.
var _contact:=0
var _material:=""
var _impact_idx:=0

static func clip(kind:String) -> AudioStreamWAV:
	if clips.has(kind): return clips[kind]
	var looping:=kind in ["fire","water"]
	var length:=1.79 if looping else (0.42 if kind=="break" else 0.185)
	var n:=roundi(RATE*length)
	var data:=PackedByteArray()
	data.resize(n*2)
	var rng:=RandomNumberGenerator.new()
	rng.seed=kind.hash()
	var bass:=0.
	var body:=0.
	var air:=0.
	var pop:=0.
	var pitch:=0.
	var wave:=0.
	var energy:=0.
	for i in n:
		var noise:=rng.randf_range(-1.,1.)
		var t:=float(i)/RATE
		bass=lerpf(bass,noise,0.035)
		body=lerpf(body,noise,0.145)
		air=lerpf(air,noise,0.50)
		var high:=air-body
		var sound:=0.
		if looping:
			if noise>0.998:
				pop=rng.randf_range(0.06,0.19)
				pitch=rng.randf_range(550,1760)
				wave=0.
			wave+=TAU*pitch/RATE
			pop*=0.992
			energy=lerpf(energy,absf(bass),0.0018)
			if kind=="water":
				# 水柱的嘶声与大大小小的气泡分开，气泡上浮时音高渐升。
				pitch*=1.0012
				sound=(high*0.42+body*0.49+bass*0.34)*(0.58+energy*3.5)+sin(wave)*pop
			else:
				sound=(bass*1.69+body*0.17+high*0.15)*(0.55+energy*4.1)+noise*pop
		elif kind=="chip" or kind=="break":
			var smash:=kind=="break"
			var start:=exp(-t*(19. if smash else 46.))
			sound=(body*0.88+high*0.41+sin(TAU*(109.*t+2.1*(1.-exp(-t*53.))))*0.23)*start
			sound+=(sin(TAU*t*1357.)+sin(TAU*t*2268.))*0.059*exp(-t*30.)
			if smash:
				if t>0.053 and noise>0.995:
					pitch=rng.randf_range(270.,1220.)
					pop=0.18*exp(-t*5.)
				pop*=0.994
				sound+=pop*(sin(t*TAU*pitch)+high)
		else:
			var heel:=exp(-t*44.)
			var toe:=smoothstep(0.026,0.062,t)*(1.-smoothstep(0.065,0.174,t))
			sound=(body*0.28+sin(TAU*(108.*t+0.45*(1.-exp(-t*53.))))*0.18)*heel
			match kind:
				"slab":
					sound+=noise*0.18*exp(-t*110.)+high*toe*0.043
				"plank":
					sound+=(sin(TAU*t*181.)*0.14+sin(TAU*t*372.)*0.073)*exp(-t*31.)+high*toe*0.025
				"wet":
					if noise>0.994:
						pitch=rng.randf_range(530.,1700.)
						pop=0.083
					wave+=TAU*pitch/RATE
					pop*=0.992
					sound+=toe*(air*0.18+pop*sin(wave))
				_:
					sound+=toe*(high*0.13+body*0.065)*(0.75+0.25*cos(122.*t))
		var edge:=minf(1.,minf(i,n-i-1)/(96. if looping else 27.))
		data.encode_s16(i*2,roundi(clampf(sound*edge,-0.94,0.94)*32767.))
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=RATE
	stream.data=data
	if looping:
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		stream.loop_end=n
	clips[kind]=stream
	return stream

func _source() -> AudioStreamPlayer2D:
	var voice:=AudioStreamPlayer2D.new()
	voice.bus="SFX"
	voice.max_distance=830.
	voice.attenuation=1.12
	voice.panning_strength=1.12
	add_child(voice)
	return voice

func _ready() -> void:
	if DisplayServer.get_name()=="headless":
		set_process(false)
		return
	# 在人物、镜头和技能之后取同一帧的落点。
	process_priority=1
	steps=_source()
	for i in 2:
		jets.append(_source())
		impacts.append(_source())

func _process(delta:float) -> void:
	if _next<CLIPS.size():
		clip(CLIPS[_next])
		_next+=1
	if not game.running or game.player.dead:
		if _travel!=0.: _travel=0.
		for i in jets.size():
			if levels[i]>0.:
				levels[i]=0.
				jets[i].stop()
		return
	if game.paused:
		for stream in jets:
			if stream.playing and not stream.stream_paused: stream.stream_paused=true
		return
	_walk(game.player)
	_track(0,game.streams.hero,delta)
	_track(1,game.streams.rival,delta)

static func surface(world:World,at:Vector2) -> String:
	if world.in_interior: return "plank"
	if not world.on_surface(): return "slab"
	var cell:=TerrainLayers.cell_at(at)
	if not GameData.MAP_RECT.has_point(cell): return "grass"
	var i:=GameData.surface_index(cell.x,cell.y)
	if world.bridge_tiles.has(i): return "plank"
	if world.map[i]==GameData.T_WATER: return "wet"
	if world.blocks.walk_height(cell)>0 or (world.map[i]==GameData.T_DIRT and world.paving_at(cell.x,cell.y) in [6,8]): return "slab"
	return "grass"

func _walk(p:Player) -> void:
	var anim:=p.animation
	var now:=anim.walk_distance
	var previous:=_travel
	_travel=now
	if now<=previous or p.dash_t>0 or p.impact.active or not anim.moving or anim.action!="idle": return
	# 先等第一脚踏实，之后每半个循环触地一次。掉帧也不会叠放数声。
	if floori((previous-4.)/STEPS)==floori((now-4.)/STEPS): return
	_material=surface(game.world,p.position)
	steps.stream=clip(_material)
	steps.position=p.position+Vector2(4. if _contact%2==0 else -4.,0)
	steps.volume_db=lerpf(-9.2,-4.6,smoothstep(56.,195.,anim.gait_speed))
	steps.pitch_scale=0.93+float((_contact*5)%7)*0.023
	steps.play()
	_contact+=1

func rock(at:Vector2,broken:bool) -> void:
	if impacts.is_empty() or game.player.position.distance_squared_to(at)>600.*600.: return
	var voice:=impacts[_impact_idx]
	_impact_idx=(_impact_idx+1)%impacts.size()
	voice.stream=clip("break" if broken else "chip")
	voice.position=at
	voice.volume_db=-2. if broken else -5.
	voice.pitch_scale=1.+_impact_idx*0.08
	voice.play()

func _track(i:int,beam:ElementJet,delta:float) -> void:
	if beam==null and levels[i]<=0.: return
	var channel:=jets[i]
	if channel.stream_paused: channel.stream_paused=false
	var target:=0.
	if beam!=null and beam.school in ["fire","water"]:
		var sound:=clip(beam.school)
		if channel.stream!=sound: channel.stream=sound
		channel.position=beam.start.lerp(beam.tip,0.48)
		target=0.30+0.25*smoothstep(15.,275.,beam.start.distance_to(beam.tip))
		if i==1: target*=0.75
	levels[i]=move_toward(levels[i],target,delta*(6.3 if target>0. else 4.8))
	if levels[i]<=0.:
		channel.stop()
		return
	channel.volume_db=linear_to_db(levels[i])
	if not channel.playing: channel.play()
