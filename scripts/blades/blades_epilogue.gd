extends RefCounted
## Author-directed coda immediately following Chapter 26. The whispered
## sentence is intentionally never stored in dialogue or inferred by the UI.
const T:=preload("res://scripts/blades/techniques.gd")
const FLAG:="blades_epilogue_seen"
const TITLE:="The Quiet After"
const LINES:=[
	{"speaker":"Narrator","art":"epilogue_rubble","text":"The city lay still. Calysta searched the rubble for anyone who had not made it out."},
	{"speaker":"Narrator","art":"epilogue_rubble","text":"Her movements were half-hearted, but she could not bring herself to stop. Vyrden watched the empty sky where Clover had disappeared."},
	{"speaker":"Narrator","art":"epilogue_merlin","text":"Merlin approached his grandson. Vyrden did not look away from the sky."},
	{"speaker":"Merlin","art":"epilogue_merlin","text":"I understand how hard it is to lose someone important to you. I have endured that pain myself."},
	{"speaker":"Vyrden","art":"epilogue_merlin","text":"Then why were you not here? Why did you stand by and watch your own grandson endure the very same hardship?"},
	{"speaker":"Merlin","art":"epilogue_merlin","text":"I am sorry, Vyrden. Truly, I am."},
	{"speaker":"Narrator","art":"epilogue_whisper","text":"Merlin walked over to Calysta and whispered something into her ear. Vyrden could not hear what he said."},
	{"speaker":"Narrator","art":"epilogue_lastlook","text":"Without another word, Merlin departed. Vyrden turned to Calysta."},
	{"speaker":"Vyrden","art":"epilogue_lastlook","text":"What did he say?"},
	{"speaker":"Calysta","art":"epilogue_lastlook","text":"It's nothing."},
	{"speaker":"Narrator","art":"epilogue_lastlook","text":"She was still as sorrowful as before, but there was something on her mind."}
]
static func available(data:Dictionary)->bool:
	return T.completed_chapter(data)>=26

static func seen(data:Dictionary)->bool:
	return available(data) and data.get("flags",{}).get(FLAG,false)==true

static func valid(data:Dictionary)->bool:
	var flags:Dictionary=data.get("flags",{})
	return not flags.has(FLAG) or (flags[FLAG] is bool and (not flags[FLAG] or available(data)))

static func finish(data:Dictionary)->bool:
	if not available(data) or seen(data):return false
	data["flags"][FLAG]=true
	return true
