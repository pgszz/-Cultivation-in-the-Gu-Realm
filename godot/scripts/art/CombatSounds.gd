class_name CombatSounds
extends RefCounted

# 单声道短音，固定独立噪声源，不改变战斗和掉落的随机序列。
const RATE := 22050
const LENGTH := {"clash":0.63,"swing":0.14,"punch":0.15,"heavy":0.26,"hurt":0.23,"parry":0.38,"pulse":0.40,"victory":0.54,"loot":0.38,"warn":0.22}
static var cache := {}

static func clip(id: String) -> AudioStreamWAV:
	if cache.has(id): return cache[id]
	var rng:=RandomNumberGenerator.new()
	rng.seed=3415
	var count:=int(RATE*float(LENGTH[id]))
	var pcm:=PackedByteArray()
	pcm.resize(count*2)
	var air:=0.0
	for i in count:
		var t:=float(i)/RATE
		var noise:=rng.randf_range(-1,1)
		air=lerpf(air,noise,0.28)
		var y:=0.0
		match id:
			"swing": y=air*sin(PI*i/count)*0.27
			"clash":
				var surge:=sin(TAU*(54*t+4.2*(1-exp(-40*t))))
				y=(0.35*surge+0.36*air)*exp(-7*t)+noise*0.27*exp(-65*t)
				y+=0.085*(sin(TAU*930*t)+sin(TAU*1397*t))*exp(-6*t)
			"parry":
				y=0.27*noise*exp(-95*t)+0.09*(sin(TAU*1260*t)+sin(TAU*1925*t)+sin(TAU*3100*t))*exp(-10*t)
			"pulse":
				for beat in [0.0,0.17]:
					var d:float=t-beat
					if d>=0: y+=0.21*sin(TAU*62*d)*exp(-22*d)
			"victory","loot","warn":
				var root:=392.0 if id=="victory" else (740.0 if id=="loot" else 220.0)
				for j in (3 if id=="victory" else 2):
					var d:=t-0.085*j
					if d<0: continue
					var f:float=root*([1.0,1.5,2.0][j] if id!="warn" else [1.0,0.75][j])
					y+=0.115*(sin(TAU*f*d)+0.32*sin(TAU*2.01*f*d))*exp(-12*d)
			_:
				var base:=95.0 if id=="punch" else (55.0 if id=="heavy" else 70.0)
				var decay:=24.0 if id=="punch" else 14.0
				y=(0.31*sin(TAU*(base*t+1.8*(1-exp(-68*t))))+air*0.40)*exp(-decay*t)
				y+=noise*0.29*exp(-78*t)
		y*=minf(1.0,float(count-i)/160.0)
		pcm.encode_s16(i*2,int(clampf(y,-1,1)*32767.0))
	var wave:=AudioStreamWAV.new()
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate=RATE
	wave.data=pcm
	cache[id]=wave
	return wave
