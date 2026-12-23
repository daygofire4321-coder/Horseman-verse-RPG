extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")
const Bounty := preload("res://scripts/core/guard_bounties.gd")
const Content := preload("res://scripts/core/content_store.gd")
const Party := preload("res://scripts/core/party_engine.gd")
const Battle := preload("res://scripts/core/party_battle_engine.gd")
const Inventory := preload("res://scripts/core/inventory_engine.gd")
const Economy := preload("res://scripts/core/economy_engine.gd")
const Training := preload("res://scripts/core/training_engine.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)

func _frames() -> void:
	for i in range(4):
		await process_frame

func _node(game: Node, id: String) -> Control:
	return game.get("frontend_body").find_child(id, true, false) as Control

func _tap(view: SubViewport, game: Node, id: String) -> void:
	var button := _node(game,id) as Button
	_check(button != null and button.is_visible_in_tree() and not button.disabled, "Clickable " + id)
	if button == null or button.disabled or not button.is_visible_in_tree():
		return
	var point := button.get_global_rect().get_center()
	_check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2.0).encloses(button.get_global_rect()), "%s fits %s (%s)" % [id,view.size,button.get_global_rect()])
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		event.position = point
		event.global_position = point
		view.push_input(event, true)
	await _frames()

func _fixture(level: int) -> Dictionary:
	var save := Save.new_save()
	var prog := {}
	for id in ["asmodeus","haniel","alric","joren"]:
		prog[id] = {"level":level,"xp":0,"hp":100+8*(level-1),"max_hp":100+8*(level-1)}
	save["campaigns"] = {"love_beyond": {"opening_parts_completed": 9,
		"economy": {"gold": 20}, "secret_subchapters": {"militia_gate":{"cleared":true,"rewarded":true}},
		"progression":prog, "party":{"active":["asmodeus","haniel","alric"]},
		"inventory":{"starter_granted":true,"backpack":{},"slots":{}}}}
	return save

func _move_for(fight: RefCounted) -> Dictionary:
	var actor: Dictionary = fight.current_actor()
	var foe: Dictionary = fight.enemies[0]
	var actor_index: int = fight.allies.find(actor)
	var marked: bool = foe.get("boss_phase") == "marked" and int(foe.get("boss_target_slot",-1)) == actor_index
	var best: Dictionary = {}
	for move: Dictionary in fight.current_moves():
		if fight.move_cooldown_left(move.id) > 0:
			continue
		if marked and move.kind == "guard":
			return {"id":move.id,"target":-1}
		if move.kind == "heal":
			var valid: Array = fight.targets(move.id)
			for j in valid:
				if int(fight.allies[j].hp) <= int(fight.allies[j].max_hp) - int(move.power) - 3:
					return {"id":move.id,"target":j}
		if move.kind == "damage" and int(move.power) > int(best.get("power",0)):
			best = {"id":move.id,"power":move.power,"target":0}
	return best

func _do_fight(game: Node) -> bool:
	for step in range(100):
		if not game.get("_bounty_battling"):
			return Bounty.read(game.get("save_data")).get("stage") in ["completed","judgment"]
		var fight: RefCounted = game.get("party_battle")
		var action := _move_for(fight)
		if action.is_empty():
			return false
		if not game.call("_do_adventure_turn","move",action.id,action.target):
			return false
	return false

