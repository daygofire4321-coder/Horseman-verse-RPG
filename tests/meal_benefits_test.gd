extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/core/save_store.gd")
const Home:=preload("res://scripts/core/homestead_life.gd")
const Food:=preload("res://scripts/core/household_food.gd")
const Cook:=preload("res://scripts/core/cooking.gd")
const Garden:=preload("res://scripts/core/ingredient_garden.gd")
const Meals:=preload("res://scripts/core/meal_catalog.gd")
const Battle:=preload("res://scripts/core/party_battle_engine.gd")
const Duel:=preload("res://scripts/core/duel_engine.gd")
const Adventure:=preload("res://scripts/core/field_adventure.gd")
var fails:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,note:String):
	if not ok:fails+=1;push_error(note)
func fixture()->Dictionary:
	var d:=Save.new_save()
	d.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":100},"home_projects":{"stage":6},"household_food":{"food":20,"hunger":95},
		"progression":{"asmodeus":{"hp":50,"max_hp":100,"level":3},"haniel":{"hp":95,"max_hp":100,"level":3},"alric":{"hp":40,"max_hp":100}},
		"interludes":{"homestead_asmodeus":{"hp":50,"max_hp":100,"gardening_sessions":3},"homestead_haniel":{"hp":95,"max_hp":100,"woodwork_sessions":12}}}
	var r:=Garden.read(d)
	for id in Garden.CROPS:r.discovered[id]=true;r.produce[id]=10
	Garden.put(d,r)
	var Fish:=preload("res://scripts/core/fishing.gd")
	var fish:=Fish.read(d)
	for id in Fish.FISH:fish.journal[id]=1;fish.basket[id]=2
	Fish.put(d,fish)
	return d
func profile_for(id:String,include_hunger:bool=false)->Dictionary:
	var data:=Home.cook(fixture(),id,0)
	var profile:Dictionary={}
	Food.apply_profile(profile,Food.read(data),include_hunger)
	return profile
func sheets()->Dictionary:
	var r:Dictionary={}
	for id in ["asmodeus","haniel","alric"]:
		r[id]={"id":id,"name":id,"hp":100,"max_hp":100,"attack":20,"defense":20,"speed":20 if id!="alric" else 21,"moves":[{"id":"hit","name":"Hit","kind":"damage","power":20},{"id":"guard","name":"Guard","kind":"guard","power":0}]}
	return r
func foe(rule:String="")->Dictionary:
	return {"id":"dummy","name":"Dummy","max_hp":600,"ai":{"damage":20},"boss_rule":rule}
func battle(profile:Dictionary={},rule:String="")->RefCounted:
	var b:=Battle.new()
	b.setup(["asmodeus"],["haniel","alric"],sheets(),[foe(rule)],profile)
	return b
