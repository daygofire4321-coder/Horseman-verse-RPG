extends RefCounted
## Optional investigations; all save mutation is caller-owned and transactionally committed.
const T:=preload("res://scripts/blades/techniques.gd")
const A:=preload("res://scripts/blades/adventures.gd")
const KEY:="special_investigations"
const IDS:=["midnight_express", "forgotten_knight", "mirror_thief", "lantern_keeper", "drowned_bell"]
const RECORDS:={
	"midnight_express": {
		"title": "The Midnight Express",
		"level": 5,
		"required_tremors": 1,
		"location": "investigation_midnight_express",
		"enemy": "The Last Conductor",
		"enemy_sprite": "investigation_midnight_express",
		"enemy_hp": 126,
		"enemy_attack": 9,
		"reward_id": "midnight_ticket",
		"reward_name": "Midnight Ticket",
		"intro": [
			{
				"speaker": "Narrator",
				"text": "An out-of-service platform has been receiving a train at midnight. Every passenger who boards returns to the same platform, hours later."
			},
			{
				"speaker": "Calysta",
				"portrait": "calysta_jacket_concerned",
				"text": "We can't let someone get stuck in there!"
			},
			{
				"speaker": "Clover",
				"portrait": "clover_dragon_neutral",
				"text": "Public transit from hell. Great."
			},
			{
				"speaker": "Vyrden",
				"portrait": "vyrden_thoughtful",
				"text": "A wandering spirit can bind itself to a journey it never completed. This one seems caught in the idea of departure."
			}
		],
		"clues": [
			{
				"title": "Read the abandoned timetable",
				"lines": [
					{
						"speaker": "Calysta",
						"portrait": "calysta_jacket_concerned",
						"text": "The last stop is marked CLOSED. But the old route has another station."
					},
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "Then the journey was never completed. We should remember that missing stop."
					}
				]
			},
			{
				"title": "Examine the lost luggage",
				"lines": [
					{
						"speaker": "Clover",
						"portrait": "clover_dragon_neutral",
						"text": "Three identical suitcases. Same initials, same dust. The commuters are going in circles."
					},
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "Their possessions repeat because the train does. A physical ticket may anchor the spirits."
					}
				]
			},
			{
				"title": "Listen to the platform announcement",
				"lines": [
					{
						"speaker": "Narrator",
						"text": "A crackling voice repeats: Final departure. All passengers must remain seated."
					},
					{
						"speaker": "Calysta",
						"portrait": "calysta_jacket_concerned",
						"text": "It sounds frightened, not angry. Let's give them a destination."
					}
				]
			}
		],
		"choices": [
			{
				"label": "Present the unfinished route (prepared)",
				"lines": [
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "We name the final station and offer a ticket. This should disrupt the first departure bell."
					},
					{
						"speaker": "Calysta",
						"portrait": "calysta_jacket_concerned",
						"text": "Everyone gets to go home tonight."
					}
				]
			},
			{
				"label": "Board and confront the conductor",
				"lines": [
					{
						"speaker": "Clover",
						"portrait": "clover_dragon_neutral",
						"text": "We can argue with a train or get on it. I'm getting on."
					},
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "Then prepare to withstand its full departure signal."
					}
				]
			}
		],
		"battle": [
			{
				"speaker": "Narrator",
				"text": "The train pulls in. The conductor rises from the empty cab, his lantern turning a ghostly blue."
			},
			{
				"speaker": "The Last Conductor",
				"text": "No stops remain. No passengers leave."
			},
			{
				"speaker": "Calysta",
				"portrait": "calysta_jacket_determined",
				"text": "Sorry! We're changing the schedule."
			}
		],
		"ending": [
			{
				"speaker": "Narrator",
				"text": "The conductor's lantern dims. Vyrden reads the final stop aloud, and the trapped passengers step off."
			},
			{
				"speaker": "Vyrden",
				"portrait": "vyrden_serene",
				"text": "There is no need to fear arriving anymore. May peace find you."
			},
			{
				"speaker": "Clover",
				"portrait": "clover_dragon_tired",
				"text": "Never getting on a train with you two again."
			},
			{
				"speaker": "Narrator",
				"text": "A punched midnight ticket remains on the platform. It is the only part of the train that does not vanish."
			}
		]
	},
	"forgotten_knight": {
		"title": "The Forgotten Knight",
		"level": 5,
		"required_tremors": 2,
		"location": "investigation_forgotten_knight",
		"enemy": "The Hollow Champion",
		"enemy_sprite": "investigation_forgotten_knight",
		"enemy_hp": 142,
		"enemy_attack": 11,
		"reward_id": "oathbound_crest",
		"reward_name": "Oathbound Crest",
		"intro": [
			{
				"speaker": "Narrator",
				"text": "A suit of armor in a ruined exhibition hall challenges everyone who bears a magical weapon."
			},
			{
				"speaker": "Calysta",
				"portrait": "calysta_jacket_confident",
				"text": "An actual knight? That's so cool! Except for the attacking people part."
			},
			{
				"speaker": "Clover",
				"portrait": "clover_dragon_tired",
				"text": "Don't get any ideas, Gram."
			},
			{
				"speaker": "Vyrden",
				"portrait": "vyrden_serene",
				"text": "It resembles an enchanted guardian. It could interpret any drawn relic as a formal challenge."
			}
		],
		"clues": [
			{
				"title": "Inspect the battered plaque",
				"lines": [
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "This says a guardian may stand down once its charge is safe, rather than once it has won."
					},
					{
						"speaker": "Calysta",
						"portrait": "calysta_jacket_concerned",
						"text": "So whoever made it gave it an actual way to stop."
					}
				]
			},
			{
				"title": "Study the sword marks",
				"lines": [
					{
						"speaker": "Clover",
						"portrait": "clover_dragon_neutral",
						"text": "All the scratches are at the entrance. It doesn't follow people who retreat."
					},
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "A narrow command. It is guarding a threshold, not hunting us."
					}
				]
			},
			{
				"title": "Find the missing crest",
				"lines": [
					{
						"speaker": "Calysta",
						"portrait": "calysta_jacket_concerned",
						"text": "I found a crest under the display stand! It belongs to that armor."
					},
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "Its oath may recognize it. We can announce our peaceful purpose first."
					}
				]
			}
		],
		"choices": [
			{
				"label": "Present the crest and invoke its oath",
				"lines": [
					{
						"speaker": "Calysta",
						"portrait": "calysta_jacket_concerned",
						"text": "No one is threatening your charge. We ask for safe passage."
					},
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "A formal invocation should interrupt its initial defensive stance."
					}
				]
			},
			{
				"label": "Accept the guardian's challenge",
				"lines": [
					{
						"speaker": "Clover",
						"portrait": "clover_dragon_neutral",
						"text": "It wants a fight. Fine."
					},
					{
						"speaker": "Calysta",
						"portrait": "calysta_jacket_concerned",
						"text": "We aren't going to destroy it just because it challenged us, okay?"
					}
				]
			}
		],
		"battle": [
			{
				"speaker": "The Hollow Champion",
				"text": "Prove that you are worthy to wield those blades."
			},
			{
				"speaker": "Clover",
				"portrait": "clover_dragon_smirk",
				"text": "I'm not taking sword advice from a pile of scrap."
			},
			{
				"speaker": "Calysta",
				"portrait": "calysta_jacket_concerned",
				"text": "Respect the opponent, Clover!"
			}
		],
		"ending": [
			{
				"speaker": "Narrator",
				"text": "The armor lowers its blade and bows to the two weapon partners."
			},
			{
				"speaker": "Vyrden",
				"portrait": "vyrden_serene",
				"text": "Its duty is finished. No oath requires endless suffering."
			},
			{
				"speaker": "Calysta",
				"portrait": "calysta_jacket_confident",
				"text": "See? A good knight knows when to stop fighting."
			},
			{
				"speaker": "Narrator",
				"text": "The guardian presents its Oathbound Crest before the enchantment fades."
			}
		]
	},
	"mirror_thief": {
		"title": "The Mirror Thief",
		"level": 6,
		"required_tremors": 3,
		"location": "investigation_mirror_thief",
		"enemy": "The Silver Reflection",
		"enemy_sprite": "investigation_mirror_thief",
		"enemy_hp": 146,
		"enemy_attack": 11,
		"reward_id": "silvered_reflection",
		"reward_name": "Silvered Reflection",
		"intro": [
			{
				"speaker": "Narrator",
				"text": "People report that their reflections have begun moving without them. The mirrors in a closed arcade are still glowing."
			},
			{
				"speaker": "Clover",
				"portrait": "clover_dragon_neutral",
				"text": "I'm not fighting my reflection. It'll probably annoy me more than you two."
			},
			{
				"speaker": "Calysta",
				"portrait": "calysta_jacket_teasing",
				"text": "Imagine two Clovers!"
			},
			{
				"speaker": "Vyrden",
				"portrait": "vyrden_serene",
				"text": "A mimic can imitate appearances but not the nature of a soul. We should avoid revealing our strongest techniques."
			}
		],
		"clues": [
			{
				"title": "Compare the glass",
				"lines": [
					{
						"speaker": "Calysta",
						"portrait": "calysta_jacket_concerned",
						"text": "The mirror shows the buttons on my jacket on the wrong side. It's pretending to be me, badly."
					},
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "A mimic copying the reflected image, not its source."
					}
				]
			},
			{
				"title": "Follow the displaced shadows",
				"lines": [
					{
						"speaker": "Clover",
						"portrait": "clover_dragon_neutral",
						"text": "The reflection moves before I do, but its shadow doesn't."
					},
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "The imitation has no independent form. It is anchored in that large mirror."
					}
				]
			},
			{
				"title": "Locate the unbroken silver pane",
				"lines": [
					{
						"speaker": "Narrator",
						"text": "An untouched silver panel remains in the back of the arcade."
					},
					{
						"speaker": "Calysta",
						"portrait": "calysta_jacket_concerned",
						"text": "That's the only one that actually reflects us normally!"
					},
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "We could turn it toward the false image and force it to reveal its original shape."
					}
				]
			}
		],
		"choices": [
			{
				"label": "Use the silver pane to expose the mimic",
				"lines": [
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "Hold the true mirror toward it. Its first imitation should fail."
					},
					{
						"speaker": "Clover",
						"portrait": "clover_dragon_neutral",
						"text": "Finally. A way to beat me without looking at me."
					}
				]
			},
			{
				"label": "Confront the copies directly",
				"lines": [
					{
						"speaker": "Calysta",
						"portrait": "calysta_jacket_concerned",
						"text": "The copies are heading toward the doors. We have to stop them now."
					},
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "Then do not assume an imitation is incapable of hurting you."
					}
				]
			}
		],
		"battle": [
			{
				"speaker": "Narrator",
				"text": "Three silhouettes shift behind the silver surface. A single creature rises, flickering between their faces."
			},
			{
				"speaker": "Calysta",
				"portrait": "calysta_jacket_determined",
				"text": "Hey! Don't use my face to do that!"
			},
			{
				"speaker": "Clover",
				"portrait": "clover_dragon_smirk",
				"text": "Even my evil twin looks pissed off."
			}
		],
		"ending": [
			{
				"speaker": "Narrator",
				"text": "The mimic loses its borrowed faces and dissolves into harmless silver light. Missing reflections return to their owners."
			},
			{
				"speaker": "Vyrden",
				"portrait": "vyrden_serene",
				"text": "The imitation could never understand the people it copied."
			},
			{
				"speaker": "Calysta",
				"portrait": "calysta_jacket_teasing",
				"text": "Especially Clover. I still don't understand him."
			},
			{
				"speaker": "Narrator",
				"text": "A fragment of true silver becomes a Silvered Reflection relic."
			}
		]
	},
	"lantern_keeper": {
		"title": "The Lantern Keeper",
		"level": 6,
		"required_tremors": 5,
		"location": "investigation_lantern_keeper",
		"enemy": "The Wayward Lantern",
		"enemy_sprite": "investigation_lantern_keeper",
		"enemy_hp": 152,
		"enemy_attack": 12,
		"reward_id": "guiding_lantern",
		"reward_name": "Guiding Lantern",
		"intro": [
			{
				"speaker": "Narrator",
				"text": "A string of wandering lanterns leads lost pedestrians toward an empty overpass, then simply disappears."
			},
			{
				"speaker": "Calysta",
				"portrait": "calysta_jacket_concerned",
				"text": "Maybe they're trying to help."
			},
			{
				"speaker": "Clover",
				"portrait": "clover_dragon_neutral",
				"text": "Maybe they want us to walk into a ditch."
			},
			{
				"speaker": "Vyrden",
				"portrait": "vyrden_serene",
				"text": "Will-o'-the-wisps are not inherently cruel. Some guide travelers, and some lure them away. Let us see which this is."
			}
		],
		"clues": [
			{
				"title": "Follow the safe guiding lights",
				"lines": [
					{
						"speaker": "Narrator",
						"text": "Pale green lights lead to a sheltered path. A crimson light pushes them aside."
					},
					{
						"speaker": "Calysta",
						"portrait": "calysta_jacket_concerned",
						"text": "The little lights really ARE helping!"
					},
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "One intruder has overtaken their route."
					}
				]
			},
			{
				"title": "Ask the stranded traveler",
				"lines": [
					{
						"speaker": "Narrator",
						"text": "A confused traveler points at a flickering old lantern."
					},
					{
						"speaker": "Clover",
						"portrait": "clover_dragon_neutral",
						"text": "They followed the red light, then the green ones brought them back."
					},
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "We should use the gentler lights to isolate the corrupted one."
					}
				]
			},
			{
				"title": "Find the lantern's missing wick",
				"lines": [
					{
						"speaker": "Calysta",
						"portrait": "calysta_jacket_concerned",
						"text": "A charred wick beside the overpass. The red flame isn't part of the other lanterns."
					},
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "Replace the wick with a clean one. That may weaken the spirit's grip."
					}
				]
			}
		],
		"choices": [
			{
				"label": "Arrange the safe lights and replace the wick",
				"lines": [
					{
						"speaker": "Calysta",
						"portrait": "calysta_jacket_concerned",
						"text": "Come on, little guys. We'll help you."
					},
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "Their light should quiet the hostile flame's first surge."
					}
				]
			},
			{
				"label": "Intercept the crimson lantern immediately",
				"lines": [
					{
						"speaker": "Clover",
						"portrait": "clover_dragon_neutral",
						"text": "It's heading for the road. We stop it now."
					},
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "Very well. Mind the first flash."
					}
				]
			}
		],
		"battle": [
			{
				"speaker": "Narrator",
				"text": "The red lantern shakes free of its chain and blooms into a towering flame."
			},
			{
				"speaker": "Calysta",
				"portrait": "calysta_jacket_concerned",
				"text": "I don't want to hurt the helpful ones!"
			},
			{
				"speaker": "Vyrden",
				"portrait": "vyrden_serene",
				"text": "Then direct your efforts entirely at the hostile light."
			}
		],
		"ending": [
			{
				"speaker": "Narrator",
				"text": "The red flame dwindles. The smaller lantern spirits resume guiding people along the safe path."
			},
			{
				"speaker": "Calysta",
				"portrait": "calysta_jacket_confident",
				"text": "Look! They're taking that person home!"
			},
			{
				"speaker": "Clover",
				"portrait": "clover_dragon_neutral",
				"text": "Fine. That's pretty wholesome."
			},
			{
				"speaker": "Vyrden",
				"portrait": "vyrden_thoughtful",
				"text": "Wholesome? Is that an assessment of their physical condition?"
			},
			{
				"speaker": "Narrator",
				"text": "A tiny empty lantern is left beside the clean wick. It glows gently in the trio's hands."
			}
		]
	},
	"drowned_bell": {
		"title": "The Drowned Bell",
		"level": 7,
		"required_tremors": 7,
		"location": "investigation_drowned_bell",
		"enemy": "The Bellwater Wraith",
		"enemy_sprite": "investigation_drowned_bell",
		"enemy_hp": 168,
		"enemy_attack": 13,
		"reward_id": "drowned_bell_fragment",
		"reward_name": "Drowned Bell Fragment",
		"intro": [
			{
				"speaker": "Narrator",
				"text": "A bell tolls below the canal at night. Each note sends ripples upstream, and the water rises without rain."
			},
			{
				"speaker": "Clover",
				"portrait": "clover_dragon_neutral",
				"text": "That's definitely not how plumbing works."
			},
			{
				"speaker": "Vyrden",
				"portrait": "vyrden_serene",
				"text": "A water spirit may become attached to a place or object. The bell seems to be compelling it to repeat a summons."
			},
			{
				"speaker": "Calysta",
				"portrait": "calysta_jacket_concerned",
				"text": "We need to find out who it's calling before the banks overflow."
			}
		],
		"clues": [
			{
				"title": "Read the canal memorial",
				"lines": [
					{
						"speaker": "Calysta",
						"portrait": "calysta_jacket_concerned",
						"text": "This bell used to mark a safe crossing when the water was high."
					},
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "A warning signal turned into a summons; the spirit might not distinguish the two."
					}
				]
			},
			{
				"title": "Measure the ripples",
				"lines": [
					{
						"speaker": "Clover",
						"portrait": "clover_dragon_neutral",
						"text": "The water moves when the bell rings, then retreats between notes."
					},
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "The pauses are an opening. We can time our approach during one."
					}
				]
			},
			{
				"title": "Examine the loose bell rope",
				"lines": [
					{
						"speaker": "Narrator",
						"text": "An old rope rises through the water, carrying knotted fragments of metal."
					},
					{
						"speaker": "Calysta",
						"portrait": "calysta_jacket_concerned",
						"text": "We can secure it to the shore so the spirit can't pull it again."
					},
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "Do so before the next toll, if possible."
					}
				]
			}
		],
		"choices": [
			{
				"label": "Secure the rope during the pause",
				"lines": [
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "The first warning toll should be much weaker if we remove its anchor."
					},
					{
						"speaker": "Calysta",
						"portrait": "calysta_jacket_concerned",
						"text": "Let's get everyone away from the water first."
					}
				]
			},
			{
				"label": "Descend before the next flood",
				"lines": [
					{
						"speaker": "Clover",
						"portrait": "clover_dragon_neutral",
						"text": "There's no time. The water's over the steps."
					},
					{
						"speaker": "Vyrden",
						"portrait": "vyrden_serene",
						"text": "Then brace for the next toll. I will guide us back."
					}
				]
			}
		],
		"battle": [
			{
				"speaker": "Narrator",
				"text": "A water wraith rises around the sunken bell. Its voice repeats a warning no living person remembers."
			},
			{
				"speaker": "Calysta",
				"portrait": "calysta_jacket_concerned",
				"text": "We hear you! You're flooding the crossing!"
			},
			{
				"speaker": "Clover",
				"portrait": "clover_dragon_neutral",
				"text": "We'll shut the bell up if it won't listen."
			}
		],
		"ending": [
			{
				"speaker": "Narrator",
				"text": "The bell cracks with a final quiet note. Water returns to its normal level."
			},
			{
				"speaker": "Vyrden",
				"portrait": "vyrden_serene",
				"text": "The warning has been heard. You need not repeat it."
			},
			{
				"speaker": "Calysta",
				"portrait": "calysta_jacket_concerned",
				"text": "Finally, a quiet night."
			},
			{
				"speaker": "Clover",
				"portrait": "clover_dragon_smirk",
				"text": "You just jinxed it."
			},
			{
				"speaker": "Narrator",
				"text": "A small fragment of the bell washes ashore, still faintly humming."
			}
		]
	}
}

