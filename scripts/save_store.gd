extends RefCounted

const Business = preload("res://scripts/business.gd")

const VERSION := 1
const SAVE_PATH := "user://compute-yard-autosave.dat"
const WEB_KEY := "compute-yard.autosave"
const MAX_SAVE_BYTES := 512 * 1024


static func read_game() -> Dictionary:
	var bytes: PackedByteArray
	if OS.has_feature("web"):
		var encoded: Variant = JavaScriptBridge.eval("(function(){try{return localStorage.getItem(%s);}catch(error){return false;}})()" % JSON.stringify(WEB_KEY), true)
		if encoded == null:
			return {}
		if not encoded is String or encoded.length() > MAX_SAVE_BYTES * 2:
			return {"error": true}
		bytes = Marshalls.base64_to_raw(encoded)
	else:
		if not FileAccess.file_exists(SAVE_PATH):
			return {}
		var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
		if file == null or file.get_length() > MAX_SAVE_BYTES:
			return {"error": true}
		bytes = file.get_buffer(file.get_length())
	if bytes.size() < 4 or bytes.size() > MAX_SAVE_BYTES:
		return {"error": true}
	var saved: Variant = bytes_to_var(bytes)
	if not saved is Dictionary or saved.get("version") != VERSION or not saved.get("game") is Dictionary:
		return {"error": true}
	var game := Business.new()
	return {"game": game} if game.restore_snapshot(saved.game) else {"error": true}


static func write_game(game: Business) -> bool:
	var bytes := var_to_bytes({"version": VERSION, "game": game.snapshot()})
	if bytes.size() > MAX_SAVE_BYTES:
		return false
	if OS.has_feature("web"):
		var arguments := "%s, %s" % [JSON.stringify(WEB_KEY), JSON.stringify(Marshalls.raw_to_base64(bytes))]
		var result: Variant = JavaScriptBridge.eval("(function(){try{localStorage.setItem(%s);return 'saved';}catch(error){return null;}})()" % arguments, true)
		return result is String and result == "saved"

	var temporary := SAVE_PATH + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	if not file.store_buffer(bytes):
		return false
	file.flush()
	var written := file.get_error() == OK
	file.close()
	return written and DirAccess.rename_absolute(temporary, SAVE_PATH) == OK
