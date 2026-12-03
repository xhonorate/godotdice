class_name DeepSaveStore
extends RefCounted
## Every record the game keeps on disk: the profile, the settings, a run checkpoint.
## Writes go to a temporary file and are renamed into place, and the previous good copy is
## kept as `.bak`, so a crash mid-write never costs a vault.

const SCHEMA: int = 1
const MAX_BYTES: int = 8 * 1024 * 1024
const DEFAULT_SETTINGS: Dictionary = {"master_volume": 0.8, "music_volume": 0.6, "sfx_volume": 0.85, "fullscreen": false,
	"speed": 1.0, "reduced_motion": false, "outlines": true, "vsync": true, "quality": 0, "shake": 1.0, "rumble": true, "count": 1.0, "player_name": DeepProfile.DEFAULT_NAME, "last_address": "127.0.0.1",
	"music_picks": {},
	## Reading (Settings > Comfort): 1.0 for large text; each color drawn with its mark too.
	"text_size": 0.0, "color_marks": false,
	## A guest's party run, kept until it ends so a game that closes mid-run can offer to rejoin it.
	"party_run": {}}

## Tests point every store at a scratch directory so they never touch a real vault.
static var override_directory: String = ""

var directory: String
## A profile file was there but could not be used (damaged with no good backup, or written by
## a newer version): `load_profile` gave nothing back, and the file must not be written over.
var profile_unreadable: bool = false

func _init(save_directory: String = "user://deepcut") -> void:
	directory = override_directory if not override_directory.is_empty() else save_directory
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))

func read(file_name: String) -> Dictionary:
	var path := directory.path_join(file_name)
	var parsed: Variant = _parse(path)
	if parsed is Dictionary:
		return {"ok": true, "value": parsed}
	## The last good copy, whether the save is damaged or missing outright: on Windows a save
	## is replaced by deleting it and then moving the new one in, so a crash between the two
	## leaves only the backup. Started fresh instead, the next save would have overwritten it.
	var again: Variant = _parse(path + ".bak")
	if again is Dictionary:
		return {"ok": true, "value": again, "recovered": true}
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "nothing saved"}
	return {"ok": false, "error": "the save file is damaged"}

func _parse(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return null
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	_rename_materials(parsed)
	return parsed

static func _rename_materials(value: Variant) -> void:
	## A die made of a material that has since been renamed (DeepDice.RENAMED_MATERIALS: Fool's Gold
	## is Copper) is read as the new one, wherever in the save it lies: the bowl, a delver's dice, a
	## run's hands and rolls.
	if value is Dictionary:
		var material: Variant = value.get("material", null)
		if material is String and DeepDice.RENAMED_MATERIALS.has(material):
			value.material = DeepDice.RENAMED_MATERIALS[material]
		for key in value:
			if value[key] is Dictionary or value[key] is Array:
				_rename_materials(value[key])
	elif value is Array:
		for item in value:
			if item is Dictionary or item is Array:
				_rename_materials(item)

func write(file_name: String, record: Dictionary) -> Dictionary:
	var bytes := JSON.stringify(record).to_utf8_buffer()
	if bytes.size() > MAX_BYTES:
		return {"ok": false, "error": "the save is too large"}
	var target := directory.path_join(file_name)
	var temporary := target + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return {"ok": false, "error": "could not write; check disk space and permissions"}
	file.store_buffer(bytes)
	file.flush()
	var failed: bool = file.get_error() != OK
	file.close()
	if failed:
		return {"ok": false, "error": "the write failed; the previous save was kept"}
	if FileAccess.file_exists(target):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(target), ProjectSettings.globalize_path(target + ".bak"))
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(target)) != OK:
		return {"ok": false, "error": "could not replace the save; the previous one was kept"}
	return {"ok": true}

func keep_aside(file_name: String) -> String:
	## A record that cannot be used is copied (with its backup) to a name of its own before the
	## game writes a new one over it, so nothing a player had is ever thrown away unseen.
	## Returns the name it was kept under, or "" if there was nothing to keep.
	var stamp: String = Time.get_datetime_string_from_system(false).replace(":", "").replace("-", "").replace("T", "-")
	var kept: String = ""
	for suffix in ["", ".bak"]:
		var path := directory.path_join(file_name + suffix)
		if FileAccess.file_exists(path):
			var aside: String = "%s.unread-%s%s" % [file_name, stamp, suffix]
			if DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(directory.path_join(aside))) == OK and suffix.is_empty():
				kept = aside
	return kept

