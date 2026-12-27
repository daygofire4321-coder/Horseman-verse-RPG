extends SceneTree
const R:=preload("res://scripts/core/shared_roster.gd")
const P:=preload("res://scripts/core/cross_team_presets.gd")
const L:=preload("res://scripts/core/save_store.gd")
const B:=preload("res://scripts/blades/blades_save.gd")
const S:=preload("res://scripts/core/save_slots.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
	if not ok:failures+=1;push_error(msg)
func _initialize():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(2);return
	var love:=L.new_save()
	var blades:=B.initial()
	var fresh:=R.catalog(love,blades)
	check(fresh.size()==27,"All 27 catalog entries")
	check(R.unlocked_rows(fresh).size()==2,"Fresh profile starts with two protagonists")
	check(not R.validate_team(fresh,["blades/calysta"]),"No early Blades unlock")
	check(not R.validate_team(fresh,["love/asmodeus","love/asmodeus"]),"No duplicate character slot")
	check(not R.validate_team(fresh,[]),"No empty team")
	love.campaigns["love_beyond"]={"opening_parts_completed":17,"arc1_story_flags":{"azazel_roster_unlocked":true,"azrael_roster_unlocked":true,"secret_michael":true,"secret_uriel":true,"bounty_devotee_recruited":true},"wyvern_companion":{"adopted":true,"feeds":14,"name":"Bramble"}}
	blades.checkpoint="chapter26_complete"
	blades.flags={"chapter26_complete":true,"blades_epilogue_seen":true}
	blades.tremor_binder={"recruited":true}
	var roster:=R.catalog(love,blades)
	var ids:Array=[]
	for r in R.unlocked_rows(roster):ids.append(r.id)
	print("UNLOCKED: ",ids)
	check(ids.size()==27,"All unlock conditions expose all entries")
	var team:=["blades/clover_dragon","blades/calysta_jacket","blades/vyrden"]
	check(R.validate_team(roster,team),"Team Blades accepted")
	check(R.team_name(roster,team)=="Team Blades","Team name")
	team.reverse()
	check(R.team_name(roster,team)=="Team Blades","Team name order independent")
	check(R.compatible_bonds(love,blades,roster,team).size()==4,"Three pair bonds and trio bond")
	check(R.team_name(roster,["love/asmodeus","blades/clover","blades/calysta"])=="Team Blond Girl and Edgelords","Mixed named team")
	check(R.compatible_bonds(love,blades,roster,["love/asmodeus","love/haniel","blades/clover"]).has("Eclipse of Heaven and Hell"),"Native Love Beyond bond preserved in mixed team")
	check(R.compatible_bonds(love,blades,roster,["blades/clover_corrupted","blades/calysta_excalibur","blades/vyrden_staffless"]).is_empty(),"Finale forms do not fabricate Bonds")
	check(R.unlocked_rows(R.catalog(love,blades,false,true)).size()==15,"Blocked Love save is not used for unlocks")
	check(R.unlocked_rows(R.catalog(love,blades,true,false)).size()==12,"Blocked Blades save is not used for unlocks")
	check(P.save_preset(0,"Trio",team,roster),"Save preset")
	check(P.read().presets[0].members==team and P.read().presets[0].name=="Trio","Roundtrip")
	check(S.select(2),"Switch profile")
	check(P.read().presets[0].members.is_empty(),"Profiles isolated")
	check(not P.save_preset(0,"Locked",team,fresh),"Reject locked roster at write")
	check(S.select(1),"Return profile")
	check(P.read().presets[0].members==team,"Original preset remains")
	check(R.safe_team(fresh,team).is_empty(),"Saved preset cannot bypass relock")
	check(not FileAccess.file_exists(L.SAVE_PATH) and not FileAccess.file_exists(B.PATH),"Presets never touch campaign saves")
	print("SHARED ROSTER ",roster.size()," entries, failures ",failures)
	quit(0 if failures==0 else 1)