func _test_shape(size: Vector2i, outcome: String) -> void:
	var view := SubViewport.new()
	view.size = size
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	game.set("party_disable_disk_writes", true)
	game.set("save_data", _fixture(6))
	game.set("selected_campaign", "love_beyond")
	game.set("selected_profile", Content.read_dictionary("res://data/difficulties.json").profiles[1])
	game.call("_show_love_adventure")
	await _frames()
	(_node(game,"LoveMarket") as Button).pressed.emit()
	await _frames()
	await _tap(view,game,"TownGuardStation")
	await _tap(view,game,"BountyQuietDeaths")
	await _tap(view,game,"BountyAccept")
	_check(Bounty.read(game.get("save_data")).stage=="investigate","Accept saves mystery stage")
	_check((_node(game,"BountyDeduce") as Button).disabled, "Cannot deduce before all clues")
	for id in ["neighbor","herbalist","merchant"]:
		await _tap(view,game,"BountyClue_"+id)
		_check(not str(_node(game,"BountyDialogue").get("text")).is_empty(),"Witness has dialogue")
		await _tap(view,game,"BountyClueNext")
		var words: String = _node(game,"BountyDialogue").get("text")
		_check(words.begins_with("Haniel (signing)") or words.begins_with("Alric"), "Only the actual companion speaks")
		await _tap(view,game,"BountyRecordClue")
	_check(Bounty.read(game.get("save_data")).clues.size()==3,"Clues saved once")
	await _tap(view,game,"BountyDeduce")
	await _tap(view,game,"BountyWrongIllness")
	_check(Bounty.read(game.get("save_data")).stage=="investigate","Wrong inference does not skip mystery")
	await _tap(view,game,"BountyCorrect")
	for i in range(6):
		if _node(game,"BountyDialogueNext")==null:
			break
		await _tap(view,game,"BountyDialogueNext")
	await _tap(view,game,"BountyResponse_strength")
	await _tap(view,game,"BountyLoyalty_protect" if outcome in ["recruit","decline"] else "BountyLoyalty_obedience")
	for i in range(5):
		if _node(game,"BountyEndingNext")==null:
			break
		await _tap(view,game,"BountyEndingNext")
	_check(Bounty.read(game.get("save_data")).stage=="ready","Confrontation leads to battle")
	_check(int(game.get("save_data").campaigns.love_beyond.economy.gold)==20,"No premature reward")
	await _tap(view,game,"BountyStartBattle")
	_check(game.get("_bounty_battling") and game.get("party_battle").enemies[0].id=="infernal_devotee","Actual boss battle begins")
	_check(game.get("party_battle").boss_rule_hint().contains("Soul Feast"),"Drain is telegraphed")
	var sprite := _node(game,"BattlerSprite_infernal_devotee") as TextureRect
	_check(sprite != null and sprite.texture != null and sprite.flip_h, "Actual demon sprite faces the allies")
	_check((game.get("scene_image").texture as Texture2D).resource_path.ends_with("cliffside_storage.webp"),"Battle uses the new hideout environment")
	if outcome != "retreat":
		_check(_do_fight(game),"Recommended team wins the actual battle")
		await _frames()
		var eligible := outcome in ["recruit","decline"]
		var before: Dictionary = game.get("save_data")
		_check(Bounty.read(before).get("stage")==("judgment" if eligible else "completed"),"Correct dialogue gates the post-victory choice")
		_check(int(before.campaigns.love_beyond.economy.gold)==70,"Only the promised 50 G paid")
		if eligible:
			_check(not before.campaigns.love_beyond.get("arc1_story_flags",{}).get("bounty_devotee_recruited",false),"Dialogue and victory alone don't recruit")
			await _tap(view,game,"BountyJudgmentNext")
			await _tap(view,game,"BountyJudgmentNext")
			await _tap(view,game,"BountySpare" if outcome=="recruit" else "BountyFinish")
		var save: Dictionary=game.get("save_data")
		_check(Bounty.read(save).get("stage")=="completed","Resolution saved")
		var inv:=Inventory.new()
		inv.begin(save,Content.read_dictionary("res://data/items/love_beyond.json"))
		if outcome=="recruit":
			_check(inv.backpack_count("demonic_cleaver")==0 and inv.slots_for("infernal_devotee_ally")[0]=="demonic_cleaver","Recruit has the one and only cleaver equipped")
			_test_recruit_roster(save)
		else:
			_check(inv.backpack_count("demonic_cleaver")==1,"Exactly one unique cleaver awarded on lethal outcome")
			_check(not save.campaigns.love_beyond.get("arc1_story_flags",{}).get("bounty_devotee_recruited",false),"No recruitment flag on lethal path")
		var economy:=Economy.new()
		economy.begin(save,Content.read_dictionary("res://data/shops/cliffside_market.json"),Content.read_dictionary("res://data/items/love_beyond.json"))
		_check(economy.resale_value("demonic_cleaver")==0,"Unique reward cannot be sold")
		game.call("_bounty_start_battle")
		game.call("_bounty_resolve",true)
		_check(not game.get("_bounty_battling") and game.get("save_data")==save,"Completed quest cannot be farmed or changed")
	else:
		game.call("_bounty_retreat")
		_check(Bounty.read(game.get("save_data")).stage=="ready","Retreat retains quest checkpoint")
		_check(int(game.get("save_data").campaigns.love_beyond.economy.gold)==20,"Retreat grants no gold")
	view.free()

