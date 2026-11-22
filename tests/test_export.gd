extends SceneTree
## What an exported build needs that the editor forgives: every global class must live in a file
## the export keeps, and no class_name may be declared twice. A backup copy of a class_name script
## left in build/ can win the name in the class cache; the editor still finds the file, but the
## export drops build/, so the release boots to a black screen (Nov 21 2026: DeepUi, DeepDescent
## and DeepOddities all pointed at build/harden/restore/).

var checks: int = 0
var failures: Array = []

func _init() -> void:
	_test_classes_survive_export()
	_test_no_twin_class_names()
	print("Export: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func _test_classes_survive_export() -> void:
	var presets := ConfigFile.new()
	check(presets.load("res://export_presets.cfg") == OK, "export_presets.cfg reads")
	for section in presets.get_sections():
		if not section.begins_with("preset.") or section.ends_with(".options"):
			continue
		var preset: String = str(presets.get_value(section, "name", section))
		var patterns: Array = []
		for pattern in str(presets.get_value(section, "exclude_filter", "")).split(",", false):
			patterns.append(pattern.strip_edges())
		for entry in ProjectSettings.get_global_class_list():
			var path: String = str(entry.path)
			check(FileAccess.file_exists(path), "class %s points at a missing file %s" % [entry["class"], path])
			for pattern in patterns:
				check(not path.match(pattern), "%s export drops class %s: %s matches %s" % [preset, entry["class"], path, pattern])

func _test_no_twin_class_names() -> void:
	var seen: Dictionary = {}
	_walk("res://", seen)
	for name in seen:
		check(seen[name].size() == 1, "class_name %s is declared in %s" % [name, ", ".join(seen[name])])

## Walks the folders the editor scans: it skips .godot and any folder holding a project.godot
## (a nested worktree) or a .gdignore.
func _walk(dir_path: String, seen: Dictionary) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		if sub.begins_with("."):
			continue
		var child: String = dir_path.path_join(sub)
		if FileAccess.file_exists(child.path_join("project.godot")) or FileAccess.file_exists(child.path_join(".gdignore")):
			continue
		_walk(child, seen)
	for file in dir.get_files():
		if not file.ends_with(".gd"):
			continue
		var path: String = dir_path.path_join(file)
		var source := FileAccess.open(path, FileAccess.READ)
		if source == null:
			continue
		for line_number in range(12):
			if source.eof_reached():
				break
			var line: String = source.get_line().strip_edges()
			if line.begins_with("class_name "):
				var name: String = line.trim_prefix("class_name ").get_slice(" ", 0).strip_edges()
				if not seen.has(name):
					seen[name] = []
				seen[name].append(path)
				break
