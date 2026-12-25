extends RefCounted
## Game-exclusive optional Blades quest, with every mutation made to the caller's copy.
const T:=preload("res://scripts/blades/techniques.gd")
const A:=preload("res://scripts/blades/adventures.gd")
const KEY:="clover_mystery"
const TITLE:="A Clover Too Many"
const LEVEL:=6
const REQUIRED_TREMORS:=3
const REWARD_ID:="doppelgangers_mirror"
const REWARD_NAME:="Doppelgänger's Mirror"
const LOCATION:="investigation_clover_mystery"
const INTRO:=[
	{
		"speaker": "Narrator",
		"text": "Reports of a familiar black-haired swordsman have spread through the streets. The problem is not that criminals have been attacked; it is where and how often."
	},
	{
		"speaker": "Calysta",
		"text": "Clover going after criminals again? That doesn't sound especially surprising.",
		"portrait": "calysta_jacket_concerned"
	},
	{
		"speaker": "Narrator",
		"text": "Witnesses place the swordsman in two distant streets within minutes. One even says he stopped to make small talk."
	},
	{
		"speaker": "Calysta",
		"text": "Okay, NOW that's suspicious!",
		"portrait": "calysta_jacket_determined"
	},
	{
		"speaker": "Vyrden",
		"text": "Perhaps we ought to distinguish a person's reputation from the person themselves.",
		"portrait": "vyrden_thoughtful"
	},
	{
		"speaker": "Calysta",
		"text": "I'll get to the bottom of this!",
		"portrait": "calysta_jacket_concerned"
	}
]
const CLUES:=[
	{
		"title": "Interview the market witness",
		"lines": [
			{
				"speaker": "Witness",
				"text": "Black hair, strange eyes, wings. He asked me how my day was going, and smiled."
			},
			{
				"speaker": "Calysta",
				"text": "HE MADE SMALL TALK?!",
				"portrait": "calysta_jacket_concerned"
			},
			{
				"speaker": "Vyrden",
				"text": "A polite conversation would not by itself be evidence against him. Though I understand your concern.",
				"portrait": "vyrden_amused"
			}
		]
	},
	{
		"title": "Examine the blade marks",
		"lines": [
			{
				"speaker": "Narrator",
				"text": "A blade has cut deeply into a wall of the alley. The marks look like Gram's shape, but no black flame or familiar magic remains."
			},
			{
				"speaker": "Vyrden",
				"text": "The weapon's shape is not the same thing as its magical presence.",
				"portrait": "vyrden_serene"
			},
			{
				"speaker": "Calysta",
				"text": "So someone could copy how Gram looks without actually having Gram!",
				"portrait": "calysta_jacket_concerned"
			}
		]
	},
	{
		"title": "Compare the reported sightings",
		"lines": [
			{
				"speaker": "Narrator",
				"text": "One witness saw Clover by the market; another reports an attack across town at almost the same time."
			},
			{
				"speaker": "Calysta",
				"text": "Unless he suddenly learned to teleport...",
				"portrait": "calysta_jacket_concerned"
			},
			{
				"speaker": "Vyrden",
				"text": "Then we might consider two people rather than one exceptionally punctual traveler.",
				"portrait": "vyrden_serene"
			}
		]
	},
	{
		"title": "Check the hideout's testimony",
		"lines": [
			{
				"speaker": "Criminal",
				"text": "He knew which gang we were in. Asked if we had heard of him. He seemed satisfied when we said everyone had."
			},
			{
				"speaker": "Calysta",
				"text": "Clover knows he's intimidating, but he doesn't need to advertise it.",
				"portrait": "calysta_jacket_concerned"
			},
			{
				"speaker": "Vyrden",
				"text": "An imitator might know his reputation without knowing what drives him.",
				"portrait": "vyrden_serene"
			}
		]
	}
]
const QUESTIONS:=[
	"His siblings",
	"Why he fought criminals",
	"His relationship with Calysta",
	"His relationship with Vyrden",
	"Gram's personality",
	"Compare their swords",
	"His favorite color"
]
const QA:=[
	[
		"What are your siblings' names, and what's a game they play?",
		"Annie and Stephen. Old Maid. Why are you asking me this?",
		"Annie and Stephen, obviously. Cards, wasn't it?"
	],
	[
		"Why did you originally start cleaning up the streets?",
		"To get enough money to get my siblings somewhere better. You know that.",
		"To keep criminals off the streets. And earn some money for my family."
	],
	[
		"What do you think of my heroic ideals?",
		"They're ridiculous. But... at least you actually mean them. Don't make me say it again.",
		"You're ridiculously idealistic, and you never stop talking."
	],
	[
		"What do you think of Vyrden?",
		"He's a damn moonman who could END THIS RIGHT NOW.",
		"He's a strange mage. Pretty useful in a fight."
	],
	[
		"What is Gram like when you disagree?",
		"Arrogant. He can be a pain in my ass even when he means well.",
		"A powerful blade. It obeys when I tell it what to do."
	],
	[
		"Hold out your swords. Don't attack anyone.",
		"Fine. Gram's not a prop, Calysta.",
		"Look, they're identical! What else could you possibly need?"
	],
	[
		"What's your favorite color?",
		"WHAT DOES THAT HAVE TO DO WITH ANYTHING?!",
		"Black. Obviously. Are we finally done?"
	]
]
const ENDING:=[
	{
		"speaker": "Clover",
		"text": "You knew.",
		"portrait": "clover_dragon_concerned"
	},
	{
		"speaker": "Vyrden",
		"text": "Yes.",
		"portrait": "vyrden_serene"
	},
	{
		"speaker": "Clover",
		"text": "THE WHOLE TIME?!",
		"portrait": "clover_dragon_furious"
	},
	{
		"speaker": "Vyrden",
		"text": "More or less.",
		"portrait": "vyrden_amused"
	},
	{
		"speaker": "Clover",
		"text": "WHY DIDN'T YOU SAY SOMETHING?!",
		"portrait": "clover_dragon_angry"
	},
	{
		"speaker": "Vyrden",
		"text": "I thought it might be a valuable exercise in observation.",
		"portrait": "vyrden_serene"
	},
	{
		"speaker": "Calysta",
		"text": "I LEARNED SO MUCH!",
		"portrait": "calysta_jacket_confident"
	},
	{
		"speaker": "Clover",
		"text": "I'M SURROUNDED BY IDIOTS!",
		"portrait": "clover_dragon_furious"
	},
	{
		"speaker": "Vyrden",
		"text": "May peace find you, Clover.",
		"portrait": "vyrden_serene"
	},
	{
		"speaker": "Clover",
		"text": "DON'T YOU FUCKING START.",
		"portrait": "clover_dragon_furious"
	},
	{
		"speaker": "Narrator",
		"text": "The trio returns to its usual activities. A small enchanted mirror, the Doppelgänger's Mirror, is all that remains of the shapeshifter's disguise."
	}
]