func _test_recruit_roster(save: Dictionary) -> void:
	var candidate := save.duplicate(true)
	var roster := Party.new()
	roster.begin(candidate, Content.read_dictionary("res://data/party/love_beyond.json"))
	_check(roster.unlocked.has("infernal_devotee_ally"),"Recruit unlocked for Team Edit")
	_check(roster.assign(2,"infernal_devotee_ally"),"Recruit can be assigned to a real team")
	roster.write_to(candidate)
	var sheet := roster.sheet("infernal_devotee_ally",candidate)
	_check(int(sheet.max_hp)==136 and int(sheet.equipment_bonuses.attack)==11 and int(sheet.level)==5,"Recruit stats and equipped weapon bonus are balanced")
	var training := Training.new()
	training.begin(Content.read_dictionary("res://data/training/love_beyond.json"),candidate)
	_check(training.can_train("infernal_devotee_ally",9),"Recruit has a real training path")
	for i in range(3):
		_check(training.session("infernal_devotee_ally",9).ok,"Training session works")
	training.write_to(candidate)
	_check(roster.sheet("infernal_devotee_ally",candidate).battle_moves.any(func(move):return move.id=="devotee_sunder"), "Training unlocks first new move")
	sheet["hp"]=40
	var fight := Battle.new()
	fight.setup(["infernal_devotee_ally"],[],{"infernal_devotee_ally":sheet},["infernal_devotee"],{"trained_tactics":true,"enemy_damage_multiplier":0.0})
	var old_hp: int = fight.allies[0].hp
	var result := fight.use_move("devotee_siphon",0)
	_check(result.ok and int(fight.allies[0].hp)>old_hp and fight.last_log.contains("restores"),"Playable Soul Siphon actually restores health")
	_check(fight.move_cooldown_left("devotee_siphon")>0,"Siphon has a cooldown")


func _test_balance() -> void:
	var difficulties: Array=Content.read_dictionary("res://data/difficulties.json").profiles
	for difficulty: Dictionary in difficulties:
		var level:=Bounty.recommended(difficulty)
		var save:=_fixture(level)
		var roster:=Party.new()
		roster.begin(save,Content.read_dictionary("res://data/party/love_beyond.json"))
		var sheets:={}
		for id in roster.active:
			sheets[id]=roster.sheet(id,save)
		var fight:=Battle.new()
		fight.setup(roster.active,[],sheets,["infernal_devotee"],Bounty.profile(difficulty))
		for step in range(100):
			if fight.finished:
				break
			var action:=_move_for(fight)
			if action.is_empty() or not fight.use_move(action.id,action.target).get("ok",false):
				break
		print("Bounty balance: ",difficulty.id," Lv",level," victory=",fight.victory," round=",fight.round_number)
		_check(fight.finished and fight.victory,"Recommended three-person party can win "+str(difficulty.id))

func _test_guard_mechanic() -> void:
	var save := _fixture(6)
	var roster := Party.new()
	roster.begin(save, Content.read_dictionary("res://data/party/love_beyond.json"))
	var sheets := {}
	for id in roster.active:
		sheets[id] = roster.sheet(id, save)
	for guarded in [false,true]:
		var fight := Battle.new()
		fight.setup(roster.active, [], sheets, ["infernal_devotee"], Bounty.profile(Content.read_dictionary("res://data/difficulties.json").profiles[1]))
		fight.enemies[0].hp -= 50
		var marked_slot: int = fight.enemies[0].boss_target_slot
		for step in range(3):
			var actor: Dictionary = fight.current_actor()
			var chosen: Dictionary = {}
			for move: Dictionary in fight.current_moves():
				if guarded and fight.allies.find(actor) == marked_slot and move.kind == "guard":
					chosen = {"id":move.id,"target":-1}
					break
				if move.kind == "damage" and chosen.is_empty():
					chosen = {"id":move.id,"target":0}
			if not chosen.is_empty():
				fight.use_move(chosen.id,chosen.target)
		_check(fight.round_number == 2 and fight.last_log.contains("breaks the feast" if guarded else "restores"), "Soul Feast guard and drain resolve differently")

