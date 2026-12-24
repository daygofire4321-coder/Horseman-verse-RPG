extends SceneTree
const A=preload("res://scripts/core/love_abilities.gd")
const Store=preload("res://scripts/core/save_store.gd")
const Party=preload("res://scripts/core/party_engine.gd")
const Content=preload("res://scripts/core/content_store.gd")
const Fight=preload("res://scripts/core/party_battle_engine.gd")
const Field=preload("res://scripts/core/field_adventure.gd")
const Level=preload("res://scripts/core/character_leveling.gd")
const Game=preload("res://scenes/prototype_story_v29.tscn")
var failures:=0
func _initialize()->void:call_deferred("_run")
func check(ok:bool, label:String)->void:
	if not ok:failures+=1;push_error(label)
func frames()->void:
	for i in 4:await process_frame
func button(game:Node,id:String)->Button:
	return game.find_child(id,true,false) as Button
func tap(game:Node,id:String,view:SubViewport)->void:
	var b:=button(game,id)
	check(b!=null and b.is_visible_in_tree() and not b.disabled,"Available: "+id)
	if b==null or not b.is_visible_in_tree() or b.disabled:return
	check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(1).encloses(b.get_global_rect()),"Fits: "+id)
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=b.get_global_rect().get_center()
		event.global_position=event.position
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		view.push_input(event,true)
	await frames()

func _run()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1" or OS.get_environment("XDG_DATA_HOME").is_empty():quit(1);return
	var count:=0
	for path in DirAccess.get_files_at("res://data/characters"):
		if not path.ends_with(".json"):continue
		var unit:=Content.load_character(path.get_basename())
		check(not unit.is_empty(),"Character file loads")
		var slots:=A.slots(unit,true)
		check(slots.size()==3 and not slots[0].is_empty(),"Enemy has three slots and a passive: "+path)
		count+=1
	for id in ["asmodeus","haniel","alric","joren","azazel","azrael","uriel","michael","infernal_devotee_ally","household_wyvern","tavia_guest","asmodeus_full_power","haniel_full_power"]:
		var profile:=A.player_profile(id)
		check(profile.size()>=1 and profile.size()<=3,"Playable profile: "+id)
		if id in ["azrael","uriel","michael","asmodeus_full_power","haniel_full_power"]:check(profile.size()==3,"Full power has all three: "+id)
	var michael:={"id":"michael","name":"Michael","hp":100,"max_hp":100}
	for enemy in [false,true]:
		michael.erase("passive_spent")
		var notes:Array=[]
		check(A.attack(michael,20,1,"attack",enemy,notes)==20+(3 if enemy else 2),"Michael opening authority")
		check(A.attack(michael,20,2,"attack",enemy,notes)==20+(2 if enemy else 1),"Michael ramp round 2")
		check(A.attack(michael,20,100,"attack",enemy,notes)==20+(8 if enemy else 6),"Michael ramp capped")
	var asmo:={"id":"asmodeus","hp":100,"max_hp":100,"inherited_power":"obsidian_aegis"}
	check(A.defend(asmo,10,1,false,false,[])==7 and A.defend(asmo,10,1,false,false,[])==10,"First guard consumed once")
	var haniel:={"id":"haniel","hp":20,"max_hp":100,"inherited_power":"last_light"}
	check(A.recover(haniel,false,[])==28,"Last Light heals only after surviving")
	haniel.hp=20
	check(A.recover(haniel,false,[])==20,"Last Light consumed")
	haniel.hp=0
	check(A.recover(haniel,false,[])==0,"Never revives defeated character")
	var save:=Store.new_save()
	save.campaigns["love_beyond"]={"progression":{"asmodeus":{"level":1,"xp":29,"hp":100,"max_hp":100},"haniel":{"level":1,"xp":29,"hp":100,"max_hp":100}}}
	check(not A.choose(save,"asmodeus","obsidian_aegis"),"No choice before level 2")
	check(Store.write_save(save),"Write isolated fixture")
	var view:=SubViewport.new();view.size=Vector2i(650,320);root.add_child(view)
	var game=Game.instantiate();view.add_child(game)
	await frames()
	game.selected_campaign="love_beyond"
	game._show_love_campaign()
	var next:Dictionary=game.save_data.duplicate(true)
	for who in A.LEADS:next.campaigns.love_beyond.progression[who]=Level.grant_xp(next.campaigns.love_beyond.progression[who],1).progress
	check(game._write_campaign_save(next),"Normal level-up save")
	game.save_data=next;game._show_love_campaign()
	await frames()
	check(game._love_abilities.visible and game._love_abilities.lead=="asmodeus","First lead automatically gets a choice")
	await tap(game,"LoveInheritedOption_obsidian_aegis",view)
	await tap(game,"LoveConfirmInheritance",view)
	check(A.inherited(Store.load_save(),"asmodeus")=="obsidian_aegis","Choice saved on disk")
	check(game._love_abilities.visible and game._love_abilities.lead=="haniel","Other lead independently prompted")
	await tap(game,"LoveDeferInheritance",view)
	check(A.eligible(Store.load_save(),"haniel"),"Later preserves offer")
	check(not game._love_abilities.visible,"Later closes overlay")
	view.size=Vector2i(360,640)
	await frames()
	game._open_pending_power()
	await frames()
	await tap(game,"LoveInheritedOption_last_light",view)
	await tap(game,"LoveConfirmInheritance",view)
	var committed:=Store.load_save()
	check(A.inherited(committed,"haniel")=="last_light","Deferred choice saved")
	check(not A.choose(committed,"asmodeus","hellfire_heart"),"Cannot reroll")
	var party:=Party.new();party.begin(committed,Content.read_dictionary("res://data/party/love_beyond.json"))
	var sheet:Dictionary=party.sheet("asmodeus",committed)
	check(sheet.inherited_power=="obsidian_aegis" and sheet.ability_slots.size()==3,"Party sheet uses saved power")
	var fight:=Fight.new();fight.setup(["asmodeus"],[],{"asmodeus":sheet},["wild_boar"])
	var hit:=A.defend(fight.allies[0],10,1,false,false,[])
	var restored:=Fight.new();Field.restore(restored,Field.capture(fight))
	check(hit==7 and A.defend(restored.allies[0],10,1,false,false,[])==10,"Outing snapshot does not refresh one-shot protection")
	game.party_battle=fight;game.party_battle_active=true;game._love_combat_abilities()
	await frames()
	check(game._love_abilities.visible and button(game,"LoveAbilityClose")!=null,"Battle inspection available")
	for i in 3:
		var card:=game.find_child("LoveAbilitySlot_"+str(i),true,false) as Control
		check(card!=null and Rect2(Vector2.ZERO,Vector2(view.size)).grow(1).encloses(card.get_global_rect()),"Slot fits "+str(i))
	await tap(game,"LoveAbilityClose",view)
	game.party_battle_active=false;game._replay_part=4
	check(not game._ability_safe(),"Replay cannot select power")
	check(Store.load_save()==committed,"Read-only inspector and replay leave save unchanged")
	print("LOVE ABILITIES: ",count," enemies, 13 player/guest profiles; ",failures," failures")
	view.queue_free()
	await process_frame
	quit(1 if failures else 0)