static func _default()->Dictionary:
	return {"accepted":false,"clues":[],"confronted":false,"real_side":-1,"questions":[],"hints":0,"accusation":-1,"duel_result":"","won":false,"completed":false}

static func available(data:Dictionary)->bool:
	return T.actor_unlocked(data,T.VYRDEN) and A.completed(data,"tremors")>=REQUIRED_TREMORS

static func _integer(value:Variant,lo:int,hi:int)->bool:
	return (value is int or value is float) and is_finite(float(value)) and value==floor(value) and value>=lo and value<=hi

static func _index_list(value:Variant,limit:int)->bool:
	if not value is Array or value.size()>limit:return false
	var seen:Dictionary={}
	for index in value:
		if not _integer(index,0,limit-1) or seen.has(int(index)):return false
		seen[int(index)]=true
	return true

static func valid_state(data:Dictionary)->bool:
	if not data.has(KEY):return true
	var raw:Variant=data[KEY]
	if not raw is Dictionary or raw.size()!=_default().size():return false
	for key in _default():
		if not raw.has(key):return false
	for k in ["accepted","confronted","won","completed"]:
		if not raw[k] is bool:return false
	if not _index_list(raw.clues,CLUES.size()) or not _index_list(raw.questions,QUESTIONS.size()):return false
	if not _integer(raw.real_side,-1,1) or not _integer(raw.hints,0,3) or not _integer(raw.accusation,-1,1):return false
	if not raw.duel_result is String or raw.duel_result not in ["","win","loss","withdraw"]:return false
	if not raw.accepted:return raw==_default()
	if not available(data) or int(raw.real_side)<0:return false
	if not raw.confronted and (not raw.questions.is_empty() or raw.hints!=0 or raw.accusation!=-1):return false
	if not raw.duel_result.is_empty() and (raw.accusation<0 or raw.accusation!=raw.real_side):return false
	if raw.won and (raw.accusation<0 or (raw.accusation==raw.real_side and raw.duel_result.is_empty())):return false
	if raw.completed and not raw.won:return false
	return true

static func state(data:Dictionary)->Dictionary:
	if not data.has(KEY) or not valid_state(data):return _default()
	var result:Dictionary=data[KEY].duplicate(true)
	for key in ["real_side","hints","accusation"]:result[key]=int(result[key])
	for key in ["clues","questions"]:
		for index in result[key].size():result[key][index]=int(result[key][index])
	return result

