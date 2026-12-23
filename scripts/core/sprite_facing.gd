extends RefCounted
## A formation direction is not a texture flip. Older enemy and pose sheets
## were authored to the left; newer ones can face right. Resolve each frame.

const DIRECTION := &"battle_screen_facing"
const LEFT_AUTHORED := [
	"bandit_club.png", "bandit_knife.png", "joren_boss.png", "joren_idle.png",
	"false_vanguard_commander.png", "false_vanguard_outlaw.png", "gray_wolf.png", "forest_lynx.png", "grizzly_bear.png", "wild_boar.png",
	"deer.png", "goat.png", "duck.png", "rabbit.png", "pheasant.png",
	"explore_bandit_dagger.png", "explore_bandit_heavy.png",
	"explore_bandit_sword_shield.png", "explore_bandit_veteran.png",
	"azrael_boss.png", "azazel.png", "azrael.png", "alric.png", "asmodeus.png",
	"alric_idle_base.png", "alric_idle_alt.png", "joren_idle_base.png",
	"joren_idle_alt.png", "joren_guard.png", "azazel_idle_base.png",
	"azazel_idle_alt.png", "azrael_idle_base.png", "azrael_idle_alt.png", "azrael_guard.png",
]


static func native(texture: Texture2D) -> float:
	if texture == null:
		return 1.0
	var file := texture.resource_path.get_file()
	if file in LEFT_AUTHORED:
		return -1.0
	# These new poses match their explicitly left-facing base art.
	if texture.resource_path.contains("/motion/") and file.begins_with("enemy_") and not file.begins_with("enemy_cliffside_wyvern_") and not file.begins_with("enemy_infernal_devotee_") and not file.begins_with("enemy_tavia_valoryn_"):
		return -1.0
	if texture.resource_path.contains("/enemy_actions/"):
		for family in ["bandit_knife_", "gray_wolf_", "wild_boar_"]:
			if file.begins_with(family):
				return -1.0
	return 1.0


static func flipped(texture: Texture2D, toward: float) -> bool:
	return native(texture) * toward < 0.0


static func direction(sprite: TextureRect) -> float:
	if not is_instance_valid(sprite):
		return 1.0
	if sprite.has_meta(DIRECTION):
		return float(sprite.get_meta(DIRECTION))
	return native(sprite.texture) * (-1.0 if sprite.flip_h else 1.0)


static func set_direction(sprite: TextureRect, toward: float) -> void:
	if not is_instance_valid(sprite):
		return
	var side := -1.0 if toward < 0.0 else 1.0
	sprite.set_meta(DIRECTION, side)
	sprite.flip_h = flipped(sprite.texture, side)


static func pose(sprite: TextureRect, texture: Texture2D) -> void:
	if not is_instance_valid(sprite) or texture == null:
		return
	var side := direction(sprite)
	sprite.texture = texture
	set_direction(sprite, side)
