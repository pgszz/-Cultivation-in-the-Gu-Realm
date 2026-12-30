class_name WeatherClock
extends Control

## 由当天时刻决定日月的位置。下方刻度从今晨六点走到次日六点。
var absolute:=MountainJourney.START

func _init() -> void:
	custom_minimum_size=Vector2(300,176)
	clip_contents=true
	mouse_filter=MOUSE_FILTER_IGNORE

func _draw() -> void:
	var hour:=MountainJourney.minute_of_day(absolute)/60.0
	var night:=MountainJourney.daylight_loss(absolute)
	var width:=size.x
	var height:=size.y-48.0
	var sunset:=smoothstep(15.0,18.0,hour)*(1.0-smoothstep(18.0,21.0,hour))
	var top:=Color("336880").lerp(Color("553e58"),sunset).lerp(Color("11233e"),night)
	var horizon:=Color("f8dca0").lerp(Color("ee9561"),sunset).lerp(Color("495c79"),night)
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(width,0),Vector2(width,height),Vector2(0,height)]),PackedColorArray([top,top,horizon,horizon]))
	if night>0:
		for i in 36:
			var at:=Vector2(fposmod(i*0.618,1.0)*width,fposmod(i*0.373,0.61)*height)
			draw_circle(at,0.65+(i%4)*0.22,Color(0.98,0.91,0.69,night*0.83))
	var moon:=MountainJourney.moon_up(absolute)
	var progress:=fposmod(hour-6,12.0)/12.0
	var sun:=Vector2(25+progress*(width-50),height*(0.62-0.40*sin(PI*progress)))
	var gold:=Color("daecff") if moon else Color("fff1bb")
	for r in range(5,0,-1): draw_circle(sun,13+r*4,Color(gold,0.055))
	draw_circle(sun,13,gold,true,-1.0,true)
	if moon: draw_circle(sun+Vector2(5,-3),11,top.lerp(horizon,sun.y/height),true,-1.0,true)
	for i in 5:
		var at:=Vector2(width*(0.21+0.16*i),height*(0.32+(i%3)*0.115))
		draw_line(at-Vector2(32,0),at+Vector2(24,0),Color(1,0.98,0.83,0.21),1.5)
	for i in 3:
		var ridge:=PackedVector2Array([Vector2(0,height)])
		for j in 121:
			var t:=j/120.0
			var edge:=0.57+0.143*i+0.092*sin(t*9+i*2.8)+0.060*cos(t*27-i)+0.024*sin(t*64+i)+0.013*sin(j*3.6)
			ridge.append(Vector2(width*t,height*minf(0.995,edge)))
		ridge.append(Vector2(width,height))
		var paint:Color=[Color("4b7277"),Color("2b5158"),Color("15383b")][i]
		draw_colored_polygon(ridge,paint.lerp(Color("091a2b"),night*0.66))
	var line:=height+6
	var track:=width-12.0
	var colors:=[Color("e5bc79"),Color("fcde9a"),Color("d88b6b"),Color("7493b9")]
	for i in 4:
		var begin:float=(MountainJourney.PERIOD_STARTS[i]-6.0)/24.0
		var end:float=(MountainJourney.PERIOD_STARTS[i+1]-6.0)/24.0 if i<3 else 1.0
		var center:=6.0+track*(begin+end)*0.5
		draw_line(Vector2(6+track*begin,line),Vector2(5+track*end,line),colors[i],3)
		var active:bool=MountainJourney.period(absolute)==MountainJourney.PERIODS[i]
		var tint:Color=UIStyle.GOLD if active else UIStyle.DIM
		draw_string(get_theme_default_font(),Vector2(center-31,line+20),MountainJourney.PERIODS[i],HORIZONTAL_ALIGNMENT_CENTER,62,14,tint)
		draw_string(get_theme_default_font(),Vector2(center-31,line+37),"%02d:00"%MountainJourney.PERIOD_STARTS[i],HORIZONTAL_ALIGNMENT_CENTER,62,12,tint)
	var dot:=Vector2(6+track*fposmod(hour-6,24)/24.0,line)
	draw_circle(dot,6,Color("0b252c"),true,-1,true)
	draw_circle(dot,4,Color("fff2c8"),true,-1,true)
