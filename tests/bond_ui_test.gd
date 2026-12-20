extends SceneTree
## Rendering/input fixture: real F5 HUD and SubViewport mouse input. The
## instrumented view records which transactional callback a player invokes.
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")
const TITLE := "Eclipse of Heaven and Hell"
var failures := 0

class FixtureBattle extends "res://scripts/core/party_battle_engine.gd":
	var live := true
	var ready_aoe := false

	func bond_options() -> Array[Dictionary]:
		if not live:
			return []
		return [
			{"id": "eclipse", "name": "Eclipse of Heaven and Hell", "partner_id": "haniel",
				"gauge": 100 if ready_aoe else 47, "ready": ready_aoe, "reason": "Need 100 Bond", "target": "all", "power": 65, "ward": 25},
			{"id": "conspiracy", "name": "Infernal Conspiracy", "partner_id": "azazel",
				"gauge": 100, "ready": true, "target": "single", "power": 72, "pierce": 8, "expose": 7}
		]

	func bond_targets(id: String) -> Array[int]:
		return [0, 1] if id == "conspiracy" else []

	func guard_ally_targets() -> Array[int]:
		return [1, 2] if live else []

class CaptureView extends "res://scripts/prototype_story_v29.gd":
	var received: Array = []

	func _party_bond_use(id: String, target: int) -> void:
		received.append([id, target])

	func _party_guard_ally(target: int) -> void:
		received.append(["guard", target])

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)

func _settle() -> void:
	for _i in range(5):
		await process_frame

func _find(game: Node, id: String) -> Control:
	return game.get("frontend_body").find_child(id, true, false) as Control

func _visible(view: SubViewport, control: Control) -> bool:
	return control != null and control.is_visible_in_tree() and Rect2(Vector2.ZERO, Vector2(view.size)).grow(2.0).encloses(control.get_global_rect())

func _tap(view: SubViewport, target: Control, context: String) -> void:
	if not _visible(view, target):
		_check(false, "Cannot click %s at %s; bounds %s" % [context, view.size, str(target.get_global_rect()) if target != null else "missing"])
		return
	var pos := target.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pos
		event.global_position = pos
		event.pressed = pressed
		view.push_input(event, true)
	await _settle()

func _fixture() -> FixtureBattle:
	var engine := FixtureBattle.new()
	var sheets := {}
	var ids := ["asmodeus", "haniel", "azazel"]
	for i in range(ids.size()):
		var id: String = ids[i]
		sheets[id] = {"id": id, "name": id.capitalize(), "hp": 100, "max_hp": 100,
			"speed": 40 - i, "attack": 20, "defense": 10,
			"moves": [{"id": "attack", "name": "Attack", "kind": "damage", "power": 15}]}
	engine.setup(ids, [], sheets, ["wild_boar", "bandit_thug"])
	return engine

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1":
		quit(1)
		return
	var view := SubViewport.new()
	view.size = Vector2i(360, 640)
	root.add_child(view)
	var instance := Game.instantiate()
	instance.set_script(CaptureView)
	var game := instance as CaptureView
	view.add_child(game)
	game.set("party_disable_disk_writes", true)
	game.set("save_data", Save.new_save())
	var engine := _fixture()
	game.set("party_battle", engine)
	game.set("party_battle_active", true)
	for dimensions in [Vector2i(360, 640), Vector2i(420, 380), Vector2i(818, 320), Vector2i(1280, 720)]:
		view.size = dimensions
		game.call("_party_battle_draw")
		await _settle()
		await _tap(view, _find(game, "CombatTab_bond"), "Bond command")
		var scroll := _find(game, "PartyPanelScroll") as ScrollContainer
		_check(scroll != null and scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "Bond HUD does not require scrolling")
		var before := game.received.size()
		var card := _find(game, "CombatBond_eclipse")
		_check(_visible(view, card), "First bond card fits at %s" % dimensions)
		if card != null:
			var title: Label = card.get_node("CombatBondTitleRow/CombatBondName")
			var gauge: Label = card.get_node("CombatBondTitleRow/CombatBondGauge")
			var effects: Label = card.get_node("CombatBondEffects")
			var denied: Button = card.get_node("CombatAction_Bond_eclipse")
			_check(title.text == TITLE and gauge.text == "Haniel · 47%", "Bond card shows name, partner and gauge")
			_check(effects.text.contains("Ward") and denied.disabled and denied.text == "Need 100 Bond", "Effects preview and disabled reason visible")
		var previous := _find(game, "CombatPreviousActions")
		if previous != null and previous.is_visible_in_tree():
			await _tap(view, _find(game, "CombatNextActions"), "Bond page next")
		await _tap(view, _find(game, "CombatAction_Bond_conspiracy"), "Ready bond")
		await _tap(view, _find(game, "CombatSpriteTarget_Enemy_1"), "Enemy 2 sprite")
		_check(game.received.size() == before + 1 and game.received.back() == ["conspiracy", 1], "Enemy sprite routes to chosen single-target bond")
		game.call("_party_battle_draw")
		await _settle()
		await _tap(view, _find(game, "CombatTab_guard"), "Guard command")
		await _tap(view, _find(game, "CombatAction_GuardAlly"), "Guard Ally action")
		_check(_find(game, "CombatSpriteTarget_Ally_0") == null, "Guard Ally cannot select its own actor")
		await _tap(view, _find(game, "PartyTarget_Ally_1"), "Named ally target")
		_check(game.received.size() == before + 2 and game.received.back() == ["guard", 1], "Named ally routes to Guard Ally")
		engine.live = false
		game.call("_party_battle_draw")
		await _settle()
		_check(_find(game, "CombatTab_bond") == null and _find(game, "CombatAction_GuardAlly") == null,
			"Ordinary battles without bond mode do not gain commands")
		engine.live = true
	engine.ready_aoe = true
	game.call("_party_battle_draw")
	await _settle()
	await _tap(view, _find(game, "CombatTab_bond"), "Bond command for all-target move")
	await _tap(view, _find(game, "CombatAction_Bond_eclipse"), "Use ready all-target move")
	_check(game.received.back() == ["eclipse", -1], "All-target Bond dispatches the whole enemy side exactly once")
	view.free()
	if failures == 0:
		print("BOND UI PASS: no-scroll menus, gauge/reasons, paging, sprite and named targets, and ordinary layout.")
	quit(int(failures > 0))