static func _commit(data:Dictionary,s:Dictionary)->void:
	data[KEY]=s

static func accept(data:Dictionary)->bool:
	if not available(data) or not valid_state(data) or state(data).accepted:return false
	var s:=_default()
	var seed:=int(data.get("adventures",{}).get("seed",A.LEGACY_SEED))
	# Fix the side once rather than reshuffling with UI visits or save reads.
	s.real_side=posmod(seed+int(data.get("day",1)),2)
	s.accepted=true;_commit(data,s);return true

static func examine(data:Dictionary,index:int)->bool:
	if not valid_state(data) or index<0 or index>=CLUES.size():return false
	var s:=state(data)
	if not s.accepted or s.accusation>=0 or index in s.clues:return false
	s.clues.append(index);_commit(data,s);return true

static func confront(data:Dictionary)->bool:
	if not valid_state(data):return false
	var s:=state(data)
	if not s.accepted or s.confronted:return false
	s.confronted=true;_commit(data,s);return true

static func _speaker(side:int)->String:
	return "Clover A" if side==0 else "Clover B"

static func _line(speaker:String,message:String,portrait:="")->Dictionary:
	var l:Dictionary={"speaker":speaker,"text":message}
	if not portrait.is_empty():l.portrait=portrait
	return l

static func confrontation_lines(data:Dictionary)->Array:
	var s:=state(data)
	if not s.accepted:return []
	var real:=int(s.real_side)
	return [
		_line("Narrator","Two identical Clovers stand in the alley, arguing. Both appear to carry Gram."),
		_line(_speaker(real),"Would you stop looking like me?!","clover_dragon_angry"),
		_line(_speaker(1-real),"You're the one copying ME!","clover_dragon_angry"),
		_line("Calysta","Hold it! I'm going to figure out which one of you is real.","calysta_jacket_determined"),
		_line("Vyrden","An excellent opportunity to practice observation. Please proceed.","vyrden_amused")
	]

static func question_lines(data:Dictionary,index:int)->Array:
	var s:=state(data)
	if not s.confronted or s.accusation>=0 or index<0 or index>=QUESTIONS.size() or index in s.questions:return []
	var stage:int=s.questions.size()
	var real:=int(s.real_side)
	var r:Array=[_line("Calysta",QA[index][0],"calysta_jacket_concerned")]
	# Keep identical portraits and always show both answers in A/B order.
	for side in [0,1]:
		r.append(_line(_speaker(side),QA[index][1 if side==real else 2],"clover_dragon_neutral"))
	if index==5:
		r.append(_line("Narrator","The two weapons appear identical, but Calysta notices one faintly flickers when its wielder adjusts his grip."))
	if stage==1:
		r.append(_line(_speaker(real),"This is a waste of time. Come ON.","clover_dragon_angry"))
	elif stage==3:
		r.append_array([
			_line(_speaker(real),"VYRDEN! YOU KNOW WHICH ONE I AM!","clover_dragon_furious"),
			_line("Vyrden","Indeed.","vyrden_serene"),
			_line(_speaker(real),"THEN TELL HER!","clover_dragon_angry"),
			_line("Vyrden","I believe Calysta is making excellent progress.","vyrden_amused")
		])
	elif stage==5:
		r.append(_line(_speaker(real),"I'm starting to think fighting both of you would be quicker.","clover_dragon_furious"))
	# Avoid speaker identity leaks in the main interrogatory response; escalation
	# gives intentional observable behavioral clues, not a hidden state label.
	if index==6:
		r.append(_line("Calysta","AND YOU STILL HAVEN'T ANSWERED!","calysta_jacket_determined"))
	return r

static func ask(data:Dictionary,index:int)->bool:
	if not valid_state(data) or question_lines(data,index).is_empty():return false
	var s:=state(data);s.questions.append(index);_commit(data,s);return true

static func hint_lines(data:Dictionary)->Array:
	var s:=state(data)
	if not s.confronted or s.accusation>=0 or s.hints>=3:return []
	var real:=int(s.real_side)
	match int(s.hints):
		0:return [_line("Vyrden","One knows the man's reputation; the other reacts as though he has actually lived it. Compare their behavior.","vyrden_thoughtful")]
		1:return [_line("Vyrden","Can a sword's appearance tell us everything about its nature? Examine their weapons more closely.","vyrden_amused")]
		2:return [_line("Vyrden","Gram has a distinct magical presence. I sense that presence beside "+_speaker(real)+". The other weapon is merely an imitation.","vyrden_serene"),_line("Calysta","Wait... you could do that the WHOLE TIME?","calysta_jacket_concerned")]
	return []

