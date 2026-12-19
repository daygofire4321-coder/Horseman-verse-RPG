extends "res://scripts/prototype_story_v24.gd"
## The couple shares food and hunger; training has no daily-action cost.
const HOUSEHOLD = preload("res://scripts/core/household_food.gd")


func _training_roster_intro() -> String:
	return "Pick any unlocked character. Each session uses shared food, not a daily action."


func _training_roster_footer() -> String:
	return "%d food in the pantry  •  %d food per session" % [
		int(HOUSEHOLD.read(save_data)["food"]), HOUSEHOLD.TRAIN_COST]


func _training_overview() -> String:
	return _training_roster_footer() + "  •  Daily actions are not used."


func _training_confirm_label() -> String:
	return "TRAIN NOW  •  %d FOOD" % HOUSEHOLD.TRAIN_COST


func _can_pay_training() -> bool:
	return int(HOUSEHOLD.read(save_data)["food"]) >= HOUSEHOLD.TRAIN_COST


func _pay_training() -> void:
	var ledger := HOUSEHOLD.read(save_data)
	if HOUSEHOLD.spend_food(ledger, HOUSEHOLD.TRAIN_COST):
		HOUSEHOLD.write(save_data, ledger)


func _daily_action_detail(id: String) -> Dictionary:
	var detail := super._daily_action_detail(id)
	if id == "train":
		detail["description"] = "Practice a technique with any unlocked character. Uses shared food, not a daily action."
		detail["cost"] = "%d FOOD" % HOUSEHOLD.TRAIN_COST
	elif id == "hunt":
		detail["description"] = "Win a wildlife hunt to bring home food and earn EXP. No daily action cost."
	return detail


func _draw_interlude() -> void:
	super._draw_interlude()
	if not interlude_mode or interlude_engine == null:
		return
	var train := frontend_body.find_child("Daily_action_train", true, false) as Button
	if train != null:
		# The older routine cards gate by daily actions. This one opens
		# the roster even at zero actions/food so progress can be checked.
		train.disabled = false
		train.text = "CHOOSE TRAINEE  •  %d FOOD" % HOUSEHOLD.TRAIN_COST
		train.tooltip_text = "Uses shared food. Doesn't spend an action."
	var heading_panel := frontend_body.find_child("DailyDashboardHeader", true, false) as PanelContainer
	if heading_panel == null:
		return
	var body := heading_panel.get_parent() as VBoxContainer
	var ledger := HOUSEHOLD.read(save_data)
	var card := _daily_panel(body, "DailyHouseholdFood",
		Color(0.08, 0.15, 0.15, 0.95), Color(0.45, 0.78, 0.67, 0.7), 12)
	body.move_child(card.get_parent(), heading_panel.get_index() + 1)
	_daily_left_label(card, "ASMODEUS & HANIEL  •  SHARED HUNGER", 15, DAILY_MINT)
	_daily_left_label(card, "%d / %d HUNGER  •  %d FOOD" % [
		int(ledger["hunger"]), HOUSEHOLD.MAX_HUNGER, int(ledger["food"])], 15, DAILY_TEXT)
	var bar := ProgressBar.new()
	bar.name = "HouseholdHungerBar"
	bar.max_value = HOUSEHOLD.MAX_HUNGER
	bar.value = int(ledger["hunger"])
	bar.show_percentage = false
	bar.custom_minimum_size.y = 15
	card.add_child(bar)
	_daily_left_label(card, HOUSEHOLD.status(ledger), 13, DAILY_MUTED)
	var meal := _front_button(card, "SHARE A MEAL  •  %d FOOD" % HOUSEHOLD.MEAL_COST, _share_meal, 42.0)
	meal.name = "HouseholdShareMeal"
	meal.disabled = int(ledger["food"]) < HOUSEHOLD.MEAL_COST or int(ledger["hunger"]) <= 0
	meal.tooltip_text = "Reduces shared hunger by %d. No daily action cost." % HOUSEHOLD.MEAL_RELIEF


