extends SceneTree
const T:=preload("res://scripts/blades/techniques.gd")
const B:=preload("res://scripts/blades/trio_battle.gd")
const M:=preload("res://scripts/blades/mordred_boss.gd")
const P:=preload("res://scripts/blades/weapon_practice.gd")
const Solo:=preload("res://scripts/blades/story_battle.gd")
const S:=preload("res://scripts/blades/blades_save.gd")
const Game:=preload("res://scenes/prototype_story_v29.tscn")
var failures:=0
var view:SubViewport
var game:Control
var opener:Control
func settle(n:=5):
	for i in n:await process_frame
func button(id:String)->Button:return game.find_child(id,true,false) as Button
func click(id:String):
	var b:=button(id)
	check(b!=null and not b.disabled,"Button "+id)
	if b!=null and not b.disabled:b.pressed.emit();await settle()
func all_fit():
	for b in opener.find_children("*","Button",true,false):
		if b.is_visible_in_tree():check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(b.get_global_rect()),"Control fits "+str(view.size)+" "+str(b.name)+" "+str(b.get_global_rect()))
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:failures+=1;push_error(msg)
func fixture(lv:int)->Dictionary:
	var data:=S.initial()
	data.checkpoint="chapter22_complete"
	data.flags={"grocery_store_resolved":true,"chapter18_complete":true,"ch18_trio_unlocked":true,"ch18_champ_adopted":true,"chapter22_complete":true}
	data.adventures={"tremors":4*(lv-4)}
	return data
func boss(lineup:String="trio",difficulty:String="normal",lv:int=4)->B:
	var record:=M.record();record.lineup=lineup
	var b:=B.new()
	check(b.configure(record,fixture(lv),difficulty,true),"Configure boss")
	return b
func round_actions(b:B,actions:Array):
	var round_now:=b.round_number
	for act in actions:
		if b.finished() or b.round_number!=round_now:break
		check(not b.act(act).is_empty(),"Accepted "+act)
# Alternate teams lack Threefold Dawn; against Nightmare Mordred, use
# the charging round for activation, intercept endangered teammates and
# respect the devastating wave instead of spending turns on unnecessary
# defensive actions. No fixture, gauge or enemy HP manipulation.
func nightmare_champ_strategy(b:B):
	for step in 180:
		if b.finished():break
		var who:=b.actor()
		var state:Dictionary=b.members[who]
		var ratio:=float(state.hp)/float(state.max_hp)
		var attack:=b.next_spell()
		var acted:=false
		for id in b.bonds:
			if b.can_bond(id):b.act("bond:"+id);acted=true;break
		if acted:continue
		var best:="strike"
		var power:=T.basic_damage(who,int(state.active)>0)
		for id in state.moves:
			var d:=T.definition(id)
			if b.unavailable(id).is_empty() and int(d.damage)>power:best=id;power=int(d.damage)
		if attack.scope=="all":
			if ratio<.1888:best="guard"
		elif attack.scope in ["single","adjacent"]:
			if b.can_cover(b.planned_target) and ratio>.3019 and float(b.members[b.planned_target].hp)/float(b.members[b.planned_target].max_hp)<.3965:
				best="cover:"+b.planned_target
			elif who==b.planned_target and (attack.id==M.WAVE or ratio<.5054):best="guard"
		if attack.scope=="none" and b.can_activate():best="activate"
		b.act(best)
