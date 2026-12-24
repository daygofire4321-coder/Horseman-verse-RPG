extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/blades/blades_save.gd")
const Love:=preload("res://scripts/core/save_store.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const A:=preload("res://scripts/blades/adventures.gd")
const B:=preload("res://scripts/blades/trio_battle.gd")
const M:=preload("res://scripts/blades/morgan_boss.gd")
const Stage:=preload("res://scripts/blades/trio_stage.gd")
const Solo:=preload("res://scripts/blades/story_battle.gd")
var failures:=0
var view:SubViewport
var game:Control
var opener:Control
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:failures+=1;push_error(msg)
func settle(n:=4):
	for i in n:await process_frame
func button(id:String)->Button:return game.find_child(id,true,false) as Button
func click(id:String):
	var b:=button(id)
	check(b!=null and not b.disabled,"Button "+id)
	if b!=null and not b.disabled:b.pressed.emit();await settle()
func all_fit():
	for b in opener.find_children("*","Button",true,false):
		if b.is_visible_in_tree():check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(b.get_global_rect()),"Control fits "+str(view.size)+" "+str(b.name)+" "+str(b.get_global_rect()))
func fixture(lv:int=4)->Dictionary:
	var data:=Save.initial()
	data.checkpoint="chapter22_complete"
	data.flags={"grocery_store_resolved":true,"chapter18_complete":true,"ch18_trio_unlocked":true,"ch18_champ_adopted":true,"chapter22_complete":true}
	data.adventures={"tremors":4*(lv-4)}
	return data
func battle(lineup:String="trio",difficulty:String="normal",lv:int=4)->B:
	var b:=B.new()
	var record:=M.record();record.lineup=lineup
	check(b.configure(record,fixture(lv),difficulty,true),"Configure Morgan "+lineup+" "+difficulty)
	return b
func round_actions(b:B,actions:Array):
	var old:=b.round_number
	for act in actions:
		if b.finished() or b.round_number!=old:break
		check(not b.act(act).is_empty(),"Accepted "+act)
