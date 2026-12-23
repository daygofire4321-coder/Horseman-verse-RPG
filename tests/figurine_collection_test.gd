extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/core/save_store.gd")
const F:=preload("res://scripts/core/figurines.gd")
const Home:=preload("res://scripts/core/household_projects.gd")
const Art:=preload("res://scripts/core/figurine_art.gd")
func _initialize()->void:run.call_deferred()
func settle(n:int=5):
	for i in n:await process_frame
func fixture()->Dictionary:
	var d:=Save.new_save()
	d.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":100},"home_projects":{"stage":6,"timber_spent":0},"interludes":{"homestead_asmodeus":{"gardening_sessions":3,"hunts":10},"homestead_haniel":{"woodwork_sessions":24}},"carpentry":{"owned":{"bookshelf":"wax"},"placed":{"back":"bookshelf"}}}
	d.campaigns.love_beyond["field_outcomes"]={"cliffside_wyvern":"fight"}
	return F.build(d)
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	var d:=fixture()
	# Deterministic PNG fixture validates the save and art path without assuming a GPU.
	var im:=Image.create_empty(192,192,false,Image.FORMAT_RGBA8)
	im.fill(Color.TRANSPARENT);im.fill_rect(Rect2i(64,64,64,64),Color.BROWN)
	var png:=Marshalls.raw_to_base64(im.save_png_to_buffer())
	assert(F.complete_volume(d,"Invalid","wood",[19,0,-1,-1,-1],101,png).is_empty())
	assert(F.complete_volume(d,"Invalid","wood",[19,0,-1,-1,-1],100,"bad").is_empty())
	var low:=F.complete_volume(d,"Rough","stone",[0,0,0,-1,-1],15,png)
	var high:=F.complete_volume(low,"Masterwork","stone",[0,0,0,-1,-1],100,png)
	var pieces:Array=F.read(high).collection
	assert(pieces.size()==2 and F.price(pieces[1])>F.price(pieces[0]))
	assert(Home.status(d).gold-Home.status(high).gold==8)
	assert(Art.volume_texture(pieces[1].design).get_size()==Vector2(192,192))
	for i in range(4):
		high=F.complete_volume(high,"Extra "+str(i),"wood",[0,0,0,-1,-1],65,png)
	var ids:Array=F.read(high).collection
	for i in 6:high=F.display(high,F.SHELF_SLOTS[i],int(ids[i].id))
	assert(F.read(high).displayed.size()==6 and F.sell(high,int(ids[0].id)).is_empty())
	var removed:=F.display(high,"bookshelf",-1)
	var gold:int=Home.status(removed).gold
	var sold:=F.sell(removed,int(ids[0].id))
	assert(Home.status(sold).gold==gold+F.price(ids[0]) and F.find(sold,int(ids[0].id)).is_empty() and F.sell(sold,int(ids[0].id)).is_empty())
	assert(F.read(sold).displayed.size()==5)
	assert(Save.write_save(high))
	var new_data:=Save.load_save()
	assert(F.read(new_data).collection.size()==6 and F.read(new_data).displayed.size()==6)
	var game=Game.instantiate();root.add_child(game);game.selected_campaign="love_beyond"
	game._enter_homestead("haniel");await settle()
	game._figure_station();await settle()
	assert(game.find_child("FigureVolume",true,false)!=null)
	game._figure_volume_open();await settle(15)
	var lab=game._volume_lab
	assert(is_instance_valid(lab) and lab.in_game)
	lab._pick_tool(0)
	lab._stroke(lab.camera.unproject_position(Vector3(-.7,.5,1)))
	var cut:int=lab.removed
	game._figure_volume_checkpoint(lab.snapshot())
	assert(cut>0 and F.read(Save.load_save()).volume_draft.present==lab.snapshot().present)
	game._figure_volume_exit(lab.snapshot());await settle()
	game._figure_volume_open();await settle()
	assert(game._volume_lab.removed==cut)
	game._figure_volume_exit(game._volume_lab.snapshot());await settle()
	game._figure_gallery(0);await settle()
	game._figure_display_menu(int(ids[0].id));await settle()
	game._figure_shelf(int(ids[0].id));await settle()
	assert(game.find_child("FigureShelf_6",true,false)!=null)
	game._figure_view_cave();await settle()
	assert(game.find_child("CaveDecorCanvas",true,false)!=null)
	game._market_sell_menu();await settle()
	var pre_gold:int=Home.status(game.save_data).gold
	game._market_sell_with_figures("figurine:"+str(ids[0].id))
	assert(Home.status(game.save_data).gold==pre_gold)
	var candidate:=F.display(game.save_data,"bookshelf",-1)
	assert(Save.write_save(candidate));game.save_data=candidate
	game._market_sell_with_figures("figurine:"+str(ids[0].id))
	assert(Home.status(game.save_data).gold==pre_gold+F.price(ids[0]))
	assert(F.find(Save.load_save(),int(ids[0].id)).is_empty())
	print("PASS: score value, one-time material/sale, 6 shelf slots, protected displays, sprite persistence, volume checkpoint/reopen and General Store sale")
	quit(0)