func _share_meal() -> void:
	if not interlude_mode or interlude_engine == null or hunt_mode or party_battle_active:
		return
	var ledger := HOUSEHOLD.read(save_data)
	if HOUSEHOLD.share_meal(ledger):
		HOUSEHOLD.write(save_data, ledger)
		last_activity_text = "Asmodeus and Haniel share a meal."
		_save_interlude()
	_draw_interlude()


func _ordinary_tomorrow() -> void:
	if not interlude_mode or interlude_engine == null or hunt_mode or party_battle_active:
		return
	_household_day_passed()
	super._ordinary_tomorrow()


func _exciting_tomorrow() -> void:
	if not interlude_mode or interlude_engine == null or hunt_mode or party_battle_active:
		return
	if not _is_homestead_day() and not _is_cliffside_day():
		_household_day_passed()
	super._exciting_tomorrow()


func _household_day_passed() -> void:
	var ledger := HOUSEHOLD.read(save_data)
	HOUSEHOLD.next_day(ledger)
	HOUSEHOLD.write(save_data, ledger)


func _hunt_victory_bonus(animal_id: String) -> String:
	var amount := int(HOUSEHOLD.MEAT.get(animal_id, 0))
	if amount <= 0:
		return ""
	var ledger := HOUSEHOLD.read(save_data)
	var earned := HOUSEHOLD.add_food(ledger, amount)
	HOUSEHOLD.write(save_data, ledger)
	return "+%d shared food" % earned if earned > 0 else "Pantry full"


func _battle_difficulty_with_progress(player_level: int = 1) -> Dictionary:
	var result := super._battle_difficulty_with_progress(player_level)
	# Not part of canonical battles, practice, or other companions' damage.
	if balance_region in ["forest", "homestead", "cliffside"]:
		result["household_damage_bonus"] = HOUSEHOLD.damage_bonus(HOUSEHOLD.read(save_data))
	return result


func _market_menu() -> void:
	super._market_menu()
	var sell := frontend_body.find_child("MarketSell", true, false) as Button
	if sell == null or not economy_engine.market_unlocked():
		return
	var content := sell.get_parent() as VBoxContainer
	var ledger := HOUSEHOLD.read(save_data)
	var pack := _front_button(content, "BUY %d SHARED FOOD  •  %d GOLD" % [
		HOUSEHOLD.MARKET_FOOD, HOUSEHOLD.MARKET_PRICE], _buy_household_rations, 46.0)
	pack.name = "HouseholdBuyRations"
	pack.disabled = economy_engine.wallet() < HOUSEHOLD.MARKET_PRICE or (
		int(ledger["food"]) + HOUSEHOLD.MARKET_FOOD > HOUSEHOLD.MAX_FOOD)
	pack.tooltip_text = "Stocks the couple's pantry. Separate from battle healing items."
	content.move_child(pack, sell.get_index())


func _buy_household_rations() -> void:
	_economy_load()
	var ledger := HOUSEHOLD.read(save_data)
	if not economy_engine.market_unlocked() or economy_engine.wallet() < HOUSEHOLD.MARKET_PRICE or (
		int(ledger["food"]) + HOUSEHOLD.MARKET_FOOD > HOUSEHOLD.MAX_FOOD):
		return
	var previous := save_data.duplicate(true)
	economy_engine.state["gold"] = economy_engine.wallet() - HOUSEHOLD.MARKET_PRICE
	economy_engine.write_to(save_data)
	HOUSEHOLD.add_food(ledger, HOUSEHOLD.MARKET_FOOD)
	HOUSEHOLD.write(save_data, ledger)
	market_message = "Packed %d shared food for Asmodeus and Haniel." % HOUSEHOLD.MARKET_FOOD
	_commit_market_change(previous)
	_market_menu()