func strategy(b:B):
	for step in 120:
		if b.finished():break
		var who:=b.actor()
		var state:Dictionary=b.members[who]
		var next:=b.next_spell()
		var status_phase:bool=not str(next.status).is_empty()
		var aoe:bool=next.scope=="all"
		var hp_ratio:=float(state.hp)/float(state.max_hp)
		var original_nightmare:=b.enemy_attack>=32 and int(state.level)==4 and b.lineup=="trio"
		var entry_nightmare:=b.enemy_attack>=32 and int(state.level)==4 and b.lineup!="trio"
		if next.status==M.POISON and not original_nightmare:status_phase=false
		var acted:=false
		for id in b.bonds:
			if b.can_bond(id):
				b.act("bond:"+id);acted=true;break
		if acted:continue
		if b.can_activate() and ((not status_phase if entry_nightmare and b.lineup=="champ_vyrden" else ((status_phase and (not original_nightmare or next.status!=M.POISON)) or not aoe))):
			b.act("activate");continue
		var best:="strike"
		var power:=T.basic_damage(who,int(state.active)>0)
		for id in state.moves:
			var d:=T.definition(id)
			if b.unavailable(id).is_empty() and int(d.damage)>power:
				best=id;power=int(d.damage)
		var status_guard:float=.45 if next.status==M.POISON else .76
		if original_nightmare:status_guard=1.1 if next.status==M.POISON else .35
		if entry_nightmare:status_guard=.75 if b.lineup=="champ_vyrden" and next.status==M.NEEDLES else 0.0
		if status_phase and hp_ratio<status_guard:
			best="guard"
			if who==T.CHAMP and b.unavailable("champ_fade").is_empty():best="champ_fade"
		elif aoe and not status_phase and (entry_nightmare or hp_ratio<(.30 if original_nightmare else .43) or b.remaining_status(who,M.NEEDLES)>0 and hp_ratio<.60):
			best="guard"
		elif not aoe:
			if b.can_cover(b.planned_target) and ((entry_nightmare and b.lineup=="champ_calysta" and hp_ratio>.6) or (not (entry_nightmare and b.lineup=="champ_calysta") and float(b.members[b.planned_target].hp)/float(b.members[b.planned_target].max_hp)<.38 and hp_ratio>.55)):best="cover:"+b.planned_target
			elif who==b.planned_target and (hp_ratio<(.40 if original_nightmare else .63) or next.id=="lancing_hex"):best="guard"
		b.act(best)
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	var b:=battle()
	check(b.morgan and b.enemy_texture=="ch22_morgan" and b.next_spell().id=="black_mist","Morgan profile and scripted opening")
	check(b.wide_round() and not b.can_cover(T.JACKET),"No single-target cover on AoE")
	var start:=b.enemy_hp
	round_actions(b,["strike","guard","strike"])
	check(b.round_number==2 and b.last_enemy_spell.id=="black_mist" and b.last_enemy_hits.size()==3,"Black Mist hits every living ally")
	check(b.remaining_status(T.DRAGON,M.MIST)==2 and b.remaining_status(T.VYRDEN,M.MIST)==2 and b.remaining_status(T.JACKET,M.MIST)==0,"Guard resists mist; duration two rounds")
	check(b.last_status_hits.size()==2,"Actual status targets only")
	check(not b.wide_round() and b.can_cover(b.planned_target),"Single bolt telegraphed and can be covered")
	var expected:=roundi(float(T.basic_damage(T.DRAGON,false)+3)*.75)
	b.act("strike")
	check(b.last_damage==expected and b.remaining_status(T.DRAGON,M.MIST)==2,"Mist cuts outgoing power 25%")
	while b.round_number==2:b.act("guard")
	check(b.remaining_status(T.DRAGON,M.MIST)==1 and b.last_enemy_hits.size()==1 and b.last_enemy_spell.id=="arcane_bolt","Single bolt hits one, status ages")
	round_actions(b,["strike","strike","strike"])
	check(b.round_number==4 and b.last_enemy_hits.size()==3 and b.last_enemy_spell.id=="blackened_lightning","Lightning AoE")
	check(b.remaining_status(T.DRAGON,M.MIST)==0,"Mist expires")
	round_actions(b,["strike","guard","strike"])
	check(b.last_enemy_spell.id=="needle_prison" and b.remaining_status(T.DRAGON,M.NEEDLES)==2 and b.remaining_status(T.JACKET,M.NEEDLES)==0,"Needle Prison adds vulnerability; guard resists")
	var target:=b.planned_target
	var expected_received:=roundi(float(b.enemy_attack)*1.35)
	var vulnerable:=b.remaining_status(target,M.NEEDLES)>0
	var hp_before:=int(b.members[target].hp)
	round_actions(b,["strike","strike","strike"])
	if not b.finished() or b.last_enemy_spell.get("id","")=="lancing_hex":
		var hit:=mini(hp_before,ceili(float(expected_received)*(1.25 if vulnerable else 1.0)))
		check(int(b.last_enemy_hits.get(target,0))==hit,"Lancing Hex respects existing vulnerability and hits one")
	check(b.round_number==6 and b.next_spell().id=="venomous_miasma","Poison area spell telegraphed")
	round_actions(b,["guard","guard","guard"])
	check(b.last_enemy_spell.id=="venomous_miasma" and b.last_enemy_hits.size()==3 and b.remaining_status(T.DRAGON,M.NEEDLES)==0,"Venomous Miasma hits all and needles expire")
	check(b.remaining_status(T.DRAGON,M.POISON)==0 and b.last_poison_hits.is_empty(),"Guard prevents poison")
	var poisoned:=battle()
	poisoned.round_number=6
	round_actions(poisoned,["strike","guard","strike"])
	check(poisoned.remaining_status(T.DRAGON,M.POISON)==3 and poisoned.remaining_status(T.JACKET,M.POISON)==0 and poisoned.last_poison_hits.is_empty(),"Poison applies for three future rounds without instant tick; guard resists")
	for remaining in [2,1,0]:
		var before_poison:=int(poisoned.members[T.DRAGON].hp)
		round_actions(poisoned,["guard","guard","guard"])
		var tick:=roundi(float(poisoned.members[T.DRAGON].max_hp)*M.POISON_FRACTION)
		check(poisoned.last_poison_hits.get(T.DRAGON,0)==tick and not poisoned.last_poison_hits.has(T.JACKET),"Poison ticks exactly once and only for affected fighters")
		check(before_poison-int(poisoned.members[T.DRAGON].hp)==tick+int(poisoned.last_enemy_hits.get(T.DRAGON,0)),"Poison damage tracked separately from direct hits")
		check(poisoned.remaining_status(T.DRAGON,M.POISON)==remaining,"Poison counts down even while guarding")
	round_actions(poisoned,["guard","guard","guard"])
	check(poisoned.last_poison_hits.is_empty(),"No poison damage after expiration")
	poisoned.configure(M.record(),fixture(),"normal",true)
	check(poisoned.spell_status.is_empty() and poisoned.last_poison_hits.is_empty(),"Retry clears poison")

	check(b.enemy_hp<start,"Ordinary weapons and spells can hurt Morgan")
	var intercept:=battle()
	round_actions(intercept,["guard","guard","guard"])
	var protected:=intercept.planned_target
	var hp:=intercept.members[protected].hp as int
	var guardian:=intercept.actor()
	check(intercept.can_cover(protected),"Single attack allows protection")
	round_actions(intercept,["cover:"+protected,"guard","guard"])
	check(int(intercept.members[protected].hp)==hp and intercept.last_enemy_hits.has(guardian) and not intercept.last_enemy_hits.has(protected),"Cover intercepts Morgan's single spell")
	var retry:=M.record();retry.lineup="trio"
	check(b.configure(retry,fixture(),"normal",true) and b.spell_status.is_empty() and b.last_enemy_spell.is_empty() and b.round_number==1,"Retry resets all boss state")
	# Canonical Chapter 22 remains a distinct, scripted holdout.
	var solo:=Solo.new()
	check(solo.configure({"id":"ch22_morgan_duel","fighter":T.VYRDEN,"enemy":"Morgan","enemy_hp":500,"enemy_attack":20,"outcome":"survive","turn_limit":6},"normal") and solo.is_morgan_duel(),"Original story duel stays intact")
	var trials:=0
	for lineup in B.LINEUPS:
		if not B.allowed_lineup(fixture(),lineup): continue # Binder has its own recruited-party coverage.
		for difficulty in B.MODES:
			for lv in [4,6,8]:
				var sim:=battle(lineup,difficulty,lv)
				strategy(sim);trials+=1
				check(sim.success(),"Winnable Morgan "+lineup+" "+difficulty+" Lv"+str(lv)+" enemy left "+str(sim.enemy_hp))
	var data:=fixture()
	check(Save.write(data),"Write old chapter22 save")
	var love:=Love.new_save();love.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":83}}
	check(Love.write_save(love),"Love fixture")
	var before:=FileAccess.get_file_as_string(Save.PATH)
	var love_before:=FileAccess.get_file_as_string(Love.SAVE_PATH)
	ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",true)
	view=SubViewport.new();view.size=Vector2i(1280,720);root.add_child(view)
	game=Game.instantiate();view.add_child(game);game.call("_open_campaign","blades");await settle(8)
	opener=game.find_child("BladesOpening",true,false)
	await click("BladesPractice")
	await click("BladesPracticeMorgan")
	var live:=opener.trio_battle as B
	check(live.morgan and live.enemy=="Morgan La Fey","Playable boss practice")
	var art:=opener.find_child("BladesTrioBattleStage",true,false)
	check(art.foe!=null and art.foe_windup!=null and Stage.MORGAN_FOG!=null and Stage.MORGAN_NEEDLES!=null and Stage.MORGAN_LIGHTNING!=null,"Morgan and generated spell artwork loaded")
	for shape in [Vector2i(1280,720),Vector2i(360,640),Vector2i(650,320)]:
		view.size=shape;await settle();all_fit()
		check(opener.find_child("BladesMorganTelegraph",true,false)!=null and button("BladesTrioCover").disabled,"Area telegraph and disabled cover")
		await click("BladesTrioBonds");all_fit();await click("BladesTrioBackActions")
		await click("BladesTrioMoves");all_fit();await click("BladesTrioBackActions")
	await click("BladesTrioStrike");await click("BladesTrioGuard");await click("BladesTrioStrike")
	all_fit()
	art=opener.find_child("BladesTrioBattleStage",true,false)
	check(live.round_number==2 and art.enemy_spell.id=="black_mist" and art.foe_action!=null and art.foe_action.resource_path.ends_with("morgan_cast_fog.png"),"Actual fog spell animation and generated pose")
	check(opener.find_child("BladesTrioActorStatus",true,false).text.contains("Mist"),"Visible debuff timer")
	# Drive every remaining spell through actual live battle controls.
	for spell_index in range(1,6):
		for i in 3:await click("BladesTrioStrike" if spell_index==5 and i==0 else "BladesTrioGuard")
		all_fit()
		art=opener.find_child("BladesTrioBattleStage",true,false)
		check(art.enemy_spell.get("id","")==M.SPELLS[spell_index].id and art.foe_action!=null and art.foe_action.resource_path.ends_with("morgan_cast_"+str(M.SPELLS[spell_index].fx)+".png"),"Actual generated casting pose for "+str(M.SPELLS[spell_index].name))
	check(live.remaining_status(T.DRAGON,M.POISON)==3 and opener.find_child("BladesTrioActorStatus",true,false).text.contains("Poison"),"Poison status and countdown visible in live battle")
	await click("BladesTrioLeave")
	check(FileAccess.get_file_as_string(Save.PATH)==before and FileAccess.get_file_as_string(Love.SAVE_PATH)==love_before,"Practice no campaign save writes")
	view.free();await settle()
	print("BLADES MORGAN: ",trials," difficulty/party/level paths, six spells, guard/cover, statuses and UI. Failures: ",failures)
	quit(int(failures>0))
