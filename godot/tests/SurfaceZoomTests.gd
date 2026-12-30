extends RefCounted

## 只在已经站稳的同一地点用滚轮缩放。另报每次输入后的最长帧，与跳图及稳定帧率分开。
var game:Node
var suite:=CanonTests.new()

func run(main:Node) -> void:
	game=main
	suite.game=game
	game.performance_testing=true
	game.start_game()
	print("ZOOM_CONFIG device=",RenderingServer.get_video_adapter_name()," window=",game.get_window().size," vsync=",DisplayServer.window_get_vsync_mode())
	for id:String in ["guyue","s_trade","ge_camp","c_dijun","w_shalang","e_sail"]:
		var spot:=Vector2(512,1040) if id=="guyue" else TerrainLayers.center(FiveRegions.destination(id)+Vector2i.DOWN)
		game.set_camera_zoom(1.0)
		game.change_layer(0,spot,false)
		await game.get_tree().create_timer(3.0).timeout
		var here:Vector2=game.player.position
		for cycle in 2:
			var peaks:=[]
			var chunks:=[]
			for n in 8:
				var previous:=Time.get_ticks_usec()
				var peak:=0
				var away:=n<4
				var target:=clampf(game.zoom_level+(-0.1 if away else 0.1),0.65,1.75)
				_wheel(away)
				for frame in 9:
					await game.get_tree().process_frame
					var now:=Time.get_ticks_usec()
					peak=maxi(peak,now-previous)
					previous=now
				peaks.append(snappedf(peak/1000.0,0.01))
				chunks.append(game.world.terrain_chunks.size())
				var key:="%s/%d/%d"%[id,cycle,n]
				suite.expect(is_equal_approx(game.zoom_level,target) and game.camera.zoom.is_equal_approx(Vector2.ONE*target),"wheel zoom "+key)
				suite.expect(game.player.position.distance_to(here)<1.0 and not game.low_quality,"no jump or quality drop "+key)
				var view:Rect2=Rect2(game.world.camera_pos,game.world.view_size)
				suite.expect(view.has_point(here) and view.size.is_equal_approx(game.get_viewport_rect().size/target),"viewport matches "+key)
				var ok:=true
				for area in game.world._terrain_visible:
					if not game.world.terrain_chunks.has(area): ok=false
				suite.expect(ok and not game.world._terrain_visible.is_empty(),"all visible chunks present "+key)
			print("ZOOM_SAMPLE ",JSON.stringify({"scene":id,"cycle":cycle+1,"max_ms":peaks.max(),"events_ms":peaks,"chunks":chunks}))
			game.set_camera_zoom(1.0)
			await game.get_tree().create_timer(0.5).timeout
	print("ZOOMTEST checked=%d failures=%s"%[suite.checked,str(suite.failures)])
	game.get_tree().quit(0 if suite.failures.is_empty() else 1)

func _wheel(away:bool) -> void:
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_WHEEL_DOWN if away else MOUSE_BUTTON_WHEEL_UP
		event.position=game.get_viewport_rect().size*0.5
		event.pressed=pressed
		game.get_viewport().push_input(event,true)