static func record(id:String)->Dictionary:
	return RECORDS.get(id,{}).duplicate(true)

static func _default()->Dictionary:
	return {"accepted":false,"clues":[],"choice":-1,"won":false,"completed":false}

static func unlocked(data:Dictionary,id:String)->bool:
	return id in IDS and T.actor_unlocked(data,T.VYRDEN) and A.completed(data,"tremors")>=int(RECORDS[id].required_tremors)

static func _integer(value:Variant,lower:int,upper:int)->bool:
	return (value is int or value is float) and is_finite(float(value)) and value==floor(value) and value>=lower and value<=upper

static func _valid_case(data:Dictionary,id:String,raw:Variant)->bool:
	if not raw is Dictionary or raw.size()!=5:return false
	for k in _default():
		if not raw.has(k):return false
	for k in ["accepted","won","completed"]:
		if not raw[k] is bool:return false
	if not raw.clues is Array or raw.clues.size()>3:return false
	if not _integer(raw.choice,-1,1):return false
	var seen:Dictionary={}
	for clue in raw.clues:
		if not _integer(clue,0,2) or seen.has(int(clue)):return false
		seen[int(clue)]=true
	if not raw.accepted:return raw==_default()
	if not unlocked(data,id):return false
	if int(raw.choice)>=0 and raw.clues.size()!=3:return false
	if raw.won and int(raw.choice)<0:return false
	if raw.completed and not raw.won:return false
	return true