func _test_persistence() -> void:
	var fixture := _fixture(6)
	Bounty.put(fixture, {"stage":"ready","clues":["neighbor","herbalist","merchant"],"response":"strength","loyalty":"protect"})
	_check(Save.write_save(fixture), "Write isolated bounty checkpoint")
	var view := SubViewport.new()
	view.size = Vector2i(1280,720)
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	game.set("selected_campaign","love_beyond")
	game.set("selected_profile",Content.read_dictionary("res://data/difficulties.json").profiles[1])
	game.set("market_origin","love_adventure")
	game.call("_bounty_start_battle")
	await _frames()
	var fight: RefCounted=game.get("party_battle")
	_check(game.get("_bounty_battling"), "Saved ready stage resumes battle")
	var old := Save.load_save()
	var old_hp: int = fight.enemies[0].hp
	var old_cursor: int = fight.cursor
	var next := _move_for(fight)
	# A deliberately obstructed backup tests transactional rollback.
	var backup_path := Save.BACKUP_PATH
	if FileAccess.file_exists(backup_path):
		DirAccess.remove_absolute(backup_path)
	_check(DirAccess.make_dir_absolute(backup_path)==OK,"Obstruct backup")
	_check(not game.call("_do_adventure_turn","move",next.id,next.target),"Failed save rejects combat turn")
	_check(fight.enemies[0].hp==old_hp and fight.cursor==old_cursor and Save.load_save()==old,"Combat and disk rolled back")
	_check(DirAccess.remove_absolute(backup_path)==OK,"Restore backup path")
	_check(game.call("_do_adventure_turn","move",next.id,next.target),"Retry same turn succeeds")
	_check(_do_fight(game),"Real on-disk battle victory")
	var disk := Save.load_save()
	_check(Bounty.read(disk).get("stage")=="judgment" and int(disk.campaigns.love_beyond.economy.gold)==70,"Victory and judgment persist together")
	_check(int(disk.campaigns.love_beyond.inventory.backpack.get("demonic_cleaver",0))==0,"Cleaver is pending the decision, no duplicate")
	view.free()
	await _frames()
	var reloaded := Game.instantiate()
	root.add_child(reloaded)
	reloaded.set("selected_campaign","love_beyond")
	_check(Bounty.read(reloaded.get("save_data")).get("stage")=="judgment","Reload sees saved judgment, not a fight retry")
	if FileAccess.file_exists(backup_path):
		DirAccess.remove_absolute(backup_path)
	_check(DirAccess.make_dir_absolute(backup_path)==OK,"Block recruitment save")
	reloaded.call("_bounty_resolve",true)
	_check(Save.load_save()==disk and Bounty.read(reloaded.get("save_data")).get("stage")=="judgment","Failed recruitment save rolls back both flag and item")
	_check(DirAccess.remove_absolute(backup_path)==OK,"Unblock recruitment")
	reloaded.call("_bounty_resolve",true)
	var final := Save.load_save()
	_check(Bounty.read(final).get("stage")=="completed" and Bounty.read(final).get("outcome")=="recruited","Recruitment survives reload")
	_check(int(final.campaigns.love_beyond.economy.gold)==70,"No second payout for choosing mercy")
	_check(reloaded.get("_unlock_known").has("character/infernal_devotee_ally"),"Recruitment queues the character unlock scroll")
	_test_recruit_roster(final)
	var editable: Dictionary = reloaded.call("_pause_team_data","infernal_devotee_ally")
	_check(editable.get("roster",[]).has("infernal_devotee_ally"),"Real Team Edit lists the recruit")
	_check(str(reloaded.call("_pause_team_assign",2,"infernal_devotee_ally")).is_empty(),"Assign recruit through Team Edit")
	reloaded.call("_enter_homestead","asmodeus")
	reloaded.call("_open_training_menu")
	await _frames()
	_check(_node(reloaded,"TrainSelect_infernal_devotee_ally")!=null,"Daily training menu shows the recruit")
	reloaded.call("_open_training_for","infernal_devotee_ally")
	await _frames()
	var train := _node(reloaded,"TrainConfirm") as Button
	_check(train!=null and not train.disabled,"New techniques use existing daily training")
	if train != null and not train.disabled:
		train.pressed.emit()
		await _frames()
		var training_record: Dictionary = reloaded.get("save_data").campaigns.love_beyond.training.get("infernal_devotee_ally",{})
		_check(int(training_record.get("points",0))==10,"Real training session earns points")
	reloaded.call("_show_love_adventure")
	reloaded.call("_party_battle_start","forest_clearing")
	await _frames()
	var sprite := _node(reloaded,"BattlerSprite_infernal_devotee_ally") as TextureRect
	_check(sprite!=null and sprite.texture!=null and not sprite.flip_h,"Actual recruit battle sprite faces enemies")
	reloaded.free()

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	_test_balance()
	_test_guard_mechanic()
	_check(not Bounty.mercy_eligible({"response":"command","loyalty":"protect"}) and not Bounty.mercy_eligible({"response":"strength","loyalty":"obedience"}),"Either wrong dialogue selection prevents secret mercy")
	for scenario in [[Vector2i(1280,720),"slain"],[Vector2i(360,740),"recruit"],[Vector2i(740,360),"decline"],[Vector2i(420,380),"retreat"]]:
		await _test_shape(scenario[0],scenario[1])
	await _test_persistence()
	if failures==0:
		print("GUARD BOUNTY PASS: both dialogue checks, battle, both resolutions, equipped recruit, training, life drain, rollback and retreat.")
	quit(0 if failures==0 else 1)