func strategy(b:B):
	if b.abilities.difficulty=="nightmare" and b.lineup!="trio":
		nightmare_champ_strategy(b)
		return
	for step in 180:
		if b.finished():break
		var who:=b.actor()
		var state:Dictionary=b.members[who]
		var attack:=b.next_spell()
		var ratio:=float(state.hp)/float(state.max_hp)
		var acted:=false
		var keys:=b.bonds.keys()
		var entry_nightmare:=b.enemy_attack>=32 and int(state.level)==4
		var reverse_bond:=not (b.enemy_attack>=32 and ((b.lineup=="trio" and int(state.level)==4) or (b.lineup=="champ_calysta" and int(state.level)<=6)))
		if b.helmet_intact==reverse_bond:keys.reverse()
		for id in keys:
			if b.can_bond(id):
				b.act("bond:"+id);acted=true;break
		if acted:continue
		var best:="strike"
		var power:=T.basic_damage(who,int(state.active)>0)
		for id in state.moves:
			var d:=T.definition(id)
			if b.unavailable(id).is_empty() and int(d.damage)>power:best=id;power=int(d.damage)
		if attack.scope=="single" or attack.scope=="adjacent":
			if who==b.planned_target and (attack.id==M.WAVE or ratio<.55):best="guard"
			elif b.can_cover(b.planned_target) and ratio>(.30 if entry_nightmare and b.lineup=="champ_vyrden" else .50) and float(b.members[b.planned_target].hp)/float(b.members[b.planned_target].max_hp)<.5:best="cover:"+b.planned_target
		elif attack.scope=="all" and ratio<.45:best="guard"
		if b.can_activate() and (attack.scope=="none" or (entry_nightmare and b.lineup=="champ_calysta" and best!="guard" and not best.begins_with("cover:")) or (not (entry_nightmare and b.lineup=="champ_calysta") and who!=b.planned_target and attack.scope=="single")):best="activate"
		b.act(best)
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	var b:=boss()
	check(b.mordred and b.helmet_intact and not b.morgan,"Berserker profile")
	var hp:=b.enemy_hp
	b.act("strike")
	check(b.helmet_intact and b.enemy_hp<hp and b.last_damage>0,"Weak strike cannot waste helmet")
	var after_weak:=b.enemy_hp
	b.bonds.calysta_vyrden=100
	check(b.can_bond("calysta_vyrden"),"Powerful hit ready")
	b.act("bond:calysta_vyrden")
	check(b.enemy_hp==after_weak and b.last_damage==0 and not b.helmet_intact and b.helmet_just_broke,"Heavy hit fully absorbed once")
	b.bonds.clover_calysta=100
	b.act("bond:clover_calysta")
	check(b.enemy_hp<after_weak and b.last_damage>0 and not b.helmet_just_broke,"Next heavy hit lands")
	var sequence:=boss()
	round_actions(sequence,["guard","guard","guard"])
	check(sequence.last_enemy_hits.size()==1 and sequence.last_enemy_spell.id=="clarent_crush","Crush single target")
	round_actions(sequence,["guard","guard","guard"])
	check(sequence.last_enemy_hits.size()==3 and sequence.last_enemy_spell.id=="berserker_cleave","Cleave AoE")
	check(sequence.next_spell().scope=="none" and not sequence.can_cover(sequence.planned_target),"No fake cover during power-up")
	round_actions(sequence,["guard","guard","guard"])
	check(sequence.last_enemy_hits.is_empty() and sequence.last_enemy_spell.id=="crimson_charge","Charge leaves real opening")
	sequence.planned_target=sequence.party[1]
	var attack:=roundi(float(sequence.enemy_attack)*1.85)+4
	round_actions(sequence,["strike","strike","strike"])
	check(sequence.last_enemy_spell.id==M.WAVE and sequence.last_enemy_hits.size()==3,"Wave hits primary and immediate neighbors")
	check(sequence.last_enemy_hits.get(sequence.party[1],0)==attack and sequence.last_enemy_hits.get(sequence.party[0],0)==roundi(float(attack)*.2) and sequence.last_enemy_hits.get(sequence.party[2],0)==roundi(float(attack)*.2),"Wave 20% adjacent damage")
	check(b.configure(M.record(),fixture(4),"normal",true) and b.helmet_intact and not b.helmet_just_broke,"Retry resets armor")
	var trials:=0
	for lineup in B.LINEUPS:
		if not B.allowed_lineup(fixture(4),lineup): continue # Binder has its own recruited-party coverage.
		for difficulty in B.MODES:
			for lv in [4,6,8]:
				var sim:=boss(lineup,difficulty,lv)
				strategy(sim);trials+=1
				check(sim.success(),"Winnable "+lineup+" "+difficulty+" Lv"+str(lv)+" enemy left "+str(sim.enemy_hp))
	var p:=P.new(T.MORDRED)
	check(p.level==8 and p.max_hp==210 and p.helmet_intact and not p.can_activate(),"One native tank form, no Blade Mode")
	p.act(M.WAVE)
	check(p.formation==[59,71,59] and p.cooldowns[M.WAVE]==4,"Playable wave 79 main and 16 neighbors")
	p.act("guard")
	var before:=p.hp
	p.act("strike")
	check(not p.helmet_intact and p.helmet_just_broke and p.hp==before,"First heavy counter absorbed and helmet goes away")
	p.act("guard");p.act("guard")
	before=p.hp
	p.act("strike")
	check(p.finished() or p.hp==before-36,"Subsequent heavy counter receives only passive reduction")
	var solo:=Solo.new()
	check(solo.configure({"fighter":T.MORDRED,"enemy":"Trial","enemy_hp":500,"enemy_attack":50,"outcome":"win"},"normal"),"Native solo configuration")
	solo.act("strike")
	check(solo.last_counter==0 and not solo.helmet_intact,"Heavy solo hit consumed")
	solo.act("strike")
	check(solo.last_counter==36,"Tank mitigation remains after helmet")
	var unlocked:=fixture(4)
	check(not T.actor_unlocked(unlocked,T.MORDRED) and T.finale_preview_unlocked(unlocked),"Spoiler practice distinct from final unlock")
	unlocked.checkpoint="chapter26_complete"
	check(T.actor_unlocked(unlocked,T.MORDRED),"Native form unlocked after eventual Ch26 clear")
	check(S.write(fixture(4)),"Write spoiler practice save")
	var save_before:=FileAccess.get_file_as_string(S.PATH)
	ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",true)
	view=SubViewport.new();view.size=Vector2i(1280,720);root.add_child(view)
	game=Game.instantiate();view.add_child(game);game.call("_open_campaign","blades");await settle(8)
	opener=game.find_child("BladesOpening",true,false)
	await click("BladesPractice")
	for shape in [Vector2i(1280,720),Vector2i(360,640),Vector2i(650,320)]:
		view.size=shape;await settle();all_fit()
		await click("BladesPracticeMordred");all_fit()
		var live:=opener.trio_battle as B
		var stage=opener.find_child("BladesTrioBattleStage",true,false)
		check(stage.foe!=null and stage.foe.resource_path.ends_with("mordred_berserker.png") and stage.foe_windup!=null and stage.foe_action!=null,"Boss art loads")
		live.bonds.clover_calysta=100
		await click("BladesTrioBonds");all_fit()
		await click("BladesTrioBond_clover_calysta");all_fit()
		opener.trio_cinematic_until=0 # test bypasses only visual delay, not combat
		stage=opener.find_child("BladesTrioBattleStage",true,false)
		check(not live.helmet_intact and stage.foe.resource_path.ends_with("mordred_berserker_unmasked.png"),"Heavy hit switches actual battle art")
		await click("BladesTrioGuard")
		for i in 3:await click("BladesTrioGuard")
		for i in 3:await click("BladesTrioGuard")
		for i in 3:await click("BladesTrioGuard")
		stage=opener.find_child("BladesTrioBattleStage",true,false)
		check(stage.enemy_spell.get("id","")==M.WAVE,"Live wave cue")
		all_fit();await click("BladesTrioLeave")
		await click("BladesFinalePreview");all_fit()
		await click("BladesFinale_"+T.MORDRED);all_fit()
		check(opener.practice.helmet_intact and button("BladesActivate")==null,"Player native form")
		await click("BladesMoves");all_fit()
		await click("BladesTechnique_"+M.WAVE);all_fit()
		stage=opener.find_child("BladesPracticeStage",true,false)
		check(stage.sprite.resource_path.ends_with("_player.png") and stage.last_hits=={0:16,1:79,2:16},"Playable wave and two splash hits")
		await click("BladesGuard");await click("BladesStrike");all_fit()
		stage=opener.find_child("BladesPracticeStage",true,false)
		check(not opener.practice.helmet_intact and stage.sprite.resource_path.ends_with("unmasked_player.png"),"Playable helmet breaks and sprite updates")
		await click("BladesPracticeBack");await click("BladesFinaleBack")
	check(FileAccess.get_file_as_string(S.PATH)==save_before,"Practice does not write story save")
	view.free();await settle()
	print("MORDRED: ",trials," difficulty/lineup/level paths; armor, wave, charge, player variants. Failures: ",failures)
	quit(int(failures>0))