static func valid_state(data:Dictionary)->bool:
	if not data.has(KEY):return true
	var raw:Variant=data[KEY]
	if not raw is Dictionary or raw.size()>IDS.size():return false
	for id in raw:
		if id not in IDS or not _valid_case(data,str(id),raw[id]):return false
	return true

static func state(data:Dictionary,id:String)->Dictionary:
	var raw:Variant=data.get(KEY,{})
	if id in IDS and raw is Dictionary and raw.has(id) and _valid_case(data,id,raw[id]):
		var result:Dictionary=raw[id].duplicate(true)
		result.choice=int(result.choice)
		for i in result.clues.size():result.clues[i]=int(result.clues[i])
		return result
	return _default()

static func available(data:Dictionary,id:String)->bool:
	return unlocked(data,id)

static func _commit(data:Dictionary,id:String,s:Dictionary)->void:
	var cases:Dictionary=data.get(KEY,{}).duplicate(true)
	cases[id]=s
	data[KEY]=cases

static func accept(data:Dictionary,id:String)->bool:
	if not available(data,id) or not valid_state(data):return false
	var s:=state(data,id)
	if s.accepted:return false
	s.accepted=true;_commit(data,id,s);return true

static func examine(data:Dictionary,id:String,index:int)->bool:
	if not valid_state(data) or id not in IDS or index<0 or index>=3:return false
	var s:=state(data,id)
	if not s.accepted or s.choice>=0 or index in s.clues:return false
	s.clues.append(index);_commit(data,id,s);return true