func core():
	var d:=fixture()
	for id:String in Meals.MEALS:
		var e:=Meals.benefit(id);var saved:=Home.cook(d,id,0)
		var ledger:=Food.read(saved)
		var p:Dictionary={}
		Food.apply_profile(p,ledger,false)
		var count:=0
		for k in ["household_damage_bonus","household_defense_bonus","household_speed_bonus","household_slow_resistance"]:
			if int(p[k])>0:count+=1
		check(count==(0 if e.kind=="heal" else 1),"only one tactical bonus "+id)
		saved.campaigns.love_beyond["adventures"]={"day":1}
		Food.apply_profile(p,Food.read(saved),false)
		check(int(p.household_damage_bonus)+int(p.household_defense_bonus)+int(p.household_speed_bonus)+int(p.household_slow_resistance)==0,"expires dawn "+id)
	var basic:=battle()
	var attack:=battle(profile_for("pepper_boar"))
	basic.use_move("hit",0);attack.use_move("hit",0)
	check(int(basic.enemies[0].hp)-int(attack.enemies[0].hp)==2,"Meat actually increases damage")
	var defensive:=battle(profile_for("plantain_curry"))
	defensive.use_move("hit",0)
	check(int(defensive.allies[0].hp)-int(basic.allies[0].hp)==2,"Garden defense actually reduces received damage")
	var speed:=Battle.new();speed.setup(["asmodeus","haniel","alric"],[],sheets(),[foe()],profile_for("fire_breadfruit"))
	check(speed.order==["asmodeus","haniel","alric"] and speed.effective_speed(speed.allies[2])==21,"Grilled meal changes initiative of couple only")
	var slow_base:=battle({},"azrael_gravity")
	var slow_tea:=battle(profile_for("ginger_tea"),"azrael_gravity")
	slow_base.use_move("hit",0);slow_tea.use_move("hit",0)
	check(int(slow_base.allies[0].boss_slow_penalty)==10 and int(slow_tea.allies[0].boss_slow_penalty)==8,"Tea softens actual gravity slow without immunizing")
	var copy:=Adventure.capture(slow_tea);var restored:=Battle.new();Adventure.restore(restored,copy)
	check(restored.household_slow_resistance==25 and int(restored.allies[0].boss_slow_penalty)==8,"Battle snapshot restores effect")
	for k in ["household_defense_bonus","household_speed_bonus","household_slow_resistance"]:copy.erase(k)
	Adventure.restore(restored,copy);check(restored.household_slow_resistance==0 and restored.household_defense_bonus==0,"Old snapshot defaults safe")
	var duel_a:=Duel.new();var duel_b:=Duel.new()
	var hunt:Dictionary={"story_part":9,"balanced_hunt":true,"player_level":3}
	var with_def:=hunt.duplicate();with_def.merge(profile_for("plantain_curry"),true)
	duel_a.setup(sheets().asmodeus,foe(),hunt);duel_b.setup(sheets().asmodeus,foe(),with_def)
	duel_a.take_turn("hit");duel_b.take_turn("hit")
	check(duel_b.player_hp-duel_a.player_hp==2,"Defense also works in real solo hunt rules")
	var dessert:=Home.cook(d,"mango_sorbet",0);var l:=Home.love(dessert)
	check(int(l.progression.asmodeus.hp)==62 and int(l.progression.haniel.hp)==100 and int(l.progression.alric.hp)==40,"Dessert heal two living leads only, caps HP")
	check(int(l.interludes.homestead_asmodeus.hp)==62 and int(l.interludes.homestead_haniel.hp)==100,"Routine healing mirrors progression")
	check(Home.cook(dessert,"mango_sorbet",0).is_empty(),"No repeated dessert healing")
	var ko:=fixture();ko.campaigns.love_beyond.progression.haniel.hp=0;ko.campaigns.love_beyond.interludes.homestead_haniel.hp=0
	var healed:=Home.cook(ko,"papaya_cream",0)
	check(int(Home.love(healed).progression.haniel.hp)==0,"Dessert cannot revive")
	print("Tactical damage/defense/speed/Slow, snapshots, expiration, solo hunt and dessert checks")
func settle(n:int=6):
	for i in n:await process_frame
func ui():
	check(Save.write_save(fixture()),"Seed save")
	var g=Game.instantiate();root.add_child(g);g.selected_campaign="love_beyond";g._enter_homestead("asmodeus");await settle()
	var hp:int=g.interlude_engine.state.hp
	var actions:int=g.interlude_engine.state.actions_left
	var haniel_before:Dictionary=Home.love(g.save_data).progression.haniel.duplicate(true)
	var haniel_expected:=mini(int(haniel_before.max_hp),int(haniel_before.hp)+12)
	g._home_cook("mango_sorbet",Home.day(g.save_data));await settle()
	check(g.interlude_engine.state.hp==mini(int(g.interlude_engine.state.max_hp),hp+12),"Real live dessert HP")
	check(g.interlude_engine.state.actions_left==actions,"No daily action spent")
	check(int(Home.love(Save.load_save()).progression.asmodeus.hp)==int(g.interlude_engine.state.hp),"Dessert saved HP")
	check(int(Home.love(Save.load_save()).progression.haniel.hp)==haniel_expected,"Other lead recovered durably")
	g._enter_homestead("haniel");await settle()
	check(g.interlude_engine.state.hp==haniel_expected,"Switch POV preserves recovered HP")
	g.balance_region="practice"
	check(not g._battle_difficulty_with_progress(3).has("household_defense_bonus"),"Practice no meal modifier")
	g.save_data=Home.cook(fixture(),"plantain_curry",0);g.balance_region="homestead"
	check(int(g._battle_difficulty_with_progress(3).get("household_defense_bonus",0))==2,"Real profile gets garden defense")
	g.free()
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	core();await ui()
	print("MEAL BENEFITS failures: ",fails)
	quit(1 if fails else 0)
