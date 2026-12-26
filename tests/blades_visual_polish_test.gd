extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/blades/blades_save.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const Stage:=preload("res://scripts/blades/practice_stage.gd")
const StoryBattle:=preload("res://scripts/blades/story_battle.gd")
const StoryStage:=preload("res://scripts/blades/story_battle_stage.gd")
const Hydra:=preload("res://scripts/blades/hydra_stage.gd")
const Motion:=preload("res://scripts/blades/story_motion.gd")
var failures:=0
var view:SubViewport
var game:Control
var opener:Control
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:failures+=1;push_error(msg)
func settle(n:=4):
	for i in n:await process_frame
func fit():
	for b in opener.find_children("*","Button",true,false):
		if b.is_visible_in_tree():check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(b.get_global_rect()),"Visible control fits "+str(view.size)+" "+str(b.name))
func button(id:String)->Button:return game.find_child(id,true,false) as Button
func click(id:String):
	var b:=button(id);check(b!=null and not b.disabled,"Button "+id)
	if b!=null and not b.disabled:b.pressed.emit();await settle()
func check_atlas(who:String):
	var key:=who+"_player" if who==T.MORDRED else who
	var path:="res://assets/blades/practice/"+key+"_motion_atlas.png"
	var tex:Texture2D=load(path)
	check(tex!=null and tex.get_size()==Vector2(1024,256),"Four distinct 256px poses for "+who)
	if tex==null:return
	var img:=tex.get_image()
	if img.is_compressed():img.decompress()
	var unique:Dictionary={}
	for i in 4:
		var frame:=img.get_region(Rect2i(i*256,0,256,256))
		var region:=frame.get_used_rect()
		check(region.size.x>40 and region.size.y>40 and region.end.y<=256,"Transparent full pose "+who+" "+str(i))
		unique[hash(frame.get_data())]=true
	check(unique.size()==4,"No duplicated motion cells "+who)
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	check(Stage.motion_frame_at("strike",.15,false)==0 and Stage.motion_frame_at("strike",.42,false)==1 and Stage.motion_frame_at("strike",.65,false)==2 and Stage.motion_frame_at("strike",.85,false)==3,"Four attack beats")
	check(Stage.motion_frame_at("strike",.5,true)==-1 and Stage.motion_frame_at("guard",.5,false)==-1,"Dedicated guard/reduced motion")
	check(Stage.expanded_melee_frame(T.DRAGON,"strike",.39,false,true,6)==5 and Stage.expanded_melee_frame(T.DRAGON,"strike",.39,false,false,6)==1,"Additional powered lunge pose")
	check(Stage.expanded_melee_frame(T.DRAGON,"strike",.39,false,true,4)==1,"Four-frame fallback safe")
	for who in T.NATIVE_FORMS:check_atlas(who)
	# The giant Hydra fills the right-side formation but never clips its heads.
	for arena in [Vector2(800,350),Vector2(340,195),Vector2(220,105)]:
		var rect:=Hydra.hydra_layout(arena,Vector2(768,393))
		var hero_width:=minf(arena.y*.48,arena.x*.17)*1.34
		check(rect.size.x>=hero_width*2.5 and rect.size.y>=hero_width*1.25,"Hydra dwarfs heroes "+str(arena))
		check(Rect2(Vector2.ZERO,arena).encloses(rect),"Hydra remains on screen")
		for extent in [Vector2(641,503),Vector2(727,411),Vector2(696,359)]:
			check(Rect2(Vector2.ZERO,arena).encloses(Hydra.hydra_layout(arena,extent)),"Every Hydra motion frame fits")
	var data:=Save.initial();data.checkpoint="chapter26_complete";data.flags={"chapter26_complete":true,"grocery_store_resolved":true}
	check(Save.write(data),"Cleared fixture")
	var before:=FileAccess.get_file_as_string(Save.PATH)
	view=SubViewport.new();view.size=Vector2i(1280,720);root.add_child(view)
	game=Game.instantiate();view.add_child(game);game.call("_open_campaign","blades");await settle(8)
	opener=game.find_child("BladesOpening",true,false)
	var picked:Dictionary={}
	var generated:=0
	var checked_art:Dictionary={}
	for index in opener.story_pages.size():
		var page:Dictionary=opener.story_pages[index]
		# Validate every explicitly authored art reference, not just the
		# handful selected for the original visual regression. A miss
		# silently falls back to a blank stage or missing dialogue bust.
		for field in ["art","art_fallback","portrait"]:
			var key:=str(page.get(field,""))
			var directory:="portraits" if field=="portrait" else "story"
			var token:=directory+"/"+key
			if not key.is_empty() and not checked_art.has(token):
				check(opener._art_texture(directory,key)!=null,"Missing referenced art "+token+" in "+str(page.id))
				checked_art[token]=true
		if page.get("art_has_lead",false):
			check(not str(page.get("art_fallback","")).is_empty(),"Foreground scene has dedicated location plate "+str(page.id))
		if str(page.get("art","")).begins_with("polish_ch"):
			generated+=1;picked[page.section]=index
			check(opener._art_texture("story",str(page.art))!=null,"Generated illustration "+str(page.art))
			if page.get("art_has_lead",false):check(opener._art_texture("story",str(page.get("art_fallback","")))!=null,"Clean fallback "+str(page.art))
	check(picked.size()==26,"New visuals across all 26 chapters, got "+str(picked.size()))
	for page in opener.story_pages:
		var encounter:Dictionary=page.get("battle",{})
		if str(encounter.get("enemy_sprite","")) not in ["ch06_shadow_swordsman","ch08_black_knight","ch14_hydra"]:continue
		var b:=StoryBattle.new();check(b.configure(encounter,"normal"),"Authored boss config")
		if b.is_hydra():
			var stage:=Hydra.new();stage.setup_hydra(b,"")
			check(stage.hydra_motion.size()==3 and stage.hydra_regions.size()==3,"Hydra uses real new action textures")
			stage.free()
		else:
			var stage:=StoryStage.new();stage.setup_story(b,Color.WHITE,"")
			check(stage.enemy_windup_texture!=null and stage.enemy_action_texture!=null and stage.enemy_recover_texture!=null,"Boss has windup, strike, recover "+str(encounter.enemy))
			stage.free()
	for section in picked:
		opener.replaying=true;opener.page_index=picked[section];opener.story_text_page=0;opener._go("story");await settle()
		for shape in [Vector2i(1280,720),Vector2i(360,640),Vector2i(650,320)]:
			view.size=shape;await settle();fit()
			var body:=opener.find_child("BladesStoryText",true,false) as Label
			check(body!=null and body.get_visible_line_count()>0,"Readable story "+str(section))
			check(opener.find_children("*","ScrollContainer",true,false).is_empty(),"No scrolling")
	# Ambient motion never receives input, and reduced motion doesn't draw it.
	check(float(Motion.ambient_style({"location":"Ruined city","art":"fire","art_has_lead":true}).intensity)>0,"Battle/ruins atmosphere")
	check(float(Motion.ambient_style({"location":"School","art":"school"}).intensity)==0,"Everyday scenes don't receive magic particles")
	ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",true)
	opener.page_index=picked["chapter_25"];opener._go("story");await settle()
	check(opener.find_child("BladesStoryAtmosphere",true,false)==null,"Reduced motion disables atmosphere")
	opener.replaying=false;opener._go("menu");await settle();await click("BladesPractice");await click("BladesFinalePreview")
	for who in T.NATIVE_FORMS:
		await click("BladesFinale_"+who)
		var stage=opener.find_child("BladesPracticeStage",true,false)
		check(stage.motion_atlas!=null,"Stage selects actual new atlas "+who)
		await click("BladesStrike")
		stage=opener.find_child("BladesPracticeStage",true,false)
		check(stage.display_damage>0 and stage.display_counter>=0,"Floating hit data tracks real action")
		await click("BladesPracticeBack")
	check(FileAccess.get_file_as_string(Save.PATH)==before,"Visual previews never alter save")
	view.free();await settle()
	print("BLADES POLISH: ",checked_art.size()," unique story/portrait assets, ",generated," new illustration beats across ",picked.size()," chapters; 16 new poses, 3 device layouts, reduced motion. Failures: ",failures)
	quit(int(failures>0))
