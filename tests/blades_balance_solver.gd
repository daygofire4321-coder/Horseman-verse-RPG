extends RefCounted
## Exact-state search over the real solo battle simulator. A lower HP state
## may gain a low-health passive that a healthier state cannot use; retain
## both. Merge only identical future-relevant states at the same turn phase.
const B:=preload("res://scripts/blades/story_battle.gd")
static func snapshot(b:B)->Dictionary:
	return {
		"hp":b.hp,"target":b.target_hp,"g":b.gauge,"active":b.active_turns,
		"turn":b.turn,"cd":b.cooldowns.duplicate(true),"spent":b.abilities.spent.duplicate(true),
		"helmet":b.helmet_intact,"reflected":b.finale_reflected,"status":b.finale_status.duplicate(true),
	}
static func restore(b:B,s:Dictionary)->void:
	b.hp=s.hp;b.target_hp=s.target;b.gauge=s.g;b.active_turns=s.active;b.turn=s.turn
	b.cooldowns=s.cd.duplicate(true);b.abilities.spent=s.spent.duplicate(true);b.abilities.events.clear()
	b.helmet_intact=s.helmet;b.helmet_just_broke=false
	b.finale_reflected=s.reflected;b.finale_status=s.status.duplicate(true);b.finale_last_spell.clear()
	b.finale_poison_hit=0;b.last_damage=0;b.last_counter=0;b.result="";b.message=""
static func _gcd(a:int,b:int)->int:
	while b!=0:
		var r:=a%b;a=b;b=r
	return a
static func period_for(b:B)->int:
	# Authored Arthur alternates attacks. Morgan holdouts and finale spells
	# use absolute turns rather than a repeating phase.
	if b.outcome!="win" or b.is_finale_holdout():return 0
	var period:=2 if b.fighter=="arthur" else 1
	for entries in b.abilities.profiles.values():
		for ability in entries:
			if ability.trigger=="atk_period":
				var p:=maxi(1,int(ability.period))
				period=roundi(float(period*p)/_gcd(period,p))
	return period
static func _sorted_dict(d:Dictionary)->Array:
	var keys:=d.keys();keys.sort()
	var result:Array=[]
	for key in keys:result.append([key,d[key]])
	return result
static func state_key(s:Dictionary,period:int)->String:
	return JSON.stringify([s.hp,s.target,s.g,s.active,s.turn if period==0 else int(s.turn)%period,_sorted_dict(s.cd),_sorted_dict(s.spent),s.helmet,s.reflected,_sorted_dict(s.status)])
static func best_route(spec:Dictionary,difficulty:String)->Dictionary:
	var b:=B.new()
	if not b.configure(spec,difficulty) or b.is_duet():return {}
	var initial:=snapshot(b)
	var period:=period_for(b)
	var frontier:Array=[{"s":initial,"path":[]}]
	var seen:Dictionary={state_key(initial,period):true}
	var best:Dictionary={}
	var can_heal:=false
	for ability in b.abilities.profiles.get(b.fighter,[]):
		if ability.trigger=="heal_low_once":can_heal=true
	for depth in 32:
		var next:Array=[]
		for node in frontier:
			# Without an encounter-local healing passive, HP can only fall.
			# This bounds search without merging HP-dependent states.
			if not can_heal and not best.is_empty() and (int(node.s.hp)<int(best.hp) or (int(node.s.hp)==int(best.hp) and node.path.size()+1>=int(best.turns))):continue
			restore(b,node.s)
			var actions:Array=["strike","guard"]
			if b.can_activate():actions.append("activate")
			for m in b.known_moves:
				if b.can_use(m):actions.append(m)
			for action in actions:
				restore(b,node.s)
				if b.act(action).is_empty():continue
				var path:Array=node.path.duplicate();path.append(action)
				if b.success():
					if best.is_empty() or b.hp>int(best.hp) or (b.hp==int(best.hp) and path.size()<int(best.turns)):
						best={"hp":b.hp,"turns":path.size(),"path":path}
						if b.hp==b.max_hp:return best
					continue
				if b.finished():continue
				var state:=snapshot(b)
				var key:=state_key(state,period)
				if seen.has(key):continue
				seen[key]=true;next.append({"s":state,"path":path})
		if next.is_empty():break
		frontier=next
	return best
