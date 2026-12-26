class_name Best
extends RefCounted
## The best banana count, kept as plain digits in a small file.

const PATH := "user://best.txt"
const LONGEST := 9


## A missing or damaged file counts as zero.
static func read(path: String) -> int:
	if not FileAccess.file_exists(path):
		return 0
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > LONGEST:
		return 0
	var text := file.get_buffer(LONGEST).get_string_from_ascii()
	return maxi(text.to_int(), 0) if text.is_valid_int() else 0


static func write(path: String, count: int) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(str(count))
