extends Control
## Blades has an independent campaign, local save, story encounters and practice.
const Content := preload("res://scripts/core/content_store.gd")
const Save := preload("res://scripts/blades/blades_save.gd")
const VnArchive := preload("res://scripts/core/vn_archive.gd")
const StoryMotion := preload("res://scripts/blades/story_motion.gd")
const PortraitStage := preload("res://scripts/core/portrait_stage.gd")
const StoryReaderUI := preload("res://scripts/core/story_reader_ui.gd")
const PracticeStage := preload("res://scripts/blades/practice_stage.gd")
const Practice := preload("res://scripts/blades/weapon_practice.gd")
const Techniques := preload("res://scripts/blades/techniques.gd")
const Audio := preload("res://scripts/core/combat_audio.gd")
const AudioCredits := preload("res://scripts/core/audio_credits.gd")
const Adventures := preload("res://scripts/blades/adventures.gd")
const Journal := preload("res://scripts/blades/field_journal.gd")
const Binder := preload("res://scripts/blades/tremor_binder.gd")
const RelicVault := preload("res://scripts/blades/relic_vault.gd")
const Investigations := preload("res://scripts/blades/special_investigations.gd")
const Secrets := preload("res://scripts/blades/secret_subchapters.gd")
const Epilogue := preload("res://scripts/blades/blades_epilogue.gd")
const Folklore := preload("res://scripts/blades/folklore_cases.gd")
const CloverMystery := preload("res://scripts/blades/clover_mystery.gd")
const Passives:=preload("res://scripts/blades/passive_abilities.gd")
const STORY_PATH := "res://data/blades/opening.json"
const ART := "res://assets/blades/"
const StoryBattle := preload("res://scripts/blades/story_battle.gd")
const StoryBattleStage := preload("res://scripts/blades/story_battle_stage.gd")
const FinaleDuetStage := preload("res://scripts/blades/finale_duet_stage.gd")
const HydraStage := preload("res://scripts/blades/hydra_stage.gd")
const Trio := preload("res://scripts/blades/trio_battle.gd")
const TrioStage := preload("res://scripts/blades/trio_stage.gd")
const MordredBoss := preload("res://scripts/blades/mordred_boss.gd")
const MorganBoss := preload("res://scripts/blades/morgan_boss.gd")
# Optional game-exclusive invasion; not part of the regular 30-event deck.
const TARASQUE := {"title":"The Tarasque","severity":"critical","recommended_level":8,"creature":"Tarasque","creature_sprite":"tremor_tarasque","label":"CRITICAL INVASION • The Tarasque","enemy":"Tarasque","enemy_sprite":"tremor_tarasque","enemy_action_sprite":"tremor_tarasque_charge","enemy_hp":220,"enemy_attack":16,"invasion":true}
const INVASION_LINES := [
	{"speaker":"Narrator","text":"A second tremor tears through the ground, far stronger than the first. The creature you were following retreats as an enormous armored beast forces its way into the area."},
	{"speaker":"Vyrden","text":"A Tarasque. Tales from the Rhône speak of a fearsome river dragon subdued by Martha. Look at that shell. Our blows will turn aside until it exposes its softer underside.","portrait":"vyrden_concerned"},
	{"speaker":"Clover","text":"Great. The big bastard invited itself to our little field trip.","portrait":"clover_dragon_smirk"},
	{"speaker":"Calysta","text":"If we can draw it away from everyone else, we should! But if it's too dangerous, we can get out of here and come back to our investigation.","portrait":"calysta_jacket_determined"},
	{"speaker":"Vyrden","text":"Wait for the shell to open, my friends. If we choose to engage, we must do so together.","portrait":"vyrden_serene"}
]
const INVASION_RESOLUTION := [
	{"speaker":"Narrator","text":"The enormous shell shudders. The Tarasque turns away from the trio and withdraws into the distortion, leaving the area quiet."},
	{"speaker":"Clover","text":"Next time, Vee, warn me before we meet a walking mountain.","portrait":"clover_dragon_smirk"},
	{"speaker":"Vyrden","text":"I believe the mountain failed to make an appointment.","portrait":"vyrden_amused"},
	{"speaker":"Calysta","text":"Everyone's safe. That was quite a detour! Let's head home.","portrait":"calysta_jacket_confident"}
]
const STORY_FILES := [STORY_PATH, "res://data/blades/chapters_04_06.json", "res://data/blades/chapters_07_09.json", "res://data/blades/chapters_10_12.json", "res://data/blades/chapters_13_14.json", "res://data/blades/chapters_15_17.json", "res://data/blades/chapters_18.json", "res://data/blades/chapter_19.json", "res://data/blades/chapter_20.json", "res://data/blades/chapter_21.json", "res://data/blades/chapter_22.json", "res://data/blades/chapters_23.json", "res://data/blades/chapters_24.json", "res://data/blades/chapters_25.json", "res://data/blades/chapters_26.json"]
const SECTION_IDS := ["calysta_opening", "clover_dream", "clover_store", "chapter_04", "chapter_05", "chapter_06", "chapter_07", "chapter_08", "chapter_09", "chapter_10", "chapter_11", "chapter_12", "chapter_13", "chapter_14", "chapter_15", "chapter_16", "chapter_17", "chapter_18", "chapter_19", "chapter_20", "chapter_21", "chapter_22", "chapter_23", "chapter_24", "chapter_25", "chapter_26"]
const COMPLETE := "opening_complete" # Legacy checkpoint: first three sections only.
const CH12_COMPLETE := "chapter12_complete"
const CH14_COMPLETE := "chapter14_complete"
const CH17_COMPLETE := "chapter17_complete"
const CH18_COMPLETE := "chapter18_complete"
const CH22_COMPLETE := "chapter22_complete"
const CH26_COMPLETE := "chapter26_complete"
# Game-scale values for the manuscript's two explicit cash deposits.
const STORY_SAVINGS := {"ch05_custody": 105, "ch12_road_home": 35}
const SAVINGS_REVEAL := "ch12_savings_stolen"
const COLORS := {
	"calysta": Color("#e5bd69"), "clover": Color("#ac9acc"), Techniques.DRAGON: Color("#83b6e5"), Techniques.JACKET: Color("#f4c76c"), Techniques.VYRDEN: Color("#e8e0f2"),
	Techniques.CORRUPTED: Color("#aab2ff"), Techniques.EXCALIBUR: Color("#ffdf85"), Techniques.STAFFLESS: Color("#f2ecff"), Techniques.CHAMP: Color("#f7ac60"), Techniques.MORDRED: Color("#ff656f"),
	"paper": Color("#f3edf4"), "quiet": Color("#bdc4df"), "ink": Color("#151728")
}


var story_pages: Array[Dictionary] = []
var progress: Dictionary
var page_index := 0
var replaying := false
var replay_end := -1
var mode := "menu"
var inspection := ""
var story_text_page := 0
var previous_story_art := ""
var previous_story_portrait := ""
var preview_note := ""
var practice: Practice
var chapter_list_page := 0
var epilogue_index := 0
var epilogue_return := "menu"
var journal_page:=0
var journal_key:=""
var journal_artist:="calysta"
var journal_lore:=false
var vault_dialog_lines:Array=[]
var vault_dialog_index:=0
var vault_dialog_title:=""
var vault_dialog_action:=""
var vault_dialog_art:="vault_estate"
var vault_dialog_return:="vault_hub"
var vault_replay_queue:Array=[]
var vault_replay_index:=0
var vault_shop_page:=0
var vault_item_id:=""
var vault_gear_actor:=Techniques.DRAGON
var vault_gear_slot:="ward"
var vault_gear_page:=0
var vault_gear_return:="vault_hub"
var investigation_id:=""
var investigation_lines:Array=[]
var investigation_line:=0
var investigation_action:=""
var secret_active:=false
var secret_id:=Secrets.FIRST
var secret_won:=false
var secret_return:="secret_archive"
var secret_lines:Array=[]
var secret_index:=0
var secret_ending:=false
var secret_first_clear:=false
var folklore_id:=""
var folklore_replay:=false
var folklore_copy:Dictionary={}
var folklore_return:="folklore_board"
var folklore_lines:Array=[]
var folklore_line:=0
var folklore_dialog_action:=""
var mystery_replay:=false
var mystery_replay_data:Dictionary={}
var mystery_return:="investigations"
var mystery_page:=0
var mystery_lines:Array=[]
var mystery_index:=0
var mystery_action:=""
const VAULT_TITLES := {"gnome_scouts":"Gnome scouts","mimic_first":"The suspicious chest","gnome_wardens":"Gnome wardens","mimic_second":"The antique cabinet","gnome_vanguard":"Gnome vanguard","gilded_poltergeist":"The Gilded Poltergeist"}
const VAULT_AREAS := {"gnome_scouts":"vault_gnomes","mimic_first":"vault_outer","gnome_wardens":"vault_restricted","mimic_second":"vault_restricted","gnome_vanguard":"vault_central","gilded_poltergeist":"vault_central"}
const VAULT_INVITE := [
	{"speaker":"Messenger","portrait":"vault_messenger_neutral","text":"Good afternoon. Please forgive the interruption. My employer has heard of your work investigating unusual disturbances."},
	{"speaker":"Calysta","portrait":"calysta_jacket_confident","text":"Oh! Is somebody in trouble?"},
	{"speaker":"Messenger","portrait":"vault_messenger_neutral","text":"A rather delicate matter concerning his extensive collection of antiquities. He requests your assistance at his estate. Compensation will be arranged."},
	{"speaker":"Clover","portrait":"clover_dragon_smirk","text":"You had me at compensation."},
	{"speaker":"Vyrden","portrait":"vyrden_serene","text":"Perhaps we should first hear the nature of his difficulties."}
]
const VAULT_WELCOME := [
	{"speaker":"Merchant","portrait":"vault_merchant_neutral","text":"Welcome! My family has traded magical relics since the days of Camelot. Mostly low-grade trinkets, minor enchantments, historical curiosities. I take considerable pride in the collection."},
	{"speaker":"Vyrden","portrait":"vyrden_serene","text":"Anything truly powerful would likely have been drawn toward Avalon by now."},
	{"speaker":"Merchant","portrait":"vault_merchant_worried","text":"Precisely! Nothing in the vault should be dangerous. Then the little creatures appeared, and now something is actively rearranging the collection."},
	{"speaker":"Calysta","portrait":"calysta_jacket_determined","text":"Has anyone been hurt?"},
	{"speaker":"Merchant","portrait":"vault_merchant_worried","text":"Not yet, thank goodness. But the imported display cases! The ivory-lacquered cabinets! Please be very careful with the furniture."},
	{"speaker":"Clover","portrait":"clover_dragon_neutral","text":"Right. Protect the furniture from the furniture."}
]
const VAULT_CLUE_TITLES := {"ledger":"Read the shipment ledger","scratches":"Inspect the floor scratches","display":"Examine the displaced display"}
const VAULT_CLUE_DIALOGUE := {
	"ledger":[{"speaker":"Vyrden","portrait":"vyrden_serene","text":"The ledger lists ordinary enchanted ornaments, no single powerful artefact. Several crates arrived before the disturbance."},{"speaker":"Clover","portrait":"clover_dragon_smirk","text":"Great. The furniture has paperwork."}],
	"scratches":[{"speaker":"Calysta","portrait":"calysta_jacket_determined","text":"These little scratches go from the collection shelves right through the doorway. Someone has been dragging things away."},{"speaker":"Vyrden","portrait":"vyrden_concerned","text":"Small creatures may have made them. Proceed carefully."}],
	"display":[{"speaker":"Vyrden","portrait":"vyrden_serene","text":"The display is not merely disordered. Individual relics have been moved toward the inner vault."},{"speaker":"Merchant","portrait":"vault_merchant_worried","text":"That arrangement took three afternoons! Oh, and do avoid anything that looks like it might bite."}]
}
const VAULT_MIMIC_CLUES := {
	"mimic_first":[{"speaker":"Calysta","portrait":"calysta_jacket_determined","text":"There's a thin line of moisture along the lid. The carpet beneath it looks freshly scuffed."},{"speaker":"Vyrden","portrait":"vyrden_concerned","text":"The latch is warm, and the hinge is moving without being touched. A mimic. We should open it from a safe distance."}],
	"mimic_second":[{"speaker":"Clover","portrait":"clover_dragon_neutral","text":"That cabinet has moved since we walked in."},{"speaker":"Vyrden","portrait":"vyrden_concerned","text":"The keyhole contracts when approached. Another mimic. Let us not give it the element of surprise."}]
}
const VAULT_FIGHT_LINES := {
	"gnome_scouts":[{"speaker":"Calysta","portrait":"calysta_jacket_determined","text":"Little gnomes! They're moving the display pieces. Wait, those aren't friendly little gnomes!"},{"speaker":"Clover","portrait":"clover_dragon_smirk","text":"They've got weapons. That's impressive for something knee-high."}],
	"mimic_first":[{"speaker":"Narrator","text":"The suspicious chest suddenly shudders, its lid snapping open."}],
	"gnome_wardens":[{"speaker":"Vyrden","portrait":"vyrden_serene","text":"These gnomes have barricaded the approach to the restricted collection. More organized than the first group."},{"speaker":"Clover","portrait":"clover_dragon_neutral","text":"Fantastic. Tiny security guards."}],
	"mimic_second":[{"speaker":"Narrator","text":"The cabinet lurches away from the wall, exposing a row of teeth between its doors."}],
	"gnome_vanguard":[{"speaker":"Calysta","portrait":"calysta_jacket_determined","text":"They're guarding the central room now! We must be close to whatever's causing this."},{"speaker":"Vyrden","portrait":"vyrden_concerned","text":"Be alert. The relics they have collected appear to be moving of their own accord."}],
	"gilded_poltergeist":[{"speaker":"Narrator","text":"A golden helmet, blade and amulet rise around a flickering spirit. The seemingly unrelated relics begin orbiting its core."},{"speaker":"Vyrden","portrait":"vyrden_concerned","text":"A poltergeist. The components are supporting its form. Each can be targeted separately; disrupting them may weaken the spirit."},{"speaker":"Clover","portrait":"clover_dragon_neutral","text":"So it's expensive, angry junk."},{"speaker":"Calysta","portrait":"calysta_jacket_determined","text":"Let's stop it before anyone gets hurt!"}]
}
const VAULT_END_LINES := [
	{"speaker":"Narrator","text":"The last golden fragment strikes the floor. The central vault is silent again."},
	{"speaker":"Merchant","portrait":"vault_merchant_worried","text":"My helmet. That helmet was four hundred years old!"},
	{"speaker":"Calysta","portrait":"calysta_jacket_confident","text":"WELL GOOD NEWS! IT'S NOT HAUNTED ANYMORE!"},
	{"speaker":"Merchant","portrait":"vault_merchant_angry","text":"IT'S IN PIECES!"},
	{"speaker":"Clover","portrait":"clover_dragon_smirk","text":"Nothing gets a haunting out quite like brute force."},
	{"speaker":"Vyrden","portrait":"vyrden_serene","text":"We prevented further losses and resolved the disturbance. Perhaps we should discuss the agreed compensation before cataloguing the damage."},
	{"speaker":"Merchant","portrait":"vault_merchant_neutral","text":"Yes, yes. You have my gratitude. Please accept these relic marks and the Merchant’s Privilege. My private collection remains open to you at ten percent off. Preferably without any further exorcisms."}
]
var binder_dialog_lines:Array=[]
var binder_dialog_index:=0
var binder_dialog_title:=""
var binder_dialog_action:=""
var binder_dialog_return:="binder_research"
var binder_shrine_replay:=false
var binder_party_return:="routines"
const BINDER_RECRUIT_LINES := [
	{"speaker":"Tremor Binder","portrait":"binder_excited","text":"You're the actual Tremor investigators, right? I have so many questions. My grandfather said six was the minimum."},
	{"speaker":"Calysta","portrait":"calysta_jacket_confident","text":"Six what? Six creatures? Can we help?"},
	{"speaker":"Tremor Binder","portrait":"binder_thoughtful","text":"Six completed field-journal entries. Minimum for what? I have no idea! He left me these paper tags made with inherited binding spells."},
	{"speaker":"Clover","portrait":"clover_dragon_smirk","text":"You don't even know what you're looking for?"},
	{"speaker":"Tremor Binder","portrait":"binder_excited","text":"Exactly! I have a theory. Those creatures might be following a migration route that nobody can see. My grandfather's notes have circles inside circles. Coincidence?"},
	{"speaker":"Vyrden","portrait":"vyrden_concerned","text":"Possibly. A theory is not proof, young man."},
	{"speaker":"Calysta","portrait":"calysta_jacket_confident","text":"We'll show you our journal when there are six creatures!"},
]
const BINDER_JOIN_LINES := [
	{"speaker":"Tremor Binder","portrait":"binder_excited","text":"Six different creatures! No cap? This journal is absolutely cracked!"},
	{"speaker":"Vyrden","portrait":"vyrden_concerned","text":"Cracked? The cover and binding appear intact."},
	{"speaker":"Tremor Binder","portrait":"binder_thoughtful","text":"My grandfather's paper tags suppress a creature long enough to bind its power. One creature at a time. The stronger ones may need another seal."},
	{"speaker":"Clover","portrait":"clover_dragon_neutral","text":"Right. And when the thing eats you, who's responsible?"},
	{"speaker":"Calysta","portrait":"calysta_jacket_confident","text":"Let him cook, Clover! We could learn so much!"},
	{"speaker":"Vyrden","portrait":"vyrden_serene","text":"Do we have cooking utensils?"},
	{"speaker":"Tremor Binder","portrait":"binder_neutral","text":"I don't know where every Tremor comes from. But I want to understand these creatures instead of simply destroying them. May I travel with you?"},
	{"speaker":"Calysta","portrait":"calysta_jacket_confident","text":"Of course! Let's do it together."}
]
const BINDER_RESEARCH_LINES := [
	{"speaker":"Tremor Binder","portrait":"binder_thoughtful","text":"These reports show a giant shelled creature near a distortion. We can observe from a safe distance. No need to provoke it."},
	{"speaker":"Vyrden","portrait":"vyrden_serene","text":"A Tarasque. Its enormous shell protects it. The softer underside is vulnerable, but we should not test that today."},
	{"speaker":"Clover","portrait":"clover_dragon_smirk","text":"For once, that mountain can stay over there."},
	{"speaker":"Calysta","portrait":"calysta_jacket_confident","text":"I got a really good look at it! That fills the last missing sketch."}
]
const BINDER_CLUE_NAMES := ["Inspect the worn carvings","Examine the broken sigil","Read the inner threshold"]
const BINDER_CLUE_LINES := [
	[{"speaker":"Tremor Binder","portrait":"binder_excited","text":"Look! The same marks repeat around the entrance. This is deliberate. Somebody studied these creatures long before us."},{"speaker":"Vyrden","portrait":"vyrden_serene","text":"The inscriptions describe a restraint. They do not tell us the creatures’ origin."}],
	[{"speaker":"Tremor Binder","portrait":"binder_thoughtful","text":"This sigil is low-key fire. The markings match the ones outside, but one portion has fractured."},{"speaker":"Vyrden","portrait":"vyrden_concerned","text":"Fire? Should we extinguish it?"},{"speaker":"Calysta","portrait":"calysta_jacket_confident","text":"No, Vyrden. He means it’s really cool."}],
	[{"speaker":"Clover","portrait":"clover_dragon_neutral","text":"That thing on the other side isn't sleeping, is it?"},{"speaker":"Tremor Binder","portrait":"binder_worried","text":"I think the seal is failing. Whatever is inside deserves care, but first we need to keep everyone safe."},{"speaker":"Vyrden","portrait":"vyrden_serene","text":"Then we shall approach it together."}]
]
const BINDER_BOSS_INTRO := [
	{"speaker":"Narrator","text":"A deep tremor runs through the chamber. The ancient seal fractures, and the creature lifts its head."},
	{"speaker":"Tremor Binder","portrait":"binder_worried","text":"The First Bound. We cannot force it into submission forever. Watch how it moves; when it weakens, give me an opening."},
	{"speaker":"Clover","portrait":"clover_dragon_neutral","text":"Fine. Just try not to get flattened."},
	{"speaker":"Calysta","portrait":"calysta_jacket_determined","text":"We'll protect you. Let's help it."}
]
const BINDER_END_LINES := [
	{"speaker":"Narrator","text":"The creature lowers its head. The broken seal settles into stillness."},
	{"speaker":"Tremor Binder","portrait":"binder_worried","text":"I thought finding answers would make me feel clever. That thing had been alone for so long."},
	{"speaker":"Vyrden","portrait":"vyrden_serene","text":"Knowledge can lead us to empathy, my friend. You chose to see a living creature rather than a mystery to solve."},
	{"speaker":"Calysta","portrait":"calysta_jacket_confident","text":"And you didn't have to do it alone."},
	{"speaker":"Clover","portrait":"clover_dragon_smirk","text":"Yeah, professor. Don't get all sappy on me."},
	{"speaker":"Tremor Binder","portrait":"binder_neutral","text":"Thank you. I won't pretend this seal solves every question. But I want to keep learning, and make sure nobody gets hurt."},
	{"speaker":"Tremor Binder","portrait":"binder_excited","text":"Also, I am now seventy percent certain the migration follows a gigantic invisible goose."},
	{"speaker":"Clover","portrait":"clover_dragon_smirk","text":"There it is."},
	{"speaker":"Vyrden","portrait":"vyrden_serene","text":"An invisible goose. A rather bold hypothesis."}
]
var ability_modal_open:=false
var ability_modal_selected:=""
var ability_modal:Control
var trio_battle: Trio
var trio_practice := false
var trio_spec: Dictionary = {}
var trio_submenu := ""
var trio_cue := ""
var trio_prior_power: Dictionary = {}
var trio_cinematic_until := 0
var story_battle: StoryBattle
var story_battle_spec: Dictionary = {}
var story_battle_cue := ""
var story_battle_was_powered := false
var street_battle := false
var adventure_actor := ""
var adventure_event: Dictionary = {}
var adventure_phase := ""
var adventure_lines: Array = []
var adventure_line := 0
var invasion_checked:=false
var invasion_win:=false
var invasion_index:=0
var practice_cue := ""
var practice_cue_powered := false
var training_actor := "calysta"
var technique_menu := false
var game: Control
var generation := 0
var stack: VBoxContainer
var underlay: TextureRect
var cast: TextureRect
var paragraphs: Label
var primary: Button
var pager: HBoxContainer
var prior_text: Button
var next_text: Button
var text_position: Label
var visible_lines := 4
var save_warning: Label

func setup(owner: Control) -> void:
	game = owner
	name = "BladesOpening"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	progress = Save.read()
	_load_story()
	get_viewport().size_changed.connect(_on_resize)
	_render()

func _load_story() -> void:
	story_pages.clear()
	var sections: Array = []
	for path in STORY_FILES:
		var group: Variant = Content.read_dictionary(path).get("sections")
		if not group is Array:
			return
		sections.append_array(group)
	if sections.size() != SECTION_IDS.size():
		return
	var seen := {}
	for i in sections.size():
		var section: Variant = sections[i]
		if not section is Dictionary or section.get("id") != SECTION_IDS[i]:
			story_pages.clear()
			return
		var pages: Variant = section.get("pages")
		if not pages is Array or pages.is_empty():
			story_pages.clear()
			return
		for j in pages.size():
			var page: Variant = pages[j]
			if not page is Dictionary or not page.get("id") is String or page.id.is_empty() or seen.has(page.id) or not page.get("text") is String:
				story_pages.clear()
				return
			seen[page.id] = true
			var record: Dictionary = page.duplicate(true)
			record["section"] = section["id"]
			record["title"] = str(section.get("title", "Blades"))
			record["lead"] = str(page.get("lead", section.get("lead", "")))
			record["checkpoint"] = j == 0 or page.get("checkpoint", false) == true or page.get("battle") is Dictionary or STORY_SAVINGS.has(page.id)
			if not story_pages.is_empty() and story_pages.back().get("battle") is Dictionary:
				record["checkpoint"] = true
			story_pages.append(record)

func _section_start(section_id: String) -> int:
	for index in story_pages.size():
		if story_pages[index]["section"] == section_id:
			return index
	return -1


static func dragon_unlocked(data: Dictionary) -> bool:
	return Techniques.actor_unlocked(data, Techniques.DRAGON)


static func vyrden_unlocked(data:Dictionary)->bool:
	return Techniques.actor_unlocked(data,Techniques.VYRDEN)


static func champ_unlocked(data:Dictionary)->bool:
	return Techniques.actor_unlocked(data,Techniques.CHAMP)


static func jacket_unlocked(data: Dictionary) -> bool:
	return Techniques.actor_unlocked(data, Techniques.JACKET)


static func opening_passed(data: Dictionary) -> bool:
	var key := str(data.get("checkpoint", ""))
	return key in [COMPLETE, CH12_COMPLETE, CH14_COMPLETE, CH17_COMPLETE, CH18_COMPLETE, CH22_COMPLETE, CH26_COMPLETE] or key.left(5) in ["ch04_", "ch05_", "ch06_", "ch07_", "ch08_", "ch09_", "ch10_", "ch11_", "ch12_", "ch13_", "ch14_", "ch15_", "ch16_", "ch17_", "ch18_", "ch19_", "ch20_", "ch21_", "ch22_", "ch23_", "ch24_", "ch25_", "ch26_"] or bool(data.get("flags", {}).get("grocery_store_resolved", false))


func _checkpoint_index() -> int:
	var key: String = progress["checkpoint"]
	for index in story_pages.size():
		if story_pages[index]["id"] == key and story_pages[index]["checkpoint"]:
			return index
	return -1

func _on_resize() -> void:
	_render.call_deferred()

func _compact() -> bool:
	var view := get_viewport_rect().size
	return view.x < 745 or view.y < 510 or OS.has_feature("mobile")

func _render() -> void:
	if is_queued_for_deletion():
		return
	generation += 1
	for child in get_children():
		remove_child(child)
		child.queue_free()
	paragraphs = null
	primary = null
	pager = null
	var shade := ColorRect.new()
	shade.color = Color("#171a2e")
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	underlay = TextureRect.new()
	underlay.name = "BladesBackdrop"
	underlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	underlay.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	underlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(underlay)
	underlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bounds := MarginContainer.new()
	add_child(bounds)
	bounds.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right", "top", "bottom"]:
		bounds.add_theme_constant_override("margin_" + edge, 10 if _compact() else 26)
	stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6 if _compact() else 10)
	bounds.add_child(stack)
	save_warning = null
	match mode:
		"story": _story_view()
		"chapters": _chapters_view()
		"routines": _routine_view()
		"tremor_party": _tremor_party_view()
		"binder_research":_binder_research_view()
		"binder_dialogue":_binder_dialogue_view()
		"binder_shrine":_binder_shrine_view()
		"binder_archive":_binder_archive_view()
		"binder_binding":_binder_binding_view()
		"vault_hub":_vault_hub_view()
		"vault_dialogue":_vault_dialogue_view()
		"vault_shop":_vault_shop_view()
		"vault_item":_vault_item_view()
		"vault_gear":_vault_gear_view()
		"vault_equip":_vault_equip_view()
		"vault_archive":_vault_archive_view()
		"investigations":_investigation_board()
		"secret_archive":_secret_archive_view()
		"secret_scene":_secret_scene_view()
		"folklore_board":_folklore_board(false)
		"folklore_archive":_folklore_board(true)
		"folklore_case":_folklore_case()
		"folklore_dialogue":_folklore_dialogue()
		"investigation_case":_investigation_case()
		"investigation_dialogue":_investigation_dialogue()
		"clover_mystery":_mystery_view()
		"clover_mystery_dialogue":_mystery_dialogue_view()
		"clover_mystery_archive":_mystery_archive_view()
		"field_journal":_journal_view()
		"journal_entry":_journal_entry_view()
		"training": _training_view()
		"adventure": _adventure_view()
		"tremor_invasion": _invasion_view()
		"pick": _practice_picker()
		"finale_pick": _finale_picker()
		"finale_credits": _finale_credits()
		"audio_credits": _audio_credits()
		"epilogue": _epilogue_view()
		"camelot_pick": _camelot_picker()
		"camelot_bonds": _camelot_bond_picker()
		"practice": _practice_view()
		"story_battle": _story_battle_view()
		"trio_battle": _trio_battle_view()
		_: _menu_view()
	if ability_modal_open:_show_ability_modal()

## One compact read-only inspector shared by all combat variants. It has a
## fixed three-slot page and a character dropdown, so even a four-combatant
## fight doesn't add scrolling or new command rows to the battlefield.
func _ability_runtime():
	if mode=="story_battle" and story_battle!=null:return story_battle.get("abilities")
	if mode=="practice" and practice!=null:return practice.get("abilities")
	if mode=="trio_battle" and trio_battle!=null:return trio_battle.get("abilities")
	return null

func _ability_heading(parent:Node,caption:String,font_size:int,tint:Color)->void:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",5)
	parent.add_child(row)
	var label:=_text(row,caption,font_size,tint)
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label.tooltip_text=caption
	if _compact():label.max_lines_visible=1;label.clip_text=true
	var runtime=_ability_runtime()
	var feedback:String=runtime.feedback() if runtime!=null else ""
	var button:=_button(row,"BladesAbilities","Abilities" if feedback.is_empty() else "Abilities ✦",_open_ability_modal)
	button.autowrap_mode=TextServer.AUTOWRAP_OFF
	button.custom_minimum_size=Vector2(90 if _compact() else 120,29 if _compact() else 34)
	button.add_theme_font_size_override("font_size",12 if _compact() else 15)
	button.tooltip_text="Three innate ability slots." if feedback.is_empty() else feedback
	if not feedback.is_empty():button.add_theme_color_override("font_color",COLORS.calysta)

func _ability_roster()->Dictionary:
	var runtime=_ability_runtime()
	if runtime!=null:return runtime.profiles
	var output:Dictionary={}
	if mode=="finale_pick":
		for who in Techniques.NATIVE_FORMS:output[who]=Passives.player_slots(who)
	elif mode=="camelot_pick" and Techniques.camelot_unlocked(progress):
		for who in Techniques.CAMELOT_FORMS:output[who]=Passives.player_slots(who)
	else:
		for who in ["clover","calysta",Techniques.DRAGON,Techniques.JACKET,Techniques.VYRDEN,Techniques.CHAMP,Binder.BINDER]+Techniques.NATIVE_FORMS+Techniques.CAMELOT_FORMS:
			if Techniques.actor_unlocked(progress,who):output[who]=Passives.player_slots(who)
		if mode=="tremor_party":
			output.clear()
			for who in [Techniques.DRAGON,Techniques.JACKET,Techniques.VYRDEN,Techniques.CHAMP]:
				if Techniques.actor_unlocked(progress,who):output[who]=Passives.player_slots(who)
			if Binder.recruited(progress):output[Binder.BINDER]=Passives.player_slots(Binder.BINDER)
	return output

