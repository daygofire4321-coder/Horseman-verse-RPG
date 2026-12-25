extends SceneTree
const M:=preload("res://scripts/blades/clover_mystery.gd")
const S:=preload("res://scripts/blades/blades_save.gd")
var failures:=0
func check(ok:bool,msg:String):
	if not ok:failures+=1;push_error(msg)
func fixture(seed:int)->Dictionary:
	var d:=S.initial()
	d.checkpoint="chapter18_complete";d.flags={"ch18_trio_unlocked":true}
	d.adventures={"seed":seed,"tremors":3,"tremor_cursor":3};d.day=8
	return d
func _initialize():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	var old:=S.initial();var original:=old.duplicate(true)
	check(M.valid_state(old) and not M.available(old) and M.reward_ids(old).is_empty() and not M.accept(old) and old==original,"Legacy and locked")
	var insufficient:=fixture(1);insufficient.adventures.tremors=2
	check(not M.available(insufficient),"3 real tremors minimum")
	for seed in [1,2]:
		for correct in [true,false]:
			for outcome in (["win","loss","withdraw"] if not correct else [""]):
				var d:=fixture(seed)
				check(M.available(d) and M.accept(d) and not M.accept(d),"accept only once")
				var real:=int(M.state(d).real_side)
				check(real==seed%2,"deterministic stored real side")
				check(not M.ask(d,0) and not M.request_hint(d) and not M.accuse(d,0),"not confronted")
				# One path collects all evidence; others can leave immediately.
				if outcome=="win":
					for i in M.CLUES.size():
						check(M.examine(d,i) and not M.examine(d,i),"unique optional clue")
				check(not M.confrontation_lines(d).is_empty() and M.confront(d) and not M.confront(d),"confront once")
				if outcome=="win":
					for i in M.QUESTIONS.size():
						var lines:=M.question_lines(d,i)
						check(lines.size()>=3 and lines[1].speaker=="Clover A" and lines[2].speaker=="Clover B" and lines[1].portrait==lines[2].portrait,"equal visible portraits")
						check(M.ask(d,i) and not M.ask(d,i),"unique question")
					for i in 3:
						check(not M.hint_lines(d).is_empty(),"hint stage")
						if i==2:check(M.hint_lines(d)[0].text.contains("Clover "+("A" if real==0 else "B")),"final hint points to real")
						check(M.request_hint(d),"hint persists")
					check(not M.request_hint(d),"hints capped")
				d=JSON.parse_string(JSON.stringify(d))
				check(M.valid_state(d) and M.state(d).real_side==real,"JSON reload side invariant")
				var accused:=1-real if correct else real
				check(not M.accusation_lines(d,accused).is_empty() and M.accuse(d,accused) and not M.accuse(d,1-accused),"early or informed accusation")
				check(M.is_correct(d)==correct and M.duel_pending(d)==not correct,"correct distinction")
				if not correct:
					check(M.encounter(d).is_empty() and M.reveal_lines(d).is_empty() and not M.encounter(d,true).is_empty(),"mistaken duel gate")
					check(M.record_duel(d,outcome) and not M.record_duel(d,"win"),"recover every outcome")
				check(not M.reveal_lines(d).is_empty() and not M.encounter(d).is_empty() and M.encounter(d).inspected==correct,"reveal and boss preparation")
				check(M.record_victory(d) and not M.record_victory(d) and M.reward_ids(d).is_empty(),"record victory before reward")
				check(M.finish(d) and not M.finish(d) and M.reward_ids(d)==[M.REWARD_ID],"reward once")
				var snapshot:=d.duplicate(true)
				check(not M.encounter(d,false,true).is_empty() and M.encounter(d,true,true).is_empty()==correct and d==snapshot,"read-only replays")
				check(M.valid_state(JSON.parse_string(JSON.stringify(d))),"completed roundtrip")
				var invalid:=d.duplicate(true);invalid[M.KEY].won=false
				check(not M.valid_state(invalid),"reject completed missing boss")
				invalid=d.duplicate(true);invalid[M.KEY].questions=[0,0]
				check(not M.valid_state(invalid),"reject duplicate questions")
	print("CLOVER MYSTERY STATE: both identities, optional clues/questions/hints, correct and all duel results, replay/reward; failures ",failures)
	quit(int(failures>0))
