extends RefCounted

const Business = preload("res://scripts/business.gd")

const VERSION := 1
const SAVE_PATH := "user://compute-yard-autosave.dat"
const WEB_KEY := "compute-yard.autosave"
const SLOT_COUNT := 3
const MAX_SAVE_BYTES := 512 * 1024
const MAX_RAW_BYTES := 16 * 1024 * 1024
const PACKED_MAGIC := 0x43595244


static func read_game(slot := 0) -> Dictionary:
	if slot < 0 or slot > SLOT_COUNT:
		return {"error": true}
	var bytes: PackedByteArray
	if OS.has_feature("web"):
		var encoded: Variant = JavaScriptBridge.eval("(function(){try{return localStorage.getItem(%s);}catch(error){return 'unavailable';}})()" % JSON.stringify(web_key(slot)), true)
		if encoded == null:
			return {}
		if not encoded is String or encoded == "unavailable" or encoded.length() > MAX_SAVE_BYTES * 2:
			return {"error": true}
		bytes = Marshalls.base64_to_raw(encoded)
	else:
		var path := save_path(slot)
		if not FileAccess.file_exists(path):
			return {}
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null or file.get_length() > MAX_SAVE_BYTES:
			return {"error": true}
		bytes = file.get_buffer(file.get_length())
	if bytes.size() < 4 or bytes.size() > MAX_SAVE_BYTES:
		return {"error": true}
	var saved: Variant = unpack(bytes)
	if not saved is Dictionary or saved.get("version") != VERSION or not saved.get("game") is Dictionary:
		return {"error": true}
	var game := Business.new()
	if not game.restore_snapshot(saved.game):
		return {"error": true}
	var ui: Variant = saved.get("ui", {})
	return {"game": game, "ui": ui if ui is Dictionary else {}}


static func write_game(game: Business, slot := 0, ui := {}) -> bool:
	if slot < 0 or slot > SLOT_COUNT:
		return false
	var bytes := pack({"version": VERSION, "game": game.snapshot(), "ui": ui})
	if bytes.is_empty() or bytes.size() > MAX_SAVE_BYTES:
		return false
	if OS.has_feature("web"):
		var arguments := "%s, %s" % [JSON.stringify(web_key(slot)), JSON.stringify(Marshalls.raw_to_base64(bytes))]
		var result: Variant = JavaScriptBridge.eval("(function(){try{localStorage.setItem(%s);return 'saved';}catch(error){return null;}})()" % arguments, true)
		return result is String and result == "saved"

	var path := save_path(slot)
	var temporary := "%s.%d.tmp" % [path, OS.get_process_id()]
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	if not file.store_buffer(bytes):
		return false
	file.flush()
	var written := file.get_error() == OK
	file.close()
	return written and DirAccess.rename_absolute(temporary, path) == OK


static func pack(saved: Dictionary) -> PackedByteArray:
	var raw := var_to_bytes(saved)
	if raw.size() > MAX_RAW_BYTES:
		return PackedByteArray()
	var compressed := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	if compressed.is_empty():
		return PackedByteArray()
	var bytes := PackedByteArray()
	bytes.resize(8)
	bytes.encode_u32(0, PACKED_MAGIC)
	bytes.encode_u32(4, raw.size())
	bytes.append_array(compressed)
	return bytes


static func unpack(bytes: PackedByteArray) -> Variant:
	if bytes.size() < 4 or bytes.size() > MAX_SAVE_BYTES:
		return null
	if bytes.decode_u32(0) != PACKED_MAGIC:
		return bytes_to_var(bytes)
	if bytes.size() <= 8:
		return null
	var size := bytes.decode_u32(4)
	if size < 4 or size > MAX_RAW_BYTES:
		return null
	var raw := bytes.slice(8).decompress(size, FileAccess.COMPRESSION_DEFLATE)
	return bytes_to_var(raw) if raw.size() == size else null


static func save_path(slot: int) -> String:
	return SAVE_PATH if slot == 0 else "user://compute-yard-save-%d.dat" % slot


static func web_key(slot: int) -> String:
	return WEB_KEY if slot == 0 else "compute-yard.save.%d" % slot
