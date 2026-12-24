extends SceneTree

const B := preload("res://scripts/blades/tremor_binder.gd")
const A := preload("res://scripts/blades/adventures.gd")
const J := preload("res://scripts/blades/field_journal.gd")
const Save := preload("res://scripts/blades/blades_save.gd")
const Love := preload("res://scripts/core/save_store.gd")
var failures := 0

func _initialize() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1":quit(1);return
	run()

func check(ok:bool,msg:String)->void:
	if not ok:failures+=1;push_error(msg)

func run()->void:
	var legacy:=Save.initial()
	var original:=legacy.duplicate(true)
	check(B.valid_state(legacy) and not B.recruit_available(legacy) and not B.recruited(legacy),"Legacy save needs no new key.")
	check(B.state(legacy)=={"recruited":false,"shrine_clues":0,"first_bound_sealed":false,"seal":false,"companion":""},"Default state read-only.")
	check(original==legacy,"Reading binder state never migrates/writes a save.")
	var love_path:=ProjectSettings.globalize_path(Love.SAVE_PATH)
	var existing_love:=FileAccess.get_file_as_string(love_path)
	var d:=Save.initial();d.checkpoint="chapter18_complete";d.flags={"ch18_trio_unlocked":true,"chapter18_complete":true}
	d.adventures={"seed":12345,"tremor_invasion_seed":2}
	for i in 2:
		var event:=A.next_event(d,"tremors")
		check(A.complete(d,"tremors",event.id).xp==A.XP_PER_EVENT,"Actual completed mission grants ordinary XP.")
		d.day+=1
	check(B.completed_missions(d)==2 and not B.recruit_available(d),"Two completed missions do not unlock contact.")
	var event:=A.next_event(d,"tremors")
	check(A.observe_tremor(d,event.id),"Observe third mission.")
	check(A.defer_tremor(d,event.id),"Decline mission.")
	d.day+=1
	check(B.completed_missions(d)==2 and not B.recruit_available(d),"Decline is not a completed mission.")
	event=A.next_event(d,"tremors")
	A.complete(d,"tremors",event.id);d.day+=1
	check(B.recruit_available(d),"Three actual completions unlock recruitment.")
	check(B.recruit_progress(d)==6,"Existing distinct sightings, including two story species, count toward six.")
	var prerecruit:=d.duplicate(true)
	check(not B.replace(d,"tremor_basilisk") and d==prerecruit,"No binding before recruitment.")
	check(B.recruit(d) and B.recruited(d) and d.has(B.KEY),"Recruit accepted once six entries found.")
	prerecruit=d.duplicate(true)
	check(not B.recruit(d) and d==prerecruit,"Cannot recruit twice.")
	var bindable:=0;var critical:=0
	for catalog_event in A.catalog("tremors"):
		var key:=str(catalog_event.creature_sprite);var spec:=B.species(key)
		if catalog_event.has("battle"):
			bindable+=1
			check(not spec.is_empty() and spec.moves.size()>=1 and spec.moves.size()<=3,"Combat creature has meaningful actions "+key)
			for move in spec.moves:
				check(move.damage>=0 and move.damage<=24 and move.cooldown>=2 and not str(move.name).is_empty(),"Moderated move.")
			var advanced:=str(catalog_event.severity)=="critical"
			if advanced:critical+=1
			check(B.eligible(d,key)!=advanced,"Critical species only locked until seal: "+key)
		else:check(spec.is_empty(),"Peaceful creatures are not bindable.")
	check(bindable==15 and critical==4,"All existing 10 combat and 5 combat-choice species covered.")
	for key in [J.TARASQUE,J.HYDRA,J.CHAMP,"ch22_morgan","mordred_berserker","nonsense"]:
		check(B.species(key).is_empty() and not B.eligible(d,key) and B.chance(d,key,1,100,true)==0,"Story/unknown boss immune.")
	check(B.chance(d,"tremor_basilisk",41,100)==0 and B.chance(d,"tremor_basilisk",60,100,true)>0,"Exposure improves threshold.")
	check(B.chance(d,"tremor_basilisk",61,100,true)==0 and B.chance(d,"tremor_basilisk",0,100,true)==0,"No high HP or KO binding.")
	check(B.chance(d,"tremor_basilisk",10,100)>B.chance(d,"tremor_basilisk",40,100),"Weakened enemies easier to bind.")
	check(B.chance(d,"tremor_basilisk",20,100,false,"nightmare")<B.chance(d,"tremor_basilisk",20,100,false,"story"),"Difficulty scales chance.")
	check(B.replace(d,"tremor_basilisk") and B.companion(d)=="tremor_basilisk","First successful binding.")
	check(B.replace(d,"tremor_kappa") and B.companion(d)=="tremor_kappa","Replacement is exactly one companion.")
	var before:=d.duplicate(true)
	check(not B.replace(d,"tremor_kappa") and not B.replace(d,"tremor_chimera") and d==before,"Same creature or locked critical cannot replace.")
	check(Save.write(d) and B.companion(Save.read())=="tremor_kappa","Actual save/read retains recruitment and companion.")
	check(not B.research_available(d) and not B.shrine_available(d),"Research catch-up not premature.")
	for key in B.ORIGINAL_NORMAL:
		J.observe(d,A.order(d,"tremors"),key)
	check(B.required_species().size()==33 and B.journal_progress(d)==32,"Exactly thirty normal plus two story sightings, rare one missing.")
	check(B.research_available(d),"Guaranteed Tarasque research available without random combat.")
	var adventure_state:Dictionary=d.adventures.duplicate(true);var day:int=d.day;var xp:=A.xp(d,"tremors")
	check(B.research_tarasque(d) and d.field_journal[J.TARASQUE].outcome=="observed","Catch-up records observation, not a win.")
	check(d.adventures==adventure_state and d.day==day and A.xp(d,"tremors")==xp,"No XP, day, cursor or victory inflation.")
	check(not B.research_tarasque(d) and B.journal_progress(d)==33,"Catch-up cannot duplicate.")
	check(B.shrine_available(d) and not B.clue(d,2) and not B.seal_reward(d),"Shrine clues ordered; no early seal.")
	for index in 3:
		check(B.clue(d,index) and not B.clue(d,index),"Each shrine clue one-time, ordered.")
	check(not B.seal_reward(d) and B.record_first_bound(d) and not B.record_first_bound(d),"Actual final boss victory separately recorded, one time.")
	check(Save.write(d),"Save before seal claim.")
	d=Save.read()
	check(B.state(d).first_bound_sealed and not B.state(d).seal,"Pending seal persists after close.")
	check(B.seal_reward(d) and not B.seal_reward(d) and not B.shrine_available(d),"Claim seal exactly once.")
	check(B.eligible(d,"tremor_chimera") and B.replace(d,"tremor_chimera"),"Critical companion unlock after seal.")
	check(Save.write(d) and B.state(Save.read()).seal and B.companion(Save.read())=="tremor_chimera","Final state persistent.")
	for bad in [
		[],{"companion":"champ"},{"recruited":true,"companion":"tremor_chimera"},
		{"recruited":true,"shrine_clues":1.5},{"recruited":true,"seal":true},
		{"recruited":true,"first_bound_sealed":true,"shrine_clues":2},
		{"recruited":true,"companion":"tremor_kappa","collection":[]}
	]:
		var corrupted:=d.duplicate(true);corrupted[B.KEY]=bad
		check(not B.valid_state(corrupted) and not Save.write(corrupted),"Malformed state rejected without overwriting disk.")
	check(B.companion(Save.read())=="tremor_chimera","Invalid writes preserve last good save.")
	check(FileAccess.get_file_as_string(love_path)==existing_love,"Love Beyond data untouched.")
	print("BINDER STATE: recruitment, 15 species, full journal, catch-up, sequential shrine and seal, save/reload; failures ",failures)
	quit(0 if failures==0 else 1)
