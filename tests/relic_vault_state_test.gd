extends SceneTree
const V:=preload("res://scripts/blades/relic_vault.gd")
const A:=preload("res://scripts/blades/adventures.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const S:=preload("res://scripts/blades/blades_save.gd")
const Love:=preload("res://scripts/core/save_store.gd")
var failures:=0
func _initialize():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	run()
func check(ok:bool,msg:String):
	if not ok:failures+=1;push_error(msg)
func run():
	var love_before:=FileAccess.get_file_as_string(Love.SAVE_PATH)
	var legacy:=S.initial();var before:=legacy.duplicate(true)
	check(V.valid_state(legacy) and V.balance(legacy)==0 and not V.available(legacy) and legacy==before,"Legacy save untouched")
	var d:=S.initial();d.checkpoint="chapter18_complete";d.flags={"ch18_trio_unlocked":true};d.adventures={"seed":12,"tremors":3,"tremor_cursor":3};d.day=8
	check(not V.available(d) and not V.accept(d),"Three completed missions insufficient")
	var offered:=A.next_event(d,"tremors")
	check(A.defer_tremor(d,offered.id) and not V.available(d),"Declining does not count toward invitation")
	d.day+=1
	offered=A.next_event(d,"tremors");check(A.complete(d,"tremors",offered.id).xp==25,"Fourth real completion")
	check(V.available(d) and not V.shop_unlocked(d),"Invitation after fourth completed mission")
	before=d.duplicate(true);check(not V.visit(d) and not V.award_outing(d) and before==d,"Decline/leave availability untouched")
	check(V.accept(d) and V.state(d).paid_through==4 and V.balance(d)==0,"Acceptance begins tracking without retroactive marks")
	before=d.duplicate(true);check(not V.accept(d) and not V.examine(d,"ledger") and not V.award_outing(d) and before==d,"No repeat acceptance or premature clues/awards")
	check(V.visit(d) and not V.visit(d),"Mansion visit persists once")
	check(V.examine(d,"scratches") and not V.examine(d,"scratches"),"Independent clues one time")
	check(V.next_encounter(d)=="" and V.encounter(d,"gnome_scouts").is_empty(),"Clues required before battle")
	check(V.examine(d,"ledger") and V.examine(d,"display"),"All clues found")
	check(V.next_encounter(d)=="gnome_scouts" and not V.record_victory(d,"gnome_wardens"),"Sequential encounter gating")
	for id in V.ENCOUNTERS:
		if id in V.MIMICS:
			check(V.encounter(d,id).is_empty(),"Mimic choice required")
			var inspect:bool=id=="mimic_first"
			check(V.inspect_mimic(d,id,inspect) and not V.inspect_mimic(d,id,not inspect),"Mimic choice irreversible in checkpoint")
			var mimic:=V.encounter(d,id);check(mimic.inspected==inspect and mimic.surprise!=inspect,"Deterministic inspection advantage versus surprise")
		var spec:=V.encounter(d,id);check(spec.id==id and spec.vault_profile==id and spec.enemy_hp>0,"Encounter valid "+id)
		before=d.duplicate(true);check(V.encounter(d,id)==spec and before==d,"Retry setup read-only")
		check(V.record_victory(d,id) and not V.record_victory(d,id),"Encounter checkpoint one time "+id)
		check(S.write(d) and V.state(S.read()).wins==V.state(d).wins,"Checkpoint save/reload "+id)
	check(V.next_encounter(d)=="" and not V.shop_unlocked(d),"Return required after final boss")
	check(V.finish(d) and V.balance(d)==100 and V.shop_unlocked(d),"One-time privilege and 100 relic marks")
	before=d.duplicate(true);check(not V.finish(d) and before==d,"Cannot duplicate clear reward")
	var rows:=V.shop_items(d);check(rows.size()==20,"Twenty unique equipment pieces")
	for row in rows:
		check(row.price==ceili(float(row.base_price)*.9) and row.price<row.base_price,"10% merchant privilege")
		check(row.slot in V.SLOTS and not str(row.effect).is_empty(),"Meaningful slot and effect")
	check(V.buy(d,"copper_ward") and V.balance(d)==77,"Discount purchase")
	check(V.buy(d,"iron_signet") and V.balance(d)==54,"Separate marks economy")
	before=d.duplicate(true);check(not V.buy(d,"iron_signet") and not V.buy(d,"blackstone_signet") and not V.buy(d,"nonsense") and d==before,"Duplicate, gated and unknown items rejected")
	check(V.equip(d,T.DRAGON,"ward","copper_ward") and V.equip(d,T.DRAGON,"relic","iron_signet"),"Two slots per fighter")
	check(V.equipped(d,T.DRAGON).size()==2,"Both actual equipment descriptors")
	before=d.duplicate(true)
	check(not V.equip(d,T.DRAGON,"ward","iron_signet") and not V.equip(d,T.MORDRED,"ward","copper_ward") and not V.equip(d,"clover","ward","copper_ward") and not V.equip(d,"calysta","ward","copper_ward") and not V.equip(d,T.JACKET,"relic","fox_tooth") and d==before,"Wrong slot, locked fighter, unowned item rejected")
	check(V.equip(d,T.JACKET,"ward","copper_ward") and V.equipped(d,T.DRAGON).size()==1 and V.equipped(d,T.JACKET)[0].id=="copper_ward","Atomic one-copy transfer")
	check(V.equip(d,T.JACKET,"ward","") and V.equipped(d,T.JACKET).is_empty(),"Unequip retains ownership")
	check(V.equip(d,T.VYRDEN,"ward","copper_ward"),"Unequipped item reusable")
	var finale:=d.duplicate(true);finale.checkpoint="chapter26_complete"
	check(T.actor_unlocked(finale,T.MORDRED) and not V.wearer_available(finale,T.MORDRED) and not V.equip(finale,T.MORDRED,"ward","copper_ward"),"Unlocked finale forms still cannot equip non-applicable optional gear")
	check(V.wearer_available(d,T.DRAGON) and V.wearer_available(d,T.JACKET) and V.wearer_available(d,T.VYRDEN) and not V.wearer_available(d,T.BINDER),"Only unlocked active optional fighters wear gear")
	# Actual Tremor completion, paid exactly once even if the UI repeats hook.
	d.day+=1;offered=A.next_event(d,"tremors");A.complete(d,"tremors",offered.id)
	var marks:=V.balance(d)
	check(V.award_outing(d) and V.balance(d)==marks+10 and not V.award_outing(d),"10 marks per actual postacceptance Tremor, idempotent")
	check(V.state(d).paid_through==A.completed(d,"tremors"),"Paid-through count committed")
	before=d.duplicate(true)
	for id in V.ENCOUNTERS:
		check(not V.encounter(d,id,true).is_empty(),"Archive record accessible "+id)
		check(not V.record_victory(d,id),"Replay cannot grant duplicate checkpoint")
	check(before==d,"All archive accesses read-only")
	var street_before:=int(d.street_savings)
	check(S.write(d),"Write final state")
	var loaded:=S.read()
	check(V.valid_state(loaded) and V.state(loaded).owned==V.state(d).owned and V.balance(loaded)==V.balance(d),"Inventory/wallet persisted")
	check(V.equipped(loaded,T.VYRDEN)[0].id=="copper_ward" and int(loaded.street_savings)==street_before,"Equipment persisted, Clover savings unchanged")
	for raw in [
		[],{"accepted":true,"paid_through":-1},
		{"accepted":true,"visited":true,"wins":["gnome_wardens"]},
		{"accepted":true,"visited":true,"marks":-1},
		{"accepted":true,"completed":true},
		{"accepted":true,"owned":["copper_ward"]},
		{"accepted":true,"visited":true,"clues":["bogus"]},
		{"accepted":true,"marks":10000001}
	]:
		var bad:=d.duplicate(true);bad[V.KEY]=raw
		check(not V.valid_state(bad) and not S.write(bad),"Malformed state rejected")
	var unsupported:=d.duplicate(true);unsupported[V.KEY].equipped={"clover":{"ward":"copper_ward"}}
	check(not V.valid_state(unsupported) and not S.write(unsupported),"Non-applicable former human variant rejected even in malformed state")
	var duplicate:=d.duplicate(true);duplicate[V.KEY].equipped[T.JACKET]={"ward":"copper_ward"}
	check(not V.valid_state(duplicate) and not S.write(duplicate),"Unique item cannot be worn twice even in malformed save")
	check(V.balance(S.read())==V.balance(d),"Failed writes preserve last good save")
	# Exercise every newly stocked item through the same validated transaction
	# path used by shop and transfer. Work on a high-progress copy.
	var expansion:=d.duplicate(true)
	expansion.adventures.tremors=20
	expansion.adventures.tremor_cursor=20
	expansion[V.KEY].marks=1000
	for row in V.shop_items(expansion).slice(V.ORIGINAL_ITEM_COUNT):
		var id:String=row.id
		var funds:=V.balance(expansion)
		check(row.available and V.buy(expansion,id) and V.balance(expansion)==funds-int(row.price),"Expansion purchase "+id)
		check(not V.buy(expansion,id) and V.equip(expansion,T.DRAGON,row.slot,id),"Equip unique expansion item "+id)
		check(V.equip(expansion,T.JACKET,row.slot,id) and V.valid_state(expansion),"Transfer expansion item "+id)
		check(V.equipped(expansion,T.JACKET).any(func(gear):return gear.id==id),"Transferred gear visible "+id)
	check(S.write(expansion) and V.state(S.read()).owned==V.state(expansion).owned,"Expanded inventory persisted")

	check(FileAccess.get_file_as_string(Love.SAVE_PATH)==love_before,"Love Beyond save untouched")
	print("RELIC VAULT STATE: invitation, all checkpoints, mimic decisions, reward, economy, 20 items, transfer, archive; failures ",failures)
	quit(0 if failures==0 else 1)