static func request_hint(data:Dictionary)->bool:
	if not valid_state(data) or hint_lines(data).is_empty():return false
	var s:=state(data);s.hints+=1;_commit(data,s);return true

static func accusation_lines(data:Dictionary,side:int)->Array:
	var s:=state(data)
	if not s.confronted or side not in [0,1] or s.accusation>=0:return []
	var result:Array=[_line("Calysta",_speaker(side)+", YOU'RE the impersonator!","calysta_jacket_determined")]
	if side!=s.real_side:
		result.append_array([
			_line(_speaker(1-side),"FINALLY. Took you long enough.","clover_dragon_tired"),
			_line("Vyrden","A sound conclusion. I am impressed.","vyrden_amused")
		])
	else:
		result.append_array([
			_line(_speaker(side),"YOU HAVE GOT TO BE KIDDING ME.","clover_dragon_furious"),
			_line(_speaker(1-side),"Obviously. Great investigative work.","clover_dragon_smirk"),
			_line("Vyrden","An unfortunate deduction. Perhaps we can settle this without lasting harm.","vyrden_concerned"),
			_line("Calysta","A controlled test, then. Just enough to see which one really fights like Clover.","calysta_jacket_determined"),
			_line(_speaker(side),"Don't say I didn't warn you.","clover_dragon_angry")
		])
	return result

static func accuse(data:Dictionary,side:int)->bool:
	if not valid_state(data) or accusation_lines(data,side).is_empty():return false
	var s:=state(data);s.accusation=side;_commit(data,s);return true

static func is_correct(data:Dictionary)->bool:
	var s:=state(data)
	return s.accusation>=0 and s.accusation!=s.real_side

static func duel_pending(data:Dictionary)->bool:
	var s:=state(data)
	return s.confronted and s.accusation>=0 and s.accusation==s.real_side and s.duel_result.is_empty()

static func record_duel(data:Dictionary,outcome:String)->bool:
	if not valid_state(data) or not duel_pending(data) or outcome not in ["win","loss","withdraw"]:return false
	var s:=state(data);s.duel_result=outcome;_commit(data,s);return true

static func reveal_lines(data:Dictionary)->Array:
	var s:=state(data)
	if s.accusation<0 or duel_pending(data):return []
	var r:Array=[]
	if not is_correct(data):
		r.append(_line("Narrator","The controlled spar ends without lasting injury. The second Clover moves while everyone's attention is elsewhere." if s.duel_result!="withdraw" else "Calysta calls off the test. The other Clover moves to strike while they are distracted."))
		r.append(_line("Vyrden","Enough. That sword does not carry Gram's essence.","vyrden_serene"))
		r.append(_line("Calysta","OH. I'M SORRY, CLOVER!","calysta_jacket_concerned"))
		r.append(_line("Clover","We'll discuss this later.","clover_dragon_furious"))
	r.append_array([
		_line("Narrator","The impostor's face fractures into shifting silver reflections. The imitation of Gram dissolves first."),
		_line("Doppelgänger","You should have believed me."),
		_line("Vyrden","It can mimic the appearance of a blade, but not a soul's bond with it. Beware the false faces.","vyrden_thoughtful"),
		_line("Clover","Good. Something I can actually hit.","clover_dragon_angry")
	])
	return r

static func encounter(data:Dictionary,duel:=false,replay:=false)->Dictionary:
	if not valid_state(data):return {}
	var s:=state(data)
	if replay:
		if not s.completed or (duel and s.duel_result.is_empty()):return {}
	elif duel:
		if not duel_pending(data):return {}
	elif s.accusation<0 or duel_pending(data) or s.won:return {}
	var id:="investigation_clover_duel" if duel else "investigation_doppelganger"
	return {"id":id,"label":TITLE+(" • Replay" if replay else ""),"location":LOCATION,"enemy":"Clover (controlled duel)" if duel else "The Doppelgänger","enemy_sprite":id,"enemy_hp":80 if duel else 155,"enemy_attack":8 if duel else 12,"vault_profile":id,"clover_mystery":true,"mystery_duel":duel,"investigation_replay":replay,"inspected":is_correct(data) and not duel,"surprise":not is_correct(data) and not duel}

static func record_victory(data:Dictionary)->bool:
	if encounter(data).is_empty():return false
	var s:=state(data);s.won=true;_commit(data,s);return true

static func finish(data:Dictionary)->bool:
	if not valid_state(data):return false
	var s:=state(data)
	if not s.won or s.completed:return false
	s.completed=true;_commit(data,s);return true

static func reward_ids(data:Dictionary)->Array:
	return [REWARD_ID] if state(data).completed else []
