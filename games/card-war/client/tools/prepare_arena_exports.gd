extends SceneTree

## export_presets.cfg is local to the editor. Prepare the optional arena packs
## for this run of export-web.ps1, preserving existing per-project presets.
const PRESETS := "res://export_presets.cfg"


func _init() -> void:
	var config := ConfigFile.new()
	if config.load(PRESETS) != OK:
		quit(1)
		return
	var sections := {}
	for section in config.get_sections():
		if section.begins_with("preset.") and not section.ends_with(".options"):
			sections[config.get_value(section, "name")] = section
	if not sections.has("Web"):
		printerr("Missing Godot Web export preset")
		quit(1)
		return
	var web: String = sections["Web"]
	var filters := str(config.get_value(web, "exclude_filter", "")).split(",", false)
	# Released models must be available even on the fallback arena.
	# Older Web presets exclude all candy creatures, including released ones.
	var creatures := "arena3d/creatures/candy/"
	var blanket := filters.find(creatures + "*")
	var released_glbs := [
		"pegasus.glb",
		"sieulinhgac.glb",
		"swablu.glb",
		"goldenswablu.glb",
		"rowlet.glb",
		"cloudy.glb",
		"mintbird.glb",
		"sunbird.glb",
		"chimxanh.glb",
		"swablu_female.glb",
		"rongphuongdong.glb",
	]
	if blanket >= 0:
		filters.remove_at(blanket)
		for file in DirAccess.get_files_at("res://" + creatures):
			if file.ends_with(".glb") and file not in released_glbs:
				filters.append(creatures + file)
	for file in released_glbs:
		var index := filters.find(creatures + file)
		if index >= 0:
			filters.remove_at(index)
	for entry in [
		["Arena3DCandyPack", "candy"],
		["Arena3DGptCandyWorldPack", "gpt_candy_world"],
		["Arena3DMeadowMillPack", "meadow_mill"],
		["Arena3DNonSongGamVocPack", "non_song_gam_voc"],
		["Arena3DNoelPack", "noel"],
		["Arena3DMarioWorldPack", "mario_world"],
		["Arena3DMoonBasePack", "moon_base"],
		["Arena3DJurassicPack", "jurassic"],
	]:
		var folder := "arena3d/%s" % entry[1]
		var pattern := folder + "/*"
		if not filters.has(pattern):
			filters.append(pattern)
		if sections.has(entry[0]):
			continue
		var section := "preset.%d" % sections.size()
		sections[entry[0]] = section
		for suffix in ["", ".options"]:
			for key in config.get_section_keys(web + suffix):
				config.set_value(section + suffix, key, config.get_value(web + suffix, key))
		config.set_value(section, "name", entry[0])
		config.set_value(section, "runnable", false)
		config.set_value(section, "export_filter", "resources")
		config.set_value(section, "exclude_filter", "")
		config.set_value(section, "include_filter", "")
		# Include dynamically chosen props as well as direct scene dependencies.
		var files := PackedStringArray()
		_collect_resources("res://" + folder, files)
		config.set_value(section, "export_files", files)
	config.set_value(web, "exclude_filter", ",".join(filters))
	quit(0 if config.save(PRESETS) == OK else 1)


func _collect_resources(path: String, files: PackedStringArray) -> void:
	for file in DirAccess.get_files_at(path):
		if file.get_extension() in ["tscn", "glb", "png", "jpg", "gdshader", "gdshaderinc", "gd"]:
			files.append(path.path_join(file))
	for child in DirAccess.get_directories_at(path):
		_collect_resources(path.path_join(child), files)
