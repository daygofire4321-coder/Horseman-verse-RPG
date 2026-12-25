extends SceneTree
const I:=preload("res://scripts/blades/special_investigations.gd")
const S:=preload("res://scripts/blades/blades_save.gd")
var failures:=0
func check(ok:bool,msg:String):
	if not ok:failures+=1;push_error(msg)
func _initialize():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	var initial:=S.initial();var untouched:=initial.duplicate(true)
	check(I.valid_state(initial) and I.reward_ids(initial).is_empty() and initial==untouched,"legacy read-only")
	var d:=S.initial();d.checkpoint="chapter18_complete";d.flags={"ch18_trio_unlocked":true};d.day=8
	d.adventures={"seed":12,"tremors":0,"tremor_cursor":0}
	for id in I.IDS:
		check(not I.available(d,id) and not I.accept(d,id),"locked investigation: "+id)
	for id in I.IDS:
		var r:=I.record(id);d.adventures.tremors=r.required_tremors;d.adventures.tremor_cursor=r.required_tremors
		check(I.available(d,id) and I.accept(d,id) and not I.accept(d,id),"accept once")
		check(I.encounter(d,id).is_empty() and not I.choose(d,id,0) and not I.finish(d,id),"gated by clues")
		for i in [2,0,1]:
			check(I.examine(d,id,i) and not I.examine(d,id,i),"clue once")
		check(I.choose(d,id,0) and not I.choose(d,id,1),"choice persists")
		var battle:=I.encounter(d,id)
		check(not battle.is_empty() and battle.inspected and not battle.surprise and battle.investigation_id==id,"prepared record")
		var cold:Dictionary=JSON.parse_string(JSON.stringify(d))
		check(I.valid_state(cold) and I.state(cold,id).clues==[2,0,1],"cold reload")
		check(I.record_victory(d,id) and not I.record_victory(d,id) and I.encounter(d,id).is_empty(),"victory once")
		check(I.finish(d,id) and not I.finish(d,id),"reward once")
		var snapshot:=d.duplicate(true)
		check(not I.encounter(d,id,true).is_empty() and I.reward_ids(d).has(r.reward_id) and d==snapshot,"read-only replay")
	check(I.reward_ids(d).size()==5,"all five rewards")
	for id in I.IDS:
		var risky:=d.duplicate(true);risky.erase(I.KEY)
		check(I.accept(risky,id),"risk accept")
		for n in 3:I.examine(risky,id,n)
		check(I.choose(risky,id,1) and I.encounter(risky,id).surprise and not I.encounter(risky,id).inspected,"risky choice")
		check(I.record_victory(risky,id) and I.finish(risky,id) and I.reward_ids(risky).size()==1,"same unique reward")
	var illegal:=d.duplicate(true);illegal[I.KEY][I.IDS[0]].clues=[0,0,1]
	check(not I.valid_state(illegal),"duplicate clues invalid")
	illegal=d.duplicate(true);illegal[I.KEY][I.IDS[0]].won=false
	check(not I.valid_state(illegal),"completed without victory invalid")
	illegal=d.duplicate(true);illegal[I.KEY].bogus={}
	check(not I.valid_state(illegal),"unknown record invalid")
	print("SPECIAL INVESTIGATIONS STATE: 5 routes, alternate choices, gates, cold reload, unique rewards; failures ",failures)
	quit(int(failures>0))
