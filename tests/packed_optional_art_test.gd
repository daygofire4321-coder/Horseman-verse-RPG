extends SceneTree
## An isolated mounted pack reproduces exported builds without raw PNG/WebP sources.
const Art := preload("res://scripts/core/optional_art_loader.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1":
		quit(1)
		return
	var source := "res://assets/paleverse/campaign_title.webp"
	var config := ConfigFile.new()
	if config.load(source + ".import") != OK:
		push_error("Import campaign title art before running this test.")
		quit(1)
		return
	var imported: String = config.get_value("remap", "path", "")
	var path := "user://optional_art_export_fixture.pck"
	var direct := "res://optional_art_export_fixture/title.webp"
	var nested := "res://OptionalArtFixtureZip/optional_art_export_fixture/nested.webp"
	var raw := "res://OptionalArtFixtureZip/optional_art_export_fixture/raw.webp"
	var pack := PCKPacker.new()
	_check(pack.pck_start(ProjectSettings.globalize_path(path)) == OK, "Start packed art fixture.")
	for virtual_path in [direct, nested]:
		_check(pack.add_file(virtual_path + ".import", ProjectSettings.globalize_path(source + ".import")) == OK, "Pack texture import remap.")
	_check(pack.add_file(imported, ProjectSettings.globalize_path(imported)) == OK, "Pack imported texture.")
	_check(pack.add_file(raw, ProjectSettings.globalize_path(source)) == OK, "Pack raw optional texture.")
	_check(pack.flush() == OK, "Finish packed art fixture.")
	_check(ProjectSettings.load_resource_pack(path), "Mount packed art fixture.")
	_check(not FileAccess.file_exists(direct), "Exported fixture deliberately has no raw source.")
	_check(ResourceLoader.exists(direct, "Texture2D"), "Imported-only fixture is a texture resource.")
	_check(Art.available(direct), "Imported-only art is discoverable.")
	_check(is_instance_valid(Art.texture(direct)), "Imported-only art loads instead of silently vanishing.")
	_check(Art.resolve("optional_art_export_fixture/nested.webp") == nested, "Imported nested-pack art is discoverable.")
	_check(is_instance_valid(Art.texture("optional_art_export_fixture/nested.webp")), "Nested imported art loads.")
	_check(Art.resolve("optional_art_export_fixture/raw.webp") == raw, "Freshly extracted raw art remains discoverable.")
	_check(is_instance_valid(Art.texture("optional_art_export_fixture/raw.webp")), "Raw art still loads without import.")
	_check(not Art.available("optional_art_export_fixture/missing.webp"), "Missing assets still fall back.")
	_check(not Art.available("../campaign_title.webp"), "Unsafe paths remain rejected.")
	print("PACKED OPTIONAL ART failures: ", failures)
	quit(0 if failures == 0 else 1)
