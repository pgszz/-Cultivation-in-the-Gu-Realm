extends SceneTree

# Game art pipeline for the RGBA source sheets. Enforce a two-texel
# gutter even after scaling. This is an offline build step, never run on spawn.
func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()<4 or args.size()>10:
		printerr("Expected canopies, crags, courtyard, optional understory, landmarks, grove, fort, crossing and spirits, then output folder")
		quit(1)
		return
	for sheet in args.size()-1:
		var src:=Image.load_from_file(args[sheet])
		if src==null or src.get_size()!=Vector2i(1536,1024) or src.get_format()!=Image.FORMAT_RGBA8:
			quit(1)
			return
		var pixels:=src.get_data()
		for i in range(3,pixels.size(),4):
			var a:=float(pixels[i])
			if sheet==0 or sheet==5:
				# Leaf highlights have a hue even when very bright. Suppress
				# faint neutral matte in the negative space between twigs.
				var pale:=mini(pixels[i-3],mini(pixels[i-2],pixels[i-1]))
				a=smoothstep(196.0,242.0,a)*(1.0-smoothstep(160.0,220.0,pale)*(1.0-smoothstep(236.0,249.0,a)))
			elif sheet==8:
				# Retain the semi-transparent edges of water, gold filaments and sparks.
				a=smoothstep(12.,244.,a)
			else:
				a=smoothstep(78.0,221.0,a)
			pixels[i]=roundi(a*255.0)
		src.set_data(1536,1024,false,Image.FORMAT_RGBA8,pixels)
		var atlas:=Image.create(960,640,false,Image.FORMAT_RGBA8)
		for frame in 6:
			var cell:=Vector2i(frame%3,frame/3)
			var bounds:=Rect2i(cell*512,Vector2i(512,512))
			if sheet==4 and frame==0: bounds=Rect2i(24,0,510,510)
			if sheet==4 and frame==1: bounds=Rect2i(533,0,477,477)
			if sheet==4 and frame==2: bounds=Rect2i(1011,0,512,512)
			# The boat extends past the nominal last cell. Preserve its proportions.
			if sheet==7:
				bounds=[Rect2i(0,0,512,512),Rect2i(490,0,512,512),Rect2i(1004,0,512,512),
					Rect2i(0,512,410,512),Rect2i(427,512,512,512),Rect2i(941,570,595,400)][frame]
			if sheet==8:
				bounds=[Rect2i(0,0,512,512),Rect2i(495,0,510,512),Rect2i(1007,0,529,512),
					Rect2i(0,512,506,512),Rect2i(498,512,504,512),Rect2i(1004,512,532,512)][frame]
			var tex:=src.get_region(bounds)
			tex.fix_alpha_edges()
			var fit:=Vector2i((Vector2(bounds.size)*(312.0/maxi(bounds.size.x,bounds.size.y))).round())
			tex.resize(fit.x,fit.y,Image.INTERPOLATE_LANCZOS)
			atlas.blit_rect(tex,Rect2i(Vector2i.ZERO,fit),cell*320+(Vector2i(320,320)-fit)/2)
		atlas.fix_alpha_edges()
		var filename:String=["canopies","crags","courtyard","understory","landmarks","grove","fort","crossing","spirits"][sheet]+".png"
		if atlas.save_png(args[-1].path_join(filename))!=OK:
			quit(1)
			return
		print("Baked ",filename)
	quit()
