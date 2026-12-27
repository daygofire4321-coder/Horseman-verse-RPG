extends RefCounted
## A noncanonical mixed-party encounter. Both native campaigns remain read-only.
## This is also the common combat surface for future arena and replay adapters.
const R:=preload("res://scripts/core/shared_roster.gd")
const CR:=preload("res://scripts/core/cross_battle_roster.gd")
const LA:=preload("res://scripts/core/love_abilities.gd")
const BA:=preload("res://scripts/blades/passive_abilities.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const STAGES:=["Bandit Skirmish","Tremor Pack","Tarasque Trial"]
const MODES:={"story":Vector2(.78,.7),"normal":Vector2(1,1),"hard":Vector2(1.15,1.17),"nightmare":Vector2(1.30,1.36)}
var fighters:Dictionary={}
var team:Array=[]
var foes:Array[Dictionary]=[]
var bonds:Array[Dictionary]=[]
var blade_passives:=BA.new()
var ready:Array=[]
var round_number:=1
var outcome:=""
var log_text:=""
var notes:Array=[]
var last:Dictionary={}
var difficulty:="normal"
var stage:=0
var marks:Dictionary={}
var cover:Dictionary={}
var cover_awarded:Dictionary={}
var next_command:Dictionary={}
var observed:Dictionary={}
var damage_totals:Dictionary={}
var heal_totals:Dictionary={}
var hits_taken:Dictionary={}
var actions:Dictionary={}
var blocked_totals:Dictionary={}

func configure(love:Dictionary,blades:Dictionary,members:Array,mode:="normal",encounter:=0,love_valid:=true,blades_valid:=true,benchmark_level:=0)->bool:
	fighters=CR.project(love,blades,members,love_valid,blades_valid,benchmark_level)
	if fighters.is_empty() or not MODES.has(mode) or encounter<0 or encounter>=STAGES.size():return false
	team=members.duplicate();difficulty=mode;stage=encounter
	damage_totals.clear();heal_totals.clear();hits_taken.clear();actions.clear();blocked_totals.clear();cover_awarded.clear()
	bonds=CR.bonds(love,blades,R.catalog(love,blades,love_valid,blades_valid),members)
	blade_passives.configure([],{},mode)
	for key in team:
		var u:Dictionary=fighters[key]
		if u.source=="blades":
			blade_passives.profiles[key]=BA.player_slots(u.id)
			blade_passives.equip(key,u.equipment)
		damage_totals[key]=0;heal_totals[key]=0;hits_taken[key]=0;actions[key]=0;blocked_totals[key]=0
	var total_level:=0
	for u in fighters.values():total_level+=int(u.level)
	var lv:=float(total_level)/team.size()
	var factor:Vector2=MODES[mode]
	var count:=team.size()
	foes.clear()
	match encounter:
		0:
			for i in count:
				var source:String=["bandit_club","bandit_dagger","bandit_shield"][i]
				_add_foe(source,["Bandit","Knife Outlaw","Shield Bandit"][i],"love",roundi((66+lv*8)*factor.x),roundi((12+lv*1.2)*factor.y),2 if i==2 else 0)
		1:
			for i in count:
				var source:String=["tremor_basilisk","tremor_griffin","tremor_manticore"][i]
				_add_foe(source,["Basilisk","Griffin","Manticore"][i],"blades",roundi((83+lv*9)*factor.x),roundi((15+lv*1.25)*factor.y),1)
		2:
			_add_foe("tremor_tarasque","Tarasque","blades",roundi((115+lv*15)*count*factor.x),roundi((21+lv*1.8)*factor.y),3)
	round_number=1;outcome="";last={};marks.clear();cover.clear();next_command.clear();observed.clear()
	log_text="Practice echoes. No rewards or changes to campaign progress."
	_begin_round()
	return true

func _add_foe(id:String,title:String,source:String,hp:int,power:int,armor:int)->void:
	var key:="enemy/%d" % foes.size()
	foes.append({"key":key,"id":id,"name":title,"source":source,"hp":hp,"max_hp":hp,"power":power,"armor":armor,"passive_spent":{},"weaken_percent":0,"scorch":0,"expose":0,"expose_percent":0})
	if source=="blades":blade_passives.profiles[key]=BA.enemy_slots({"enemy_sprite":id})

func alive(key:String)->bool:
	return fighters.has(key) and int(fighters[key].hp)>0

func living()->Array:
	return team.filter(func(key):return alive(key))

func enemy_slots()->Array:
	var out:Array=[]
	for i in foes.size():
		if int(foes[i].hp)>0:out.append(i)
	return out

func _begin_round()->void:
	ready=living()
	ready.sort_custom(func(a,b):return int(fighters[a].speed)>int(fighters[b].speed) if int(fighters[a].speed)!=int(fighters[b].speed) else team.find(a)<team.find(b))
	marks.clear()
	var targets:=living()
	if targets.is_empty():outcome="defeat";return
	for i in enemy_slots():
		marks[i]=targets[posmod(round_number-1+i,targets.size())]

func actor()->Dictionary:
	return {} if not outcome.is_empty() or ready.is_empty() else fighters[ready[0]]

func can_activate()->bool:
	var u:=actor()
	return not u.is_empty() and not str(u.mode).is_empty() and int(u.gauge)>=100 and int(u.active)==0

func moves()->Array:
	return actor().get("moves",[])

func reason(m:Dictionary)->String:
	var u:=actor()
	if u.is_empty() or m.is_empty():return "Unavailable"
	if int(u.cooldowns.get(m.id,0))>round_number:return "CD %d" % (int(u.cooldowns[m.id])-round_number)
	if m.get("form")=="blade" and int(u.active)==0:return "Requires mode"
	if m.get("form")=="normal" and int(u.active)>0:return "Normal form"
	if m.id=="binder_observe" and observed.has(u.key):return "Already studied"
	return ""

func move(id:String)->Dictionary:
	for m in moves():
		if m.id==id:return m
	return {}

func targets(m:Dictionary)->Array:
	if not reason(m).is_empty():return []
	match str(m.get("kind","damage")):
		"heal":return living()
		"guard","ward","observe","command":return []
		_:return enemy_slots()

func bond_ready(b:Dictionary)->bool:
	if actor().is_empty() or b.get("used",false) or int(b.gauge)<100 or actor().key not in b.partners:return false
	for key in b.partners:
		if not alive(key) or key not in ready:return false
	return true

func _charge(key:String,amount:int,other:="")->void:
	for b in bonds:
		if b.get("used",false) or key not in b.partners:continue
		if not other.is_empty() and other not in b.partners:continue
		if not b.partners.all(func(id):return alive(id)):continue
		b.gauge=mini(100,int(b.gauge)+(9 if b.id=="trio" and other.is_empty() and amount==20 else amount))

func _note_start()->void:
	notes.clear();blade_passives.begin_action()

func _ctx(u:Dictionary,guarding:=false,covering:=false)->Dictionary:
	return BA.context(int(u.hp),int(u.max_hp),round_number,int(u.get("active",0))>0,guarding,covering)

func _attack(u:Dictionary,power:int,id:String,enemy:=false)->int:
	if power<=0:return 0
	if u.source=="love":return LA.attack(u,power,round_number,id,enemy,notes)
	return blade_passives.attack(u.key,power,_ctx(u))

func _defend(u:Dictionary,power:int,guarded:bool,covering:bool,enemy:=false)->int:
	if power<=0:return 0
	if u.source=="love":return LA.defend(u,power,round_number,guarded,enemy,notes)
	return blade_passives.defend(u.key,power,_ctx(u,guarded,covering))

func _recover(u:Dictionary,enemy:=false)->void:
	if u.source=="love":LA.recover(u,enemy,notes)
	else:u.hp=blade_passives.recover(u.key,int(u.hp),int(u.max_hp),round_number)

func _heal(key:String,value:int,source:String)->int:
	if not alive(key):return 0
	var u:Dictionary=fighters[key]
	var restored:=mini(maxi(0,value),int(u.max_hp)-int(u.hp))
	u.hp+=restored
	if heal_totals.has(source):heal_totals[source]+=restored
	return restored

func _damage(index:int,amount:int,source:String,pierce:=0)->int:
	var foe:Dictionary=foes[index]
	if int(foe.hp)<=0 or amount<=0:return 0
	var raw:=maxi(1,amount-maxi(0,int(foe.armor)-pierce)+int(foe.expose))
	raw=roundi(raw*(1.0+float(foe.expose_percent)/100.0))
	foe.expose=0;foe.expose_percent=0
	if stage==2:
		if round_number%3==2:raw=maxi(1,roundi(raw*.70))
		elif round_number%3==0:raw=roundi(raw*1.35)
	var hit:=mini(int(foe.hp),_defend(foe,raw,false,false,true))
	foe.hp-=hit
	_recover(foe,true)
	if damage_totals.has(source):damage_totals[source]+=hit
	return hit

func _finish_action(keys:Array,activated:=false)->void:
	for key in keys:
		if not ready.has(key):continue
		var u:Dictionary=fighters[key]
		actions[key]+=1
		# Preserve mode through the enemy volley following the last empowered
		# action; expire at the beginning of the next round instead.
		if not activated and int(u.active)>0:
			u.active-=1
			if int(u.active)==0:u["mode_expiring"]=true
		ready.erase(key)
	if enemy_slots().is_empty():outcome="victory";return
	if ready.is_empty():
		_enemy_phase()
		if outcome.is_empty():
			round_number+=1
			_begin_round()

func perform(id:String,target:Variant=null)->bool:
	var u:=actor()
	if u.is_empty():return false
	var key:=str(u.key)
	if id=="activate":
		if not can_activate():return false
		_note_start();u.gauge=0;u.active=2
		last={"actor":key,"id":id,"targets":[]};log_text="%s activates %s for two turns." % [u.name,u.mode]
		_finish_action([key],true);return true
	if id=="cover":
		if not target is String or target==key or not alive(target):return false
		_note_start();cover[target]=key;u.guard=maxf(float(u.guard),.62)
		last={"actor":key,"id":id,"targets":[target]}
		log_text="%s protects %s." % [u.name,fighters[target].name]
		_finish_action([key]);return true
	if id.begins_with("bond:"):return _use_bond(id.substr(5),target)
	var m:=move(id)
	if not reason(m).is_empty():return false
	var kind:=str(m.get("kind","damage"))
	var native:=str(u.source)
	if kind=="heal" and (not target is String or not alive(target)):return false
	if kind not in ["heal","guard","ward","observe","command"] and (not target is int or target not in enemy_slots()):return false
	_note_start()
	var amount:=0
	var impacted:Array=[]
	var power:=int(m.power)
	if kind in ["damage","slow","weaken"]:
		if int(u.active)>0 and m.has("active_power"):power=int(m.active_power)
		if power>0:power+=int(u.level)-1+int(u.get("attack_bonus",0))
		if power>0 and native=="blades" and u.id==T.BINDER and next_command.has(key):
			power+=4;next_command.erase(key)
		elif power>0:
			for binder in next_command.keys():
				if binder!=key and str(fighters[binder].get("companion","")).is_empty():
					power+=4;next_command.erase(binder);break
		power=_attack(u,power,id)
		var indexes:=enemy_slots() if m.get("all_enemies",false) else [target]
		for index in indexes:
			var dealt:=_damage(index,power,key,int(m.get("pierce",0)))
			amount+=dealt;impacted.append(index)
		if not m.get("all_enemies",false):
			var adjacent:=float(m.get("adjacent_splash",0.0))
			if adjacent>0:
				for i in [target-1,target+1]:
					if i in enemy_slots():amount+=_damage(i,maxi(1,roundi(power*adjacent)),key);impacted.append(i)
			elif int(m.get("splash",0))>0:
				for i in enemy_slots():
					if i!=target:amount+=_damage(i,int(m.splash),key);impacted.append(i);break
		if amount>0:
			_charge(key,20)
			if int(m.get("life_steal_percent",0))>0:_heal(key,ceili(amount*float(m.life_steal_percent)/100.0),key)
		for index in indexes:
			var foe:Dictionary=foes[index]
			foe.expose=maxi(int(foe.expose),int(m.get("expose",0)))
			foe.scorch=maxi(int(foe.scorch),int(m.get("scorch",0)))
			foe.weaken_percent=maxi(int(foe.weaken_percent),int(m.get("weaken_percent",0)))
			if kind=="slow" or kind=="weaken":foe.weaken_percent=maxi(int(foe.weaken_percent),25 if kind=="slow" else 20)
	elif kind=="heal":
		if int(m.get("ward_percent",0))>0:fighters[target].ward=maxi(int(fighters[target].ward),int(m.ward_percent))
		else:
			if native=="love":power=LA.heal_power(u,power,false,notes)
			else:power=blade_passives.bonus_healing(key,power,round_number)
			amount=_heal(target,power+int(u.level)-1,key)
			if amount>0 and target!=key:_charge(key,12,target)
		impacted=[target]
	elif kind=="guard":
		u.guard=maxf(float(u.guard),.72 if u.id==T.BINDER else .62)
		u.ward=maxi(int(u.ward),int(m.get("ward_percent",0)))
	elif kind=="ward" or kind=="command":
		for k in living():fighters[k].ward=maxi(int(fighters[k].ward),28 if kind=="ward" else 24)
		if kind=="command":
			next_command[key]=true
			# An unbound Binder guides one ordinary ally without personally attacking.
	elif kind=="observe":
		observed[key]=true
		if not enemy_slots().is_empty():foes[enemy_slots()[0]].expose_percent=15
	else:return false
	if u.source=="blades" and float(m.get("counter",1.0))<1.0:u.guard=maxf(float(u.guard),1.0-float(m.counter))
	if not str(u.mode).is_empty() and int(u.active)==0:u.gauge=mini(100,int(u.gauge)+int(m.get("charge",0)))
	if int(u.active)>0 and T.is_calysta(str(u.id)):u.guard=maxf(float(u.guard),.50)
	if int(m.cooldown)>0:u.cooldowns[id]=round_number+int(m.cooldown)+1
	last={"actor":key,"id":id,"targets":impacted}
	log_text="%s • %s%s" % [u.name,m.name,(" · %d HP" % amount) if amount>0 else ""]
	_finish_action([key]);return true

func _use_bond(id:String,target:Variant)->bool:
	var b:Dictionary={}
	for candidate in bonds:
		if candidate.id==id:b=candidate;break
	if b.is_empty() or not bond_ready(b):return false
	var indexes:=enemy_slots() if b.get("target")=="all" else [target]
	if indexes.is_empty() or not indexes.all(func(i):return i is int and i in enemy_slots()):return false
	_note_start()
	var bonus:=0
	for key in b.partners:bonus+=int(fighters[key].level)-1
	var damage:=0
	for index in indexes:
		damage+=_damage(index,int(b.power)+bonus*2,str(actor().key),int(b.get("pierce",0)))
		var foe:Dictionary=foes[index]
		foe.expose=maxi(int(foe.expose),int(b.get("expose",0)))
		foe.expose_percent=maxi(int(foe.expose_percent),int(b.get("expose_percent",0)))
		foe.weaken_percent=maxi(int(foe.weaken_percent),int(b.get("weaken_percent",0)))
	for key in living():
		var u:Dictionary=fighters[key]
		u.ward=maxi(int(u.ward),int(b.get("ward",0)))
		_heal(key,int(b.get("heal",0))+roundi(int(u.max_hp)*float(b.get("heal_percent",0))/100.0),str(actor().key))
	b.gauge=0;b["used"]=b.native_source=="love" or id=="trio"
	if id=="trio":
		for other in bonds:other.gauge=0
	last={"actor":str(actor().key),"id":"bond:"+id,"targets":indexes,"bond":b.duplicate(true)}
	log_text="%s! %d damage." % [b.name,damage]
	_finish_action(b.partners);return true

func _enemy_phase()->void:
	var lines:Array[String]=[]
	for i in enemy_slots():
		var foe:Dictionary=foes[i]
		if int(foe.scorch)>0:
			foe.hp=maxi(0,int(foe.hp)-int(foe.scorch));foe.scorch=0
			if int(foe.hp)==0:continue
		var alive_now:=living()
		if alive_now.is_empty():break
		var targeted:Variant=marks.get(i,alive_now[0])
		if not alive(targeted):targeted=alive_now[0]
		var attacker_power:=_attack(foe,int(foe.power),"enemy_attack",true)
		attacker_power=roundi(attacker_power*(1.0-float(foe.weaken_percent)/100.0))
		foe.weaken_percent=0
		var targets_now:Array=[targeted]
		if stage==2 and round_number%3==0:targets_now=alive_now
		for original in targets_now:
			if not alive(original):continue
			var victim:=str(cover.get(original,original))
			if not alive(victim):victim=str(original)
			var u:Dictionary=fighters[victim]
			var covering:bool=victim!=original
			var guarded:=float(u.guard)>0.0
			var raw:=attacker_power
			if stage==2 and round_number%3==0:raw=roundi(raw*.80)
			var amount:=maxi(1,raw-int(u.armor))
			var reduction:=maxf(float(u.guard),float(u.ward)/100.0)
			if int(u.get("active",0))>0 or u.get("mode_expiring",false):
				if T.is_calysta(str(u.id)):reduction=maxf(reduction,.50)
			amount=maxi(1,roundi(amount*(1.0-reduction)))
			# The helmet checks the incoming heavy blow before armor reduces it.
			if bool(u.helm) and raw>=45:
				u.helm=false;amount=0;lines.append("%s's helmet shattered!" % u.name)
			else:
				amount=maxi(1,roundi(amount*(1.0-float(u.get("native_reduction",0.0)))))
				amount=_defend(u,amount,guarded,covering)
			var dealt:=mini(int(u.hp),amount)
			u.hp-=dealt;hits_taken[victim]+=dealt;blocked_totals[victim]+=maxi(0,raw-dealt)
			_recover(u)
			if covering:
				var guard_key:=victim+":"+str(original)
				if not cover_awarded.has(guard_key):
					_charge(victim,10,str(original));cover_awarded[guard_key]=true
				if u.source=="blades":u.hp=blade_passives.cover_healing(victim,int(u.hp),int(u.max_hp),round_number)
				for equipment in u.equipment:
					if not equipment is Dictionary or str(equipment.get("id",""))!="vanguards_insignia" or u.passive_spent.has("vanguard_cross"):continue
					if alive(original):
						u.passive_spent["vanguard_cross"]=true
						_heal(str(original),ceili(float(fighters[original].max_hp)*.05),victim)
			lines.append("%s hits %s for %d." % [foe.name,u.name,dealt])
	for key in team:
		fighters[key].guard=0.0;fighters[key].ward=0;fighters[key].erase("mode_expiring")
	cover.clear();cover_awarded.clear()
	if not lines.is_empty():log_text+="\n"+" ".join(lines)
	if living().is_empty():outcome="defeat"
	elif enemy_slots().is_empty():outcome="victory"
	elif round_number>=40:outcome="draw"