static func _same_kind(value: Variant, like: Variant) -> bool:
	## Whether a saved value can stand where the default does: numbers of either kind for a
	## number, otherwise the same type.
	var numbers: Array = [TYPE_INT, TYPE_FLOAT]
	if typeof(like) in numbers:
		return typeof(value) in numbers
	return typeof(value) == typeof(like)

func remove(file_name: String) -> void:
	## The backup goes first: `read` falls back to it, so it must never outlive the record.
	for suffix in [".bak", ".tmp", ""]:
		var path := directory.path_join(file_name + suffix)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

# --- the records ---------------------------------------------------------------------------

func load_settings() -> Dictionary:
	var out: Dictionary = DEFAULT_SETTINGS.duplicate(true)
	var saved := read("settings.json")
	if saved.ok:
		for key in DEFAULT_SETTINGS:
			## A value of the wrong kind (a hand edit, a damaged file) keeps the default: a speed of
			## null stopped the game opening at all (November 20, 2026).
			if saved.value.has(key) and _same_kind(saved.value[key], DEFAULT_SETTINGS[key]):
				out[key] = saved.value[key]
	return out

func save_settings(settings: Dictionary) -> Dictionary:
	var out: Dictionary = DEFAULT_SETTINGS.duplicate(true)
	for key in DEFAULT_SETTINGS:
		if settings.has(key):
			out[key] = settings[key]
	return write("settings.json", out)

func load_profile() -> Dictionary:
	var saved := read("profile.json")
	if saved.ok and saved.value.get("profile", null) is Dictionary and int(saved.value.get("schema", 0)) == SCHEMA:
		profile_unreadable = false
		return saved.value.profile
	## Something was there and it was not a profile this version can use.
	profile_unreadable = FileAccess.file_exists(directory.path_join("profile.json")) or FileAccess.file_exists(directory.path_join("profile.json.bak"))
	return {}

func save_profile(profile: Dictionary) -> Dictionary:
	return write("profile.json", {"schema": SCHEMA, "saved_at": Time.get_datetime_string_from_system(true), "profile": profile})

func save_checkpoint(run: Dictionary, lobby: Dictionary) -> Dictionary:
	return write("run.json", {"schema": SCHEMA, "saved_at": Time.get_datetime_string_from_system(true), "run": run, "lobby": lobby})

func load_checkpoint() -> Dictionary:
	var saved := read("run.json")
	if saved.ok and saved.value.get("run", null) is Dictionary and int(saved.value.get("schema", 0)) == SCHEMA:
		var lobby: Variant = saved.value.get("lobby", {})
		if _whole_run(saved.value.run, lobby):
			return {"ok": true, "run": saved.value.run, "lobby": lobby, "saved_at": str(saved.value.get("saved_at", ""))}
		## A checkpoint missing what every run has (its phase, its players, the lobby's seats)
		## half-loaded and threw errors every frame: it is kept aside and the workshop opens.
		var kept: String = keep_aside("run.json")
		clear_checkpoint()
		return {"ok": false, "set_aside": kept}
	return {"ok": false}

static func _whole_run(run: Dictionary, lobby: Variant) -> bool:
	## The least a saved run needs to be played on from.
	if not run.get("phase", null) is String or str(run.phase).is_empty() or not run.get("run_id", null) is String:
		return false
	var players: Variant = run.get("players", null)
	if not players is Array or (players as Array).is_empty() or not (players as Array).all(func(p: Variant) -> bool: return p is Dictionary):
		return false
	if not run.get("depth", 0) is float and not run.get("depth", 0) is int:
		return false
	return lobby is Dictionary and lobby.get("members", null) is Dictionary and lobby.get("order", null) is Array

func clear_checkpoint() -> void:
	remove("run.json")

func load_held() -> Dictionary:
	## What this machine, as a host, is keeping for lapidaries who dropped out of a run and were
	## not back when it ended: {profile id: [{player_id, results}]}. See DeepSession.
	var saved := read("held.json")
	if saved.ok and saved.value.get("held", null) is Dictionary and int(saved.value.get("schema", 0)) == SCHEMA:
		return saved.value.held
	return {}

func save_held(held: Dictionary) -> Dictionary:
	if held.is_empty():
		remove("held.json")
		return {"ok": true}
	return write("held.json", {"schema": SCHEMA, "saved_at": Time.get_datetime_string_from_system(true), "held": held})
