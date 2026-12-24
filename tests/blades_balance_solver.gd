extends RefCounted
## Deterministic health-dominance search over the real solo battle simulator.
## Same enemy HP, gauge, form and cooldowns: a lower player HP state cannot
## outperform the healthier one. Never invent a damage formula in tests.
const B:=preload("res://scripts/blades/story_battle.gd")
static func snapshot(b:B)->Dictionary:
	return {"hp":b.hp,"target":b.target_hp,"g":b.gauge,"active":b.active_turns,"turn":b.turn,"cd":b.cooldowns.duplicate(true)}
static func restore(b:B,s:Dictionary)->void:
	b.hp=s.hp;b.target_hp=s.target;b.gauge=s.g;b.active_turns=s.active;b.turn=s.turn;b.cooldowns=s.cd.duplicate(true);b.result="";b.message=""
static func best_route(spec:Dictionary,difficulty:String)->Dictionary:
	var b:=B.new()
	if not b.configure(spec,difficulty) or b.is_hydra():return {}
	var frontier:Array=[{"s":snapshot(b),"path":[]}]
	var seen:Dictionary={}
	var best:Dictionary={}
	for depth in 32:
		var next:Array=[]
		for node in frontier:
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
					continue
				if b.finished():continue
				var state:=snapshot(b)
				var key:="%d/%d/%d/%s" % [state.target,state.g,state.active,str(state.cd)]
				if int(seen.get(key,-1))>=int(state.hp):continue
				seen[key]=state.hp;next.append({"s":state,"path":path})
		if next.is_empty():break
		frontier=next
	return best