func _ability_label(who:String)->String:
	if who==Binder.BINDER:return "Tremor Binder"
	if who!=Passives.ENEMY:return Techniques.display_name(who)
	if mode=="story_battle" and story_battle!=null:return str(story_battle.enemy)
	if mode=="trio_battle" and trio_battle!=null:return str(trio_battle.enemy)
	return "Training target"

func _open_ability_modal()->void:
	ability_modal_open=true
	ability_modal_selected=""
	if mode=="story_battle" and story_battle!=null:ability_modal_selected=story_battle.hydra_actor if story_battle.is_duet() else story_battle.fighter
	elif mode=="practice" and practice!=null:ability_modal_selected=practice.fighter
	elif mode=="trio_battle" and trio_battle!=null:ability_modal_selected=trio_battle.actor()
	_show_ability_modal()

func _close_ability_modal()->void:
	ability_modal_open=false
	if is_instance_valid(ability_modal):ability_modal.queue_free()

func _ability_select(index:int,keys:Array)->void:
	if index>=0 and index<keys.size():
		ability_modal_selected=str(keys[index]);_show_ability_modal()

func _show_ability_modal()->void:
	if not ability_modal_open:return
	if is_instance_valid(ability_modal):
		if ability_modal.get_parent()==self:remove_child(ability_modal)
		ability_modal.queue_free()
	var profiles:=_ability_roster()
	if profiles.is_empty():ability_modal_open=false;return
	var keys:Array=profiles.keys()
	if ability_modal_selected not in keys:ability_modal_selected=str(keys[0])
	var short:=get_viewport_rect().size.y<395
	var shade:=ColorRect.new()
	shade.name="BladesAbilityInspector";shade.color=Color("#0e101deF")
	shade.mouse_filter=Control.MOUSE_FILTER_STOP;shade.z_index=50
	add_child(shade);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);ability_modal=shade
	var center:=CenterContainer.new();shade.add_child(center);center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter=Control.MOUSE_FILTER_STOP
	var panel:=PanelContainer.new()
	panel.custom_minimum_size.x=minf(680,get_viewport_rect().size.x-20)
	var style:StyleBoxFlat=game._panel_style()
	style.bg_color=Color("#1e223bf9");style.border_color=COLORS.calysta;style.set_content_margin_all(8 if short else 13)
	panel.add_theme_stylebox_override("panel",style);center.add_child(panel)
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",4 if short else 8);panel.add_child(body)
	_text(body,"INNATE ABILITIES  •  3 SLOTS",17 if _compact() else 23,COLORS.calysta,true)
	var select:=OptionButton.new()
	select.name="BladesAbilityCombatant"
	select.fit_to_longest_item=false
	select.custom_minimum_size.y=30 if short else 38
	select.add_theme_font_size_override("font_size",13 if _compact() else 16)
	for i in keys.size():select.add_item(_ability_label(str(keys[i])),i)
	select.select(keys.find(ability_modal_selected))
	select.item_selected.connect(_ability_select.bind(keys));body.add_child(select)
	var slots:Array=profiles[ability_modal_selected]
	for index in Passives.SLOT_COUNT:
		var panel_slot:=PanelContainer.new()
		var background:=StyleBoxFlat.new()
		background.bg_color=Color("#2d324a") if index<slots.size() else Color("#24273a")
		background.border_color=Color("#626980") if index<slots.size() else Color("#40445b")
		background.set_border_width_all(1);background.set_corner_radius_all(4);background.set_content_margin_all(5 if short else 8)
		panel_slot.add_theme_stylebox_override("panel",background)
		panel_slot.name="BladesAbilitySlot_"+str(index)
		body.add_child(panel_slot)
		var slot:=VBoxContainer.new();slot.add_theme_constant_override("separation",1);panel_slot.add_child(slot)
		if index<slots.size():
			var def:Dictionary=slots[index]
			if not def.is_empty():
				_text(slot,"%d  •  %s" % [index+1,str(def.name)],14 if _compact() else 18,COLORS.paper).name="BladesAbilityName"
				_text(slot,str(def.description),12 if short else (14 if _compact() else 16),COLORS.quiet).name="BladesAbilityDescription"
			else:_text(slot,"%d  •  Empty" % (index+1),13,COLORS.quiet)
		else:_text(slot,"%d  •  Empty" % (index+1),13,COLORS.quiet).name="BladesEmptyAbility"
	var runtime=_ability_runtime()
	var latest:String=runtime.feedback() if runtime!=null else ""
	if not latest.is_empty():
		var note:=_text(body,latest,11 if short else 13,COLORS.calysta)
		note.name="BladesAbilityFeedback";note.tooltip_text=latest
		note.max_lines_visible=1 if short else 2;note.clip_text=true
	elif ability_modal_selected==Passives.ENEMY:
		_text(body,"Story difficulty softens enemy ability effects.",11 if short else 13,COLORS.quiet)
	var done:=_button(body,"BladesAbilityClose","Close",_close_ability_modal)
	done.custom_minimum_size.y=29 if short else 42
	done.add_theme_font_size_override("font_size",13 if short else 16)

func _panel(width := 720.0) -> VBoxContainer:
	var panel := PanelContainer.new()
	var style: StyleBoxFlat = game._panel_style()
	style.bg_color = Color("#151728f4")
	style.border_color = COLORS.quiet
	style.set_content_margin_all(9 if _compact() else 17)
	panel.add_theme_stylebox_override("panel", style)
	if not _compact():
		panel.custom_minimum_size.x = minf(width, get_viewport_rect().size.x - 56)
		panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 4 if _compact() else 9)
	panel.add_child(body)
	return body

func _text(at: Node, value: String, size: int, color: Color = COLORS.paper, centered := false) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	at.add_child(label)
	return label

func _button(at: Node, key: String, title: String, callback: Callable) -> Button:
	var b := Button.new()
	b.name = key
	b.text = title
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	game._polish_button(b)
	b.add_theme_font_size_override("font_size", 15 if _compact() else 17)
	b.custom_minimum_size.y = 42 if _compact() else 45
	b.pressed.connect(_accept.bind(callback, generation))
	at.add_child(b)
	return b

func _accept(callback: Callable, token: int) -> void:
	if token == generation and callback.is_valid() and not is_queued_for_deletion():
		var audio_host := game.get_node_or_null("BattleMusic")
		if audio_host != null:
			Audio.play_named(audio_host, "ui_select", "", 1.0, -13.0)
		callback.call()

func _spacer(fill := false) -> void:
	var space := Control.new()
	if fill:
		space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(space)

func _go(target: String) -> void:
	ability_modal_open=false;ability_modal_selected=""
	if target != "story":
		_vn_stop()
		previous_story_art="";previous_story_portrait=""
	mode = target
	technique_menu = false
	preview_note = ""
	_render()

func leave_scene_for_menu() -> void:
	trio_battle=null;trio_spec.clear();trio_submenu="";trio_cinematic_until=0
	binder_shrine_replay=false;binder_party_return="routines"
	vault_replay_queue.clear();vault_replay_index=0
	investigation_id="";investigation_lines.clear();investigation_action="";vault_gear_return="vault_hub"
	mystery_replay=false;mystery_replay_data.clear();mystery_return="investigations"
	folklore_replay=false;folklore_copy.clear();folklore_id="";folklore_lines.clear();folklore_return="folklore_board"
	secret_active=false;secret_lines.clear();secret_ending=false;secret_first_clear=false
	story_battle = null
	story_battle_spec.clear()
	street_battle = false
	_clear_adventure()
	_go("menu")

func _menu_view() -> void:
	_spacer(true)
	var box := _panel()
	_text(box, "BLADES OF COURAGE AND FEROCITY", 21 if _compact() else 31, COLORS.calysta)
	_text(box, "Chapters 1–26 • Calysta, Clover & Vyrden", 14 if _compact() else 18, COLORS.quiet)
	var key := str(progress["checkpoint"])
	var begun := not key.is_empty()
	var complete := key == CH26_COMPLETE
	if complete:
		_text(box, "Story complete • Endless Horizons", 15, COLORS.paper)
		_button(box,"BladesCredits","View ending credits",_go.bind("finale_credits"))
		if Epilogue.available(progress) and not Save.is_blocked():_button(box,"BladesEpilogue","Replay epilogue" if Epilogue.seen(progress) else "Watch epilogue",_open_epilogue.bind("menu"))
	if Save.is_blocked():
		_text(box, "The Blades save cannot be used. The original file won’t be replaced.", 15, Color("#ffc2a8"))
	elif not complete:
		var valid := not story_pages.is_empty() and (not begun or key in [COMPLETE, CH12_COMPLETE, CH14_COMPLETE, CH17_COMPLETE, CH18_COMPLETE, CH22_COMPLETE] or _checkpoint_index() >= 0)
		var title := "Begin the story" if not begun else ("Continue Chapter Four" if key == COMPLETE else ("Continue Chapter Thirteen" if key == CH12_COMPLETE else ("Continue Chapter Fifteen" if key == CH14_COMPLETE else ("Continue Chapter Eighteen" if key==CH17_COMPLETE else ("Continue Chapter Nineteen" if key==CH18_COMPLETE else ("Continue Chapter Twenty-three" if key==CH22_COMPLETE else "Continue story"))))))
		var start := _button(box, "BladesContinue" if begun else "BladesBegin", title, _open_story)
		start.disabled = not valid
		if not valid:
			_text(box, "The story data or saved checkpoint is unavailable in this build.", 15, Color("#ffc2a8"))
	_button(box, "BladesChapterSelect", "Chapter Select", _enter_chapters)
	if opening_passed(progress):
		_button(box, "BladesRoutines", "Daily routines", _go.bind("routines"))
		_button(box, "BladesPractice", "Practice & Extras" if Binder.recruited(progress) or bool(RelicVault.state(progress).get("accepted",false)) or CloverMystery.available(progress) or Secrets.any_discovered(progress) else "Weapon Partner Practice", _go.bind("pick"))
	save_warning = _text(box, "", 14, Color("#ffc2a8"))
	save_warning.hide()
	_spacer(true)



func _finale_credits()->void:
	underlay.texture=_art_texture("story","ch26_horizon")
	_spacer(true)
	var box:=_panel()
	_text(box,"ENDLESS HORIZONS",23 if _compact() else 34,COLORS.calysta)
	_text(box,"Blades of Courage and Ferocity",18 if _compact() else 24,COLORS.paper)
	_text(box,"Story and characters by Brandon Day",15,COLORS.quiet)
	var game_credit:=_text(box,str(ProjectSettings.get_setting("application/config/name")),15,COLORS.quiet)
	game_credit.name="BladesGameCredit"
	_text(box,"Thank you for playing.",16,COLORS.paper)
	if Epilogue.available(progress) and not Save.is_blocked():_button(box,"BladesCreditsEpilogue","Replay epilogue" if Epilogue.seen(progress) else "Continue to epilogue",_open_epilogue.bind("finale_credits"))
	_button(box,"BladesAudioCredits","Audio credits",_go.bind("audio_credits"))
	_button(box,"BladesFinaleCreditsBack","Return to Blades",_go.bind("menu"))
	_spacer(true)

func _audio_credits()->void:
	underlay.texture=_art_texture("story","ch26_horizon")
	_spacer(true)
	var box:=_panel()
	_text(box,"Audio credits",20 if _compact() else 26,COLORS.calysta)
	_text(box,"Freesound · CC BY 4.0",13,COLORS.quiet)
	for i in AudioCredits.ATTRIBUTIONS.size():
		var entry: Dictionary = AudioCredits.ATTRIBUTIONS[i]
		var source:=_button(box,"BladesAudioSource%d" % i,"%s · %s" % [entry.title,entry.author],_open_credit_link.bind(entry.url))
		source.tooltip_text=entry.url
	_text(box,AudioCredits.MODIFICATIONS,12,COLORS.quiet)
	var license:=_button(box,"BladesAudioLicense","CC BY 4.0 license",_open_credit_link.bind(AudioCredits.LICENSE_URL))
	license.tooltip_text=AudioCredits.LICENSE_URL
	_button(box,"BladesAudioBack","Back to ending credits",_go.bind("finale_credits"))
	_spacer(true)

func _open_credit_link(url:String)->void:
	OS.shell_open(url)


func _open_epilogue(return_to:String)->void:
	if not Epilogue.available(progress) or Save.is_blocked():return
	epilogue_return=return_to
	epilogue_index=0
	_go("epilogue")

func _epilogue_view()->void:
	if not Epilogue.available(progress):_go("menu");return
	var size:=get_viewport_rect().size
	var short:=size.y<475
	var wide:=short and size.x>=600
	var line:Dictionary=Epilogue.LINES[epilogue_index]
	underlay.texture=_art_texture("story","ch26_horizon")
	underlay.modulate=Color(.42,.44,.53)
	_spacer(true)
	var box:=_panel(1050)
	_text(box,"EPILOGUE · "+Epilogue.TITLE.to_upper(),17 if short else (21 if _compact() else 28),COLORS.calysta)
	var layout:BoxContainer=HBoxContainer.new() if wide else VBoxContainer.new()
	box.add_child(layout)
	var art:=TextureRect.new()
	art.name="BladesEpilogueIllustration"
	art.texture=_art_texture("story",str(line.art))
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size=Vector2(300,170) if wide else Vector2(0,190 if _compact() else 320)
	art.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	layout.add_child(art)
	var words:=VBoxContainer.new()
	words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	layout.add_child(words)
	_text(words,str(line.speaker),16 if short else 19,COLORS.calysta)
	_text(words,str(line.text),15 if short else (17 if _compact() else 20),COLORS.paper)
	_text(words,"%d / %d" % [epilogue_index+1,Epilogue.LINES.size()],12,COLORS.quiet)
	var footer:=HBoxContainer.new()
	box.add_child(footer)
	var last:=epilogue_index+1==Epilogue.LINES.size()
	var next:=_button(footer,"BladesEpilogueNext","Finish epilogue" if last else "Continue",_epilogue_next)
	next.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var leave:=_button(footer,"BladesEpilogueLeave","Return",_go.bind(epilogue_return))
	leave.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if short:
		for b in footer.get_children():b.custom_minimum_size.y=34
	save_warning=_text(box,"",13,Color("#ffc2a8"));save_warning.hide()
	_spacer(true)

func _epilogue_next()->void:
	if mode!="epilogue" or not Epilogue.available(progress):return
	if epilogue_index+1<Epilogue.LINES.size():epilogue_index+=1;_render();return
	if not Epilogue.seen(progress):
		var data:=progress.duplicate(true)
		if not Epilogue.finish(data) or not _commit(data):return
		_go("camelot_pick")
	else:_go(epilogue_return)

func _camelot_picker()->void:
	if not Techniques.camelot_unlocked(progress):_go("finale_pick");return
	_spacer(true)
	var box:=_panel(820)
	var short:=get_viewport_rect().size.y<390
	_ability_heading(box,"CAMELOT LEGENDS",19 if short else 28,COLORS.calysta)
	_text(box,"Postgame bonus fighters • Non-canon practice",13 if short else 16,COLORS.quiet)
	var forms:=GridContainer.new()
	forms.columns=2 if get_viewport_rect().size.x>=600 else 1
	box.add_child(forms)
	for who in Techniques.CAMELOT_FORMS:
		var choice:=_button(forms,"BladesCamelot_"+who,Techniques.display_name(who),_begin_practice.bind(who))
		choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if short:choice.custom_minimum_size.y=34
	_button(box,"BladesCamelotBonds","Camelot Bond Ultimates",_go.bind("camelot_bonds"))
	_button(box,"BladesCamelotBack","Back to finale forms",_go.bind("finale_pick"))
	_button(box,"BladesCamelotMenu","Return to Blades",_go.bind("menu"))
	_spacer(true)

func _camelot_bond_picker()->void:
	if not Techniques.camelot_unlocked(progress):_go("camelot_pick");return
	_spacer(true)
	var box:=_panel(960)
	var short:=get_viewport_rect().size.y<395
	_text(box,"CAMELOT BOND ULTIMATES",18 if short else (21 if _compact() else 28),COLORS.calysta)
	_text(box,"Non-canon pair practice • Earn Bond through attacks and protecting your partner.",12 if short else 15,COLORS.quiet)
	var pairs:=GridContainer.new()
	pairs.columns=2 if get_viewport_rect().size.x>=600 else 1
	box.add_child(pairs)
	for id in Trio.CAMELOT_BONDS:
		var bond:Dictionary=Trio.PAIRS[id]
		var names:=PackedStringArray()
		for who in bond.members:names.append(Techniques.display_name(who))
		var b:=_button(pairs,"BladesCamelotBond_"+id,str(bond.name)+"\n"+" + ".join(names),_practice_camelot_bond.bind(id))
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y=42 if short else 54
		if short:b.add_theme_font_size_override("font_size",12)
	_button(box,"BladesCamelotBondsBack","Back to Camelot legends",_go.bind("camelot_pick"))
	_spacer(true)

func _practice_camelot_bond(id:String)->void:
	if mode!="camelot_bonds" or not Techniques.camelot_unlocked(progress) or id not in Trio.CAMELOT_BONDS:return
	_begin_trio(Trio.camelot_bond_record(id),true)

func _enter_chapters() -> void:
	chapter_list_page = 0
	_go("chapters")


func _cleared_sections() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if Save.is_blocked():
		return result
	var boundary := _checkpoint_index()
	if progress["checkpoint"] == COMPLETE:
		boundary = _section_start("chapter_04")
	elif progress["checkpoint"] == CH12_COMPLETE:
		boundary = _section_start("chapter_13")
	elif progress["checkpoint"] == CH14_COMPLETE:
		boundary = _section_start("chapter_15")
	elif progress["checkpoint"] == CH17_COMPLETE:
		boundary = _section_start("chapter_18")
	elif progress["checkpoint"] == CH18_COMPLETE:
		boundary = _section_start("chapter_19")
	elif progress["checkpoint"] == CH22_COMPLETE:
		boundary = _section_start("chapter_23")
	elif progress["checkpoint"] == CH26_COMPLETE:
		boundary = story_pages.size()
	var start := 0
	while start < boundary:
		var section := str(story_pages[start]["section"])
		var stop := start + 1
		while stop < story_pages.size() and story_pages[stop]["section"] == section:
			stop += 1
		if stop > boundary:
			break
		result.append({"id": section, "start": start, "stop": stop, "title": story_pages[start]["title"]})
		start = stop
	return result


