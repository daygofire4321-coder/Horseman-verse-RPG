extends SceneTree
const T=preload("res://scripts/blades/techniques.gd")
const A=preload("res://scripts/blades/adventures.gd")
const P=preload("res://scripts/blades/weapon_practice.gd")
const Stage=preload("res://scripts/blades/practice_stage.gd")
const Passives=preload("res://scripts/blades/passive_abilities.gd")
const FX=preload("res://scripts/blades/combat_fx.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
	if not ok:failures+=1;push_error(msg)
func _initialize()->void:run.call_deferred()
func run()->void:
	check(not T.camelot_unlocked({"flags":{"blades_epilogue_seen":true}}),"Epilogue flag alone cannot unlock roster")
	var before:={"checkpoint":"chapter26_complete","flags":{"chapter26_complete":true}}
	var after:=before.duplicate(true);after.flags.blades_epilogue_seen=true
	check(T.actor_unlocked(before,T.MORDRED),"Existing Berserker remains unlocked")
	check(T.camelot_unlocked(after),"Gate after epilogue")
	for who in T.CAMELOT_FORMS:
		check(not T.actor_unlocked(before,who) and T.actor_unlocked(after,who),"Gate "+who)
		check(T.known(before,who).is_empty() and T.known(after,who).size()==4,"Four techniques "+who)
		check(Passives.player_slots(who).size()==3,"Three abilities "+who)
		var p:=P.new(who,T.known(after,who),A.level(after,who))
		check(p.level==8 and p.formation.size()==3 and not p.can_activate(),"Native kit "+who)
		for move in T.known(after,who):
			check(T.definition(move).id==move and not FX.style(who,move).is_empty(),"Defined visual effect "+move)
			var fresh:=P.new(who,[],1)
			check(not fresh.act(move).is_empty() and fresh.visual_damage>0,"Move executes "+move)
			check(fresh.gauge==0 and fresh.active_turns==0,"Native technique no charge "+move)
			if T.definition(move).get("all_enemies",false):check(fresh.last_hits.size()==3,"AOE "+move)
			if T.definition(move).get("adjacent_splash",0.0)>0:check(fresh.last_hits.size()==3 and fresh.last_hits[1]>fresh.last_hits[0],"Splash "+move)
		var rounds:=0
		while not p.finished() and rounds<30:
			var best:="strike";var score:=T.basic_damage(who,false)
			for move in p.known_moves:
				if not p.can_use(move):continue
				var m:=T.definition(move)
				var damage:int=int(m.damage)*(p.formation.filter(func(x):return x>0).size() if m.get("all_enemies",false) else 1)
				if damage>score:score=damage;best=move
			check(not p.act(best).is_empty(),"Combat progression "+who)
			rounds+=1
		check(p.target_hp==0 and p.hp>0,"Winnable "+who)
		print(who," win HP ",p.hp,"/",p.max_hp," in ",rounds," turns")
		check(ResourceLoader.exists("res://assets/blades/practice/"+who+".png"),"Idle sprite exists "+who)
		check(ResourceLoader.exists("res://assets/blades/practice/"+who+"_action_atlas.png"),"Action atlas exists "+who)
		for dims in [Vector2(640,240),Vector2(260,100),Vector2(340,145)]:
			var stage:=Stage.new()
			stage.size=dims;root.add_child(stage)
			stage.setup(who,Color.WHITE,T.starters(who)[0],false,true)
			check(stage.sprite!=null and stage.actions!=null,"Stage art "+who)
			if stage.sprite!=null and stage.actions!=null:
				check(stage.actions.get_size()==Vector2(1024,256),"Four square action poses "+who)
				stage.elapsed=.5;stage.queue_redraw();await process_frame
			stage.queue_free();await process_frame
	check(P.new(T.KNIGHT_MORDRED).max_hp<P.new(T.MORDRED).max_hp and not P.new(T.KNIGHT_MORDRED).helmet_intact,"Distinct ordinary Mordred")
	print("CAMELOT ROSTER: four legends, sixteen moves, twelve innate abilities, twelve stage layouts; failures ",failures);quit(0 if failures==0 else 1)
