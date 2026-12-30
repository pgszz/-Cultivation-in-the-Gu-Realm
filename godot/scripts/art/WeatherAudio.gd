class_name WeatherAudio
extends Node

## 六条独立的自制循环，按游戏时刻调节阵风、雷声和海浪。
## 不占用战斗音效池。整个声场都走设置中的 SFX 总线。
const RATE:=12000
const TRACKS:=["wind","rain","hail","night","thunder","surf"]
const MIX:={
	"drizzle":Vector3(0.03,0.065,0),"rain":Vector3(0.11,0.13,0),"storm":Vector3(0.23,0.18,0),
	"toxic":Vector3(0.065,0.093,0),"flurries":Vector3(0.04,0,0),"snow":Vector3(0.11,0,0),
	"blizzard":Vector3(0.33,0.033,0),"wind":Vector3(0.20,0,0),"sandstorm":Vector3(0.28,0.056,0),
	"hail":Vector3(0.12,0.075,0.15),"tsunami":Vector3(0.21,0.05,0),
}
var game:Node
var channels:Array[AudioStreamPlayer]=[]
var levels:=PackedFloat32Array()

func _ready() -> void:
	if DisplayServer.get_name()=="headless":
		set_process(false)
		return
	levels.resize(TRACKS.size())
	for track:String in TRACKS:
		var sound:=AudioStreamPlayer.new()
		sound.name=track
		sound.stream=_synthesize(track)
		sound.bus="SFX"
		add_child(sound)
		channels.append(sound)

static func _synthesize(track:String) -> AudioStreamWAV:
	var samples:=PackedByteArray()
	var count:=RATE*4
	samples.resize(count*2)
	var random:=RandomNumberGenerator.new()
	random.seed=track.hash()
	var bass:=0.0
	var middle:=0.0
	var hit:=0.0
	var pitch:=0.0
	var phase:=0.0
	for i in count:
		var t:=float(i)/RATE
		var noise:=random.randf_range(-1,1)
		var value:=0.0
		match track:
			"wind":
				bass=lerpf(bass,noise,0.04)
				middle=lerpf(middle,noise,0.14)
				value=bass*1.5+middle*0.3
			"thunder":
				bass=lerpf(bass,noise,0.055)
				middle=lerpf(middle,bass,0.05)
				value=(middle*3.8+bass*0.45)*(0.8+0.18*sin(29*t)+0.13*sin(18*t))
			"surf":
				bass=lerpf(bass,noise,0.062)
				middle=lerpf(middle,noise,0.38)
				value=bass*1.9+middle*(0.37+0.14*sin(t*4)+0.07*sin(t*17))
			"night":
				var chirp:=fposmod(t,0.16)
				if chirp<0.09 and (t<0.62 or (t>2.08 and t<2.52)):
					var env:=sin(PI*chirp/0.09)
					value=sin(TAU*(t*3010+chirp*chirp*330))*env*env*0.25
			_:
				var hail:=track=="hail"
				if noise>(0.996 if hail else 0.984):
					hit=random.randf_range(0.17,0.65)
					pitch=random.randf_range(460,1400) if hail else random.randf_range(1200,3300)
					phase=0.0
				phase+=TAU*pitch/RATE
				hit*=0.988 if hail else 0.960
				middle=lerpf(middle,noise,0.53)
				value=hit*(sin(phase)+noise*0.42)+middle*(0.05 if hail else 0.49)
		var seam:=minf(1.0,minf(i,count-1-i)/64.0)
		samples.encode_s16(i*2,int(32760*seam*clampf(value,-1,1)))
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=RATE
	stream.data=samples
	stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	stream.loop_end=count
	return stream

func _process(delta:float) -> void:
	if not game.running or game.player.dead:
		for channel in channels:
			if channel.playing or channel.stream_paused: channel.stop()
		levels.fill(0.0)
		return
	if game.paused:
		for channel in channels:
			if channel.playing and not channel.stream_paused: channel.stream_paused=true
		return
	var w:WeatherSystem=game.weather
	var outside:=w.exposed()
	var volume:Vector3=MIX.get(w.kind,Vector3.ZERO) if outside else Vector3.ZERO
	var night:=0.0
	var thunder:=0.0
	var surf:=0.0
	if outside and w.region in ["south","central"] and w.kind in ["clear","clouds","overcast"]:
		night=w.night*0.056
	volume.x*=0.78+0.13*sin(w.now*1.94)+0.09*sin(w.now*0.78)
	if w.kind=="tsunami" and w.at_sea:
		var swell:=sin(PI*WeatherSystem.wave_progress(w.now))
		surf=0.025+0.33*pow(swell,6.0)
	elif w.kind=="storm" and outside:
		var age:=fposmod(w.now,9.0)
		thunder=0.39*smoothstep(0.4,0.64,age)*(1.0-smoothstep(0.64,2.9,age))
	var targets:=[volume.x,volume.y,volume.z,night,thunder,surf]
	for i in channels.size():
		var channel:=channels[i]
		levels[i]=move_toward(levels[i],targets[i],delta*(1.6 if TRACKS[i]=="thunder" else 0.42))
		if levels[i]<=0.0001:
			if channel.playing or channel.stream_paused: channel.stop()
			continue
		channel.volume_db=linear_to_db(levels[i])
		if channel.stream_paused: channel.stream_paused=false
		if not channel.playing: channel.play()