func _chapters_view() -> void:
	_spacer(true)
	var box := _panel()
	_text(box, "CHAPTER SELECT", 21 if _compact() else 30, COLORS.calysta)
	var cleared := _cleared_sections()
	var short := get_viewport_rect().size.y < 445
	var capacity := 3 if short else 5
	# At 320px landscape a navigation row needs the space of one chapter.
	if get_viewport_rect().size.y <= 335 and cleared.size() > 3:
		capacity = 2
	var count := maxi(1, ceili(float(cleared.size()) / capacity))
	chapter_list_page = clampi(chapter_list_page, 0, count - 1)
	if not short or cleared.is_empty():
		_text(box, "Finish a chapter to unlock it here." if cleared.is_empty() else "Replay only. Your progress doesn’t change.", 14, COLORS.quiet)
	for i in range(chapter_list_page * capacity, mini((chapter_list_page + 1) * capacity, cleared.size())):
		var entry: Dictionary = cleared[i]
		_button(box, "BladesReplay_" + entry.id, entry.title, _open_replay.bind(entry.id))
	if count > 1:
		var nav := HBoxContainer.new()
		box.add_child(nav)
		var prev := _button(nav, "BladesChaptersPrev", "‹ Prev", _chapter_page.bind(-1))
		var next := _button(nav, "BladesChaptersNext", "Next ›", _chapter_page.bind(1))
		prev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		prev.disabled = chapter_list_page == 0
		next.disabled = chapter_list_page + 1 >= count
		nav.move_child(_text(nav, "%d / %d" % [chapter_list_page + 1, count], 13, COLORS.quiet), 1)
	var footer := HBoxContainer.new()
	box.add_child(footer)
	_button(footer, "BladesStoryGallery", "Story gallery", game._vn_open_archive.bind("blades",true)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(footer, "BladesChaptersBack", "Back to Blades", _go.bind("menu")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spacer(true)


func _chapter_page(direction: int) -> void:
	chapter_list_page += direction
	_render()


func _open_replay(section: String) -> void:
	if mode != "chapters" or replaying:
		return
	for entry in _cleared_sections():
		if entry.id != section:
			continue
		replaying = true
		replay_end = int(entry.stop)
		page_index = int(entry.start)
		inspection = ""
		story_text_page = 0
		_go("story")
		return


func leave_replay() -> void:
	if not replaying:
		return
	replaying = false
	replay_end = -1
	story_battle = null
	story_battle_spec.clear()
	_go("chapters")


func resume_from_title() -> void:
	if progress.get("checkpoint", "") not in ["", COMPLETE, CH12_COMPLETE, CH14_COMPLETE, CH17_COMPLETE, CH18_COMPLETE, CH22_COMPLETE, CH26_COMPLETE] and _checkpoint_index() >= 0:
		_open_story()


func _open_story() -> void:
	replaying = false
	if story_pages.is_empty():
		return
	story_battle = null
	story_battle_spec.clear()
	var index := _checkpoint_index()
	if progress["checkpoint"] in [COMPLETE, CH12_COMPLETE, CH14_COMPLETE, CH17_COMPLETE, CH18_COMPLETE, CH22_COMPLETE]:
		index = _section_start({COMPLETE:"chapter_04", CH12_COMPLETE:"chapter_13", CH14_COMPLETE:"chapter_15", CH17_COMPLETE:"chapter_18", CH18_COMPLETE:"chapter_19", CH22_COMPLETE:"chapter_23"}[progress["checkpoint"]])
		if index < 0 or not _save_checkpoint(index):
			return
	if index < 0:
		if progress["checkpoint"] != "" or not _save_checkpoint(0):
			_warn_save()
			return
		index = 0
	page_index = index
	inspection = ""
	story_text_page = 0
	_go("story")

func _save_checkpoint(next: int, opening_finish := false, twelve_finish := false, fourteen_finish := false, seventeen_finish := false, eighteen_finish := false, twentytwo_finish := false) -> bool:
	var data := progress.duplicate(true)
	var key:String=CH26_COMPLETE if next>=story_pages.size() else str(story_pages[next]["id"])
	if opening_finish:key=COMPLETE
	elif twelve_finish:key=CH12_COMPLETE
	elif fourteen_finish:key=CH14_COMPLETE
	elif seventeen_finish:key=CH17_COMPLETE
	elif eighteen_finish:key=CH18_COMPLETE
	elif twentytwo_finish:key=CH22_COMPLETE
	data["checkpoint"] = key
	var flags: Dictionary = data["flags"]
	match key:
		"back_mid_jump": flags["excalibur_chosen"] = true
		"clover_wakes_in_glass": flags["boy_rescued"] = true
		"before_the_bakery": flags["gram_drawn_in_dream"] = true
		"owner_offers_help":
			flags["gram_pendant_found"] = true
			flags["clover_injured"] = true
		COMPLETE: flags["grocery_store_resolved"] = true
		CH12_COMPLETE: flags["chapter12_complete"] = true
		CH14_COMPLETE:
			flags["chapter14_complete"] = true
			flags["ch14_dragon_revealed"] = true
			flags["ch13_jacket_revealed"] = true
		CH17_COMPLETE: flags["chapter17_complete"] = true
		CH18_COMPLETE:
			flags["chapter18_complete"]=true
			flags["ch18_trio_unlocked"]=true
			flags["ch18_champ_adopted"]=true
		CH22_COMPLETE: flags["chapter22_complete"] = true
		CH26_COMPLETE: flags["chapter26_complete"] = true
		"ch16_fafnir_reveal": flags["ch16_fafnir_revealed"] = true
		"ch14_gram_transforms": flags["ch14_dragon_revealed"] = true
		"ch13_annie_door": flags["ch13_jacket_revealed"] = true
		"ch06_track_finish": flags["blades_streets_unlocked"] = true
		SAVINGS_REVEAL:
			if not bool(flags.get(SAVINGS_REVEAL, false)):
				data["street_savings_lost"] = int(data.get("street_savings", 0))
				data["street_savings"] = 0
				flags[SAVINGS_REVEAL] = true
	if STORY_SAVINGS.has(key) and not bool(flags.get("savings_credit_" + key, false)) and not bool(flags.get(SAVINGS_REVEAL, false)):
		# Freeze legacy adventure XP before depositing story money: these
		# canonical earnings are not completed daily adventure events.
		var ledger: Dictionary = data.get("adventures", {}).duplicate(true)
		ledger["clover"] = Adventures.completed(data, "clover")
		data["adventures"] = ledger
		data["street_savings"] = mini(1000000, int(data.get("street_savings", 0)) + int(STORY_SAVINGS[key]))
		flags["savings_credit_" + key] = true
	# General clear marker: old saves retain all prior flag values.
	if next >= 0 and next < story_pages.size() and story_pages[next]["section"] in SECTION_IDS.slice(5):
		flags["blades_streets_unlocked"] = true
	return _commit(data)

func _commit(data: Dictionary) -> bool:
	if not Save.write(data):
		_warn_save()
		return false
	progress = data
	if is_instance_valid(game) and game.has_method("_note_blades_commit"):
		game._note_blades_commit(data)
	return true

func _warn_save() -> void:
	if is_instance_valid(save_warning):
		save_warning.text = "Couldn’t save Blades. No progress was written."
		save_warning.show()

func _advance_story() -> void:
	if inspection != "":
		inspection = ""
		story_text_page = 0
		_render()
		return
	if primary == null or primary.disabled or mode != "story":
		return
	var current: Dictionary = story_pages[page_index]
	VnArchive.mark_read("blades",_vn_key(current))
	var action := str(current.get("action","Continue"))
	if action != "Continue":
		VnArchive.note("blades",_vn_key(current)+":choice","Choice",action)
	if current.get("battle") is Dictionary:
		_start_story_battle(current["battle"])
		return
	_advance_story_page()


func _advance_story_page() -> void:
	var next := page_index + 1
	if replaying and next >= replay_end:
		leave_replay()
		return
	# Keep the original opening completion boundary and legacy saves intact.
	if not replaying and next == _section_start("chapter_04"):
		if _save_checkpoint(next, true):
			_go("menu")
		return
	if not replaying and next == _section_start("chapter_13"):
		if _save_checkpoint(next, false, true):
			_go("menu")
		return
	if not replaying and next == _section_start("chapter_15"):
		if _save_checkpoint(next, false, false, true):
			_go("menu")
		return
	if not replaying and next == _section_start("chapter_18"):
		if _save_checkpoint(next, false, false, false, true):
			_go("menu")
		return
	if not replaying and next == _section_start("chapter_19"):
		if _save_checkpoint(next, false, false, false, false, true):
			_go("menu")
		return
	if not replaying and next == _section_start("chapter_23"):
		if _save_checkpoint(next, false, false, false, false, false, true):
			_go("menu")
		return
	if next >= story_pages.size():
		if _save_checkpoint(next):
			_go("finale_credits")
		return
	if not replaying and story_pages[next]["checkpoint"] and not _save_checkpoint(next):
		return
	page_index = next
	story_text_page = 0
	_go("story")


func _battle_difficulty() -> String:
	return str(game.save_data.get("settings", {}).get("difficulty", "normal"))


func _begin_encounter(data: Dictionary, optional_street := false) -> bool:
	var spec := data.duplicate(true)
	if spec.get("initial_blade", false) and not bool(spec.get("secret_first_clash",false)):
		spec["always_blade"] = true
	if spec.get("id") == "ch12_warehouse_fight":
		spec["allow_blade"] = false
		spec["player_sprite"] = "ch12_clover_claw"
		spec["player_action_atlas"] = "ch12_clover_claw_action_atlas"
		spec["enemy_variants"] = ["ch12_warehouse_criminal_2", "ch12_warehouse_criminal_3"]
	# Chapter replay uses only knowledge appropriate to that chapter.
	# The warehouse has a fixed, swordless outcome; the engine disables
	# techniques there regardless of later training.
	var chapter_cap := 12 if optional_street else maxi(0, SECTION_IDS.find(story_pages[page_index]["section"]))
	spec["known_moves"] = Techniques.known(progress, str(spec.get("fighter", "")), chapter_cap)
	if Techniques.is_finale(str(spec.get("fighter",""))):spec["known_moves"]=Techniques.starters(str(spec.fighter))
	if spec.get("hydra_duet", false):
		spec["known_moves"] = Techniques.starters(Techniques.DRAGON)
		spec["ally_fighter"] = Techniques.JACKET
		spec["ally_level"] = Adventures.level(progress,Techniques.JACKET)
		spec["ally_moves"] = Techniques.starters(Techniques.JACKET)
	spec["player_level"] = Adventures.level(progress, str(spec.get("fighter", "")))
	if spec.get("id")=="ch23_mordred_duet":
		spec["known_moves"]=Techniques.starters(Techniques.DRAGON)
		spec["ally_fighter"]=Techniques.EXCALIBUR
		spec["ally_moves"]=Techniques.starters(Techniques.EXCALIBUR)
		spec["ally_level"]=8
		spec["initial_blade"]=true
		spec["player_level"]=maxi(5,int(spec.player_level))
	var candidate := StoryBattle.new()
	if not candidate.configure(spec, _battle_difficulty()):
		return false
	story_battle = candidate
	story_battle_spec = spec
	street_battle = optional_street
	story_battle_cue = ""
	story_battle_was_powered = false
	_go("story_battle")
	return true


func _start_story_battle(data: Dictionary) -> void:
	_vn_stop()
	if not replaying and not _save_checkpoint(page_index):
		return
	if not _begin_encounter(data):
		_warn_save()


func _story_battle_background() -> Texture2D:
	if secret_active:return _art_texture("story","ch08_alley")
	if street_battle:
		return _art_texture("story", str(adventure_event.get("location", "alley")))
	var page: Dictionary = story_pages[page_index]
	return _art_texture("story", str(page.get("art_fallback", page.get("art", ""))))


func _story_battle_view() -> void:
	if story_battle == null:
		_go("menu")
		return
	if story_battle.is_duet():
		_hydra_battle_view()
		return
	_spacer(true)
	var box := _panel(870)
	var memory := bool(story_battle.spec.get("memory_duel", false))
	var holdout := story_battle.is_morgan_duel() or story_battle.is_finale_holdout()
	var accent: Color = COLORS.calysta if memory else COLORS.get(story_battle.fighter, COLORS.quiet)
	var short := get_viewport_rect().size.y < 475
	var header := box
	var area: Control = box
	if short:
		var split := HBoxContainer.new()
		split.add_theme_constant_override("separation", 7)
		box.add_child(split)
		header = VBoxContainer.new()
		header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_theme_constant_override("separation", 3)
		split.add_child(header)
		area = split
	var stage := StoryBattleStage.new()
	stage.custom_minimum_size = Vector2(145, 95) if short else Vector2(0, 168 if _compact() else 245)
	stage.setup_story(story_battle, accent, story_battle_cue, story_battle_was_powered, _story_battle_background())
	story_battle_cue = ""
	story_battle_was_powered = false
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.add_child(stage)
	_ability_heading(header,str(story_battle.spec.get("label","Encounter")),17 if _compact() else 24,accent)
	_text(header, "%s Lv%d %d/%d HP  •  %s %d/%d HP" % [Techniques.display_name(story_battle.fighter), story_battle.level, story_battle.hp, story_battle.max_hp, story_battle.enemy + (" ward" if holdout else ""), story_battle.target_hp, story_battle.max_target_hp], 13 if short else 15, COLORS.paper)
	if story_battle.allow_blade:
		var status := "%s gauge: %d%%" % [story_battle.partner, story_battle.gauge]
		if story_battle.active_turns > 0:
			status = "%s active • %d turns left" % [story_battle.partner, story_battle.active_turns]
		_text(header, status, 14, accent)
		var meter := ProgressBar.new()
		meter.name = "BladesStoryGauge"
		meter.custom_minimum_size.y = 8
		meter.show_percentage = false
		meter.value = story_battle.gauge
		header.add_child(meter)
	var message := story_battle.message if not story_battle.message.is_empty() else (str(story_battle.narrative) if not story_battle.narrative.is_empty() else "Choose an action.")
	if bool(story_battle.spec.get("hydra_duet", false)) and not story_battle.finished() and (story_battle.turn + 1) % 3 == 0:
		message += " Emerald fire is gathering — guard!"
	if holdout and not story_battle.finished():
		message = "%s • %d/%d exchanges" % [story_battle.finale_telegraph() if story_battle.is_finale_holdout() else story_battle.morgan_telegraph(), mini(story_battle.turn + 1,story_battle.turn_limit), story_battle.turn_limit]
		if story_battle.turn>0:message = "%d dealt / %d taken • " % [story_battle.last_damage,story_battle.last_counter] + message
	elif story_battle.is_first_clash() and not story_battle.finished():
		message=story_battle.first_clash_telegraph()
		if story_battle.turn>0:message="%d dealt / %d taken • " % [story_battle.last_damage,story_battle.last_counter]+message
	elif memory and not story_battle.finished():
		message += "  •  Exchange %d / %d" % [story_battle.turn + 1, story_battle.turn_limit]
	if story_battle.finished():
		message = "The encounter reaches its story conclusion." if story_battle.result == "story_defeat" else ("Encounter complete." if story_battle.success() else "Defeated. Retry the encounter without changing story progress.")
		if holdout and story_battle.success():
			message = "The battle continues in the story." if story_battle.is_finale_holdout() else "Vyrden finds an opening. The battle continues in the story."
		elif memory:
			message = "Arthur cannot bring himself to take his son’s life. The memory continues."
		if story_battle.is_first_clash() and story_battle.success():message="The boy stops attacking. Calysta lowers her blade."
		if street_battle and story_battle.success():
			message = "Enemies knocked out, still alive." if adventure_actor == "calysta" else "Enemies defeated."
	var battle_log:=_text(box,message,13 if short else 15,COLORS.quiet)
	battle_log.tooltip_text=message
	if short:battle_log.max_lines_visible=2;battle_log.clip_text=true
	if story_battle.finished():
		if story_battle.success():
			_button(box, "BladesStoryBattleContinue", "Continue" if street_battle or secret_active else "Continue the story", _finish_story_battle)
		else:
			_button(box, "BladesStoryBattleRetry", "Retry encounter", _retry_story_battle)
	elif technique_menu and not story_battle.known_moves.is_empty():
		_move_buttons(box, story_battle, _story_battle_act)
	else:
		var commands := HBoxContainer.new()
		box.add_child(commands)
		_button(commands, "BladesStoryStrike", "Clarent strike" if memory else "Strike", _story_battle_act.bind("strike")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_button(commands, "BladesStoryGuard", "Parry" if memory else "Guard", _story_battle_act.bind("guard")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if story_battle.allow_blade:
			var other := HBoxContainer.new()
			box.add_child(other)
			var activate := _button(other, "BladesStoryActivate", "Activate %s" % story_battle.partner, _story_battle_act.bind("activate"))
			activate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			activate.disabled = not story_battle.can_activate()
			if not story_battle.known_moves.is_empty():
				_button(other, "BladesMoves", "Techniques", _toggle_techniques).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		elif not story_battle.known_moves.is_empty():
			_button(commands,"BladesMoves","Techniques",_toggle_techniques).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var footer: Node = box
	if technique_menu and not story_battle.finished() and not story_battle.known_moves.is_empty():
		var buttons := HBoxContainer.new()
		box.add_child(buttons)
		footer = buttons
		_button(footer, "BladesMovesBack", "Basic actions", _toggle_techniques).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(footer, "BladesStoryBattleLeave", "Leave alternate duel" if secret_active else ("Back to routines" if street_battle else "Return to checkpoint"), _leave_story_battle).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_warning = _text(box, "", 13, Color("#ffc2a8"))
	save_warning.hide()
	_spacer(true)

func _hydra_battle_view() -> void:
	_spacer(true)
	var box := _panel(1180)
	var short:=get_viewport_rect().size.y<475
	var wide:=get_viewport_rect().size.x>=600 and get_viewport_rect().size.x>get_viewport_rect().size.y
	var finale:=story_battle.is_finale_duet()
	_ability_heading(box,"MORDRED • TREMENDOUS MIGHT" if finale else "LERNAEAN HYDRA • THE TIME TO ACT",16 if _compact() else 24,COLORS.calysta)
	var header:=box
	var arena_parent:Control=box
	if wide:
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",6)
		box.add_child(row)
		header=VBoxContainer.new();header.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		header.add_theme_constant_override("separation",3);header.custom_minimum_size.x=190 if short else 240;header.size_flags_stretch_ratio=.68;row.add_child(header)
		arena_parent=row
	var stage=FinaleDuetStage.new() if finale else HydraStage.new()
	stage.custom_minimum_size=Vector2(180,102) if short else Vector2(0,195 if _compact() else 350)
	stage.size_flags_horizontal=Control.SIZE_EXPAND_FILL;stage.size_flags_stretch_ratio=2.0
	if finale:stage.setup_finale(story_battle,story_battle_cue,_story_battle_background())
	else:stage.setup_hydra(story_battle,story_battle_cue)
	var finished_cinematic:=story_battle_cue=="bond"
	story_battle_cue=""
	story_battle_was_powered=false
	arena_parent.add_child(stage)
	var b:=story_battle
	_text(header,"Clover %d/%d HP · Gram %s" % [b.hp,b.max_hp,("%dt" % b.active_turns) if b.active_turns>0 else ("%d%%" % b.gauge)],13 if _compact() else 16,COLORS.clover)
	_text(header,("Calysta %d/%d HP · Excalibur" % [b.hydra_ally_hp,b.hydra_ally_max_hp]) if finale else ("Calysta %d/%d HP · Excalibur %s" % [b.hydra_ally_hp,b.hydra_ally_max_hp,("%dt" % b.hydra_ally_blade_turns) if b.hydra_ally_blade_turns>0 else ("%d%%" % b.hydra_ally_gauge)]),13 if _compact() else 16,COLORS.calysta)
	if finale:
		_text(header,"Mordred %d/%d · %s" % [b.target_hp,b.max_target_hp,"Armor ready" if b.enemy_helmet else "Armor cracked"],13 if _compact() else 16,COLORS.paper)
	else:
		_text(header,"Hydra defense %d/%d · Bond %d%%" % [b.target_hp,b.max_target_hp,b.hydra_bond],13 if _compact() else 16,COLORS.paper)
		var meter:=ProgressBar.new();meter.name="BladesHydraBondGauge";meter.custom_minimum_size.y=8
		meter.show_percentage=false;meter.value=b.hydra_bond;header.add_child(meter)
	var callout:=("Hold out for %d rounds. Guard against heavy blows; use stronger attacks to crack his armor." % b.turn_limit if finale else "Attack together to stop regeneration. Finish at Bond 100%, defense ≤35%.") if b.message.is_empty() else b.message
	if not b.finished():
		_text(box,"Round %d · %s’s turn · %s" % [b.hydra_round,Techniques.display_name(b.hydra_actor),(b.finale_telegraph() if finale else b.hydra_telegraph())],13 if _compact() else 16,COLORS.calysta)
	var battle_message:=_text(box,callout,12 if short else (13 if _compact() else 15),COLORS.quiet)
	battle_message.tooltip_text=callout
	if short:battle_message.max_lines_visible=2;battle_message.clip_text=true
	if b.finished():
		if b.success():
			var cont:=_button(box,"BladesStoryBattleContinue","Continue the story",_finish_story_battle)
			if finished_cinematic and not bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion",false)):
				cont.disabled=true
				_hydra_cinematic_overlay()
				get_tree().create_timer(HydraStage.BOND_TIME).timeout.connect(func():
					if is_instance_valid(cont):cont.disabled=false)
		else:
			_button(box,"BladesStoryBattleRetry","Retry encounter",_retry_story_battle)
	elif technique_menu:
		var moves:=b.current_known_moves()
		var row:HBoxContainer
		# Story-use techniques are available to their own fighter only.
		for i in moves.size():
			if i%2==0:row=HBoxContainer.new();box.add_child(row)
			var id:String=moves[i]
			var info:=Techniques.definition(id)
			var reason:=b.unavailable(id)
			var btn:=_button(row,"BladesTechnique_"+id,str(info.name)+( " · "+reason if not reason.is_empty() else ""),_story_battle_act.bind(id))
			btn.disabled=not b.can_use(id);btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_button(box,"BladesMovesBack","Basic actions",_toggle_techniques)
	else:
		var basics:=HBoxContainer.new();box.add_child(basics)
		for action in ["strike","guard","guard_ally"]:
			var title:="Guard ally" if action=="guard_ally" else str(action).capitalize()
			var node_name:="BladesStoryGuardAlly" if action=="guard_ally" else "BladesStory"+str(action).capitalize()
			var command:=_button(basics,node_name,title,_story_battle_act.bind(action))
			command.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			if action=="guard_ally" and finale:command.disabled=not b.can_duet_cover()
		if wide:_button(basics,"BladesStoryBattleLeave","Back",_leave_story_battle).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var other:=HBoxContainer.new();box.add_child(other)
		var activate:=_button(other,"BladesStoryActivate","Renew Blade",_story_battle_act.bind("activate"))
		activate.size_flags_horizontal=Control.SIZE_EXPAND_FILL;activate.disabled=not b.can_activate()
		_button(other,"BladesMoves","Techniques",_toggle_techniques).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if not finale:
			var bond:=_button(other if wide else box,"BladesHydraBond","Bond Ultimate" if short else "Bond Ultimate • Courage & Ferocity",_story_battle_act.bind("bond"))
			bond.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			bond.disabled=not b.can_bond_finish()
			bond.tooltip_text="Both alive, both turns available, Bond 100%, Hydra defense 35% or lower."
	if not wide or b.finished() or technique_menu:_button(box,"BladesStoryBattleLeave","Return to checkpoint",_leave_story_battle)
	if short:
		for child in box.find_children("*","Button",true,false):
			child.custom_minimum_size.y=34
			child.add_theme_font_size_override("font_size",13)
	save_warning=_text(box,"",13,Color("#ffc2a8"));save_warning.hide()
	_spacer(true)




func _hydra_cinematic_overlay() -> void:
	preload("res://scripts/blades/bond_cinematic.gd").show_on(self, "hydra", HydraStage.BOND_TIME, bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion",false)))

func _story_battle_act(action: String) -> void:
	if mode != "story_battle" or story_battle == null:
		return
	var was_powered := story_battle.active_turns > 0
	if not story_battle.act(action).is_empty():
		story_battle_cue = action
		story_battle_was_powered = was_powered
		technique_menu = false
		_render()


func _retry_story_battle() -> void:
	if story_battle == null or not story_battle.finished() or story_battle.success():
		return
	_begin_encounter(story_battle_spec, street_battle)


func _finish_story_battle() -> void:
	if story_battle == null or not story_battle.success():
		return
	if secret_active:
		if not story_battle.is_first_clash():return
		var data:=progress.duplicate(true)
		secret_first_clear=not Secrets.state(data).cleared
		if secret_first_clear and (not Secrets.clear(data) or not _commit(data)):return
		story_battle=null;story_battle_spec.clear();secret_ending=true;secret_index=0;secret_lines=Secrets.ENDING.duplicate(true)
		_go("secret_scene");return
	if street_battle:
		if adventure_event.is_empty() or adventure_event.get("kind") != "combat":
			return
		story_battle = null
		story_battle_spec.clear()
		street_battle = false
		_adventure_resolution([])
		return
	# Next story page is a checkpoint; don't discard the fight on a write error.
	_advance_story_page()
	if mode != "story_battle":
		story_battle = null
		story_battle_spec.clear()


func _leave_story_battle() -> void:
	if secret_active:_secret_exit();return
	var optional_street := street_battle
	story_battle = null
	story_battle_spec.clear()
	street_battle = false
	if optional_street:
		_leave_adventure()
	else:
		# Stay on the pre-fight page; nothing besides its checkpoint is saved.
		story_text_page = 0
		_go("story")


func _art_texture(kind: String, key: String) -> Texture2D:
	if key.is_empty() or not key.is_valid_identifier():
		return null
	for extension in [".webp", ".png"]:
		var path: String = ART + kind + "/" + key + str(extension)
		if ResourceLoader.exists(path, "Texture2D"):
			return load(path) as Texture2D
	return null

func _add_savings_counter(bar: HBoxContainer, _page: Dictionary) -> void:
	var stolen := bool(progress.get("flags", {}).get(SAVINGS_REVEAL, false))
	var amount := int(progress.get("street_savings", 0))
	if replaying and stolen:
		# Replay never mutates the live balance. The saved amount lost is
		# the exact balance at discovery, not a historical chapter ledger.
		var reveal_index := -1
		for i in story_pages.size():
			if story_pages[i]["id"] == SAVINGS_REVEAL:
				reveal_index = i
				break
		stolen = reveal_index >= 0 and page_index >= reveal_index
		amount = 0 if stolen else int(progress.get("street_savings_lost", 0))
	var badge := PanelContainer.new()
	badge.name = "BladesSavingsBadge"
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("#421e2df0") if stolen else Color("#171a2ef2")
	skin.border_color = Color("#f28181") if stolen else Color("#c6aa69")
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(6)
	skin.set_content_margin_all(5 if _compact() else 9)
	badge.add_theme_stylebox_override("panel", skin)
	bar.add_child(badge)
	var caption := "Saved: $%d" % amount
	var counter := _text(badge, caption, 13 if _compact() else 18, Color("#ffc1bd") if stolen else Color("#f5d48d"), true)
	counter.name = "BladesStorySavings"
	counter.autowrap_mode = TextServer.AUTOWRAP_OFF
	counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counter.tooltip_text = "Savings for Annie and Stephen." if not replaying else "Replay shows the recorded run balance, not a historical chapter-by-chapter ledger."
	counter.accessibility_name = "Clover's savings: %d dollars%s" % [amount, ", stolen" if stolen else ""]


func _story_view() -> void:
	if page_index < 0 or page_index >= story_pages.size():
		_go("menu")
		return
	var page: Dictionary = story_pages[page_index]
	var lead := str(page["lead"])
	var accent: Color = COLORS.get(lead, COLORS.quiet)
	var bar := HBoxContainer.new()
	stack.add_child(bar)
	var title := _text(bar, page["title"] + ("  •  Replay" if replaying else ""), 17 if _compact() else 25, accent)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if lead == "clover" and page["section"] in SECTION_IDS.slice(0,12):
		_add_savings_counter(bar, page)
		# Keep the counter clear of the global Pause button.
		var pause_space := Control.new()
		pause_space.custom_minimum_size.x = 56
		bar.add_child(pause_space)
	var plate := _art_texture("story", str(page.get("art", "")))
	var lead_is_in_plate := plate != null and bool(page.get("art_has_lead", false))
	if plate == null:
		plate = _art_texture("story", str(page.get("art_fallback", "")))
	var fit_action_plate := lead_is_in_plate
	underlay.texture = _art_texture("story", str(page.get("art_fallback", ""))) if fit_action_plate else plate
	var art_key:=str(page.get("art",""))
	var art_changed:=previous_story_art!=art_key
	previous_story_art=art_key
	if not bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion",false)):
		var style:=StoryMotion.ambient_style(page)
		if float(style.intensity)>0:
			var atmosphere:=StoryMotion.new()
			underlay.add_child(atmosphere)
			atmosphere.configure(style)
		if not fit_action_plate:StoryMotion.reveal(underlay,art_changed,false)
	var ultra_wide := get_viewport_rect().size.y <= 395 and get_viewport_rect().size.x >= 600
	var scene_row: HBoxContainer
	if ultra_wide:
		scene_row = HBoxContainer.new()
		scene_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scene_row.add_theme_constant_override("separation", 6)
		stack.add_child(scene_row)
	var stage := VBoxContainer.new()
	stage.name = "BladesIllustrationStage"
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if ultra_wide:
		stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stage.size_flags_stretch_ratio = 0.75
		stage.custom_minimum_size.x = minf(240, get_viewport_rect().size.x * 0.28)
		scene_row.add_child(stage)
	else:
		stack.add_child(stage)
	_text(stage, str(page.get("location", "")), 13 if _compact() else 17, accent)
	if fit_action_plate:
		# Preserve action art as a foreground illustration at every size.
		# The location behind dialogue and portraits contains no cast.
		var frame := TextureRect.new()
		frame.name = "BladesActionFrame"
		frame.texture = plate
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
		frame.size_flags_stretch_ratio = 2.2
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(frame)
		StoryMotion.reveal(frame,art_changed,true)
		VnArchive.note_art("blades",plate.resource_path,str(page.get("title","Blades"))+" · Illustration")
	var portrait_key := str(page.get("portrait", ""))
	if portrait_key == "" and not lead_is_in_plate and str(page.get("speaker", "")).to_lower() == lead:
		portrait_key = lead + "_neutral"
	var portrait := _art_texture("portraits", portrait_key)
	var portrait_changed:=previous_story_portrait!=portrait_key
	previous_story_portrait=portrait_key
	# On very short viewports, prioritize scene art over the automatic
	# lead bust. An explicit speaking/non-speaking side portrait still fits:
	# it takes the available height but never adds to the stage's minimum.
	if portrait != null and (get_viewport_rect().size.y >= 430 or page.has("portrait")):
		cast = TextureRect.new()
		cast.name = "BladesPortrait"
		cast.texture = portrait
		cast.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cast.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cast.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var stage_area := Control.new()
		stage_area.name = "BladesPortraitStage"
		stage_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage.add_child(stage_area)
		stage_area.add_child(cast)
		var fit := _dock_cast.bind(stage_area, cast)
		stage_area.resized.connect(fit)
		fit.call_deferred()
		PortraitStage.breathe(cast)
		StoryMotion.reveal(cast,portrait_changed,false)
	var box := _panel(810)
	if ultra_wide:
		var reader := box.get_parent() as PanelContainer
		reader.reparent(scene_row, false)
		reader.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reader.size_flags_stretch_ratio = 1.6
		reader.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text(box, "Inspect" if inspection != "" else str(page.get("speaker", "")), 15 if _compact() else 19, accent)
	var story_copy := str(page["text"])
	if not replaying and page["id"] == "ch12_savings_stolen" and int(progress.get("street_savings_lost", 0)) > 0:
		story_copy += "\n\nStreet savings lost: $%d." % int(progress["street_savings_lost"])
	paragraphs = _text(box, inspection if inspection != "" else story_copy, 17 if _compact() else 22)
	paragraphs.name = "BladesStoryText"
	paragraphs.clip_text = true
	visible_lines = 2 if ultra_wide and get_viewport_rect().size.y <= 335 else (3 if get_viewport_rect().size.y < 410 else (4 if _compact() else 5))
	paragraphs.max_lines_visible = visible_lines
	StoryReaderUI.ensure_page_height(paragraphs, visible_lines)
	pager = HBoxContainer.new()
	pager.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(pager)
	prior_text = _button(pager, "BladesTextPrev", "Previous", _turn_text.bind(-1))
	text_position = _text(pager, "", 14, COLORS.quiet)
	next_text = _button(pager, "BladesTextNext", "Next", _turn_text.bind(1))
	pager.hide()
	if inspection == "":
		var items: Variant = page.get("inspect", [])
		if items is Array and not items.is_empty():
			var choices := HBoxContainer.new()
			box.add_child(choices)
			for raw in items:
				if raw is Dictionary:
					var button := _button(choices, "BladesInspect%d" % choices.get_child_count(),
						str(raw.get("label", "Inspect")), _inspect.bind(str(raw.get("text", ""))))
					button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var caption := "Back" if inspection != "" else str(page.get("action", "Continue"))
	VnArchive.note("blades",_vn_key(page) if inspection.is_empty() else _vn_key(page)+":"+inspection.sha256_text().left(10), "Inspect" if not inspection.is_empty() else str(page.get("speaker","Narrator")), inspection if not inspection.is_empty() else str(page["text"]))
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation",4)
	box.add_child(tools)
	_vn_auto_button = _button(tools,"BladesVNAuto","Auto off" if _vn_speed==0 else "Auto %ds"%[0,4,2,1][_vn_speed],_vn_toggle)
	_vn_auto_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vn_auto_button.tooltip_text = "Auto off → 4 seconds → 2 seconds → 1 second. Stops at choices and page breaks."
	var skip_read := _button(tools,"BladesVNSkipRead","Skip read",_vn_skip_read)
	skip_read.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skip_read.disabled = not inspection.is_empty() or page.get("battle") is Dictionary or not VnArchive.was_read("blades",_vn_key(page)) or caption!="Continue"
	_button(tools,"BladesVNHistory","History",game._vn_open_archive.bind("blades",false)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# On very short landscape screens, a second toolbar can hide Advance.
	# Combine pagination and VN tools into one horizontal row so a
	# two-line page on a very short screen does not add a separate toolbar.
	if ultra_wide:
		prior_text.text = "‹"
		prior_text.tooltip_text = "Previous text page"
		next_text.text = "›"
		next_text.tooltip_text = "Next text page"
		skip_read.text = "Skip read"
		var compact_tools := HBoxContainer.new()
		compact_tools.add_theme_constant_override("separation", 4)
		box.add_child(compact_tools)
		pager.reparent(compact_tools, false)
		tools.reparent(compact_tools, false)
		tools.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for child in box.find_children("Blades*", "Button", true, false):
			var auxiliary := child as Button
			auxiliary.custom_minimum_size.y = 34
			auxiliary.add_theme_font_size_override("font_size", 13)
	if inspection.is_empty() and page.id in [Secrets.ANCHOR,Secrets.SECOND_ANCHOR]:
		var branch_row:=HBoxContainer.new();branch_row.add_theme_constant_override("separation",4);box.add_child(branch_row)
		primary=_button(branch_row,"BladesAdvance",caption,_advance_story)
		primary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var second:bool=page.id==Secrets.SECOND_ANCHOR
		var secret:=_button(branch_row,"BladesSecretVyrdenDuel" if second else "BladesSecretFirstClash","Draw your blades" if second else "Follow a black glimmer",_secret_open.bind(false,Secrets.SECOND if second else Secrets.FIRST))
		secret.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if ultra_wide:primary.custom_minimum_size.y=34;secret.custom_minimum_size.y=34;secret.add_theme_font_size_override("font_size",13);primary.add_theme_font_size_override("font_size",13)
	else:primary = _button(box, "BladesAdvance", caption, _advance_story)
	save_warning = _text(box, "", 14, Color("#ffc2a8"))
	save_warning.hide()
	paragraphs.resized.connect(_page_controls.bind(generation))
	_page_controls.call_deferred(generation)
	_vn_schedule.call_deferred()

func _dock_cast(area: Control, picture: TextureRect) -> void:
	if not is_instance_valid(area) or not is_instance_valid(picture):
		return
	var width := minf(area.size.x * (0.88 if get_viewport_rect().size.y <= 395 and get_viewport_rect().size.x >= 600 else 0.44), 178.0 if _compact() else 326.0)
	PortraitStage.dock(picture, width * 0.5, area.size.y, width, area.size.y)


func _inspect(value: String) -> void:
	_vn_stop()
	inspection = value
	story_text_page = 0
	_render()

func _turn_text(delta: int) -> void:
	story_text_page += delta
	_page_controls(generation)

func _page_controls(token: int) -> void:
	if token != generation or not is_instance_valid(paragraphs) or not is_instance_valid(pager):
		return
	StoryReaderUI.ensure_page_height(paragraphs, visible_lines)
	var total := maxi(1, ceili(float(paragraphs.get_line_count()) / float(visible_lines)))
	story_text_page = clampi(story_text_page, 0, total - 1)
	paragraphs.lines_skipped = story_text_page * visible_lines
	pager.visible = total > 1
	prior_text.disabled = story_text_page == 0
	next_text.disabled = story_text_page + 1 == total
	text_position.text = "%d / %d" % [story_text_page + 1, total]
	primary.disabled = not next_text.disabled

func _routine_view() -> void:
	_spacer(true)
	var box := _panel()
	_text(box, "DAILY ROUTINES", 20 if _compact() else 28, COLORS.calysta)
	if Techniques.actor_unlocked(progress,Techniques.VYRDEN):
		_tremor_routines(box)
		return
	var deeds := int(progress["deeds"])
	var goal := "Community goal met" if deeds >= 3 else "Goal %d/3" % deeds
	_text(box, "Day %d  •  Good deeds: %d  •  %s" % [progress["day"], deeds, goal], 14, COLORS.quiet).name = "BladesCommunityGoal"
	if preview_note != "":
		_text(box, preview_note, 14)
	var calysta := _button(box, "BladesGoodDeeds", "Calysta • Do Good Deeds", _start_adventure.bind("calysta"))
	calysta.disabled = not Adventures.available(progress, "calysta")
	calysta.tooltip_text = "Dialogue miniquests, occasional nonlethal combat. +25 XP per finished outing."
	_text(box, Adventures.progress_text(progress, "calysta"), 13, COLORS.calysta).name = "BladesCalystaXP"
	var unlocked := bool(progress["flags"].get("blades_streets_unlocked", false))
	var stolen := bool(progress["flags"].get("ch12_savings_stolen", false))
	var caption := "Clover • Clean Up the Streets (later)" if not unlocked else ("Clover • Clean Up the Streets" if not stolen else "Clover • Outings suspended")
	var streets := _button(box, "BladesCleanStreets", caption, _start_adventure.bind("clover"))
	streets.disabled = not Adventures.available(progress, "clover")
	streets.tooltip_text = "Save money to move Annie and Stephen somewhere safer." if unlocked else "Clover’s street outings begin after Chapter Five."
	var savings := "$%d saved for Annie & Stephen" % int(progress.get("street_savings", 0))
	if stolen:
		savings = "$0 • Savings stolen • Outings paused"
	_text(box, Adventures.progress_text(progress, "clover") + ("  •  " + savings if unlocked else ""), 13, COLORS.clover).name = "BladesSavings"
	var footer := HBoxContainer.new()
	box.add_child(footer)
	_button(footer, "BladesTraining", "Training", _go.bind("training")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(footer, "BladesNextDay", "Next day", _next_day).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(footer, "BladesRoutineBack", "Back", _go.bind("menu")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_warning = _text(box, "", 14, Color("#ffc2a8"))
	save_warning.hide()
	_spacer(true)


func _clear_adventure() -> void:
	adventure_actor = ""
	adventure_event = {}
	adventure_phase = ""
	adventure_lines = []
	adventure_line = 0
	invasion_checked=false;invasion_win=false;invasion_index=0


func _start_adventure(who: String) -> void:
	if mode != "routines" or not Adventures.available(progress, who):
		return
	if who=="tremors":
		var sighting:=progress.duplicate(true)
		var seeded:=Adventures.prepare_invasion(sighting)
		var offered:=Adventures.next_event(sighting,who)
		var found:=Adventures.observe_tremor(sighting,str(offered.get("id","")))
		if (seeded or found) and not _commit(sighting):return
	invasion_checked=false;invasion_win=false;invasion_index=0
	var event := Adventures.next_event(progress, who)
	if event.is_empty():
		preview_note = "No adventures are available in this build."
		_render()
		return
	adventure_actor = who
	adventure_event = event.duplicate(true)
	adventure_phase = "intro"
	adventure_lines = adventure_event.intro.duplicate(true)
	if who=="tremors":_insert_binder_banter()
	adventure_line = 0
	_go("adventure")


# A few stable, optional exchanges after the authored Vyrden lore.
# This never mutates event data, choices, rewards, or the field journal.
func _insert_binder_banter()->void:
	if not Binder.recruited(progress) or Binder.BINDER not in Trio.LINEUPS.get(Trio.selected_lineup(progress),[]):return
	var cursor:=Adventures.cursor(progress)
	if cursor%5!=2:return
	var exchanges:=[
		[{"speaker":"Tremor Binder","portrait":"binder_excited","text":"Bro, that thing has negative rizz."},{"speaker":"Vyrden","portrait":"vyrden_concerned","text":"Is rizz a unit of measurement?"},{"speaker":"Clover","portrait":"clover_dragon_smirk","text":"Please don't teach him."}],
		[{"speaker":"Tremor Binder","portrait":"binder_thoughtful","text":"What if all these creatures are secretly following the same invisible migration route?"},{"speaker":"Calysta","portrait":"calysta_jacket_confident","text":"Ooh! We could draw a map!"},{"speaker":"Vyrden","portrait":"vyrden_serene","text":"Let us collect evidence before drawing conclusions."}],
		[{"speaker":"Tremor Binder","portrait":"binder_excited","text":"That is actually cracked."},{"speaker":"Vyrden","portrait":"vyrden_concerned","text":"Where? I do not see a fracture."},{"speaker":"Calysta","portrait":"calysta_jacket_confident","text":"He means it's impressive, Vyrden!"}]
	]
	var selected:Array=exchanges[floori(float(cursor)/5.0)%exchanges.size()]
	for index in adventure_lines.size():
		if str(adventure_lines[index].get("speaker",""))=="Vyrden":
			for j in selected.size():adventure_lines.insert(index+1+j,selected[j].duplicate(true))
			return

func _adventure_view() -> void:
	if adventure_event.is_empty() or adventure_lines.is_empty():
		_leave_adventure()
		return
	underlay.texture = _art_texture("story", str(adventure_event.location))
	underlay.modulate = Color(0.71, 0.71, 0.77)
	_spacer(true)
	var box := _panel(860)
	var short := get_viewport_rect().size.y < 390
	var color: Color = COLORS.get(adventure_actor, COLORS.quiet)
	var tremor:=adventure_actor=="tremors"
	var display_event:Dictionary=TARASQUE if invasion_win else adventure_event
	_text(box,str(display_event.title),16 if short and tremor else (20 if _compact() else 28),color)
	if tremor:
		_text(box,"Tremor level: %s  •  Suggested Lv %d" % [Adventures.severity_label(display_event),int(display_event.recommended_level)],12 if short else 15,_tremor_color(display_event)).name="BladesTremorRating"
	var data: Dictionary = adventure_lines[adventure_line]
	var row := HBoxContainer.new()
	box.add_child(row)
	var portrait_key:=str(data.get("portrait",""))
	if portrait_key.is_empty():
		if tremor:
			portrait_key = {"Clover":"clover_dragon_neutral","Calysta":"calysta_jacket_confident","Vyrden":"vyrden_serene"}.get(str(data.speaker),"")
		elif str(data.speaker).to_lower() == adventure_actor:
			portrait_key = adventure_actor + "_neutral"
	# A narrated line, stranger or unseen weapon partner must not wear
	# the protagonist's face. Leave the location visible when there is
	# no authored portrait (especially before Cali and Fafnir's reveal).
	var art := _art_texture("portraits", portrait_key)
	var art_parent:Container=row
	if tremor:
		var creature:=_art_texture("practice",str(display_event.get("creature_sprite","")))
		if creature!=null:
			var narrow:=get_viewport_rect().size.x<500
			art_parent=VBoxContainer.new() if narrow else HBoxContainer.new()
			art_parent.add_theme_constant_override("separation",3)
			row.add_child(art_parent)
			var beast:=TextureRect.new()
			beast.name="BladesTremorCreature"
			beast.texture=creature;beast.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;beast.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			beast.custom_minimum_size=Vector2(90,73) if short else (Vector2(100,87) if narrow else Vector2(180,132))
			beast.mouse_filter=Control.MOUSE_FILTER_IGNORE
			beast.tooltip_text=str(display_event.creature)
			art_parent.add_child(beast)
	if art != null:
		var portrait := TextureRect.new()
		portrait.name = "BladesAdventurePortrait"
		portrait.texture = art
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.custom_minimum_size = Vector2(65,76) if tremor and short else (Vector2(100,105) if tremor else (Vector2(70, 90) if short else Vector2(106 if _compact() else 150, 130 if _compact() else 160)))
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_parent.add_child(portrait)
	var reader := VBoxContainer.new()
	reader.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reader.add_theme_constant_override("separation", 5)
	row.add_child(reader)
	_text(reader, str(data.speaker), 14 if short else 18, color)
	_text(reader, str(data.text), 15 if _compact() else 18, COLORS.paper).name = "BladesAdventureText"
	_text(reader, "%d / %d" % [adventure_line + 1, adventure_lines.size()], 12, COLORS.quiet)
	var last := adventure_line >= adventure_lines.size() - 1
	if not last:
		_button(box, "BladesAdventureNext", "Continue", _adventure_next)
	elif adventure_phase == "resolution":
		_button(box, "BladesAdventureCollect", "Finish • +%d XP" % (Adventures.XP_PER_EVENT+(Adventures.INVASION_BONUS if invasion_win else 0)), _collect_adventure)
	elif adventure_event.kind == "combat" or adventure_phase=="approach":
		_button(box, "BladesAdventureFight", "Intervene" if adventure_actor == "calysta" else "Confront", _adventure_fight)
	elif tremor and adventure_event.kind=="dialogue":
		_button(box,"BladesAdventureDiscuss","Finish the investigation",_adventure_discuss)
	else:
		var choices_parent:Container=box
		if short and tremor:
			choices_parent=HBoxContainer.new();box.add_child(choices_parent)
		for i in adventure_event.choices.size():
			var choice: Dictionary = adventure_event.choices[i]
			var option:=_button(choices_parent, "BladesAdventureChoice%d" % i, str(choice.label), _adventure_choose.bind(i))
			option.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(box, "BladesAdventureBack", "Back to routines", _leave_adventure)
	if tremor and short:
		for button in box.find_children("*","Button",true,false):
			button.custom_minimum_size.y=32;button.add_theme_font_size_override("font_size",13)
	save_warning = _text(box, "", 13, Color("#ffc2a8"))
	save_warning.hide()
	_spacer(true)


func _adventure_next() -> void:
	if mode == "adventure" and adventure_line + 1 < adventure_lines.size():
		var prior_speaker:=str(adventure_lines[adventure_line].speaker)
		var checkpoint:=adventure_actor=="tremors" and adventure_phase=="intro" and not invasion_checked and prior_speaker=="Vyrden"
		var invaded:=checkpoint and Adventures.invasion_roll(progress)
		if invaded:
			var sighting:=progress.duplicate(true)
			if Adventures.observe_tremor(sighting,str(adventure_event.id),true) and not _commit(sighting):return
		adventure_line += 1
		if checkpoint:
			invasion_checked=true
			if invaded:
				invasion_index=0
				_go("tremor_invasion")
				return
		_render()


func _adventure_choose(index: int) -> void:
	if mode != "adventure" or adventure_phase != "intro" or adventure_line + 1 != adventure_lines.size():return
	var kind:=str(adventure_event.get("kind",""))
	if (adventure_actor=="tremors" and kind!="choice") or (adventure_actor!="tremors" and kind!="dialogue"):return
	if index >= 0 and index < adventure_event.choices.size():
		var choice:Dictionary=adventure_event.choices[index]
		if adventure_actor=="tremors" and bool(choice.get("fight",false)):
			adventure_phase="approach"
			adventure_lines=choice.reply.duplicate(true)
			adventure_line=0
			_render()
		else:_adventure_resolution(choice.reply)

func _adventure_discuss()->void:
	if mode=="adventure" and adventure_actor=="tremors" and adventure_event.get("kind")=="dialogue" and adventure_phase=="intro" and adventure_line+1==adventure_lines.size():
		_adventure_resolution([])


func _adventure_fight() -> void:
	if mode!="adventure" or adventure_line+1!=adventure_lines.size():return
	var normal_fight:bool=adventure_phase=="intro" and adventure_event.get("kind")=="combat"
	var choice_fight:bool=adventure_actor=="tremors" and adventure_event.get("kind")=="choice" and adventure_phase=="approach"
	if not normal_fight and not choice_fight:return
	var spec: Dictionary = adventure_event.battle.duplicate(true)
	if adventure_actor=="tremors":
		spec["label"]=Adventures.severity_label(adventure_event)+" • "+str(adventure_event.title)
		spec["severity"]=adventure_event.severity
		_begin_trio(spec,false)
		return
	spec["id"] = adventure_event.id
	spec["label"] = adventure_event.title
	spec["outcome"] = "win"
	spec["fighter"] = adventure_actor
	spec["daily_adventure"] = true
	spec["nonlethal_ko"] = adventure_actor == "calysta"
	if not _begin_encounter(spec, true):
		_warn_save()


func _adventure_resolution(reply: Array) -> void:
	adventure_phase = "resolution"
	adventure_lines = reply.duplicate(true)
	adventure_lines.append_array(adventure_event.resolution)
	adventure_line = 0
	_go("adventure")


func _collect_adventure() -> void:
	if mode != "adventure" or adventure_phase != "resolution" or adventure_line + 1 != adventure_lines.size():
		return
	var data := progress.duplicate(true)
	var reward := Adventures.complete(data, adventure_actor, str(adventure_event.get("id", "")),invasion_win,invasion_checked and Adventures.invasion_roll(progress))
	if reward.is_empty():return
	var marks_before:=RelicVault.balance(data)
	if adventure_actor=="tremors":RelicVault.award_outing(data)
	var marks_earned:=RelicVault.balance(data)-marks_before
	if not _commit(data):return
	var who := "The team" if adventure_actor=="tremors" and Techniques.actor_unlocked(progress,Techniques.CHAMP) else ("All three" if adventure_actor=="tremors" else adventure_actor.capitalize())
	_clear_adventure()
	mode = "routines"
	preview_note = "%s earned %d XP." % [who, reward.xp]
	if int(reward.cash) > 0:
		preview_note += " $%d saved." % int(reward.cash)
	if bool(reward.leveled):
		preview_note += " Level %d!" % int(reward.level)
	if marks_earned>0:preview_note+=" +%d relic marks." % marks_earned
	var discoveries:Array=reward.get("journal_discovered",[])
	if not discoveries.is_empty():preview_note+=" Journal: +%d new." % discoveries.size()
	_render()


func _leave_adventure() -> void:
	_clear_adventure()
	_go("routines")


func _training_view() -> void:
	_spacer(true)
	var box := _panel()
	var short := get_viewport_rect().size.y < 390
	_text(box, "TECHNIQUE TRAINING", 19 if _compact() else 28, COLORS.calysta)
	var pick := GridContainer.new()
	pick.columns=2 if get_viewport_rect().size.x<520 else (6 if Techniques.actor_unlocked(progress,Techniques.CHAMP) else (5 if Techniques.actor_unlocked(progress,Techniques.VYRDEN) else 4))
	box.add_child(pick)
	for who in ["calysta", "clover", Techniques.JACKET, Techniques.DRAGON,Techniques.VYRDEN,Techniques.CHAMP]:
		if not Techniques.actor_unlocked(progress, who): continue
		var button_id := "BladesTrain" + str(who).capitalize()
		var b := _button(pick, button_id, "Half-Dragon" if who == Techniques.DRAGON else ("Jacket" if who==Techniques.JACKET else who.capitalize()), _select_training.bind(who))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = who == training_actor
		if short:b.custom_minimum_size.y=35
	var state := Techniques.entry(progress, training_actor)
	var learned := Techniques.known(progress, training_actor)
	var names := PackedStringArray()
	for id in learned:
		names.append(str(Techniques.definition(id).name))
	var actor_color: Color = COLORS.get(training_actor, COLORS.quiet)
	_text(box, "%s · Day %d · Learned %d/%d" % [Techniques.display_name(training_actor),progress.day,state.learned.size(),Techniques.PATHS[training_actor].size()], 13 if short else 14, actor_color)
	var next := Techniques.next_move(progress, training_actor)
	if not next.is_empty():
		var locked := Techniques.completed_chapter(progress) < int(next.after)
		var status := "Clear Chapter %d" % int(next.after) if locked else "%d/%d sessions" % [state.points, next.sessions]
		_text(box, "%s • %s" % [next.name, status], 15 if short else 18, COLORS.paper)
		var meter := ProgressBar.new()
		meter.name = "BladesTrainingBar"
		meter.show_percentage = false
		meter.custom_minimum_size.y = 8
		meter.max_value = int(next.sessions)
		meter.value = int(state.points)
		box.add_child(meter)
		if not short:
			_text(box, str(next.description) + " Cooldown %d turns." % int(next.cooldown), 14, COLORS.quiet)
	else:
		_text(box, "All current techniques mastered.", 16, COLORS.paper)
	var detail := preview_note if not preview_note.is_empty() else ("Learned: " + ", ".join(names) if not names.is_empty() else "One session per character per day. No food or money cost.")
	_text(box, detail, 13 if short else 15, COLORS.quiet)
	var row := HBoxContainer.new()
	box.add_child(row)
	var train := _button(row, "BladesTrainSession", "Train today" if int(state.last_day) < int(progress.day) else "Trained today", _train_today)
	train.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	train.disabled = not Techniques.can_train(progress, training_actor)
	if not next.is_empty():
		train.tooltip_text = str(next.description)
	_button(row, "BladesTrainingBack", "Back", _go.bind("routines")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_warning = _text(box, "", 13, Color("#ffc2a8"))
	save_warning.hide()
	_spacer(true)


func _select_training(who: String) -> void:
	if Techniques.actor_unlocked(progress, who) and mode == "training":
		training_actor = who
		preview_note = ""
		_render()


func _train_today() -> void:
	if mode != "training" or not opening_passed(progress):
		return
	var data := progress.duplicate(true)
	var note := Techniques.train(data, training_actor)
	if not note.is_empty() and _commit(data):
		preview_note = note
		_render()


func _toggle_techniques() -> void:
	technique_menu = not technique_menu
	_render()


func _move_buttons(box: VBoxContainer, battle: RefCounted, activate: Callable) -> void:
	# Use three columns only for the expanded kit in short landscape,
	# preserving two-column touch targets on portrait and taller displays.
	var columns:=3 if battle.known_moves.size()>4 and get_viewport_rect().size.y<475 and get_viewport_rect().size.x>=600 else 2
	var row: HBoxContainer
	for i in battle.known_moves.size():
		if i % columns == 0:
			row = HBoxContainer.new()
			box.add_child(row)
		var id: String = battle.known_moves[i]
		var move := Techniques.definition(id)
		var reason: String = battle.unavailable(id)
		var title := str(move.name) + (" • " + reason if not reason.is_empty() else " • %d%s" % [int(move.damage) + int(battle.damage_bonus), " each" if bool(move.get("all_enemies",false)) else ""])
		var b := _button(row, "BladesTechnique_" + id, title, activate.bind(id))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = not battle.can_use(id)
		if columns==3:
			b.custom_minimum_size.y=34
			b.add_theme_font_size_override("font_size",13)
		b.tooltip_text = str(move.description) + " Cooldown %d turns." % int(move.cooldown)



func _next_day() -> void:
	var data := progress.duplicate(true)
	data["day"] += 1
	data["deed_today"] = false
	data["street_today"] = false
	if _commit(data):
		_go("routines")

func _practice_picker() -> void:
	_spacer(true)
	var box := _panel()
	var short:=get_viewport_rect().size.y<390
	_ability_heading(box,"WEAPON PARTNER PRACTICE",16 if short else (21 if _compact() else 28),COLORS.calysta)
	_text(box, "Practice only • no save changes." if short else "Trial only. A personal gauge, separate from team combos. No story or save changes.", 13 if short else 15, COLORS.quiet)
	var choices:=GridContainer.new()
	choices.columns=3 if Techniques.actor_unlocked(progress,Techniques.CHAMP) and get_viewport_rect().size.x>=600 and get_viewport_rect().size.y<390 else 2
	box.add_child(choices)
	_button(choices,"BladesPracticeCalysta","Calysta · Excalibur",_begin_practice.bind("calysta")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(choices,"BladesPracticeClover","Clover · Gram",_begin_practice.bind("clover")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if Techniques.actor_unlocked(progress,Techniques.JACKET):
		_button(choices,"BladesPracticeJacket","Jacket Calysta" if short else "Calysta (Jacket) · Excalibur",_begin_practice.bind(Techniques.JACKET)).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if Techniques.actor_unlocked(progress,Techniques.DRAGON):
		_button(choices,"BladesPracticeHalfDragon","Half-Dragon Clover" if short else "Clover (Half-Dragon) · Gram",_begin_practice.bind(Techniques.DRAGON)).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if Techniques.actor_unlocked(progress,Techniques.VYRDEN):
		_button(choices,"BladesPracticeVyrden","Vyrden" if short else "Vyrden · White Butterflies",_begin_practice.bind(Techniques.VYRDEN)).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_button(choices,"BladesPracticeTrio","Trio Bond Practice",_practice_trio).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if Techniques.actor_unlocked(progress,Techniques.CHAMP):
		_button(choices,"BladesPracticeChamp","Champ • Bond Practice",_practice_champ).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if bool(RelicVault.state(progress).get("accepted",false)):
		_button(choices,"BladesVaultArchive","Vault archive" if short else "Relic Vault • Archive",_go.bind("vault_archive")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if Binder.recruited(progress):
		_button(choices,"BladesBinderArchive","Binder archive" if short else "Special Encounters • Tremor Binder",_go.bind("binder_archive")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if bool(CloverMystery.state(progress).completed) or not Folklore.reward_ids(progress).is_empty():
		_button(choices,"BladesSpecialQuests","Special quests",_go.bind("clover_mystery_archive" if bool(CloverMystery.state(progress).completed) else "folklore_archive")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if Secrets.any_discovered(progress):
		_button(choices,"BladesSecretArchive","Secret subchapters",_go.bind("secret_archive")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if Techniques.finale_preview_unlocked(progress):
		_button(choices,"BladesPracticeMorgan","Morgan • Boss Practice",_practice_morgan).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_button(choices,"BladesPracticeMordred","Mordred • Boss Practice",_practice_mordred).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_button(box,"BladesFinalePreview","Finale forms • Spoiler practice",_go.bind("finale_pick"))
	_button(box, "BladesPracticePickerBack", "Back to Blades", _go.bind("menu"))
	if short:
		for b in box.find_children("*","Button",true,false):
			b.custom_minimum_size.y=33;b.add_theme_font_size_override("font_size",13)
	_spacer(true)

func _finale_picker()->void:
	if not Techniques.finale_preview_unlocked(progress):
		_go("pick")
		return
	_spacer(true)
	var box:=_panel()
	_ability_heading(box,"FINALE FORMS",21 if _compact() else 28,COLORS.calysta)
	_text(box,"Solo practice • Lv8 • Native power, no transformation.",15,COLORS.quiet)
	var forms:=GridContainer.new()
	forms.columns=2 if get_viewport_rect().size.x>=600 else 1
	box.add_child(forms)
	for who in Techniques.NATIVE_FORMS:
		_button(forms,"BladesFinale_"+who,Techniques.display_name(who),_begin_practice.bind(who)).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if Techniques.camelot_unlocked(progress):_button(box,"BladesCamelotLegends","Camelot legends",_go.bind("camelot_pick"))
	_button(box,"BladesFinaleBack","Back to practice",_go.bind("pick"))
	if get_viewport_rect().size.y<390:
		for b in box.find_children("*","Button",true,false):b.custom_minimum_size.y=34
	_spacer(true)

func _begin_practice(fighter: String) -> void:
	if not opening_passed(progress) or not (Techniques.actor_unlocked(progress, fighter) or (Techniques.is_finale(fighter) and not Techniques.is_camelot(fighter) and Techniques.finale_preview_unlocked(progress))):
		return
	practice = Practice.new(fighter, Techniques.known(progress, fighter), Adventures.level(progress, fighter))
	_go("practice")

func _practice_view() -> void:
	_spacer(true)
	var box := _panel()
	var accent: Color = COLORS.get(practice.fighter, COLORS.quiet)
	var short := get_viewport_rect().size.y < 475
	var header := box
	if short:
		var split := HBoxContainer.new()
		split.add_theme_constant_override("separation", 10)
		box.add_child(split)
		header = VBoxContainer.new()
		header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_theme_constant_override("separation", 4)
		split.add_child(header)
		_add_practice_stage(split, accent, Vector2(156 if not practice.formation.is_empty() else 112, 65))
	else:
		_add_practice_stage(box, accent, Vector2(0, 128.0 if _compact() else 216.0))
	_ability_heading(header,"%s  •  %s" % [Techniques.display_name(practice.fighter),practice.partner],17 if short else (21 if _compact() else 28),accent)
	_text(header, "Lv%d HP %d/%d  •  Target %d/%d  •  Turn %d" % [practice.level, practice.hp, practice.max_hp,
		practice.target_hp, practice.max_target_hp, practice.turn], 15, COLORS.quiet)
	var finale := Techniques.is_finale(practice.fighter)
	if finale:
		_text(header,("Fafnir’s Armor: "+("ready" if practice.helmet_intact else "shattered")+" • 28% damage reduction") if practice.fighter==Techniques.MORDRED else "Native power • No transformation",15,accent).name="BladesNativeStatus"
	else:
		var status := ("Fae gauge  %d%%" if practice.fighter==Techniques.VYRDEN else "Weapon gauge  %d%%") % practice.gauge
		if practice.active_turns > 0:
			status = "%s active  •  %d turns left" % [practice.partner, practice.active_turns]
		_text(header, status, 17, accent).name = "BladesGaugeText"
		var meter := ProgressBar.new()
		meter.name = "BladesGauge"
		meter.custom_minimum_size.y = 10
		meter.show_percentage = false
		meter.value = practice.gauge
		var shine := StyleBoxFlat.new()
		shine.bg_color = accent
		shine.set_corner_radius_all(3)
		meter.add_theme_stylebox_override("fill", shine)
		header.add_child(meter)
	if not practice.formation.is_empty():
		var targets:=HBoxContainer.new()
		box.add_child(targets)
		for index in practice.formation.size():
			var selected:=index==practice.selected_target and not practice.finished()
			var label:="%s%s %d/%d" % ["▸ " if selected else "",Practice.TARGET_LABELS[index],practice.formation[index],practice.formation_max[index]]
			var b:=_button(targets,"BladesPracticeTarget"+str(index),label,_select_practice_target.bind(index))
			b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			b.disabled=practice.formation[index]<=0 or practice.finished() or selected
			if short:
				b.custom_minimum_size.y=30
				b.add_theme_font_size_override("font_size",13)
			if selected:b.add_theme_color_override("font_disabled_color",accent)
	if practice.finished():
		_text(box, "Practice complete." if practice.target_hp == 0 else "Practice ended. You can try again.", 15)
		_button(box, "BladesPracticeRetry", "Restart practice", _begin_practice.bind(practice.fighter))
	else:
		var practice_log:=_text(box, preview_note if preview_note != "" else ("Fafnir’s Tempest: hits all living dummies equally." if practice.fighter==Techniques.CORRUPTED else ("Magic’s True Nature: choose one target for concentrated damage." if practice.fighter==Techniques.STAFFLESS else ("Golden Horizon: pick a target; 20% splash to adjacent dummies." if practice.fighter==Techniques.EXCALIBUR else ("Crimson Cataclysm: 20% adjacent splash. Heavy counter every third turn." if practice.fighter==Techniques.MORDRED else ("Native techniques • no transformation" if Techniques.is_camelot(practice.fighter) else "Strike +25  •  Successful guard +35"))))), 13 if short else 15)
		practice_log.tooltip_text=practice_log.text
		if short:practice_log.max_lines_visible=2;practice_log.clip_text=true
		if technique_menu and not practice.known_moves.is_empty():
			_move_buttons(box, practice, _practice_act)
		else:
			var commands := HBoxContainer.new()
			box.add_child(commands)
			_button(commands, "BladesStrike", "Strike", _practice_act.bind("strike")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_button(commands, "BladesGuard", "Guard", _practice_act.bind("guard")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var other := HBoxContainer.new()
			box.add_child(other)
			if not finale:
				var activate := _button(other, "BladesActivate", "Activate %s" % practice.partner, _practice_act.bind("activate"))
				activate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				activate.disabled = not practice.can_activate()
			if not practice.known_moves.is_empty():
				_button(other, "BladesMoves", "Techniques", _toggle_techniques).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var footer: Node = box
	if technique_menu and not practice.finished() and not practice.known_moves.is_empty():
		var buttons := HBoxContainer.new()
		box.add_child(buttons)
		footer = buttons
		_button(footer, "BladesMovesBack", "Basic actions", _toggle_techniques).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(footer, "BladesPracticeBack", "Back to practice selection", _go.bind("camelot_pick" if Techniques.is_camelot(practice.fighter) else ("finale_pick" if finale else "pick"))).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spacer(true)

func _add_practice_stage(area: Control, accent: Color, minimum: Vector2) -> void:
	var stage := PracticeStage.new()
	stage.custom_minimum_size = minimum
	stage.setup(practice.fighter, accent, practice_cue, practice.active_turns > 0, practice.target_hp > 0, practice_cue_powered)
	stage.formation=practice.formation.duplicate()
	stage.formation_max=practice.formation_max.duplicate()
	if practice.fighter==Techniques.MORDRED:stage.set_mordred_helmet(practice.helmet_intact,practice.helmet_just_broke and not practice_cue.is_empty())
	stage.selected_target=practice.selected_target
	stage.last_target=practice.last_target
	stage.last_hits=practice.last_hits.duplicate() if not practice_cue.is_empty() else {}
	if not practice_cue.is_empty():
		stage.display_damage=practice.visual_damage;stage.display_counter=practice.visual_counter
	if practice.finished() and not practice_cue.is_empty():
		stage.audio_result = "victory" if practice.target_hp <= 0 else "defeat"
	practice_cue = ""
	practice_cue_powered = false
	area.add_child(stage)

func _select_practice_target(index:int)->void:
	if mode=="practice" and practice.select_target(index):
		_render()

func _practice_act(move: String) -> void:
	var was_powered := practice.active_turns > 0
	var note: String = practice.act(move)
	if note != "":
		preview_note = note
		practice_cue = move
		practice_cue_powered = was_powered
		technique_menu = false
		_render()

# Blades uses the same independent archive, with its own visual novel pager.
var _vn_speed := 0
var _vn_token := 0
var _vn_auto_button: Button
func _vn_key(page: Dictionary) -> String:
	return VnArchive.key(str(page["id"]),str(page.get("speaker","Narrator")),str(page["text"]))
func _vn_stop() -> void:
	_vn_speed=0
	_vn_token+=1
	if is_instance_valid(_vn_auto_button): _vn_auto_button.text="Auto off"
func _vn_safe(skip_pages := false) -> bool:
	if mode!="story" or not inspection.is_empty() or get_tree().paused or page_index<0 or page_index+1>=story_pages.size() or (replaying and page_index+1>=replay_end):
		return false
	if not is_instance_valid(primary) or (primary.disabled and not skip_pages) or not is_instance_valid(game) or game._vn_modal_open():
		return false
	var current: Dictionary=story_pages[page_index]
	if current.id in [Secrets.ANCHOR,Secrets.SECOND_ANCHOR]:return false
	var next: Dictionary=story_pages[page_index+1]
	return not current.get("battle") is Dictionary and not next.get("battle") is Dictionary and current.get("action","Continue")=="Continue" and current.get("inspect",[]).is_empty() and next.get("action","Continue")=="Continue" and next.get("inspect",[]).is_empty() and current["section"]==next["section"]
func _vn_toggle() -> void:
	_vn_speed=(_vn_speed+1)%4
	if is_instance_valid(_vn_auto_button): _vn_auto_button.text="Auto off" if _vn_speed==0 else "Auto %ds"%[0,4,2,1][_vn_speed]
	_vn_schedule()
func _vn_schedule() -> void:
	_vn_token+=1
	if _vn_speed==0: return
	if not _vn_safe():
		_vn_stop()
		return
	get_tree().create_timer(float([0,4,2,1][_vn_speed]),false).timeout.connect(_vn_tick.bind(_vn_token,generation))
func _vn_tick(token: int,render_token: int) -> void:
	if token!=_vn_token or render_token!=generation: return
	if not _vn_safe():
		_vn_stop()
		return
	_advance_story()
func _vn_skip_read() -> void:
	_vn_stop()
	for step in 100:
		if not _vn_safe(true) or not VnArchive.was_read("blades",_vn_key(story_pages[page_index])):
			return
		# Normal click transition, including checkpoint save handling.
		var old:=page_index
		primary.disabled=false # known previously acknowledged text may bypass its pager
		_advance_story()
		if page_index==old: return
		# Layout is deferred. Stop before the next paginated block so no
		# unseen controls or custom actions can be bypassed.
		if not VnArchive.was_read("blades",_vn_key(story_pages[page_index])): return
		_page_controls(generation)

# Audio is presentation only: no saves, no campaign mutations, no rerender replay.
func audio_context() -> Dictionary:
	if mode=="epilogue":return {"music":"somber","ambience":"wind"}
	if mode=="tremor_invasion":return {"music":"tournament","story_key":"blades:tarasque_ambush_"+str(Adventures.cursor(progress)),"cue":"quake"}
	if mode=="trio_battle" and trio_battle!=null:
		return {"music":"arena" if trio_practice else "tournament"} if not trio_battle.finished() else {"music":""}
	if mode == "story_battle" and story_battle != null:
		if story_battle.finished():
			return {"music": ""}
		if street_battle or story_battle.is_hydra():
			return {"music": "tournament"}
		match str(story_battle_spec.get("id", "")):
			"shadow_first_duel": return {"music": "calysta_theme"}
			"ch08_faeling_knight", "ch12_warehouse_fight": return {"music": "clover_theme"}
		return {"music": "tournament"}
	if mode == "practice":
		return {"music": "arena" if practice != null and not practice.finished() else ""}
	if mode == "adventure":
		return {}
	if mode != "story" or page_index < 0 or page_index >= story_pages.size():
		return {}
	var page := story_pages[page_index]
	var id := str(page.id)
	var section := str(page.section)
	var location := str(page.get("location", "")).to_lower()
	var music := ""
	if section == "calysta_opening" and page_index >= _page_index_for_audio("the_choice_below"):
		music = "calysta_theme"
	elif section == "clover_store" and page_index >= _page_index_for_audio("stand_up"):
		music = "clover_theme"
	elif section in ["chapter_15", "chapter_16", "chapter_17"]:
		music = "somber" if section != "chapter_15" or page_index >= _page_index_for_audio("ch15_deal") else ""
	elif section == "chapter_12" and page_index >= _page_index_for_audio("ch12_savings_stolen"):
		music = "somber"
	elif section == "chapter_26":
		music = "somber"
	elif section == "chapter_25" and page_index >= _page_index_for_audio("ch25_tears") and page_index < _page_index_for_audio("ch25_titanic_wings"):
		music = "somber"
	var ambience := "cave" if "cave" in location else ("wind" if "cliff" in location or "coast" in location or "ruined city" in location else "")
	var cues := {
		"reach_for_him": "run_street", "safe_in_the_bin": "impact", "gram_revealed": "sword_draw",
		"fire_breaks_free": "fire", "ch06_butterflies": "magic_burst", "ch08_knife": "metal_hit",
		"ch08_warning": "fire_short", "ch08_battle_end": "magic_burst", "ch09_great_wings": "dragon_wing",
		"ch09_onwards": "dragon_wing", "ch09_shots": "gunfire", "ch10_door_knock": "door_close",
		"ch10_teleported": "magic_launch", "ch11_first_tremors": "quake", "ch12_savings_stolen": "deep_hit",
		"ch12_end": "explosion", "ch13_phoenix": "dragon_wing", "ch13_hydra_rises": "quake",
		"ch14_gram_transforms": "sword_draw", "ch17_spell":"magic_burst", "ch17_blast":"explosion", "ch17_clarent":"sword_draw", "ch17_final_blow":"sword_clash", "ch17_sleep":"magic_light", "ch18_tremor":"dragon_wing", "ch18_teleport":"magic_launch", "ch18_alert":"quake",
		"ch22_tremor":"quake", "ch22_magic_rises":"magic_launch", "ch22_fireball":"explosion",
		"ch22_fall":"rubble", "ch23_golden_swing":"magic_launch", "ch23_more_fire":"fire_short",
		"ch23_lightning_barrier":"thunder", "ch23_collapse":"rubble", "ch23_window_shatter":"explosion",
		"ch24_begin":"thunder", "ch24_white_butterflies":"magic_light", "ch24_white_fireball":"magic_burst",
		"ch24_collapse":"rubble", "ch25_white_butterflies":"magic_launch", "ch25_titanic_wings":"dragon_wing"
	}
	return {"music": music, "ambience": ambience, "story_key": "blades:" + id, "cue": str(cues.get(id, ""))}

func _page_index_for_audio(id: String) -> int:
	for i in story_pages.size():
		if story_pages[i].id == id:
			return i
	return story_pages.size()

# Chapter Eighteen introduces a shared outing, rather than awarding separate
# event rewards to three duplicate copies of a party battle.
func _tremor_color(event:Dictionary)->Color:
	return {"harmless":Color("#a3e5b4"),"low":Color("#b9dcbf"),"moderate":Color("#f3d283"),"high":Color("#f4a47a"),"critical":Color("#ff858e")}.get(str(event.get("severity","")),COLORS.quiet)

func _tremor_routines(box:VBoxContainer)->void:
	var heading:=HBoxContainer.new();box.add_child(heading)
	var day_label:=_text(heading,"Day %d  •  Explore Tremors" % int(progress.day),15,COLORS.quiet)
	day_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	day_label.text="Day %d" % int(progress.day) if _compact() else day_label.text
	var research:=_button(heading,"BladesBinderResearch","Research" if _compact() else "Tremor Research",_go.bind("binder_research"))
	research.custom_minimum_size=Vector2(82 if _compact() else 130,32 if get_viewport_rect().size.y<395 else 38)
	research.autowrap_mode=TextServer.AUTOWRAP_OFF;research.add_theme_font_size_override("font_size",13 if _compact() else 16)
	research.tooltip_text="Six Pages of the Unknown • recruitment and field research."
	var journal:=_button(heading,"BladesFieldJournal","Field journal",_enter_journal)
	journal.custom_minimum_size=Vector2(106 if _compact() else 140,32 if get_viewport_rect().size.y<395 else 38)
	journal.autowrap_mode=TextServer.AUTOWRAP_OFF
	journal.add_theme_font_size_override("font_size",13 if _compact() else 16)
	journal.tooltip_text="Collect the trio’s sketches when you encounter creatures."
	if RelicVault.available(progress) or bool(RelicVault.state(progress).get("accepted",false)):
		var caption:="Relics" if RelicVault.shop_unlocked(progress) else ("Vault" if bool(RelicVault.state(progress).get("accepted",false)) else "Invite")
		var vault:=_button(heading,"BladesVaultEntry",caption,_go.bind("vault_hub"))
		vault.custom_minimum_size=Vector2(62 if _compact() else 100,32 if get_viewport_rect().size.y<395 else 38)
		vault.autowrap_mode=TextServer.AUTOWRAP_OFF;vault.add_theme_font_size_override("font_size",13 if _compact() else 16)
		vault.tooltip_text="Mystery invitation • Relic Merchant’s Vault" if not RelicVault.shop_unlocked(progress) else "Merchant’s permanent relic shop and equipment."
	_text(box, str(Trio.LINEUP_LABELS[Trio.selected_lineup(progress)])+"  •  "+Adventures.progress_text(progress,"tremors"),14,COLORS.calysta)
	if not preview_note.is_empty():_text(box,preview_note,14)
	if Adventures.invasion_wins(progress)>0:_text(box,"Tarasque invasions repelled: %d" % Adventures.invasion_wins(progress),13,COLORS.quiet)
	var event:=Adventures.next_event(progress,"tremors")
	var available:=Adventures.available(progress,"tremors") and not event.is_empty()
	if available:
		var warning:="Tremor level: %s  •  Suggested Lv %d" % [Adventures.severity_label(event),int(event.recommended_level)]
		if Adventures.level(progress,"tremors")<int(event.recommended_level):warning+="  •  Above your level"
		_text(box,warning,14,_tremor_color(event)).name="BladesTremorRating"
	else:
		_text(box,"Today's tremor has been handled. Rest to investigate again.",13,COLORS.quiet)
	var actions:=HBoxContainer.new();box.add_child(actions)
	var outing:=_button(actions,"BladesExploreTremors","Explore Tremors",_start_adventure.bind("tremors"))
	outing.size_flags_horizontal=Control.SIZE_EXPAND_FILL;outing.disabled=not available
	outing.tooltip_text="Investigate together. Suggested level is guidance, not a gate. Each finished outing grants shared progression to the unlocked team."
	var skip:=_button(actions,"BladesTremorPass","Pass today (0 XP)",_tremor_pass.bind(str(event.get("id",""))))
	skip.size_flags_horizontal=Control.SIZE_EXPAND_FILL;skip.disabled=not available
	skip.tooltip_text="Decline this encounter. Uses today's outing and advances to another tremor without XP or loot."
	var cases:=_button(actions,"BladesInvestigations","Cases" if _compact() else "Special Investigations",_go.bind("investigations"))
	cases.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cases.tooltip_text="Optional supernatural mysteries • unique rewards and replayable bosses."
	if _compact():
		outing.text="Explore";skip.text="Pass (0 XP)"
	_text(box,"One shared outing a day. You can decline dangerous tremors.",13,COLORS.quiet)
	var row:=HBoxContainer.new();box.add_child(row)
	_button(row,"BladesTraining","Training",_go.bind("training")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if Techniques.actor_unlocked(progress,Techniques.CHAMP) or Binder.recruited(progress):
		_button(row,"BladesTremorParty","Party",_open_tremor_party.bind("routines")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(row,"BladesNextDay","Next day",_next_day).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(row,"BladesRoutineBack","Back",_go.bind("menu")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	save_warning=_text(box,"",13,Color("#ffc2a8"));save_warning.hide()
	_spacer(true)

func _tremor_pass(expected:String)->void:
	if mode!="routines":return
	var data:=progress.duplicate(true)
	if Adventures.defer_tremor(data,expected) and _commit(data):
		preview_note="Tremor deferred. No XP awarded."
		_render()

# Field journal: no scrolling, no save writes while reading, no spoilers for
# undiscovered creatures. Only actual sightings unlock their three pages.
func _journal_entries()->Dictionary:
	return Journal.entries(progress,Adventures.order(progress,"tremors"))

func _enter_journal()->void:
	if not Techniques.actor_unlocked(progress,Techniques.VYRDEN):return
	journal_page=0;journal_key="";journal_artist="calysta";journal_lore=false
	_go("field_journal")

func _journal_page_turn(delta:int)->void:
	if mode!="field_journal":return
	journal_page+=delta
	_render()

func _journal_open(key:String)->void:
	if mode!="field_journal" or not _journal_entries().has(key):return
	journal_key=key;journal_artist="calysta";journal_lore=false
	_go("journal_entry")

func _journal_choose_artist(artist:String)->void:
	if mode!="journal_entry" or artist not in Journal.AUTHORS:return
	journal_artist=artist;journal_lore=false;_render()

func _journal_toggle_lore()->void:
	if mode!="journal_entry":return
	journal_lore=not journal_lore;_render()

func _journal_cards_per_page()->int:
	return 4 if _compact() else 8

func _journal_view()->void:
	if not Techniques.actor_unlocked(progress,Techniques.VYRDEN):
		_go("routines");return
	var entries:=_journal_entries()
	var records:=Journal.catalog()
	var short:=get_viewport_rect().size.y<395
	var page_size:=_journal_cards_per_page()
	var pages:=maxi(1,ceili(float(records.size())/float(page_size)))
	journal_page=clampi(journal_page,0,pages-1)
	_spacer(true)
	var box:=_panel(850)
	_text(box,"TREMOR FIELD JOURNAL",17 if short else (22 if _compact() else 29),COLORS.calysta,true)
	_text(box,"%d / %d creatures  •  %d sketches" % [entries.size(),records.size(),entries.size()*Journal.AUTHORS.size()],13 if short else 16,COLORS.quiet,true).name="BladesJournalProgress"
	if entries.is_empty() and not short:_text(box,"Encounter a creature to add the trio’s first sketches.",13,COLORS.quiet,true)
	var grid:=GridContainer.new();grid.columns=2 if _compact() else 4
	grid.add_theme_constant_override("h_separation",6);grid.add_theme_constant_override("v_separation",6)
	box.add_child(grid)
	for index in range(journal_page*page_size,mini(records.size(),(journal_page+1)*page_size)):
		var record:Dictionary=records[index]
		var key:=str(record.key)
		var known:=entries.has(key)
		var caption:="%02d  %s" % [index+1,str(record.name) if known else "???"]
		var card:=_button(grid,"BladesJournalCard_"+str(index),caption,_journal_open.bind(key))
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		card.disabled=not known
		card.custom_minimum_size.y=38 if short else (64 if _compact() else 88)
		card.add_theme_font_size_override("font_size",13 if _compact() else 16)
		if known:
			card.tooltip_text="%s • %s • 3 sketches" % [record.name,Adventures.severity_label(record)]
			card.add_theme_color_override("font_color",_tremor_color(record))
			if not _compact():
				var thumb_path:=Journal.image_path(key,"calysta")
				if ResourceLoader.exists(thumb_path):
					card.icon=load(thumb_path);card.expand_icon=true
					card.add_theme_constant_override("icon_max_width",54)
	var footer:=HBoxContainer.new();box.add_child(footer)
	var prev:=_button(footer,"BladesJournalPrev","‹",_journal_page_turn.bind(-1));prev.disabled=journal_page==0
	prev.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_text(footer,"%d / %d" % [journal_page+1,pages],14,COLORS.quiet,true).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var next:=_button(footer,"BladesJournalNext","›",_journal_page_turn.bind(1));next.disabled=journal_page+1==pages
	next.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(footer,"BladesJournalBack","Back",_go.bind("routines")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if short:
		for b in footer.get_children():
			if b is Button:b.custom_minimum_size.y=32
	_spacer(true)

func _journal_entry_back()->void:
	var records:=Journal.catalog()
	for index in records.size():
		if records[index].key==journal_key:
			journal_page=floori(float(index)/_journal_cards_per_page());break
	_go("field_journal")

func _journal_entry_view()->void:
	var entries:=_journal_entries()
	var record:=Journal.info(journal_key)
	if record.is_empty() or not entries.has(journal_key):
		_go("field_journal");return
	var short:=get_viewport_rect().size.y<395
	var wide:=get_viewport_rect().size.x>=600
	var item:Dictionary=entries[journal_key]
	_spacer(true)
	var box:=_panel(960)
	var title:=_text(box,str(record.name),18 if short else 27,COLORS.calysta,true)
	title.name="BladesJournalCreatureName"
	_text(box,"%s  •  Sightings: %d" % [Adventures.severity_label(record),int(item.visits)],13 if short else 16,_tremor_color(record),true)
	var tabs:=HBoxContainer.new();box.add_child(tabs)
	for author in Journal.AUTHORS:
		var tab:=_button(tabs,"BladesJournalArtist_"+author,author.capitalize(),_journal_choose_artist.bind(author))
		tab.tooltip_text=str(Journal.LABELS[author]);tab.disabled=journal_artist==author and not journal_lore
		tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size.y=30 if short else 38
		tab.add_theme_font_size_override("font_size",13 if _compact() else 16)
	var content:BoxContainer=HBoxContainer.new() if wide else VBoxContainer.new()
	content.add_theme_constant_override("separation",8)
	box.add_child(content)
	if not journal_lore:
		# The sketches themselves are parchment-colored artist originals.
		var frame:=PanelContainer.new()
		var paper:=StyleBoxFlat.new()
		paper.bg_color=Color("#f7eed7");paper.border_color=Color("#a78b5d");paper.set_border_width_all(2);paper.set_content_margin_all(4)
		frame.add_theme_stylebox_override("panel",paper)
		frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		content.add_child(frame)
		var art:=TextureRect.new();art.name="BladesJournalSketch";art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var path:=Journal.image_path(journal_key,journal_artist)
		if ResourceLoader.exists(path):art.texture=load(path)
		art.custom_minimum_size=Vector2(140 if wide else 100,115 if short else (225 if _compact() else 280))
		frame.add_child(art)
	var paper_card:=PanelContainer.new()
	var paper_style:=StyleBoxFlat.new()
	paper_style.bg_color=Color("#f5ebd5");paper_style.border_color=Color("#9c8058")
	paper_style.set_border_width_all(2);paper_style.set_content_margin_all(8)
	paper_card.add_theme_stylebox_override("panel",paper_style)
	paper_card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.add_child(paper_card)
	var writing:=VBoxContainer.new();writing.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	paper_card.add_child(writing)
	var paper_ink:=Color("#382d24")
	var paper_accent:=Color("#735120")
	if journal_lore:
		_text(writing,"Vyrden’s field observations",15 if short else 19,paper_accent).name="BladesJournalLoreHeading"
		_text(writing,str(record.lore),14 if _compact() else 18,paper_ink).name="BladesJournalLore"
		if not short:
			_text(writing,"Encounter: "+str(record.event),14,paper_accent)
	else:
		_text(writing,str(Journal.LABELS[journal_artist]),14 if short else 17,paper_accent)
		var note:=Journal.note(journal_key,journal_artist)
		if not note.is_empty():
			_text(writing,"“%s”" % note,14 if _compact() else 18,paper_ink).name="BladesJournalNote"
		if not short and int(item.first_day)>0:_text(writing,"First recorded: Day %d" % int(item.first_day),13,paper_accent)
		if not short:_text(writing,"Field record: "+str(item.outcome).capitalize(),13,paper_accent)
	var footer:=HBoxContainer.new();box.add_child(footer)
	var lore:=_button(footer,"BladesJournalLoreToggle","View sketch" if journal_lore else "Vyrden’s lore",_journal_toggle_lore)
	lore.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var back:=_button(footer,"BladesJournalEntryBack","Journal index",_journal_entry_back)
	back.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if short:
		lore.custom_minimum_size.y=32;back.custom_minimum_size.y=32
	_spacer(true)

func _open_tremor_party(return_mode:String)->void:
	binder_party_return=return_mode
	_go("tremor_party")

func _tremor_party_view()->void:
	if not Techniques.actor_unlocked(progress,Techniques.CHAMP) and not Binder.recruited(progress):
		_go("routines");return
	_spacer(true)
	var box:=_panel()
	var short:=get_viewport_rect().size.y<395
	_ability_heading(box,"TREMOR COMBAT PARTY",18 if short else 24,COLORS.calysta)
	var header:=HBoxContainer.new();box.add_child(header)
	var portrait:=TextureRect.new()
	portrait.name="BladesChampPortrait" if not Binder.recruited(progress) else "BladesBinderPartyPortrait"
	portrait.texture=_art_texture("portraits","binder_neutral" if Binder.recruited(progress) else "champ_happy")
	portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size=Vector2(68,58) if short else Vector2(120,100)
	header.add_child(portrait)
	var detail:=VBoxContainer.new();detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(detail)
	var caption:="Choose your expedition!"
	if Binder.recruited(progress):
		var creature:=Binder.species(Binder.companion(progress))
		caption="Binder • "+str(creature.get("name","No creature bound"))+(" • "+str(creature.get("role","")) if not creature.is_empty() else "")
	_text(detail,caption,14 if short else 16,COLORS[Techniques.CHAMP])
	_text(detail,"Choose three fighters. Reserved allies still appear in story dialogue and share outing XP.",12 if short else 15,COLORS.quiet)
	var grid:=GridContainer.new()
	grid.columns=2 if Binder.recruited(progress) and get_viewport_rect().size.x>=520 else 1
	box.add_child(grid)
	for id in Trio.LINEUPS:
		if not Trio.allowed_lineup(progress,id):continue
		var chosen:bool=Trio.selected_lineup(progress)==id
		var button:=_button(grid,"BladesLineup_"+id,("✓  " if chosen else "")+str(Trio.LINEUP_LABELS[id]),_choose_tremor_lineup.bind(id))
		button.disabled=chosen;button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if short:button.custom_minimum_size.y=30;button.add_theme_font_size_override("font_size",12)
	var back:=_button(box,"BladesPartyBack","Back",_go.bind(binder_party_return))
	if short:back.custom_minimum_size.y=30
	save_warning=_text(box,"",13,Color("#ffc2a8"));save_warning.hide()
	_spacer(true)

func _choose_tremor_lineup(id:String)->void:
	if mode!="tremor_party" or not Trio.allowed_lineup(progress,id):return
	var data:=progress.duplicate(true)
	data["tremor_lineup"]=id
	if _commit(data):_go(binder_party_return)

func _practice_mordred()->void:
	if not Techniques.finale_preview_unlocked(progress):return
	var record:=MordredBoss.record()
	record["lineup"]=Trio.selected_lineup(progress)
	_begin_trio(record,true)

func _practice_morgan()->void:
	if not Techniques.finale_preview_unlocked(progress):return
	var record:=MorganBoss.record()
	record["lineup"]=Trio.selected_lineup(progress)
	_begin_trio(record,true)

func _practice_champ()->void:
	if not Techniques.actor_unlocked(progress,Techniques.CHAMP):return
	_begin_trio({"label":"Champ Bond Practice","enemy":"Training echo","enemy_sprite":"ch06_shadow_swordsman","enemy_hp":280,"enemy_attack":9,"lineup":"champ_calysta"},true)

func _practice_trio()->void:
	if not Techniques.actor_unlocked(progress,Techniques.VYRDEN):return
	_begin_trio({"label":"Trio Bond Practice","enemy":"Training echo","enemy_sprite":"ch06_shadow_swordsman","enemy_hp":280,"enemy_attack":9,"lineup":"trio"},true)

func _begin_trio(record:Dictionary,training:bool)->void:
	if not str(record.get("camelot_bond","")).is_empty() and (not training or not Techniques.camelot_unlocked(progress)):return
	if not Techniques.actor_unlocked(progress,Techniques.VYRDEN) and not (secret_active and secret_id==Secrets.SECOND and bool(record.get("secret_vyrden_duel",false))):return
	var candidate:=Trio.new()
	if not candidate.configure(record,progress,_battle_difficulty(),training):return
	trio_battle=candidate;trio_spec=candidate.spec.duplicate(true);trio_practice=training
	trio_submenu="";trio_cue="";trio_prior_power.clear();trio_cinematic_until=0
	_go("trio_battle")

func _trio_battle_view()->void:
	if trio_battle==null:
		_go("pick" if trio_practice else "routines");return
	var b:=trio_battle
	_spacer(true)
	var box:=_panel(980)
	var short:=get_viewport_rect().size.y<395
	var compact:=_compact()
	_ability_heading(box,b.label+"  •  Round "+str(b.round_number),16 if short else (20 if compact else 23),COLORS.calysta)
	var stage:=TrioStage.new()
	var vault_boss:bool=b.vault_profile=="gilded_poltergeist"
	stage.custom_minimum_size=Vector2(0,((62 if not trio_submenu.is_empty() else 75) if vault_boss else ((73 if not trio_submenu.is_empty() else 93) if b.morgan or b.mordred or b.first_bound or not b.vault_profile.is_empty() else (87 if not trio_submenu.is_empty() else 108))) if short else ((144 if compact else 212) if vault_boss else (156 if compact else 212)))
	stage.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var scene:=str(b.spec.get("location","ch17_quiet_ruins")) if not str(b.spec.get("camelot_bond","")).is_empty() else (str(b.spec.get("location","vault_central")) if not b.vault_profile.is_empty() else (str(b.spec.get("location","binder_shrine_chamber")) if b.spec.get("boss_profile","")=="first_bound" else (str(b.spec.get("location","ch22_rooftop")) if b.morgan or b.mordred else (str(adventure_event.get("location","ch17_ruined_city")) if not trio_practice else "ch17_quiet_ruins"))))
	var lastcue:=trio_cue
	stage.setup_trio(b,lastcue,trio_prior_power,_art_texture("story",scene))
	trio_cue="";trio_prior_power.clear()
	box.add_child(stage)
	var hp_line:="%s %d/%d  |  %s" % [b.enemy,b.enemy_hp,b.enemy_max,b.telegraph() if not b.finished() else "Encounter concluded"]
	if b.exposed and not b.finished():hp_line+="  •  Exposed"
	if b.mordred and not b.finished():hp_line+=" • "+("Armor ready" if b.helmet_intact else "Helmet shattered")
	if b.spec.get("boss_profile","")=="first_bound" and not b.finished():
		hp_line+=" • Seal ready" if b.first_bound_seal_ready else " • Phase %d" % b.first_bound_phase
	if vault_boss and not b.finished():hp_line+=" • Phase %d" % b.vault_phase
	_text(box,hp_line,12 if short else 15,COLORS.quiet).name="BladesTrioEnemyStatus"
	if (b.morgan or b.mordred) and not b.finished():
		_text(box,str(b.next_spell().hint),11 if short else 13,Color("#ff8e90") if b.mordred else Color("#e5b9f7")).name="BladesMordredTelegraph" if b.mordred else "BladesMorganTelegraph"
	if vault_boss and not b.finished() and trio_submenu.is_empty():
		var effects:String=b.vault_effects()
		if not effects.is_empty():
			var note:=_text(box,effects,11 if short else 14,COLORS.quiet);note.tooltip_text=effects
			note.max_lines_visible=1 if short else 2;note.clip_text=true
		var targets:=GridContainer.new();targets.columns=4 if get_viewport_rect().size.x>=520 else 2
		targets.add_theme_constant_override("h_separation",4);targets.add_theme_constant_override("v_separation",3);box.add_child(targets)
		for key in ["helm","blade","amulet","core"]:
			var item:Dictionary=b.vault_components.get(key,{})
			var caption:="Core %d/%d" % [b.enemy_hp,b.enemy_max] if key=="core" else "%s %d/%d" % [key.capitalize() if _compact() else str(item.get("name",key.capitalize())),int(item.get("hp",0)),int(item.get("max_hp",0))]
			var button:=_button(targets,"BladesVaultTarget_"+key,("✓ " if b.vault_target==key else "")+caption,_vault_select_target.bind(key))
			button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.disabled=key not in b.vault_targets() or key==b.vault_target
			button.tooltip_text="Select "+key+" without spending a turn."
			if short:button.custom_minimum_size.y=26;button.add_theme_font_size_override("font_size",11)
	elif vault_boss and not b.finished():
		_text(box,"Target: "+b.vault_target.capitalize()+" • Back to change",11 if short else 14,COLORS.quiet)
	var members_text:=PackedStringArray()
	for who in b.party:
		var info:Dictionary=b.members[who]
		var effect:=b.active_statuses(who)
		members_text.append("%s %d/%d%s" % [Trio.LABELS[who],info.hp,info.max_hp,(" ("+effect+")") if not effect.is_empty() else ""])
	if not short:_text(box,"  •  ".join(members_text),13 if compact else 15,COLORS.quiet)
	if b.finished() and secret_active and secret_id==Secrets.SECOND:
		_text(box,"The ward breaks. Vyrden lowers his staff." if b.success() else "Vyrden calls a halt. Nobody is seriously hurt.",13 if short else 16,COLORS.paper)
		_button(box,"BladesSecretVyrdenResolve","Hear him out",_secret_vyrden_resolve.bind(b.success()))
		if not b.success():_button(box,"BladesTrioRetry","Retry",_begin_trio.bind(trio_spec,trio_practice))
	elif b.finished() and bool(trio_spec.get("mystery_duel",false)):
		_text(box,"Sparring ends. Nobody is seriously hurt." if b.success() else "Vyrden calls a halt to the misunderstanding. Nobody is seriously hurt.",13 if short else 16,COLORS.paper)
		_button(box,"BladesMysteryEndDuel","End the misunderstanding",_mystery_duel_resolve.bind("win" if b.success() else "loss"))
	elif b.finished():
		var success_text:="Bond practice cleared." if not str(trio_spec.get("camelot_bond","")).is_empty() else ("Investigation encounter cleared. Continue." if bool(b.spec.get("clover_mystery",false)) or not str(b.spec.get("investigation_id","")).is_empty() or not str(b.spec.get("folklore_id","")).is_empty() else ("Vault encounter cleared. Continue." if not b.vault_profile.is_empty() else ("The First Bound is peaceful. Continue." if b.spec.get("boss_profile","")=="first_bound" else ("The Tarasque retreats. Finish the outing." if b.invasion else "Victory. Continue the investigation."))))
		if not b.binding_confirmed.is_empty():success_text=str(Binder.species(b.binding_confirmed).get("name","Creature"))+" bound! Continue the investigation."
		_text(box,success_text if b.success() else "The party fell. Retry without spending the day.",13 if short else 16,COLORS.paper)
		if b.success():
			_button(box,"BladesTrioContinue","Continue" if not b.vault_profile.is_empty() else ("Return to practice" if trio_practice else "Continue"),_finish_trio)
		else:_button(box,"BladesTrioRetry","Retry",_begin_trio.bind(trio_spec,trio_practice))
		_button(box,"BladesTrioLeave","Withdraw safely" if b.invasion else "Back",_leave_trio)
	else:
		var actor:=b.actor()
		var status:Dictionary=b.members[actor]
		var active_text:="  •  "+("No creature bound" if Binder.companion(progress).is_empty() else str(Binder.species(Binder.companion(progress)).get("name","Bound creature"))) if actor==Binder.BINDER else ("  •  Companion" if actor==Techniques.CHAMP else ("  •  Native power" if Techniques.is_finale(actor) else ("  •  %s (%d turns)" % [Trio.PARTNERS[actor],status.active] if int(status.active)>0 else "  •  Gauge %d%%" % status.gauge)))
		if not str(b.spec.get("camelot_bond","")).is_empty():active_text+="  •  Bond %d%%" % int(b.bonds.get(b.spec.camelot_bond,0))
		var conditions:=b.active_statuses(actor)
		_text(box,Trio.LABELS[actor]+"'s turn"+active_text+("  •  "+conditions if not conditions.is_empty() else ""),14 if short else 17,COLORS.calysta).name="BladesTrioActorStatus"
		if not short and not b.message.is_empty():
			var log_line:=_text(box,b.message,13 if compact else 15)
			log_line.tooltip_text=b.message
			if compact:log_line.max_lines_visible=3;log_line.clip_text=true
		if trio_submenu=="bonds":
			var row:HBoxContainer
			var i:=0
			for key in b.bonds:
				if i%2==0:row=HBoxContainer.new();box.add_child(row)
				var info:Dictionary=Trio.PAIRS[key]
				var tagline:="USED" if key=="trio" and b.trio_used else "%d%%" % int(b.bonds[key])
				var button:=_button(row,"BladesTrioBond_"+key,str(info.name)+" • "+tagline,_trio_act.bind("bond:"+key))
				button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.disabled=not b.can_bond(key)
				button.tooltip_text="Requires conscious partners with unspent turns and full gauge. "+("Exposes the enemy: next damaging hit +15%." if key=="clover_champ" else ("Once per battle." if key=="trio" else ""))
				i+=1
			_button(box,"BladesTrioBackActions","Back to actions",_trio_switch.bind(""))
		elif trio_submenu=="moves":
			var row:HBoxContainer
			var listed:Array=status.moves.filter(func(id):return id not in ["binder_tag","binder_seal"])
			var columns:=3 if short and get_viewport_rect().size.x>=600 and listed.size()>4 else 2
			for i in listed.size():
				if i%columns==0:row=HBoxContainer.new();box.add_child(row)
				var id:String=listed[i]
				var info:Dictionary=b.move_definition(id)
				var reason:=b.unavailable(id)
				var button:=_button(row,"BladesTrioMove_"+id,str(info.name)+( " • "+reason if not reason.is_empty() else ""),_trio_act.bind(id))
				button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.disabled=not reason.is_empty();button.tooltip_text=str(info.description)
			_button(box,"BladesTrioBackActions","Back to actions",_trio_switch.bind(""))
		else:
			var first:=HBoxContainer.new();box.add_child(first)
			if actor==Binder.BINDER:
				var first_bound:bool=bool(b.spec.get("boss_profile","")=="first_bound")
				if first_bound:
					var seal:=_button(first,"BladesBinderSeal","Seal",_trio_act.bind("binder_seal"))
					seal.disabled=not b.first_bound_seal_ready;seal.size_flags_horizontal=Control.SIZE_EXPAND_FILL
					seal.tooltip_text="Wait until the First Bound is weakened and the seal is ready."
				else:
					var chance:int=b.binding_chance()
					var description:String=b.binding_reason()
					var species:Dictionary=Binder.species(str(b.spec.get("enemy_sprite","")))
					if bool(species.get("requires_seal",false)) and not bool(Binder.state(progress).get("seal",false)):
						description="Ancestral Seal required for this creature."
					var bind:=_button(first,"BladesTrioBind","Bind %d%% (%d left)" % [chance,b.binding_attempts],_trio_act.bind("binder_tag"))
					bind.disabled=chance<=0;bind.size_flags_horizontal=Control.SIZE_EXPAND_FILL;bind.tooltip_text=description
					if chance<=0:
						var reason:=_text(box,description,11 if short else 12,COLORS.quiet)
						reason.tooltip_text=description
						if short:reason.max_lines_visible=1;reason.clip_text=true
			else:_button(first,"BladesTrioStrike","Strike",_trio_act.bind("strike")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
			_button(first,"BladesTrioGuard","Guard",_trio_act.bind("guard")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
			var protect:=_button(first,"BladesTrioCover","Area spell" if (b.morgan or b.mordred or not b.vault_profile.is_empty()) and b.wide_round() else "Cover "+str(Trio.LABELS.get(b.planned_target,"Ally")),_trio_act.bind("cover:"+b.planned_target))
			protect.size_flags_horizontal=Control.SIZE_EXPAND_FILL;protect.disabled=not b.can_cover(b.planned_target)
			protect.tooltip_text="Intercept the telegraphed attack on your ally. Successful cover adds 10% to their pair Bond."
			var second:=HBoxContainer.new();box.add_child(second)
			if actor not in [Techniques.CHAMP,Binder.BINDER] and not Techniques.is_finale(actor):
				var activate:=_button(second,"BladesTrioActivate","White Butterflies" if actor==Techniques.VYRDEN else "Blade Mode",_trio_act.bind("activate"))
				activate.size_flags_horizontal=Control.SIZE_EXPAND_FILL;activate.disabled=not b.can_activate()
			_button(second,"BladesTrioMoves","Techniques",_trio_switch.bind("moves")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
			if not b.bonds.is_empty():_button(second,"BladesTrioBonds","Bond Ultimates",_trio_switch.bind("bonds")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
			_button(second if short else box,"BladesTrioLeave","Withdraw" if b.invasion else "Back",_leave_trio).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if short:
		for button in box.find_children("*","Button",true,false):
			button.custom_minimum_size.y=26 if str(button.name).begins_with("BladesVaultTarget_") else (29 if vault_boss else 32)
			button.add_theme_font_size_override("font_size",11 if str(button.name).begins_with("BladesVaultTarget_") else 12)
	_spacer(true)
	if lastcue.begins_with("bond:"):_trio_cinematic(lastcue.substr(5))

func _trio_switch(target:String)->void:
	if Time.get_ticks_msec()<trio_cinematic_until:return
	trio_submenu=target;_render()

func _trio_act(action:String)->void:
	if mode!="trio_battle" or trio_battle==null or Time.get_ticks_msec()<trio_cinematic_until:return
	var previous:Dictionary={}
	for who in trio_battle.party:previous[who]=int(trio_battle.members[who].active)>0
	if trio_battle.act(action).is_empty():return
	trio_cue=action;trio_prior_power=previous;trio_submenu=""
	if not trio_battle.binding_pending.is_empty():
		_go("binder_binding");return
	if not bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion",false)) and trio_battle.last_actor==Binder.BINDER:
		var binder_time:=1.10 if action=="binder_observe" else (1.28 if action in ["binder_tag","binder_seal"] else (1.08 if action=="binder_command" else (1.38 if trio_battle.binder_moves.has(action) else 0.0)))
		trio_cinematic_until=maxi(trio_cinematic_until,Time.get_ticks_msec()+roundi(binder_time*1000.0))
	if action.begins_with("bond:"):
		trio_cinematic_until=Time.get_ticks_msec()+(1650 if bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion",false)) else roundi(PracticeStage.MoveFX.bond_duration(action.substr(5))*1000.0))
	if (trio_battle.morgan or trio_battle.mordred or not trio_battle.vault_profile.is_empty()) and not trio_battle.last_enemy_spell.is_empty() and not bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion",false)):
		var player_time:float=PracticeStage.MoveFX.bond_duration(action.substr(5)) if action.begins_with("bond:") else PracticeStage._cue_length("guard" if action.begins_with("cover:") else action)
		trio_cinematic_until=maxi(trio_cinematic_until,Time.get_ticks_msec()+roundi((player_time+TrioStage.MORGAN_CAST_TIME)*1000.0))
	_render()

func _trio_cinematic(id:String)->void:
	preload("res://scripts/blades/bond_cinematic.gd").show_on(self, id, PracticeStage.MoveFX.bond_duration(id), bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion",false)))

func _finish_trio()->void:
	if trio_battle==null or not trio_battle.success() or Time.get_ticks_msec()<trio_cinematic_until:return
	var training:=trio_practice
	if not str(trio_spec.get("camelot_bond","")).is_empty():
		_leave_camelot_bond();return
	if not str(trio_spec.get("folklore_id","")).is_empty():
		_folklore_finish_battle();return
	if bool(trio_spec.get("clover_mystery",false)):
		_mystery_battle_finish();return
	if not str(trio_spec.get("investigation_id","")).is_empty():
		_investigation_finish_battle();return
	if not trio_battle.vault_profile.is_empty():
		_vault_finish_battle();return
	var rare:=trio_battle.invasion
	var shrine:bool=trio_spec.get("boss_profile","")=="first_bound"
	var captured:String=trio_battle.binding_confirmed
	if shrine and not binder_shrine_replay:
		var data:=progress.duplicate(true)
		if not Binder.record_first_bound(data) or not Binder.seal_reward(data) or not _commit(data):return
	trio_battle=null;trio_spec.clear();trio_submenu=""
	if shrine:
		var replay:=binder_shrine_replay;binder_shrine_replay=false
		_binder_dialog("THE FIRST BOUND",BINDER_END_LINES,"replay_end" if replay else "seal_end","binder_archive" if replay else "binder_research")
	elif training:_go("pick")
	elif rare:
		invasion_win=true
		adventure_phase="resolution";adventure_lines=INVASION_RESOLUTION.duplicate(true);adventure_line=0
		_go("adventure")
	elif not captured.is_empty():
		# A captured creature is not slain or driven away. Preserve the
		# encounter's normal completion reward without contradictory dialogue.
		var creature:=str(Binder.species(captured).get("name","creature"))
		adventure_phase="resolution";adventure_line=0
		adventure_lines=[
			{"speaker":"Narrator","text":"The "+creature+" settles as the paper tag completes its binding."},
			{"speaker":"Tremor Binder","portrait":"binder_excited","text":"It worked! We'll study its abilities safely. One creature, one binding."},
			{"speaker":"Calysta","portrait":"calysta_jacket_confident","text":"Amazing! That's a much better ending than another fight."},
			{"speaker":"Clover","portrait":"clover_dragon_smirk","text":"Sure. Just don't let it eat our stuff."}]
		_go("adventure")
	else:_adventure_resolution([])

func _leave_camelot_bond()->void:
	trio_battle=null;trio_spec.clear();trio_submenu="";trio_cinematic_until=0
	_go("camelot_bonds")

func _leave_trio()->void:
	if not str(trio_spec.get("camelot_bond","")).is_empty():_leave_camelot_bond();return
	if secret_active and secret_id==Secrets.SECOND:_secret_exit();return
	if not str(trio_spec.get("folklore_id","")).is_empty():
		_folklore_clear_battle();_go("folklore_case");return
	if bool(trio_spec.get("clover_mystery",false)):
		if bool(trio_spec.get("mystery_duel",false)):
			_mystery_duel_resolve("withdraw");return
		_mystery_clear_battle();_go("clover_mystery");return
	if not str(trio_spec.get("investigation_id","")).is_empty():
		investigation_id=str(trio_spec.investigation_id)
		trio_battle=null;trio_spec.clear();trio_submenu="";trio_cinematic_until=0
		_go("investigation_case");return
	if trio_battle!=null and not trio_battle.vault_profile.is_empty():
		var replay:=trio_practice
		trio_battle=null;trio_spec.clear();trio_submenu="";trio_cinematic_until=0
		vault_replay_queue.clear();vault_replay_index=0
		_go("vault_archive" if replay else "vault_hub");return
	var rare:=bool(trio_spec.get("invasion",false))
	var shrine:bool=trio_spec.get("boss_profile","")=="first_bound"
	trio_battle=null;trio_spec.clear();trio_submenu="";trio_cinematic_until=0
	if shrine:
		var replay:=binder_shrine_replay;binder_shrine_replay=false
		_go("binder_archive" if replay else "binder_shrine")
	elif trio_practice:_go("pick")
	elif rare:_invasion_retreat()
	else:_leave_adventure()

func _invasion_view()->void:
	if adventure_actor!="tremors" or not invasion_checked:
		_leave_adventure();return
	underlay.texture=_art_texture("story",str(adventure_event.get("location","ch07_city_street")))
	underlay.modulate=Color(.65,.61,.65)
	_spacer(true)
	var box:=_panel(900)
	var short:=get_viewport_rect().size.y<395
	_text(box,"⚠  CRITICAL TREMOR INVASION",17 if short else 25,Color("#ff9292")).name="BladesInvasionAlert"
	_text(box,"Tarasque • Suggested Lv8 • Rare 1% encounter",13 if short else 16,COLORS.quiet)
	var row:=HBoxContainer.new();box.add_child(row)
	var art:=TextureRect.new();art.name="BladesInvasionArt"
	art.texture=_art_texture("story","tarasque_invasion") if invasion_index==0 and str(adventure_event.get("location","")) in ["ch07_city_street","alley","adventure_shops","ch06_parking","ch08_alley","adventure_bus_stop"] else _art_texture("practice","tremor_tarasque")
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size=Vector2(125,95) if short else (Vector2(115,130) if _compact() else Vector2(280,190))
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE;row.add_child(art)
	var dialogue:=VBoxContainer.new();dialogue.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(dialogue)
	var line:Dictionary=INVASION_LINES[invasion_index]
	_text(dialogue,str(line.speaker),15 if short else 18,COLORS.calysta)
	_text(dialogue,str(line.text),15 if _compact() else 19)
	if invasion_index+1<INVASION_LINES.size():
		_button(box,"BladesInvasionNext","Continue",_invasion_next)
	else:
		var commands:=HBoxContainer.new();box.add_child(commands)
		_button(commands,"BladesInvasionFight","Challenge Tarasque",_invasion_fight).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_button(commands,"BladesInvasionRetreat","Let it pass",_invasion_retreat).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_text(box,"Victory: +50 XP to each ally. Retreat: resume the original investigation.",12 if short else 14,COLORS.quiet)
	if short:
		for button in box.find_children("*","Button",true,false):
			button.custom_minimum_size.y=34;button.add_theme_font_size_override("font_size",13)
	_spacer(true)

func _invasion_next()->void:
	if mode=="tremor_invasion" and invasion_index+1<INVASION_LINES.size():
		invasion_index+=1;_render()

func _invasion_fight()->void:
	if mode=="tremor_invasion" and invasion_index+1==INVASION_LINES.size() and Adventures.invasion_roll(progress):
		_begin_trio(TARASQUE,false)

func _invasion_retreat()->void:
	if adventure_actor!="tremors" or not invasion_checked:return
	invasion_win=false
	# The group waits for the invader to move on, then continues the original
	# authored outing at its saved dialogue cursor. No reward or second roll.
	_go("adventure")

# Optional Binder questline. All persistent transitions are explicit atomic
# commits of a copied campaign save. Dialogue replay and archive battles never
# call these mutators.
func _binder_small_buttons(box:Node)->void:
	if get_viewport_rect().size.y<395:
		for b in box.find_children("*","Button",true,false):
			b.custom_minimum_size.y=31;b.add_theme_font_size_override("font_size",12)

func _binder_warning(box:Node)->void:
	save_warning=_text(box,"",12,Color("#ffc2a8"));save_warning.hide()

func _binder_research_view()->void:
	if not Techniques.actor_unlocked(progress,Techniques.VYRDEN):
		_go("routines");return
	_spacer(true)
	var box:=_panel(800)
	var short:=get_viewport_rect().size.y<395
	_text(box,"TREMOR RESEARCH",18 if short else 26,COLORS.calysta)
	if not Binder.recruited(progress):
		_text(box,"Six Pages of the Unknown",16 if short else 21,COLORS.paper)
		_text(box,"Completed investigations: %d / 3  •  Distinct sightings: %d / 6" % [mini(3,Binder.completed_missions(progress)),Binder.recruit_progress(progress)],13 if short else 16,COLORS.quiet).name="BladesBinderRecruitProgress"
		_text(box,"A young researcher is looking for a team with first-hand experience of unusual creatures. Existing journal entries count.",13 if short else 15,COLORS.quiet)
		var met:=bool(progress.get("flags",{}).get("binder_met",false))
		var meet:=_button(box,"BladesBinderMeet","Show six journal entries" if met else "Meet the researcher",_binder_start_recruit)
		meet.disabled=not Binder.recruit_available(progress) or (met and Binder.recruit_progress(progress)<6)
		meet.tooltip_text="Complete three investigations and unlock six distinct journal entries."
	else:
		var state:Dictionary=Binder.state(progress)
		var header:=HBoxContainer.new();box.add_child(header)
		var portrait:=TextureRect.new();portrait.texture=_art_texture("portraits","binder_neutral")
		portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.custom_minimum_size=Vector2(63,61) if short else Vector2(100,110);header.add_child(portrait)
		var detail:=VBoxContainer.new();detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(detail)
		_text(detail,"Tremor Binder • Recruited",16 if short else 21,COLORS.calysta)
		_text(detail,"Journal: %d / 33 creatures" % Binder.journal_progress(progress),13 if short else 16,COLORS.quiet).name="BladesBinderJournalProgress"
		var key:String=Binder.companion(progress)
		var beast:Dictionary=Binder.species(key)
		_text(detail,"Bound: "+str(beast.get("name","None"))+(" • "+str(beast.get("role","")) if not beast.is_empty() else ""),13 if short else 15,COLORS.quiet)
		if bool(state.get("seal",false)):
			_text(detail,"Ancestral Seal earned • Critical binding unlocked",12 if short else 15,COLORS.calysta)
		var actions:=HBoxContainer.new();box.add_child(actions)
		var party:=_button(actions,"BladesBinderParty","Select party",_open_tremor_party.bind("binder_research"));party.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var shrine:=_button(actions,"BladesBinderShrine","Ancestral Shrine",_go.bind("binder_shrine"))
		shrine.size_flags_horizontal=Control.SIZE_EXPAND_FILL;shrine.disabled=not Binder.shrine_available(progress) and not bool(state.get("seal",false))
		shrine.tooltip_text="Complete all 33 field-journal creature entries to find the shrine."
		if Binder.research_available(progress):
			_button(box,"BladesBinderTarasqueResearch","Observe the rare Tarasque safely",_binder_start_research)
		elif Binder.journal_progress(progress)<33:
			_text(box,"Complete the field journal to locate the shrine. Rare sightings can be researched without battle once the ordinary catalogue is complete.",12 if short else 14,COLORS.quiet)
		_button(box,"BladesBinderArchive","Optional quest archive",_go.bind("binder_archive"))
	var footer:=HBoxContainer.new();box.add_child(footer)
	_button(footer,"BladesBinderJournal","Field journal",_enter_journal).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(footer,"BladesBinderBack","Daily routines",_go.bind("routines")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_binder_warning(box);_binder_small_buttons(box);_spacer(true)

func _binder_start_recruit()->void:
	if mode!="binder_research" or not Binder.recruit_available(progress):return
	var met:=bool(progress.get("flags",{}).get("binder_met",false))
	var ready:=Binder.recruit_progress(progress)>=6
	if met and not ready:return
	var lines:Array=[] if met else BINDER_RECRUIT_LINES.duplicate(true)
	if ready:lines.append_array(BINDER_JOIN_LINES)
	_binder_dialog("SIX PAGES OF THE UNKNOWN",lines,"recruit" if ready else "meet","binder_research")

func _binder_start_research()->void:
	if mode!="binder_research" or not Binder.research_available(progress):return
	_binder_dialog("A DISTANT TARASQUE",BINDER_RESEARCH_LINES,"tarasque","binder_research")

func _binder_dialog(title:String,lines:Array,action:String,back:String)->void:
	binder_dialog_title=title;binder_dialog_lines=lines.duplicate(true);binder_dialog_index=0
	binder_dialog_action=action;binder_dialog_return=back
	_go("binder_dialogue")

func _binder_dialogue_view()->void:
	if binder_dialog_lines.is_empty():
		_go(binder_dialog_return);return
	var short:=get_viewport_rect().size.y<395
	var chapter_art:="tarasque_invasion" if binder_dialog_action=="tarasque" else ("binder_shrine_chamber" if binder_dialog_action in ["boss","replay_boss","seal_end","replay_end"] else ("binder_shrine_exterior" if binder_dialog_action.begins_with("clue:") else "ch17_quiet_ruins"))
	underlay.texture=_art_texture("story",chapter_art)
	if binder_dialog_action in ["boss","replay_boss"] and binder_dialog_index==0:
		var reveal:=_art_texture("story","binder_first_bound")
		if reveal!=null:underlay.texture=reveal
	underlay.modulate=Color(.73,.73,.8)
	_spacer(true)
	var box:=_panel(900)
	_text(box,binder_dialog_title,17 if short else 26,COLORS.calysta)
	var line:Dictionary=binder_dialog_lines[binder_dialog_index]
	var row:=HBoxContainer.new();box.add_child(row)
	var art:=_art_texture("practice","tremor_tarasque") if binder_dialog_action=="tarasque" else _art_texture("portraits",str(line.get("portrait","")))
	if art!=null:
		var portrait:=TextureRect.new();portrait.texture=art
		if binder_dialog_action=="tarasque":portrait.name="BladesBinderTarasqueSighting"
		portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.custom_minimum_size=Vector2(68,86) if short else Vector2(105 if _compact() else 152,140 if _compact() else 180)
		row.add_child(portrait)
	var words:=VBoxContainer.new();words.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(words)
	_text(words,str(line.speaker),15 if short else 18,COLORS.calysta)
	_text(words,str(line.text),14 if short else (16 if _compact() else 19),COLORS.paper).name="BladesBinderDialogue"
	_text(words,"%d / %d" % [binder_dialog_index+1,binder_dialog_lines.size()],12,COLORS.quiet)
	var label:="Continue"
	if binder_dialog_index+1>=binder_dialog_lines.size():
		match binder_dialog_action:
			"recruit":label="Recruit Tremor Binder"
			"meet":label="Return with six entries"
			"tarasque":label="Record the sighting"
			"boss","replay_boss":label="Enter the chamber"
			"seal_end":label="Ancestral Seal acquired"
			_:label="Finish"
	_button(box,"BladesBinderDialogueNext",label,_binder_dialog_next)
	_button(box,"BladesBinderDialogueBack","Back",_go.bind(binder_dialog_return))
	_binder_warning(box);_binder_small_buttons(box);_spacer(true)

func _binder_dialog_next()->void:
	if mode!="binder_dialogue":return
	if binder_dialog_index+1<binder_dialog_lines.size():
		binder_dialog_index+=1;_render();return
	var action:=binder_dialog_action
	if action=="boss" or action=="replay_boss":
		_binder_start_shrine_battle(action=="replay_boss");return
	if action in ["meet","recruit","tarasque"] or action.begins_with("clue:"):
		var data:=progress.duplicate(true)
		var changed:=false
		if action=="meet":
			data.flags["binder_met"]=true;changed=true
		elif action=="recruit":
			changed=Binder.recruit(data)
			if changed:data.flags["binder_met"]=true
		elif action=="tarasque":changed=Binder.research_tarasque(data)
		else:changed=Binder.clue(data,int(action.substr(5)))
		if not changed or not _commit(data):return
	_go(binder_dialog_return)

func _binder_shrine_view()->void:
	if not Binder.recruited(progress):
		_go("binder_research");return
	var state:Dictionary=Binder.state(progress)
	if not Binder.shrine_available(progress) and not bool(state.get("seal",false)):
		_go("binder_research");return
	underlay.texture=_art_texture("story","binder_shrine_exterior");underlay.modulate=Color(.7,.7,.78)
	_spacer(true)
	var box:=_panel(810)
	var short:=get_viewport_rect().size.y<395
	_text(box,"THE ANCESTRAL SHRINE",18 if short else 27,COLORS.calysta)
	if bool(state.get("seal",false)):
		_text(box,"The First Bound • Complete",16,COLORS.paper)
		_text(box,"The Ancestral Seal is already earned. Replay the encounter in the archive without changing your save.",13 if short else 16,COLORS.quiet)
		_button(box,"BladesBinderShrineArchive","Open quest archive",_go.bind("binder_archive"))
	elif bool(state.get("first_bound_sealed",false)):
		_text(box,"The First Bound is sealed. The Ancestral Seal awaits.",14,COLORS.quiet)
		_button(box,"BladesBinderClaimSeal","Claim Ancestral Seal",_binder_claim_seal)
	else:
		var found:=int(state.get("shrine_clues",0))
		_text(box,"Clues investigated: %d / 3" % found,14 if short else 17,COLORS.quiet).name="BladesBinderClueProgress"
		if found<3:
			for i in BINDER_CLUE_NAMES.size():
				var button:=_button(box,"BladesBinderClue%d" % i,("✓ " if i<found else "")+BINDER_CLUE_NAMES[i],_binder_choose_clue.bind(i))
				button.disabled=i!=found
		else:
			_text(box,"The First Bound waits beyond the threshold. Binder is required to complete the seal.",13 if short else 16,COLORS.quiet)
			var lineup:=Trio.selected_lineup(progress)
			var has_binder:bool=Binder.BINDER in Trio.LINEUPS.get(lineup,[])
			_button(box,"BladesBinderShrineParty","Party • "+str(Trio.LINEUP_LABELS[lineup]),_open_tremor_party.bind("binder_shrine"))
			var fight:=_button(box,"BladesBinderShrineFight","Confront The First Bound",_binder_boss_dialog.bind(false))
			fight.disabled=not has_binder;fight.tooltip_text="Choose a three-member lineup including Tremor Binder."
	_button(box,"BladesBinderShrineBack","Back to research",_go.bind("binder_research"))
	_binder_warning(box);_binder_small_buttons(box);_spacer(true)

func _binder_claim_seal()->void:
	if mode!="binder_shrine":return
	var data:=progress.duplicate(true)
	if Binder.seal_reward(data) and _commit(data):
		_binder_dialog("THE FIRST BOUND",BINDER_END_LINES,"seal_end","binder_research")

func _binder_choose_clue(index:int)->void:
	if mode!="binder_shrine" or not Binder.shrine_available(progress) or int(Binder.state(progress).get("shrine_clues",0))!=index:return
	if index<0 or index>=BINDER_CLUE_LINES.size():return
	_binder_dialog("THE ANCESTRAL SHRINE",BINDER_CLUE_LINES[index],"clue:"+str(index),"binder_shrine")

func _binder_boss_dialog(replay:bool)->void:
	var state:Dictionary=Binder.state(progress)
	if replay:
		if not bool(state.get("seal",false)):return
	else:
		if not Binder.shrine_available(progress) or int(state.get("shrine_clues",0))!=3 or Binder.BINDER not in Trio.LINEUPS.get(Trio.selected_lineup(progress),[]):return
	_binder_dialog("THE FIRST BOUND",BINDER_BOSS_INTRO,"replay_boss" if replay else "boss","binder_archive" if replay else "binder_shrine")

func _binder_start_shrine_battle(replay:bool)->void:
	var state:Dictionary=Binder.state(progress)
	var lineup:=Trio.selected_lineup(progress)
	if replay:
		if not bool(state.get("seal",false)):return
		if Binder.BINDER not in Trio.LINEUPS.get(lineup,[]):lineup="binder_vyrden"
	elif not Binder.shrine_available(progress) or int(state.get("shrine_clues",0))!=3 or Binder.BINDER not in Trio.LINEUPS.get(lineup,[]):return
	binder_shrine_replay=replay
	_begin_trio(Trio.first_bound_record(lineup,replay),replay)

func _binder_archive_view()->void:
	if not Binder.recruited(progress):
		_go("pick");return
	_spacer(true)
	var box:=_panel(810)
	var short:=get_viewport_rect().size.y<395
	_text(box,"OPTIONAL QUEST ARCHIVE",18 if short else 26,COLORS.calysta)
	_text(box,"Replays never change your save, rewards, journal or companion.",13 if short else 16,COLORS.quiet)
	_button(box,"BladesBinderReplayRecruit","Six Pages of the Unknown • Complete",_binder_dialog.bind("SIX PAGES OF THE UNKNOWN",BINDER_RECRUIT_LINES+BINDER_JOIN_LINES,"archive","binder_archive"))
	var state:Dictionary=Binder.state(progress)
	if int(state.get("shrine_clues",0))>0:
		_text(box,"The Ancestral Shrine • %d / 3 clues" % int(state.get("shrine_clues",0)),13 if short else 16,COLORS.quiet)
	if bool(state.get("seal",false)):
		_button(box,"BladesBinderReplayFirstBound","The First Bound • Replay battle",_binder_boss_dialog.bind(true))
		_button(box,"BladesBinderReplayEnding","The First Bound • Replay ending",_binder_dialog.bind("THE FIRST BOUND",BINDER_END_LINES,"archive","binder_archive"))
		_text(box,"Unique reward: Ancestral Seal • Owned",12 if short else 15,COLORS.calysta)
	var row:=HBoxContainer.new();box.add_child(row)
	_button(row,"BladesBinderArchiveResearch","Research",_go.bind("binder_research")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(row,"BladesBinderArchiveBack","Back to practice",_go.bind("pick")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_binder_small_buttons(box);_spacer(true)

func open_binder_extras()->void:
	if Binder.recruited(progress):_go("binder_archive")

func _binder_binding_view()->void:
	if trio_battle==null or trio_battle.binding_pending.is_empty():
		_go("trio_battle");return
	_spacer(true)
	var box:=_panel(850)
	var short:=get_viewport_rect().size.y<395
	var key:String=trio_battle.binding_pending
	var old:String=Binder.companion(progress)
	_text(box,"A NEW BOND",18 if short else 27,COLORS.calysta)
	_text(box,"Replace your current creature?" if not old.is_empty() else "Accept this creature as your companion?",14 if short else 18,COLORS.paper)
	var columns:BoxContainer=HBoxContainer.new() if get_viewport_rect().size.x>=530 else VBoxContainer.new()
	columns.add_theme_constant_override("separation",6);box.add_child(columns)
	_binder_species_card(columns,old,"Current creature",short)
	_binder_species_card(columns,key,"New creature",short)
	_text(box,"Only one creature can be bound. Declining keeps your current companion.",12 if short else 15,COLORS.quiet)
	var row:=HBoxContainer.new();box.add_child(row)
	_button(row,"BladesBinderConfirm","Replace companion" if not old.is_empty() else "Accept companion",_binder_resolve_binding.bind(true)).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(row,"BladesBinderDecline","Decline",_binder_resolve_binding.bind(false)).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_binder_warning(box);_binder_small_buttons(box);_spacer(true)

func _binder_species_card(parent:Container,key:String,title:String,short:bool)->void:
	var item:=Binder.species(key)
	var card:=VBoxContainer.new();card.size_flags_horizontal=Control.SIZE_EXPAND_FILL;parent.add_child(card)
	_text(card,title,12 if short else 15,COLORS.quiet)
	_text(card,str(item.get("name","None")),15 if short else 19,COLORS.calysta)
	if item.is_empty():return
	_text(card,str(item.role),13 if short else 16,COLORS.paper)
	if not short and get_viewport_rect().size.x>=530:
		var art:=TextureRect.new();art.texture=_art_texture("practice",key)
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.custom_minimum_size.y=88;card.add_child(art)
	for move in item.get("moves",[]):
		var caption:="%s%s • CD %d" % [str(move.name)," (%d dmg)" % int(move.damage) if int(move.get("damage",0))>0 else "",int(move.get("cooldown",0))]
		var label:=_text(card,caption,12 if short else 14,COLORS.quiet)
		label.tooltip_text=str(move.get("description",""))

func _binder_resolve_binding(confirm:bool)->void:
	if mode!="binder_binding" or trio_battle==null or trio_battle.binding_pending.is_empty():return
	if confirm:
		if trio_practice:return
		var data:=progress.duplicate(true)
		if not Binder.replace(data,trio_battle.binding_pending) or not _commit(data):return
	trio_battle.resolve_binding(confirm)
	_go("trio_battle")

# Relic Merchant's Vault is optional side content. All live mutations go through
# _commit; archive encounters use the same combat records in practice mode.
func _vault_hub_view()->void:
	vault_gear_return="vault_hub"
	var state:Dictionary=RelicVault.state(progress)
	if not bool(state.accepted) and not RelicVault.available(progress):
		_go("routines");return
	var short:=get_viewport_rect().size.y<395
	underlay.texture=_art_texture("story","vault_estate" if not bool(state.visited) else "vault_outer")
	underlay.modulate=Color(.72,.72,.76)
	_spacer(true)
	var box:=_panel(850)
	_text(box,"THE RELIC MERCHANT’S VAULT",17 if short else 26,COLORS.calysta)
	if not bool(state.accepted):
		_text(box,"A mysterious invitation",16 if short else 20,COLORS.paper)
		_text(box,"Suggested level 6–7 • Optional investigation. You may leave and return at any time.",13 if short else 16,COLORS.quiet)
		_button(box,"BladesVaultInvite","Speak with the messenger",_vault_dialog.bind("A MYSTERIOUS INVITATION","vault_estate",VAULT_INVITE,"accept","vault_hub"))
	elif not bool(state.visited):
		_text(box,"Invitation accepted • Suggested level 6–7",14 if short else 18,COLORS.paper)
		_button(box,"BladesVaultVisit","Visit the merchant’s estate",_vault_dialog.bind("THE MERCHANT’S ESTATE","vault_mansion",VAULT_WELCOME,"visit","vault_hub"))
	elif bool(state.completed):
		underlay.texture=_art_texture("story","vault_mansion")
		_text(box,"Vault cleared • Merchant’s Privilege unlocked",14 if short else 18,COLORS.paper)
		_text(box,"%d relic marks • Merchant’s Privilege (10%% off)" % RelicVault.balance(progress),15 if short else 19,COLORS.calysta).name="BladesVaultBalance"
		_button(box,"BladesVaultShop","Browse relics and wards",_vault_open_shop)
		_button(box,"BladesVaultGear","Equip party relics",_go.bind("vault_gear"))
		_button(box,"BladesVaultArchive","Special encounter archive",_go.bind("vault_archive"))
	elif state.clues.size()<RelicVault.CLUES.size():
		_text(box,"Explore the outer collection • Clues %d / 3" % state.clues.size(),14 if short else 17,COLORS.quiet)
		for key in RelicVault.CLUES:
			var checked:bool=key in state.clues
			var button:=_button(box,"BladesVaultClue_"+key,("✓ " if checked else "")+str(VAULT_CLUE_TITLES[key]),_vault_clue.bind(str(key)))
			button.disabled=checked
	else:
		var id:String=RelicVault.next_encounter(progress)
		_text(box,"Vault encounters cleared: %d / 6" % state.wins.size(),14 if short else 17,COLORS.quiet).name="BladesVaultProgress"
		if id.is_empty():
			_text(box,"The disturbance has ended. Report back to the merchant.",14 if short else 17,COLORS.paper)
			_button(box,"BladesVaultReport","Report to the merchant",_vault_report)
		else:
			underlay.texture=_art_texture("story",str(VAULT_AREAS.get(id,"vault_outer")))
			_text(box,str(VAULT_TITLES[id])+" • Suggested Lv 6–7",15 if short else 18,COLORS.paper)
			if id in RelicVault.MIMICS and not state.mimics.has(id):
				_text(box,"Something about this piece of furniture feels wrong.",13 if short else 16,COLORS.quiet)
				var row:=HBoxContainer.new();box.add_child(row)
				_button(row,"BladesVaultInspectMimic","Inspect it first",_vault_inspect.bind(id,true)).size_flags_horizontal=Control.SIZE_EXPAND_FILL
				_button(row,"BladesVaultOpenMimic","Open it now",_vault_inspect.bind(id,false)).size_flags_horizontal=Control.SIZE_EXPAND_FILL
			else:
				if id in RelicVault.MIMICS:
					_text(box,"Careful inspection: prepared approach." if bool(state.mimics[id]) else "Opened without inspection: prepare for a surprise.",13 if short else 15,COLORS.quiet)
				_button(box,"BladesVaultFight","Enter encounter",_vault_fight_dialog.bind(id))
		_text(box,"Relic marks: %d • Relic marks are separate from Clover’s savings." % RelicVault.balance(progress),12 if short else 14,COLORS.quiet)
	var footer:=HBoxContainer.new();box.add_child(footer)
	if bool(state.visited) and not bool(state.completed):
		_button(footer,"BladesVaultParty","Party",_open_tremor_party.bind("vault_hub")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(footer,"BladesVaultBack","Daily routines",_go.bind("routines")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_vault_warning(box);_binder_small_buttons(box);_spacer(true)

func _vault_warning(box:Node)->void:
	save_warning=_text(box,"",12,Color("#ffc2a8"));save_warning.hide()

func _vault_dialog(title:String,art:String,lines:Array,action:String,return_mode:String)->void:
	vault_dialog_title=title;vault_dialog_art=art;vault_dialog_lines=lines.duplicate(true);vault_dialog_index=0
	vault_dialog_action=action;vault_dialog_return=return_mode
	_go("vault_dialogue")

func _vault_dialogue_view()->void:
	if vault_dialog_lines.is_empty():
		_go(vault_dialog_return);return
	var short:=get_viewport_rect().size.y<395
	underlay.texture=_art_texture("story",vault_dialog_art);underlay.modulate=Color(.73,.73,.8)
	_spacer(true)
	var box:=_panel(850)
	_text(box,vault_dialog_title,17 if short else 26,COLORS.calysta)
	var line:Dictionary=vault_dialog_lines[vault_dialog_index]
	var row:=HBoxContainer.new();box.add_child(row)
	var art:=_art_texture("portraits",str(line.get("portrait","")))
	if art!=null:
		var portrait:=TextureRect.new();portrait.texture=art
		portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.custom_minimum_size=Vector2(68,86) if short else Vector2(105 if _compact() else 152,140 if _compact() else 180)
		row.add_child(portrait)
	var words:=VBoxContainer.new();words.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(words)
	_text(words,str(line.speaker),15 if short else 18,COLORS.calysta)
	_text(words,str(line.text),14 if short else (16 if _compact() else 19),COLORS.paper).name="BladesVaultDialogue"
	_text(words,"%d / %d" % [vault_dialog_index+1,vault_dialog_lines.size()],12,COLORS.quiet)
	var label:="Continue"
	if vault_dialog_index+1>=vault_dialog_lines.size():
		if vault_dialog_action=="accept":label="Accept invitation"
		elif vault_dialog_action=="visit":label="Enter the outer collection"
		elif vault_dialog_action=="finish":label="Accept compensation • 100 marks"
		elif vault_dialog_action.begins_with("clue:"):label="Record clue"
		elif vault_dialog_action.begins_with("inspect:"):label="Prepare for the mimic"
		elif vault_dialog_action.begins_with("open:"):label="Open without checking"
		elif vault_dialog_action.begins_with("fight:"):label="Begin encounter"
	_button(box,"BladesVaultDialogueNext",label,_vault_dialog_next)
	_button(box,"BladesVaultDialogueBack","Not now" if vault_dialog_action=="accept" else "Back",_go.bind(vault_dialog_return))
	_vault_warning(box);_binder_small_buttons(box);_spacer(true)

func _vault_dialog_next()->void:
	if mode!="vault_dialogue":return
	if vault_dialog_index+1<vault_dialog_lines.size():
		vault_dialog_index+=1;_render();return
	var action:=vault_dialog_action
	if action.begins_with("fight:"):
		_vault_start_live(action.substr(6));return
	if action in ["accept","visit","finish"] or action.begins_with("clue:") or action.begins_with("inspect:") or action.begins_with("open:"):
		var data:=progress.duplicate(true)
		var changed:=false
		if action=="accept":changed=RelicVault.accept(data)
		elif action=="visit":changed=RelicVault.visit(data)
		elif action=="finish":changed=RelicVault.finish(data)
		elif action.begins_with("clue:"):changed=RelicVault.examine(data,action.substr(5))
		elif action.begins_with("inspect:"):changed=RelicVault.inspect_mimic(data,action.substr(8),true)
		elif action.begins_with("open:"):changed=RelicVault.inspect_mimic(data,action.substr(5),false)
		if not changed or not _commit(data):return
		if action.begins_with("open:"):
			_vault_start_live(action.substr(5));return
	_go(vault_dialog_return)

func _vault_clue(key:String)->void:
	if mode!="vault_hub" or key not in RelicVault.CLUES or key in RelicVault.state(progress).clues:return
	_vault_dialog("OUTER COLLECTION","vault_outer",VAULT_CLUE_DIALOGUE[key],"clue:"+key,"vault_hub")

func _vault_inspect(id:String,checked:bool)->void:
	if mode!="vault_hub" or id not in RelicVault.MIMICS or RelicVault.next_encounter(progress)!=id or RelicVault.state(progress).mimics.has(id):return
	if checked:_vault_dialog(str(VAULT_TITLES[id]),str(VAULT_AREAS[id]),VAULT_MIMIC_CLUES[id],"inspect:"+id,"vault_hub")
	else:_vault_dialog(str(VAULT_TITLES[id]),str(VAULT_AREAS[id]),[{"speaker":"Narrator","text":"You approach without inspecting the object. The surface twitches as you reach for its latch."}],"open:"+id,"vault_hub")

func _vault_fight_dialog(id:String)->void:
	if mode!="vault_hub" or RelicVault.encounter(progress,id).is_empty():return
	_vault_dialog(str(VAULT_TITLES[id]).to_upper(),str(VAULT_AREAS[id]),VAULT_FIGHT_LINES[id],"fight:"+id,"vault_hub")

func _vault_start_live(id:String)->void:
	var record:Dictionary=RelicVault.encounter(progress,id)
	if record.is_empty():return
	vault_replay_queue.clear();vault_replay_index=0
	_begin_trio(record,false)

func _vault_report()->void:
	var state:Dictionary=RelicVault.state(progress)
	if bool(state.completed) or state.wins.size()!=RelicVault.ENCOUNTERS.size():return
	_vault_dialog("THE MERCHANT’S COMPENSATION","vault_central",VAULT_END_LINES,"finish","vault_hub")

func _vault_select_target(key:String)->void:
	if mode!="trio_battle" or trio_battle==null or Time.get_ticks_msec()<trio_cinematic_until:return
	if trio_battle.select_vault_target(key):
		trio_cue="";trio_prior_power.clear();_render()

func _vault_finish_battle()->void:
	if trio_battle==null or not trio_battle.success():return
	var id:String=trio_battle.vault_profile
	if trio_practice:
		trio_battle=null;trio_spec.clear();trio_submenu="";trio_cinematic_until=0
		vault_replay_index+=1
		if vault_replay_index<vault_replay_queue.size():_vault_replay_next()
		else:
			vault_replay_queue.clear();vault_replay_index=0;_go("vault_archive")
		return
	var data:=progress.duplicate(true)
	if not RelicVault.record_victory(data,id) or not _commit(data):return
	trio_battle=null;trio_spec.clear();trio_submenu="";trio_cinematic_until=0
	if id=="gilded_poltergeist":_vault_report();return
	var lines:Array=[{"speaker":"Narrator","text":"The passage falls quiet. The group takes a moment to recover before moving deeper into the vault."}]
	if id in RelicVault.MIMICS:
		lines.append({"speaker":"Clover","portrait":"clover_dragon_smirk","text":"Next time someone offers me free furniture, I'm setting it on fire."})
	elif id=="gnome_scouts":
		lines.append({"speaker":"Calysta","portrait":"calysta_jacket_determined","text":"We cleared the way! I'll try not to touch anything expensive."})
	_vault_dialog("VAULT CHECKPOINT",str(VAULT_AREAS.get(id,"vault_outer")),lines,"checkpoint","vault_hub")

func _vault_archive_view()->void:
	if not bool(RelicVault.state(progress).accepted):
		_go("pick");return
	_spacer(true)
	var box:=_panel(820)
	var short:=get_viewport_rect().size.y<395
	var state:Dictionary=RelicVault.state(progress)
	_text(box,"RELIC VAULT • SPECIAL ENCOUNTERS",16 if short else 25,COLORS.calysta)
	_text(box,"Discovered encounters: %d / 6" % state.wins.size(),13 if short else 16,COLORS.quiet)
	var list:=GridContainer.new();list.columns=2;box.add_child(list)
	for id in state.wins:
		var label:=_text(list,"✓ "+str(VAULT_TITLES.get(id,id)),12 if short else 15,COLORS.paper)
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		label.custom_minimum_size.x=110
		label.max_lines_visible=2;label.clip_text=true;label.tooltip_text=label.text
	if bool(state.completed):
		_text(box,"Reward: 100 marks • Merchant’s Privilege (10% off)",12 if short else 15,COLORS.calysta)
		var row:=HBoxContainer.new();box.add_child(row)
		_button(row,"BladesVaultReplayBoss","Replay boss",_vault_replay.bind(false)).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_button(row,"BladesVaultReplayGauntlet","Replay gauntlet",_vault_replay.bind(true)).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_text(box,"Practice only. No marks, rewards, inventory or quest changes.",12 if short else 14,COLORS.quiet)
	var footer:=HBoxContainer.new();box.add_child(footer)
	_button(footer,"BladesVaultArchiveEstate","Estate",_go.bind("vault_hub")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(footer,"BladesVaultArchiveBack","Back to practice",_go.bind("pick")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_binder_small_buttons(box);_spacer(true)

func _vault_replay(gauntlet:bool)->void:
	if mode!="vault_archive" or not RelicVault.shop_unlocked(progress):return
	vault_replay_queue=RelicVault.ENCOUNTERS.duplicate() if gauntlet else ["gilded_poltergeist"]
	vault_replay_index=0;_vault_replay_next()

func _vault_replay_next()->void:
	if vault_replay_index<0 or vault_replay_index>=vault_replay_queue.size():return
	var record:Dictionary=RelicVault.encounter(progress,str(vault_replay_queue[vault_replay_index]),true)
	if record.is_empty():_go("vault_archive");return
	record["label"]=str(record.label)+" • Replay"
	_begin_trio(record,true)

func _vault_open_shop()->void:
	vault_gear_return="vault_hub"
	vault_shop_page=0;_go("vault_shop")

func _vault_shop_backdrop()->void:
	var art:=_art_texture("story","vault_shop")
	underlay.texture=art if art!=null else _art_texture("story","vault_mansion")
	underlay.modulate=Color(.75,.75,.8)

func _vault_shop_view()->void:
	if not RelicVault.shop_unlocked(progress):_go("vault_hub");return
	_vault_shop_backdrop()
	_spacer(true)
	var box:=_panel(810)
	var short:=get_viewport_rect().size.y<395
	_text(box,"PRIVATE RELIC COLLECTION",17 if short else 26,COLORS.calysta)
	_text(box,"%d marks • Merchant’s Privilege (10%% off)" % RelicVault.balance(progress),14 if short else 18,COLORS.calysta).name="BladesVaultBalance"
	_text(box,"Relic marks are not Clover’s savings. Items are unique.",12 if short else 15,COLORS.quiet)
	var items:Array=RelicVault.shop_items(progress)
	var size:=4 if short else 6
	var pages:=maxi(1,ceili(float(items.size())/float(size)))
	vault_shop_page=clampi(vault_shop_page,0,pages-1)
	var rows:=GridContainer.new();rows.columns=2;box.add_child(rows)
	for index in range(vault_shop_page*size,mini(items.size(),(vault_shop_page+1)*size)):
		var item:Dictionary=items[index]
		var badge:="Owned" if bool(item.owned) else ("Locked" if not bool(item.available) else "%d marks" % int(item.price))
		var button:=_button(rows,"BladesVaultItem_"+str(item.id),str(item.name)+" • "+badge,_vault_open_item.bind(str(item.id)))
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.tooltip_text=str(item.description)
		button.icon=_vault_item_icon(str(item.id));button.expand_icon=true
		button.add_theme_constant_override("icon_max_width",28 if short else (40 if _compact() else 54))
		if bool(item.owned):button.add_theme_color_override("font_color",COLORS.calysta)
	var nav:=HBoxContainer.new();box.add_child(nav)
	var prev:=_button(nav,"BladesVaultShopPrev","‹",_vault_shop_turn.bind(-1));prev.disabled=vault_shop_page==0
	prev.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_text(nav,"%d / %d" % [vault_shop_page+1,pages],13,COLORS.quiet,true).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var next:=_button(nav,"BladesVaultShopNext","›",_vault_shop_turn.bind(1));next.disabled=vault_shop_page+1==pages
	next.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var row:=HBoxContainer.new();box.add_child(row)
	_button(row,"BladesVaultShopGear","Equipment",_go.bind("vault_gear")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(row,"BladesVaultShopBack","Back to estate",_go.bind("vault_hub")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_binder_small_buttons(box);_spacer(true)

func _vault_shop_turn(delta:int)->void:
	if mode=="vault_shop":vault_shop_page+=delta;_render()

func _vault_item_icon(id:String)->Texture2D:
	if bool(RelicVault.item(id).get("reward_only",false)):
		return _art_texture("ui","investigation_"+id)
	var path:="res://assets/blades/ui/vault_relic_atlas.webp"
	var index:=-1
	for i in RelicVault.ITEMS.size():
		if str(RelicVault.ITEMS[i][0])==id:index=i;break
	if index<0:return null
	if index>=RelicVault.ORIGINAL_ITEM_COUNT:
		index-=RelicVault.ORIGINAL_ITEM_COUNT
		path="res://assets/blades/ui/vault_relic_atlas_expansion.webp"
	if not ResourceLoader.exists(path,"Texture2D"):return null
	var icon:=AtlasTexture.new();icon.atlas=load(path) as Texture2D
	if icon.atlas==null:return null
	icon.region=Rect2(index%4*362,floori(float(index)/4.0)*362,362,362)
	icon.filter_clip=true
	return icon

func _vault_open_item(id:String)->void:
	if mode!="vault_shop" or RelicVault.item(id).is_empty():return
	vault_item_id=id;_go("vault_item")

func _vault_item_view()->void:
	if not RelicVault.shop_unlocked(progress):_go("vault_hub");return
	var item:=RelicVault.item(vault_item_id)
	if item.is_empty():_go("vault_shop");return
	var state:Dictionary=RelicVault.state(progress)
	_vault_shop_backdrop()
	_spacer(true)
	var box:=_panel(790)
	var short:=get_viewport_rect().size.y<395
	var heading:=HBoxContainer.new();box.add_child(heading)
	var tex:=_vault_item_icon(vault_item_id)
	if tex!=null:
		var icon:=TextureRect.new();icon.name="BladesVaultItemIcon";icon.texture=tex
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size=Vector2(54,54) if short else Vector2(70,70);heading.add_child(icon)
	var words:=VBoxContainer.new();words.size_flags_horizontal=Control.SIZE_EXPAND_FILL;heading.add_child(words)
	_text(words,str(item.name),19 if short else 27,COLORS.calysta)
	_text(words,"%s slot • Unique item" % str(item.slot).capitalize(),14,COLORS.quiet)
	_text(words,str(item.description),14 if short else 18,COLORS.paper)
	_text(box,"%d relic marks • Price %d (was %d) • 10%% discount" % [RelicVault.balance(progress),int(item.price),int(item.base_price)],13 if short else 16,COLORS.calysta).name="BladesVaultBalance"
	var owned:bool=vault_item_id in state.owned
	var locked:bool=Adventures.completed(progress,"tremors")<int(item.min_completed)
	if owned:_text(box,"Owned • Equip in the equipment menu.",13,COLORS.quiet)
	elif locked:_text(box,"Requires %d completed Tremor missions." % int(item.min_completed),13,COLORS.quiet)
	elif RelicVault.balance(progress)<int(item.price):_text(box,"Not enough relic marks.",13,COLORS.quiet)
	var purchase:=_button(box,"BladesVaultBuy","Owned" if owned else "Purchase",_vault_buy)
	purchase.disabled=owned or locked or RelicVault.balance(progress)<int(item.price)
	var row:=HBoxContainer.new();box.add_child(row)
	_button(row,"BladesVaultItemGear","Equipment",_go.bind("vault_gear")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(row,"BladesVaultItemBack","Back to collection",_go.bind("vault_shop")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_vault_warning(box);_binder_small_buttons(box);_spacer(true)

func _vault_buy()->void:
	if mode!="vault_item":return
	var data:=progress.duplicate(true)
	if RelicVault.buy(data,vault_item_id) and _commit(data):_render()

func _vault_unlocked_fighters()->Array:
	var actors:Array=[]
	for who in [Techniques.DRAGON,Techniques.JACKET,Techniques.VYRDEN,Techniques.CHAMP,Binder.BINDER]:
		if Techniques.actor_unlocked(progress,who) and who not in actors:actors.append(who)
	return actors

func _vault_gear_view()->void:
	if not RelicVault.gear_available(progress):_go(vault_gear_return);return
	var actors:=_vault_unlocked_fighters()
	if actors.is_empty():_go(vault_gear_return);return
	if vault_gear_actor not in actors:vault_gear_actor=str(actors[0])
	var state:Dictionary=RelicVault.state(progress)
	var gear:Dictionary=state.equipped.get(vault_gear_actor,{})
	_vault_shop_backdrop()
	_spacer(true)
	var box:=_panel(810)
	var short:=get_viewport_rect().size.y<395
	_text(box,"RELIC EQUIPMENT",18 if short else 27,COLORS.calysta)
	_text(box,"%d relic marks • One ward + one relic. Used in optional Tremor/vault battles." % RelicVault.balance(progress),12 if short else 16,COLORS.quiet).name="BladesVaultBalance"
	var picker:=OptionButton.new();picker.name="BladesVaultFighter";game._polish_button(picker);box.add_child(picker)
	picker.custom_minimum_size.y=30 if short else 42
	for who in actors:picker.add_item(Techniques.display_name(str(who)))
	picker.select(actors.find(vault_gear_actor));picker.item_selected.connect(_vault_select_fighter.bind(actors))
	for slot in RelicVault.SLOTS:
		var id:=str(gear.get(slot,""))
		var item:=RelicVault.item(id)
		var row:=HBoxContainer.new();box.add_child(row)
		var label:=_text(row,str(slot).capitalize()+": "+str(item.get("name","Empty")),14 if short else 17,COLORS.paper)
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		label.tooltip_text=str(item.get("description","No effect equipped."))
		var change:=_button(row,"BladesVaultSlot_"+slot,"Change",_vault_choose_slot.bind(str(slot)))
		change.custom_minimum_size.x=74 if short else 88
		if short:label.max_lines_visible=1;label.clip_text=true
		if not item.is_empty():
			var effect:=_text(box,str(item.description),12 if short else 14,COLORS.quiet);effect.tooltip_text=str(item.description)
			if short:effect.max_lines_visible=2;effect.clip_text=true
	var footer:=HBoxContainer.new();box.add_child(footer)
	if RelicVault.shop_unlocked(progress):
		_button(footer,"BladesVaultGearShop","Collection",_vault_open_shop).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(footer,"BladesVaultGearBack","Back to cases" if vault_gear_return in ["investigations","folklore_board"] else "Back to estate",_go.bind(vault_gear_return)).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_binder_small_buttons(box);_spacer(true)

func _vault_select_fighter(index:int,actors:Array)->void:
	if mode!="vault_gear" or index<0 or index>=actors.size():return
	vault_gear_actor=str(actors[index]);_render()

func _vault_choose_slot(slot:String)->void:
	if mode!="vault_gear" or slot not in RelicVault.SLOTS:return
	vault_gear_slot=slot;vault_gear_page=0;_go("vault_equip")

func _vault_owner(id:String,state:Dictionary)->String:
	for who in state.equipped:
		if id in state.equipped[who].values():return str(who)
	return ""

func _vault_equip_view()->void:
	if not RelicVault.gear_available(progress) or vault_gear_actor not in _vault_unlocked_fighters():_go("vault_gear");return
	var state:Dictionary=RelicVault.state(progress)
	var current:=str(state.equipped.get(vault_gear_actor,{}).get(vault_gear_slot,""))
	var items:Array=[]
	for id in RelicVault.owned_items(progress):
		var item:=RelicVault.item(str(id))
		if str(item.get("slot",""))==vault_gear_slot:items.append(item)
	_vault_shop_backdrop()
	_spacer(true)
	var box:=_panel(810)
	var short:=get_viewport_rect().size.y<395
	_text(box,Techniques.display_name(vault_gear_actor)+" • "+vault_gear_slot.capitalize(),18 if short else 24,COLORS.calysta)
	_text(box,"Select an owned item. A unique item can be transferred from its current wearer.",12 if short else 14,COLORS.quiet)
	var none:=_button(box,"BladesVaultUnequip","Unequip • Empty slot",_vault_equip_item.bind(""))
	none.disabled=current.is_empty()
	var size:=3 if short else 5
	var pages:=maxi(1,ceili(float(items.size())/float(size)))
	vault_gear_page=clampi(vault_gear_page,0,pages-1)
	if items.is_empty():_text(box,"No owned items for this slot yet.",13,COLORS.quiet)
	for index in range(vault_gear_page*size,mini(items.size(),(vault_gear_page+1)*size)):
		var item:Dictionary=items[index]
		var owner:=_vault_owner(str(item.id),state)
		var badge:=" • Equipped" if owner==vault_gear_actor else (" • Transfer from "+Techniques.display_name(owner) if not owner.is_empty() else "")
		var button:=_button(box,"BladesVaultEquip_"+str(item.id),str(item.name)+badge,_vault_equip_item.bind(str(item.id)))
		button.disabled=str(item.id)==current;button.tooltip_text=str(item.description)
		if bool(item.get("reward_only",false)):
			button.icon=_vault_item_icon(str(item.id));button.expand_icon=true
			button.add_theme_constant_override("icon_max_width",24 if short else 38)
		var effect:=_text(box,str(item.description),11 if short else 13,COLORS.quiet);effect.tooltip_text=str(item.description)
		if short:effect.max_lines_visible=1;effect.clip_text=true
	var footer:=HBoxContainer.new();box.add_child(footer)
	var prev:=_button(footer,"BladesVaultEquipPrev","‹",_vault_equip_turn.bind(-1));prev.disabled=vault_gear_page==0;prev.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_text(footer,"%d / %d" % [vault_gear_page+1,pages],13,COLORS.quiet,true).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var next:=_button(footer,"BladesVaultEquipNext","›",_vault_equip_turn.bind(1));next.disabled=vault_gear_page+1==pages;next.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(footer,"BladesVaultEquipBack","Back",_go.bind("vault_gear")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_vault_warning(box);_binder_small_buttons(box);_spacer(true)

func _vault_equip_turn(delta:int)->void:
	if mode=="vault_equip":vault_gear_page+=delta;_render()

func _vault_equip_item(id:String)->void:
	if mode!="vault_equip":return
	var data:=progress.duplicate(true)
	if RelicVault.equip(data,vault_gear_actor,vault_gear_slot,id) and _commit(data):_go("vault_gear")

# Five persistent optional supernatural cases, independent of daily outing,
# journal, merchant and story flags. Only explicit transactions write saves.
func _investigation_board()->void:
	if not Techniques.actor_unlocked(progress,Techniques.VYRDEN):_go("routines");return
	underlay.texture=_art_texture("story","ch17_quiet_ruins")
	underlay.modulate=Color(.68,.68,.78)
	var short:=get_viewport_rect().size.y<395
	_spacer(true)
	var box:=_panel(850)
	_text(box,"SPECIAL INVESTIGATIONS",18 if short else 26,COLORS.calysta)
	_text(box,"Optional cases • No day cost • Unique relics",12 if short else 15,COLORS.quiet)
	var grid:=GridContainer.new();grid.columns=2 if get_viewport_rect().size.x>=520 else 1;box.add_child(grid)
	for id in Investigations.IDS:
		var rec:=Investigations.record(id)
		var st:=Investigations.state(progress,id)
		var open:bool=Investigations.available(progress,id)
		var caption:=str(rec.title)
		if bool(st.completed):caption+=" • Solved"
		elif bool(st.accepted):caption+=" • In progress"
		elif not open:caption+=" • "+str(rec.required_tremors)+" Tremors"
		else:caption+=" • Lv "+str(rec.level)
		var btn:=_button(grid,"BladesInvestigation_"+id,caption,_investigation_open.bind(id))
		btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		btn.disabled=not open
		btn.tooltip_text="Suggested Lv "+str(rec.level)+" • "+("Reward earned" if bool(st.completed) else ("Optional supernatural case" if open else "Complete more Tremor outings"))
	var mystery_state:=CloverMystery.state(progress)
	var mystery_label:="A Clover Too Many"+(" • Solved" if bool(mystery_state.completed) else (" • In progress" if bool(mystery_state.accepted) else (" • Lv 6" if CloverMystery.available(progress) else " • 3 Tremors")))
	var mystery_btn:=_button(grid,"BladesInvestigationCloverMystery",mystery_label,_mystery_open.bind("investigations"))
	mystery_btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL;mystery_btn.disabled=not CloverMystery.available(progress)
	mystery_btn.tooltip_text="Identify a convincing impostor • Optional investigation"
	var footer:=HBoxContainer.new();box.add_child(footer)
	if RelicVault.gear_available(progress):
		_button(footer,"BladesInvestigationGear","Equipment",_investigation_gear).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(footer,"BladesFolkloreBoard","More cases ›",_go.bind("folklore_board")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(footer,"BladesInvestigationBack","Routines" if _compact() else "Daily routines",_go.bind("routines")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_vault_warning(box);_binder_small_buttons(box);_spacer(true)

func _investigation_open(id:String)->void:
	if mode!="investigations" or not Investigations.available(progress,id):return
	investigation_id=id;_go("investigation_case")

func _investigation_gear()->void:
	if not RelicVault.gear_available(progress):return
	vault_gear_return="investigations";_go("vault_gear")

func _investigation_case()->void:
	var rec:=Investigations.record(investigation_id)
	if rec.is_empty() or not Investigations.available(progress,investigation_id):_go("investigations");return
	var st:=Investigations.state(progress,investigation_id)
	var short:=get_viewport_rect().size.y<395
	underlay.texture=_art_texture("story",str(rec.location));underlay.modulate=Color(.7,.7,.78)
	_spacer(true)
	var box:=_panel(850)
	_text(box,str(rec.title).to_upper(),18 if short else 26,COLORS.calysta)
	if bool(st.completed):
		var item:=RelicVault.item(str(rec.reward_id))
		var row:=HBoxContainer.new();box.add_child(row)
		var icon_tex:=_vault_item_icon(str(rec.reward_id))
		if icon_tex!=null:
			var icon:=TextureRect.new();icon.texture=icon_tex;icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;icon.custom_minimum_size=Vector2(45,45) if short else Vector2(76,76);row.add_child(icon)
		var words:=VBoxContainer.new();words.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(words)
		_text(words,"Unique reward acquired: "+str(rec.reward_name),15 if short else 19,COLORS.calysta)
		_text(words,str(item.get("description","A memento of a solved investigation.")),12 if short else 16,COLORS.paper)
		_button(box,"BladesInvestigationReplay","Replay boss • No rewards",_investigation_start.bind(true))
		_button(box,"BladesInvestigationReadEnding","Read the resolution",_investigation_dialog.bind(rec.ending,"read"))
	elif not bool(st.accepted):
		_text(box,"Suggested Lv "+str(rec.level)+" • Leave and return at any time.",14 if short else 18,COLORS.quiet)
		_button(box,"BladesInvestigationAccept","Investigate the report",_investigation_dialog.bind(rec.intro,"accept"))
	elif bool(st.won):
		_text(box,"Disturbance resolved. Claim your unique reward.",14 if short else 18,COLORS.paper)
		_button(box,"BladesInvestigationClaim","Complete investigation",_investigation_dialog.bind(rec.ending,"finish"))
	elif st.clues.size()<rec.clues.size():
		_text(box,"Gather evidence • %d/%d clues" % [st.clues.size(),rec.clues.size()],14 if short else 18,COLORS.quiet)
		for i in rec.clues.size():
			var clue:Dictionary=rec.clues[i]
			var found:bool=i in st.clues
			var btn:=_button(box,"BladesInvestigationClue_"+str(i),("✓ " if found else "")+str(clue.title),_investigation_dialog.bind(clue.lines,"read" if found else "clue:"+str(i)))
			btn.tooltip_text="Revisit evidence" if found else "Investigate clue"
	elif int(st.choice)<0:
		_text(box,"What should the trio do?",14 if short else 18,COLORS.paper)
		for i in rec.choices.size():
			var choice:Dictionary=rec.choices[i]
			_button(box,"BladesInvestigationChoice_"+str(i),str(choice.label),_investigation_dialog.bind(choice.lines,"choice:"+str(i)))
	else:
		_text(box,"Evidence gathered • "+str(rec.enemy)+" • Suggested Lv "+str(rec.level),14 if short else 18,COLORS.paper)
		_text(box,"Your approach: "+str(rec.choices[int(st.choice)].label),12 if short else 15,COLORS.quiet)
		_button(box,"BladesInvestigationFight","Confront the disturbance",_investigation_dialog.bind(rec.battle,"fight"))
		if Techniques.actor_unlocked(progress,Techniques.CHAMP) or Binder.recruited(progress):
			_button(box,"BladesInvestigationParty","Party",_open_tremor_party.bind("investigation_case"))
	_button(box,"BladesInvestigationCaseBack","Back to cases",_go.bind("investigations"))
	_vault_warning(box);_binder_small_buttons(box);_spacer(true)

func _investigation_dialog(lines:Array,action:String)->void:
	if mode!="investigation_case" or lines.is_empty():return
	investigation_lines=lines.duplicate(true);investigation_line=0;investigation_action=action
	_go("investigation_dialogue")

func _investigation_dialogue()->void:
	var rec:=Investigations.record(investigation_id)
	if rec.is_empty() or investigation_lines.is_empty():_go("investigation_case");return
	var short:=get_viewport_rect().size.y<395
	underlay.texture=_art_texture("story",str(rec.location));underlay.modulate=Color(.73,.73,.8)
	_spacer(true)
	var box:=_panel(850)
	_text(box,str(rec.title).to_upper(),17 if short else 25,COLORS.calysta)
	var line:Dictionary=investigation_lines[investigation_line]
	var row:=HBoxContainer.new();box.add_child(row)
	var art:=_art_texture("portraits",str(line.get("portrait","")))
	if art!=null:
		var portrait:=TextureRect.new();portrait.texture=art;portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.custom_minimum_size=Vector2(68,86) if short else Vector2(105 if _compact() else 152,140 if _compact() else 180)
		row.add_child(portrait)
	var words:=VBoxContainer.new();words.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(words)
	_text(words,str(line.speaker),15 if short else 18,COLORS.calysta)
	_text(words,str(line.text),14 if short else (16 if _compact() else 19),COLORS.paper).name="BladesInvestigationDialogueText"
	_text(words,"%d / %d" % [investigation_line+1,investigation_lines.size()],12,COLORS.quiet)
	var label:="Continue"
	if investigation_line+1==investigation_lines.size():
		if investigation_action=="accept":label="Accept case"
		elif investigation_action.begins_with("clue:"):label="Record evidence"
		elif investigation_action.begins_with("choice:"):label="Confirm approach"
		elif investigation_action=="fight":label="Begin encounter"
		elif investigation_action=="finish":label="Claim unique reward"
		else:label="Return to case"
	_button(box,"BladesInvestigationNext",label,_investigation_next)
	_button(box,"BladesInvestigationDialogueBack","Back",_go.bind("investigation_case"))
	_vault_warning(box);_binder_small_buttons(box);_spacer(true)

func _investigation_next()->void:
	if mode!="investigation_dialogue":return
	if investigation_line+1<investigation_lines.size():
		investigation_line+=1;_render();return
	var action:=investigation_action
	if action=="fight":_investigation_start(false);return
	if action=="read":_go("investigation_case");return
	var data:=progress.duplicate(true)
	var changed:=false
	if action=="accept":changed=Investigations.accept(data,investigation_id)
	elif action.begins_with("clue:"):changed=Investigations.examine(data,investigation_id,int(action.substr(5)))
	elif action.begins_with("choice:"):changed=Investigations.choose(data,investigation_id,int(action.substr(7)))
	elif action=="finish":changed=Investigations.finish(data,investigation_id)
	if changed and _commit(data):_go("investigation_case")

func _investigation_start(replay:bool)->void:
	if mode not in ["investigation_case","investigation_dialogue"]:return
	var rec:=Investigations.encounter(progress,investigation_id,replay)
	if rec.is_empty():return
	_begin_trio(rec,replay)

func _investigation_finish_battle()->void:
	if trio_battle==null or not trio_battle.success():return
	investigation_id=str(trio_spec.get("investigation_id",""))
	if not trio_practice:
		var data:=progress.duplicate(true)
		if not Investigations.record_victory(data,investigation_id) or not _commit(data):return
	trio_battle=null;trio_spec.clear();trio_submenu="";trio_cinematic_until=0
	_go("investigation_case")

# A Clover Too Many: the actual witness/interrogation case has its own durable
# record, and full scenario replays operate exclusively on a temporary copy.
func _mystery_data()->Dictionary:
	return mystery_replay_data if mystery_replay else progress

func _mystery_commit(data:Dictionary)->bool:
	if mystery_replay:
		if not CloverMystery.valid_state(data):return false
		mystery_replay_data=data;return true
	return _commit(data)

func _mystery_open(from_mode:String)->void:
	if not CloverMystery.available(progress):return
	mystery_replay=false;mystery_replay_data.clear();mystery_page=0;mystery_return=from_mode
	_go("clover_mystery")

func _mystery_exit()->void:
	mystery_replay=false;mystery_replay_data.clear();mystery_lines.clear();mystery_action=""
	_go(mystery_return)

func _mystery_replay_start()->void:
	if not bool(CloverMystery.state(progress).completed):return
	mystery_replay=true;mystery_replay_data=progress.duplicate(true)
	mystery_replay_data.erase(CloverMystery.KEY)
	mystery_page=0;_go("clover_mystery")

func _mystery_archive_view()->void:
	var st:=CloverMystery.state(progress)
	if not bool(st.completed):_go("pick");return
	_spacer(true)
	var box:=_panel(780)
	var short:=get_viewport_rect().size.y<395
	_text(box,"SPECIAL QUESTS • BLADES",19 if short else 26,COLORS.calysta)
	_text(box,CloverMystery.TITLE+" • Complete",16 if short else 22,COLORS.paper)
	_text(box,"%d clues • %d questions • %s" % [st.clues.size(),st.questions.size(),"Correct deduction" if CloverMystery.is_correct(progress) else "Mistaken identity"],13 if short else 16,COLORS.quiet)
	_text(box,"Hidden confrontation: "+("Discovered • "+str(st.duel_result).capitalize() if not str(st.duel_result).is_empty() else "Not discovered"),12 if short else 15,COLORS.quiet)
	_text(box,"Unique reward: "+CloverMystery.REWARD_NAME,14 if short else 18,COLORS.calysta)
	_button(box,"BladesMysteryArchiveReplay","Replay full investigation • No rewards",_mystery_archive_replay)
	if not Folklore.reward_ids(progress).is_empty():
		_button(box,"BladesFolkloreArchive","Folklore investigations",_go.bind("folklore_archive"))
	_button(box,"BladesMysteryArchiveBack","Back to Extras",_go.bind("pick"))
	_binder_small_buttons(box);_spacer(true)

func _mystery_archive_replay()->void:
	mystery_return="clover_mystery_archive";_mystery_replay_start()

func _mystery_view()->void:
	if not CloverMystery.available(progress):_mystery_exit();return
	var data:=_mystery_data()
	var st:=CloverMystery.state(data)
	var short:=get_viewport_rect().size.y<395
	var narrow:=get_viewport_rect().size.x<520
	underlay.texture=_art_texture("story","investigation_clover_mystery");underlay.modulate=Color(.70,.70,.78)
	_spacer(true)
	var box:=_panel(850)
	_text(box,CloverMystery.TITLE.to_upper()+(" • REPLAY" if mystery_replay else ""),18 if short else 25,COLORS.calysta)
	if bool(st.completed):
		_text(box,"Mystery solved • "+("Correct deduction" if CloverMystery.is_correct(data) else "Misunderstanding resolved"),15 if short else 20,COLORS.paper)
		var item:=RelicVault.item(CloverMystery.REWARD_ID)
		var row:=HBoxContainer.new();box.add_child(row)
		var tex:=_vault_item_icon(CloverMystery.REWARD_ID)
		if tex!=null:
			var icon:=TextureRect.new();icon.texture=tex;icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;icon.custom_minimum_size=Vector2(44,44) if short else Vector2(72,72);row.add_child(icon)
		var words:=VBoxContainer.new();words.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(words)
		_text(words,("Replay only • Original reward unchanged" if mystery_replay else "Unique reward: "+CloverMystery.REWARD_NAME),14 if short else 18,COLORS.calysta)
		_text(words,str(item.get("description","")),12 if short else 16,COLORS.paper)
		if not mystery_replay:_button(box,"BladesMysteryReplay","Replay full investigation • No rewards",_mystery_replay_start)
	elif not bool(st.accepted):
		_text(box,"Suggested Lv 6 • Optional investigation. No day cost.",13 if short else 16,COLORS.quiet)
		_button(box,"BladesMysteryAccept","Investigate the sightings",_mystery_dialog.bind(CloverMystery.INTRO,"accept"))
	elif not bool(st.confronted):
		_text(box,"Optional witness evidence • %d/%d" % [st.clues.size(),CloverMystery.CLUES.size()],14 if short else 18,COLORS.quiet)
		var grid:=GridContainer.new();grid.columns=2 if not narrow else 1;box.add_child(grid)
		for i in CloverMystery.CLUES.size():
			var clue:Dictionary=CloverMystery.CLUES[i]
			var seen:bool=i in st.clues
			var button:=_button(grid,"BladesMysteryClue_"+str(i),("✓ " if seen else "")+str(clue.title),_mystery_dialog.bind(clue.lines,"read" if seen else "clue:"+str(i)))
			button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_button(box,"BladesMysteryConfront","Find the two Clovers",_mystery_dialog.bind(CloverMystery.confrontation_lines(data),"confront"))
	elif int(st.accusation)<0:
		# Both suspects deliberately display the EXACT same texture. Neither
		# label, position, portrait, nor selection order reveals the answer.
		var suspects:=HBoxContainer.new();suspects.alignment=BoxContainer.ALIGNMENT_CENTER;box.add_child(suspects)
		var same:=_art_texture("portraits","clover_dragon_neutral")
		for side in ["A","B"]:
			var column:=VBoxContainer.new();column.size_flags_horizontal=Control.SIZE_EXPAND_FILL;suspects.add_child(column)
			var portrait:=TextureRect.new();portrait.name="BladesMysteryPortrait"+side;portrait.texture=same
			portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			portrait.custom_minimum_size=Vector2(48,43) if short else Vector2(100,110 if narrow else 135)
			column.add_child(portrait)
			_text(column,"Clover "+side,12 if short else 16,COLORS.paper,true)
		var page_size:=3 if short and not narrow else (4 if narrow else 6)
		var pages:=maxi(1,ceili(float(CloverMystery.QUESTIONS.size())/float(page_size)))
		mystery_page=clampi(mystery_page,0,pages-1)
		var question_grid:=GridContainer.new();question_grid.columns=3 if not narrow and short else 2;box.add_child(question_grid)
		for i in range(mystery_page*page_size,mini(CloverMystery.QUESTIONS.size(),(mystery_page+1)*page_size)):
			var asked:bool=i in st.questions
			var title:=str(CloverMystery.QUESTIONS[i])
			var q:=_button(question_grid,"BladesMysteryQuestion_"+str(i),("✓ " if asked else "")+title,_mystery_dialog.bind(CloverMystery.question_lines(data,i),"read" if asked else "question:"+str(i)))
			q.size_flags_horizontal=Control.SIZE_EXPAND_FILL;q.disabled=asked
		var nav:=HBoxContainer.new();box.add_child(nav)
		var prev:=_button(nav,"BladesMysteryPrev","‹",_mystery_page_turn.bind(-1));prev.disabled=mystery_page==0
		var count:=_text(nav,"%d/%d • %d asked" % [mystery_page+1,pages,st.questions.size()],12 if short else 14,COLORS.quiet,true)
		count.size_flags_horizontal=Control.SIZE_EXPAND_FILL;count.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var next:=_button(nav,"BladesMysteryNextQuestions","›",_mystery_page_turn.bind(1));next.disabled=mystery_page+1==pages
		var hint:=_button(nav,"BladesMysteryHint","Ask Vyrden",_mystery_dialog.bind(CloverMystery.hint_lines(data),"hint"));hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL;hint.disabled=int(st.hints)>=3
		_button(nav,"BladesMysteryEvidence","Clues",_mystery_evidence).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var accusations:=HBoxContainer.new();box.add_child(accusations)
		for i in 2:
			_button(accusations,"BladesMysteryAccuse_"+str(i),"Accuse Clover "+["A","B"][i],_mystery_accuse.bind(i)).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	elif CloverMystery.duel_pending(data):
		_text(box,"Clover has had quite enough. Controlled sparring only.",14 if short else 19,COLORS.paper)
		_button(box,"BladesMysteryDuel","Calysta & Vyrden vs. Clover",_mystery_start_battle.bind(true))
		_button(box,"BladesMysterySkipDuel","Let Vyrden stop the misunderstanding",_mystery_duel_resolve.bind("withdraw"))
	elif bool(st.won):
		_text(box,"The shapeshifter is defeated.",15 if short else 20,COLORS.paper)
		_button(box,"BladesMysteryClaim","Hear the conclusion & claim reward" if not mystery_replay else "Hear the conclusion",_mystery_dialog.bind(CloverMystery.ENDING,"finish"))
	else:
		_text(box,"The impostor has been exposed. The real Clover rejoins Calysta and Vyrden.",14 if short else 18,COLORS.paper)
		_button(box,"BladesMysteryFight","Confront the Doppelgänger",_mystery_dialog.bind(CloverMystery.reveal_lines(data),"fight"))
	_button(box,"BladesMysteryBack","Back" if short else "Return to cases / Extras",_mystery_exit)
	_vault_warning(box);_binder_small_buttons(box)
	if short and int(st.accusation)<0 and bool(st.confronted):
		for b in box.find_children("*","Button",true,false):
			b.custom_minimum_size.y=27;b.add_theme_font_size_override("font_size",12)
	_spacer(true)

# Commit the deduction BEFORE showing its result; backing out of the
# dialogue cannot erase a wrong accusation or farm the correct distinction.
func _mystery_accuse(side:int)->void:
	if mode!="clover_mystery":return
	var data:=_mystery_data().duplicate(true)
	var lines:=CloverMystery.accusation_lines(data,side)
	if not lines.is_empty() and CloverMystery.accuse(data,side) and _mystery_commit(data):
		_mystery_dialog(lines,"read")

func _mystery_evidence()->void:
	if mode!="clover_mystery":return
	var data:=_mystery_data()
	var st:=CloverMystery.state(data)
	var lines:Array=[]
	if st.clues.is_empty():
		lines=[{"speaker":"Calysta","portrait":"calysta_jacket_concerned","text":"We haven't recorded witness evidence. I can still ask the two Clovers questions."}]
	else:
		for i in st.clues:lines.append_array(CloverMystery.CLUES[int(i)].lines)
	_mystery_dialog(lines,"read")

func _mystery_page_turn(delta:int)->void:
	if mode=="clover_mystery":mystery_page+=delta;_render()

func _mystery_dialog(lines:Array,action:String)->void:
	if mode!="clover_mystery" or lines.is_empty():return
	mystery_lines=lines.duplicate(true);mystery_index=0;mystery_action=action
	_go("clover_mystery_dialogue")

func _mystery_dialogue_view()->void:
	if mystery_lines.is_empty():_go("clover_mystery");return
	var short:=get_viewport_rect().size.y<395
	var loc:="investigation_clover_confrontation" if mystery_action=="confront" else "investigation_clover_mystery"
	underlay.texture=_art_texture("story",loc)
	if underlay.texture==null:underlay.texture=_art_texture("story","investigation_clover_mystery")
	underlay.modulate=Color(.73,.73,.8)
	_spacer(true)
	var box:=_panel(850)
	_text(box,CloverMystery.TITLE.to_upper()+(" • REPLAY" if mystery_replay else ""),17 if short else 25,COLORS.calysta)
	var line:Dictionary=mystery_lines[mystery_index]
	var row:=HBoxContainer.new();box.add_child(row)
	var art:=_art_texture("portraits",str(line.get("portrait","")))
	if art!=null:
		var portrait:=TextureRect.new();portrait.texture=art;portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.custom_minimum_size=Vector2(68,86) if short else Vector2(105 if _compact() else 152,140 if _compact() else 180)
		row.add_child(portrait)
	var words:=VBoxContainer.new();words.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(words)
	_text(words,str(line.speaker),15 if short else 18,COLORS.calysta)
	_text(words,str(line.text),14 if short else (16 if _compact() else 19),COLORS.paper).name="BladesMysteryDialogueText"
	_text(words,"%d / %d" % [mystery_index+1,mystery_lines.size()],12,COLORS.quiet)
	var caption:="Continue"
	if mystery_index+1==mystery_lines.size():
		if mystery_action=="accept":caption="Begin investigation"
		elif mystery_action=="confront":caption="Question the suspects"
		elif mystery_action.begins_with("accuse:"):caption="Confirm accusation"
		elif mystery_action=="fight":caption="Begin encounter"
		elif mystery_action=="finish":caption="Finish replay" if mystery_replay else "Claim unique reward"
		else:caption="Return to investigation"
	_button(box,"BladesMysteryNext",caption,_mystery_next)
	_button(box,"BladesMysteryDialogueBack","Back",_go.bind("clover_mystery"))
	_vault_warning(box);_binder_small_buttons(box);_spacer(true)

func _mystery_next()->void:
	if mode!="clover_mystery_dialogue":return
	if mystery_index+1<mystery_lines.size():
		mystery_index+=1;_render();return
	var action:=mystery_action
	if action=="fight":_mystery_start_battle(false);return
	if action=="read":_go("clover_mystery");return
	var data:=_mystery_data().duplicate(true)
	var changed:=false
	if action=="accept":changed=CloverMystery.accept(data)
	elif action.begins_with("clue:"):changed=CloverMystery.examine(data,int(action.substr(5)))
	elif action=="confront":changed=CloverMystery.confront(data)
	elif action.begins_with("question:"):changed=CloverMystery.ask(data,int(action.substr(9)))
	elif action=="hint":changed=CloverMystery.request_hint(data)
	elif action=="finish":changed=CloverMystery.finish(data)
	if changed and _mystery_commit(data):_go("clover_mystery")

func _mystery_start_battle(duel:bool)->void:
	if mode not in ["clover_mystery","clover_mystery_dialogue"]:return
	var rec:=CloverMystery.encounter(_mystery_data(),duel,false)
	if not rec.is_empty():_begin_trio(rec,mystery_replay)

func _mystery_clear_battle()->void:
	trio_battle=null;trio_spec.clear();trio_submenu="";trio_cinematic_until=0

func _mystery_duel_resolve(outcome:String)->void:
	if not CloverMystery.duel_pending(_mystery_data()):return
	if mode not in ["clover_mystery","trio_battle"]:return
	var data:=_mystery_data().duplicate(true)
	if CloverMystery.record_duel(data,outcome) and _mystery_commit(data):
		_mystery_clear_battle();_go("clover_mystery")

func _mystery_battle_finish()->void:
	if trio_battle==null or not trio_battle.success():return
	if bool(trio_spec.get("mystery_duel",false)):_mystery_duel_resolve("win");return
	var data:=_mystery_data().duplicate(true)
	if CloverMystery.record_victory(data) and _mystery_commit(data):
		_mystery_clear_battle();_go("clover_mystery")

# Puzzle-led folklore reports: separate panel of three cases avoids adding
# scrolling or squeezing the original six investigations off mobile displays.
func _folklore_board(archive:bool)->void:
	if not Techniques.actor_unlocked(progress,Techniques.VYRDEN):_go("pick" if archive else "routines");return
	underlay.texture=_art_texture("story","ch17_quiet_ruins")
	underlay.modulate=Color(.68,.68,.78)
	var short:=get_viewport_rect().size.y<395
	_spacer(true)
	var box:=_panel(850)
	_text(box,"FOLKLORE INVESTIGATIONS",18 if short else 27,COLORS.calysta)
	_text(box,"Case replays • No saved rewards" if archive else "Three unusual reports • No day cost",12 if short else 16,COLORS.quiet)
	for id in Folklore.IDS:
		var r:=Folklore.record(id)
		var st:=Folklore.state(progress,id)
		var solved:bool=bool(st.get("completed",false))
		if archive and not solved:continue
		var open:=Folklore.available(progress,id)
		var label:=str(r.title)+(" • Solved" if solved else (" • In progress" if not st.is_empty() else (" • Lv "+str(r.level) if open else " • "+str(r.required_tremors)+" Tremors")))
		var btn:=_button(box,"BladesFolklore_"+id,label,_folklore_open.bind(id,archive))
		btn.disabled=not open
	if archive and Folklore.reward_ids(progress).is_empty():_text(box,"No completed cases yet.",15)
	var footer:=HBoxContainer.new();box.add_child(footer)
	if not archive and RelicVault.gear_available(progress):
		_button(footer,"BladesFolkloreGear","Equipment",_folklore_gear).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(footer,"BladesFolkloreBack","Back",_go.bind(("clover_mystery_archive" if bool(CloverMystery.state(progress).completed) else "pick") if archive else "investigations")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_vault_warning(box)
	_spacer(true)

func _folklore_gear()->void:
	vault_gear_return="folklore_board"
	_go("vault_gear")

func _folklore_data()->Dictionary:
	return folklore_copy if folklore_replay else progress

func _folklore_commit(data:Dictionary)->bool:
	if folklore_replay:
		if not Folklore.valid_state(data):return false
		folklore_copy=data
		return true
	return _commit(data)

func _folklore_open(id:String,archive:bool)->void:
	if not Folklore.available(progress,id):return
	if archive and not bool(Folklore.state(progress,id).get("completed",false)):return
	folklore_id=id
	folklore_return="folklore_archive" if archive else "folklore_board"
	folklore_replay=false;folklore_copy.clear();folklore_lines.clear()
	if archive:_folklore_start_replay()
	else:_go("folklore_case")

func _folklore_start_replay()->void:
	if not bool(Folklore.state(progress,folklore_id).get("completed",false)):return
	folklore_replay=true
	folklore_copy=progress.duplicate(true)
	folklore_copy[Folklore.KEY].erase(folklore_id)
	_go("folklore_case")

func _folklore_exit()->void:
	folklore_replay=false;folklore_copy.clear();folklore_lines.clear()
	_go(folklore_return)

func _folklore_case()->void:
	var r:=Folklore.record(folklore_id)
	if r.is_empty() or not Folklore.available(progress,folklore_id):_folklore_exit();return
	var st:=Folklore.state(_folklore_data(),folklore_id)
	var short:=get_viewport_rect().size.y<395
	underlay.texture=_art_texture("story",str(r.location));underlay.modulate=Color(.72,.72,.80)
	_spacer(true)
	var box:=_panel(850)
	box.add_theme_constant_override("separation",3 if short else 6)
	_text(box,str(r.title).to_upper(),16 if short else 25,COLORS.calysta)
	if st.is_empty():
		_text(box,"Suggested Lv "+str(r.level)+" • Optional report",13 if short else 17,COLORS.quiet)
		_button(box,"BladesFolkloreAccept","Investigate the report",_folklore_dialog.bind(r.intro,"accept"))
	elif st.completed:
		_text(box,"Case complete • "+("Peaceful resolution" if st.puzzle.route=="peace" else "Boss defeated"),14 if short else 18,COLORS.paper)
		var row:=HBoxContainer.new();box.add_child(row)
		var tex:=_vault_item_icon(str(r.reward_id))
		if tex!=null:
			var icon:=TextureRect.new();icon.texture=tex;icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.custom_minimum_size=Vector2(36,36) if short else Vector2(68,68);row.add_child(icon)
		var words:=VBoxContainer.new();row.add_child(words);words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_text(words,("Replay complete • " if folklore_replay else "Unique reward acquired • ")+str(r.reward_name),14 if short else 18,COLORS.calysta)
		_text(words,str(RelicVault.item(str(r.reward_id)).get("description","")),12 if short else 15,COLORS.paper)
		if not folklore_replay:_button(box,"BladesFolkloreReplay","Replay entire quest • No rewards",_folklore_start_replay)
	elif st.puzzle.route=="peace" or st.won:
		_text(box,"The disturbance is resolved.",15 if short else 18)
		var lines:Array=r.ending.duplicate(true)
		if st.won:lines.push_front({"speaker":"Narrator","text":"The trio prevails; the danger has passed and the civilians are safe."})
		_button(box,"BladesFolkloreClaim","Finish investigation",_folklore_dialog.bind(lines,"finish"))
	elif st.puzzle.route=="fight":
		_text(box,"Optional encounter • Suggested Lv "+str(r.level),14 if short else 18,COLORS.paper)
		_text(box,"Retreat or retry safely. No day or resources spent.",12 if short else 15,COLORS.quiet)
		_button(box,"BladesFolkloreFight","Confront "+str(r.creature),_folklore_start_battle)
	else:
		Folklore.module(folklore_id).build(box,st.puzzle,_folklore_action.bind(generation),_compact(),short)
	_button(box,"BladesFolkloreCaseBack","Return to cases" if not folklore_replay else "End replay",_folklore_exit)
	if short:
		var back:=box.find_child("BladesFolkloreCaseBack",true,false) as Button
		if back!=null:back.custom_minimum_size.y=28;back.add_theme_font_size_override("font_size",12)
	_vault_warning(box);_spacer(true)

func _folklore_action(action:String,render_generation:int)->void:
	if mode!="folklore_case" or render_generation!=generation:return
	var data:=_folklore_data().duplicate(true)
	if Folklore.act(data,folklore_id,action) and _folklore_commit(data):_render()

func _folklore_dialog(lines:Array,action:String)->void:
	if mode!="folklore_case" or lines.is_empty():return
	folklore_lines=lines.duplicate(true);folklore_line=0;folklore_dialog_action=action
	_go("folklore_dialogue")

func _folklore_dialogue()->void:
	var r:=Folklore.record(folklore_id)
	if r.is_empty() or folklore_lines.is_empty():_go("folklore_case");return
	var short:=get_viewport_rect().size.y<395
	underlay.texture=_art_texture("story",str(r.location));underlay.modulate=Color(.73,.73,.8)
	_spacer(true)
	var box:=_panel(850)
	_text(box,str(r.title).to_upper(),16 if short else 25,COLORS.calysta)
	var line:Dictionary=folklore_lines[folklore_line]
	var row:=HBoxContainer.new();box.add_child(row)
	var tex:=_art_texture("portraits",str(line.get("portrait","")))
	if tex!=null:
		var portrait:=TextureRect.new();portrait.texture=tex;portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.custom_minimum_size=Vector2(68,86) if short else Vector2(105 if _compact() else 152,140 if _compact() else 180);row.add_child(portrait)
	var words:=VBoxContainer.new();words.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(words)
	_text(words,str(line.speaker),15 if short else 18,COLORS.calysta)
	_text(words,str(line.text),14 if short else (16 if _compact() else 19),COLORS.paper)
	_text(words,"%d/%d" % [folklore_line+1,folklore_lines.size()],12,COLORS.quiet)
	var last:=folklore_line+1==folklore_lines.size()
	_button(box,"BladesFolkloreNext",("Accept case" if folklore_dialog_action=="accept" else ("Finish replay" if folklore_replay else "Claim unique reward")) if last else "Continue",_folklore_next)
	_button(box,"BladesFolkloreDialogueBack","Back",_go.bind("folklore_case"))
	_vault_warning(box);_spacer(true)

func _folklore_next()->void:
	if mode!="folklore_dialogue":return
	if folklore_line+1<folklore_lines.size():folklore_line+=1;_render();return
	var data:=_folklore_data().duplicate(true)
	var changed:=false
	if folklore_dialog_action=="accept":
		changed=Folklore.accept(data,folklore_id)
		if changed and not folklore_replay:Journal.observe(data,Adventures.order(data,"tremors"),"folklore_"+folklore_id)
	elif folklore_dialog_action=="finish":
		changed=Folklore.finish(data,folklore_id)
		if changed and not folklore_replay:Journal.resolve_case(data,Adventures.order(data,"tremors"),"folklore_"+folklore_id)
	if changed and _folklore_commit(data):_go("folklore_case")

func _folklore_start_battle()->void:
	if mode!="folklore_case":return
	var rec:=Folklore.encounter(_folklore_data(),folklore_id)
	if not rec.is_empty():_begin_trio(rec,folklore_replay)

func _folklore_clear_battle()->void:
	trio_battle=null;trio_spec.clear();trio_submenu="";trio_cinematic_until=0

func _folklore_finish_battle()->void:
	if trio_battle==null or not trio_battle.success():return
	var id:=str(trio_spec.get("folklore_id",""))
	var data:=_folklore_data().duplicate(true)
	if Folklore.victory(data,id) and _folklore_commit(data):
		_folklore_clear_battle();_go("folklore_case")

# Secret subchapter – original discarded encounter idea. This branch is
# anchored to Chapter 9's airborne approach, not the Chapter 13 reunion.
# The only writes are one-time discovery and first victory; the actual
# chapter page and original save checkpoint remain exactly where they were.
func _secret_open(archive:bool,id:=Secrets.FIRST)->void:
	if archive:
		if mode!="secret_archive" or not Secrets.state(progress,id).discovered:return
	else:
		if mode!="story" or page_index<0 or page_index>=story_pages.size() or story_pages[page_index].id!=Secrets.anchor(id) or not inspection.is_empty() or not Secrets.available(progress,id):return
		if not Secrets.state(progress,id).discovered:
			var data:=progress.duplicate(true)
			if not Secrets.discover(data,id) or not _commit(data):return
	secret_return="secret_archive" if archive else "story"
	secret_id=id;secret_won=false
	secret_active=true;secret_ending=false;secret_first_clear=false;secret_index=0
	secret_lines=Secrets.intro(id)
	_go("secret_scene")

func _secret_archive_view()->void:
	if not Secrets.any_discovered(progress):_go("pick");return
	underlay.texture=_art_texture("story","ch09_roofnight");underlay.modulate=Color(.72,.72,.8)
	_spacer(true)
	var box:=_panel(830)
	var short:=get_viewport_rect().size.y<395
	_text(box,"SECRET SUBCHAPTERS",18 if short else 26,COLORS.calysta)
	for id in Secrets.IDS:
		if not Secrets.state(progress,id).discovered:continue
		var cleared:=bool(Secrets.state(progress,id).cleared)
		_button(box,"BladesSecretReplay" if id==Secrets.FIRST else "BladesSecretReplay_"+id,"Ch. %d • %s%s" % [Secrets.chapter(id),Secrets.title(id)," • Cleared" if cleared else " • Discovered"],_secret_open.bind(true,id))
	_text(box,"Win an alternate duel to earn a unique reward.",13 if short else 16)
	_button(box,"BladesSecretArchiveBack","Back to Extras",_go.bind("pick"))
	_spacer(true)

func _secret_scene_view()->void:
	if not secret_active or secret_lines.is_empty():_secret_exit();return
	var short:=get_viewport_rect().size.y<395
	var wide:=short and get_viewport_rect().size.x>=600
	underlay.texture=_art_texture("story","ch10_cliff" if secret_id==Secrets.SECOND else "ch08_alley");underlay.modulate=Color(.72,.72,.8)
	var line:Dictionary=secret_lines[secret_index]
	var art:=_art_texture("story",str(line.get("art","")))
	var portrait:=_art_texture("portraits",str(line.get("portrait","")))
	_spacer(true)
	var box:=_panel(960)
	_text(box,Secrets.title(secret_id).to_upper(),16 if short else 25,COLORS.calysta)
	_text(box,"Alternate Chapter %d • " % Secrets.chapter(secret_id)+("Resolution" if secret_ending else "First encounter"),12 if short else 15,COLORS.quiet)
	var layout:BoxContainer=HBoxContainer.new() if wide else VBoxContainer.new()
	box.add_child(layout)
	if art!=null or portrait!=null:
		var frame:=TextureRect.new();frame.name="BladesSecretIllustration"
		frame.texture=art if art!=null else portrait;frame.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;frame.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		frame.custom_minimum_size=Vector2(270 if art!=null else 105,132) if wide else Vector2(0,190 if _compact() else 250)
		frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		layout.add_child(frame)
		if not bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion",false)):StoryMotion.reveal(frame,true,art!=null)
	var words:=VBoxContainer.new();words.size_flags_horizontal=Control.SIZE_EXPAND_FILL;layout.add_child(words)
	_text(words,str(line.speaker),15 if short else 19,COLORS.calysta)
	_text(words,str(line.text),14 if short else (16 if _compact() else 20),COLORS.paper)
	_text(words,"%d / %d" % [secret_index+1,secret_lines.size()],12,COLORS.quiet)
	if secret_ending and secret_index==secret_lines.size()-1:
		_text(words,("UNIQUE ITEM • Butterfly Token" if secret_id==Secrets.SECOND else "UNIQUE ITEM • Scorched Feather") if secret_first_clear else ("No reward earned • Continue the story" if secret_id==Secrets.SECOND and not secret_won else "Replay complete • No duplicate reward"),13 if short else 17,COLORS.calysta)
		if not short and secret_first_clear:
			_text(words,"Equip later • reduce damage by 2 every third round." if secret_id==Secrets.SECOND else "Equip later in optional encounters • first damaging hit reduced by 4.",13,COLORS.quiet)
	var last:=secret_index+1==secret_lines.size()
	var nav:=HBoxContainer.new();box.add_child(nav)
	_button(nav,"BladesSecretNext",("Return to story" if secret_return=="story" else "Return to archive") if last and secret_ending else ("Begin duel" if last else "Continue"),_secret_next).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(nav,"BladesSecretLeave","Leave alternate scene",_secret_exit).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for b in nav.get_children():
		if short:b.custom_minimum_size.y=31;b.add_theme_font_size_override("font_size",13)
	_vault_warning(box);_spacer(true)

func _secret_next()->void:
	if mode!="secret_scene" or not secret_active:return
	if secret_index+1<secret_lines.size():secret_index+=1;_render();return
	if secret_ending:_secret_exit();return
	if secret_id==Secrets.SECOND:_begin_trio(Secrets.encounter(secret_id),true)
	else:_begin_encounter(Secrets.encounter())

func _secret_vyrden_resolve(won:bool)->void:
	if not secret_active or secret_id!=Secrets.SECOND or trio_battle==null or not trio_battle.finished() or won!=trio_battle.success() or Time.get_ticks_msec()<trio_cinematic_until:return
	var data:=progress.duplicate(true)
	secret_won=won
	secret_first_clear=won and not Secrets.state(data,secret_id).cleared
	if secret_first_clear and (not Secrets.clear(data,secret_id) or not _commit(data)):return
	trio_battle=null;trio_spec.clear();trio_submenu="";trio_cinematic_until=0
	secret_ending=true;secret_index=0;secret_lines=(Secrets.VYRDEN_WIN if won else Secrets.VYRDEN_LOSS).duplicate(true)
	_go("secret_scene")

func _secret_exit()->void:
	if secret_id==Secrets.SECOND:
		trio_battle=null;trio_spec.clear();trio_submenu="";trio_cinematic_until=0
	story_battle=null;story_battle_spec.clear();street_battle=false;secret_active=false;secret_ending=false;secret_first_clear=false
	secret_lines.clear();secret_index=0
	_go(secret_return)