static func choose(data:Dictionary,id:String,index:int)->bool:
	if not valid_state(data) or id not in IDS or index not in [0,1]:return false
	var s:=state(data,id)
	if not s.accepted or s.clues.size()!=3 or s.choice>=0:return false
	s.choice=index;_commit(data,id,s);return true

static func encounter(data:Dictionary,id:String,replay:=false)->Dictionary:
	if id not in IDS or not valid_state(data):return {}
	var s:=state(data,id)
	if replay:
		if not s.completed:return {}
	elif not s.accepted or s.choice<0 or s.won:return {}
	var r:=record(id)
	r.id=id
	r.label=String(r.title)+(" • Replay" if replay else "")
	r.vault_profile="investigation_"+id
	r.investigation_id=id
	r.investigation_replay=replay
	r.inspected=s.choice==0
	r.surprise=s.choice==1
	return r

static func record_victory(data:Dictionary,id:String)->bool:
	if encounter(data,id).is_empty():return false
	var s:=state(data,id)
	s.won=true;_commit(data,id,s);return true

static func finish(data:Dictionary,id:String)->bool:
	if id not in IDS or not valid_state(data):return false
	var s:=state(data,id)
	if not s.won or s.completed:return false
	s.completed=true;_commit(data,id,s);return true

static func reward_ids(data:Dictionary)->Array:
	var result:Array=[]
	for id in IDS:
		if state(data,id).completed:result.append(RECORDS[id].reward_id)
	return result
