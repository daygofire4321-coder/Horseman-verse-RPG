extends SceneTree
const T=preload("res://scripts/blades/techniques.gd")
const B=preload("res://scripts/blades/trio_battle.gd")
const Stage=preload("res://scripts/blades/trio_stage.gd")
const FX=preload("res://scripts/blades/combat_fx.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
	if not ok:failures+=1;push_error(msg)
func _initialize()->void:run.call_deferred()
func drive(b:B,id:String)->int:
	var count:=0
	var fired:=0
	while not b.finished() and count<90:
		var who:=b.actor()
		if b.can_bond(id):
			var before:=b.enemy_hp
			var r:=b.round_number
			check(not b.act("bond:"+id).is_empty(),"Bond actuates "+id)
			check(b.enemy_hp<before and b.bonds[id]==0 and b.last_members.size()==2,"Damage, both members, consumed gauge "+id)
			check(b.finished() or b.round_number==r+1,"Both actors consumed "+id)
			fired+=1
		else:
			var best:="strike";var value:=float(T.basic_damage(who,false))
			if b.can_activate():best="activate"
			else:
				for move in b.members[who].moves:
					if not b.unavailable(move).is_empty():continue
					var row:=T.definition(move)
					var ratio:=float(row.counter)
					var score:=float(row.damage)+(1.0-ratio)*(45.0 if b.planned_target==who or b.wide_round() else 15.0)
					if score>value:value=score;best=move
			check(not b.act(best).is_empty(),"Legal attack")
		count+=1
	return fired
func run()->void:
	var before:={"checkpoint":"chapter26_complete","flags":{"chapter26_complete":true}}
	var after:=before.duplicate(true);after.flags.blades_epilogue_seen=true
	var original:=after.duplicate(true)
	for id in B.CAMELOT_BONDS:
		var record:=B.camelot_bond_record(id)
		var b:=B.new()
		check(not b.configure(record,before,"normal",true),"Locked before epilogue")
		check(not b.configure(record,after,"normal",false),"Practice only")
		check(b.configure(record,after,"normal",true),"Available "+id)
		check(b.party==B.PAIRS[id].members and b.bonds.keys()==[id],"Only exact bond partner")
		b.bonds[id]=100
		for other in B.CAMELOT_BONDS:
			if other!=id:check(not b.can_bond(other),"Wrong pair unavailable")
		var second:String=b.party[1]
		b.members[second].hp=0
		check(not b.can_bond(id),"KO denies bond")
		b.members[second].hp=b.members[second].max_hp
		b.ready.erase(second)
		check(not b.can_bond(id),"Spent partner denies bond")
		b.ready=b.party.duplicate()
		b.bonds[id]=0
		b.planned_target=second
		check(not b.act("cover:"+second).is_empty(),"Protect partner")
		check(not b.act("guard").is_empty(),"Complete round")
		check(b.bonds[id]==10,"Successful cover earns precisely 10 gauge")
		check(b.configure(record,after,"normal",true),"Reset")
		if T.MORDRED in b.party:
			var hp:int=b.members[T.MORDRED].hp
			b._enemy_hit(T.MORDRED,50)
			check(not b.ally_helmet_intact and b.members[T.MORDRED].hp==hp,"Berserker heavy hit absorbed")
			b._enemy_hit(T.MORDRED,50)
			check(b.members[T.MORDRED].hp==hp-36,"Berserker subsequent armor reduction")
		for difficulty in B.MODES:
			b=B.new()
			check(b.configure(record,after,difficulty,true),"Difficulty trial")
			var bonds:=drive(b,id)
			print(id," ",difficulty," ",b.result," round ",b.round_number," bonds ",bonds," HP ",b.members[b.party[0]].hp,"/",b.members[b.party[1]].hp)
			check(b.success() and bonds>=1,"Winnable with bond "+id+" "+difficulty)
		b=B.new()
		check(b.configure(record,after,"normal",true),"Stage fixture")
		b.bonds[id]=100
		b.act("bond:"+id)
		var stage:=Stage.new()
		root.add_child(stage);stage.size=Vector2(650,220)
		stage.setup_trio(b,"bond:"+id,{},null)
		for who in b.party:check(stage.normal[who]!=null and stage.atlases[who]!=null,"Native/bond art "+who)
		stage.elapsed=FX.bond_duration(id)*.52;stage.queue_redraw();await process_frame
		stage.free()
		check(after==original,"Trial never mutates progress")
	print("Camelot Bonds: five pairings, 20 difficulty simulations, gauge/KO/turn/native armor and visual checks, failures ",failures)
	quit(0 if failures==0 else 1)
