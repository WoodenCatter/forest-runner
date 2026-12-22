extends RefCounted
## One atomic transaction for wallet, records and the resumable run. No objects.
const Model = preload("res://game/run_model.gd")
const Pets = preload("res://game/pet_catalog.gd")
const VERSION := 1
const SAVE_REVISION := "paper-trail-1"
const FILE_NAME := "profile_v1.save"
var directory: String
var last_error := ""
var load_status := "new"

static func digest_of(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish().hex_encode()

func _init(path: String = "") -> void:
	directory = path if not path.is_empty() else OS.get_environment("PAPER_TRAIL_SAVE_DIR")
	if directory.is_empty(): directory = "user://paper_trail"
	directory = ProjectSettings.globalize_path(directory)

static func fresh() -> Dictionary:
	var records := {}
	for index in range(1, 5): records[str(index)] = {"distance": 0.0, "coins": 0}
	return {"version": VERSION, "revision": SAVE_REVISION, "wallet": 0, "owned_pets": [], "equipped_pet": "",
		"records": records, "inventory": {"shield": 0, "magnet": 0, "kite": 0}, "settings": {"difficulty": 2, "automatic_scan": true, "scan_interval_ms": 1500, "vault_mode": 1, "vault_seconds": 7.0}, "active_run": null}

static func valid_profile(data: Variant) -> bool:
	if not data is Dictionary or data.get("version") != VERSION or data.get("revision") != SAVE_REVISION: return false
	if typeof(data.get("wallet")) != TYPE_INT or data.wallet < 0 or data.wallet > 1000000000000: return false
	if not data.get("records") is Dictionary or not data.get("settings") is Dictionary: return false
	if not data.get("inventory") is Dictionary: return false
	for kind in ["shield", "magnet", "kite"]:
		if typeof(data.inventory.get(kind)) != TYPE_INT or data.inventory[kind] < 0 or data.inventory[kind] > 999999: return false
	var owned: Variant = data.get("owned_pets", [])
	var equipped: Variant = data.get("equipped_pet", "")
	if not owned is Array or owned.size() > Pets.PETS.size() or not equipped is String: return false
	var known := {}
	for id in owned:
		if not id is String or not Pets.PETS.has(id) or known.has(id): return false
		known[id] = true
	if not equipped.is_empty() and not known.has(equipped): return false
	for index in range(1, 5):
		var record: Variant = data.records.get(str(index))
		if not record is Dictionary or not Model.valid_number(record.get("distance"), 0, 1.0e12): return false
		if typeof(record.get("coins")) != TYPE_INT or record.coins < 0 or record.coins > 1000000000000: return false
	var settings: Dictionary = data.settings
	if typeof(settings.get("difficulty")) != TYPE_INT or settings.difficulty < 0 or settings.difficulty > 4: return false
	if typeof(settings.get("automatic_scan")) != TYPE_BOOL: return false
	if typeof(settings.get("scan_interval_ms")) != TYPE_INT or settings.scan_interval_ms < 1100 or settings.scan_interval_ms > 3000: return false
	if typeof(settings.get("vault_mode", 1)) != TYPE_INT or settings.get("vault_mode", 1) not in [0, 1, 2]: return false
	if not Model.valid_number(settings.get("vault_seconds", 7.0), 6, 10): return false
	if not data.has("active_run"): return false
	if data.active_run == null: return true
	var run: Variant = data.active_run
	if not run is Dictionary or not Model.valid_state(run.get("model")): return false
	if typeof(run.get("credited_coins")) != TYPE_INT or run.model.dead or run.credited_coins != run.model.coins_collected: return false
	# Wallet may be below earned-this-run after a shop purchase. The credit cursor,
	# wallet and inventory are committed together; cursor equality still prevents re-crediting.
	if not run.get("id") is String or run.id.is_empty() or run.id.length() > 128: return false
	if not run.get("animation") is Dictionary: return false
	if run.animation.get("clip") not in ["idle", "run", "hit"]: return false
	if not Model.valid_number(run.animation.get("position"), 0, 10): return false
	return Model.valid_number(run.get("hit_left"), 0, 2)

func read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 66 or file.get_length() > 8 * 1024 * 1024: return {}
	var digest := file.get_line()
	var bytes := file.get_buffer(file.get_length() - file.get_position())
	if digest.length() != 64 or digest_of(bytes) != digest: return {}
	var data: Variant = bytes_to_var(bytes)
	return data if valid_profile(data) else {}

func load_profile() -> Dictionary:
	last_error = ""
	var path := directory.path_join(FILE_NAME)
	for suffix in ["", ".bak"]:
		var data := read_file(path + suffix)
		if data.is_empty(): continue
		load_status = "loaded" if suffix.is_empty() else "recovered"
		return data
	load_status = "corrupt" if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak") else "new"
	if load_status == "corrupt": last_error = "存档暂时无法读取"
	return fresh()

func write_profile(data: Dictionary) -> bool:
	last_error = ""
	if not valid_profile(data):
		last_error = "存档内容无效"
		return false
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		last_error = "暂时无法保存游戏"
		return false
	var path := directory.path_join(FILE_NAME)
	var bytes := var_to_bytes(data)
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		last_error = "暂时无法保存游戏"
		return false
	file.store_line(digest_of(bytes))
	file.store_buffer(bytes)
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK or read_file(path + ".tmp").is_empty():
		last_error = "暂时无法保存游戏"
		return false
	# Keep the last VERIFIED primary. A corrupt primary must not replace a good backup.
	var previous := read_file(path)
	if not previous.is_empty():
		if DirAccess.copy_absolute(path, path + ".bak.tmp") != OK or DirAccess.rename_absolute(path + ".bak.tmp", path + ".bak") != OK:
			last_error = "暂时无法保存游戏"
			return false
	if DirAccess.rename_absolute(path + ".tmp", path) != OK:
		last_error = "暂时无法保存游戏"
		return false
	return true

func clear_files() -> void:
	# Known files in this game's namespace only; never recurse or touch other games.
	for suffix in ["", ".bak", ".tmp", ".bak.tmp"]:
		var path := directory.path_join(FILE_NAME + suffix)
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
