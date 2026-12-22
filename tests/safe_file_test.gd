# 저장 보호 검사: godot --headless --script tests/safe_file_test.gd
extends SceneTree

const SafeFile = preload("res://safe_file.gd")
const P := "user://safe_file_test.dat"
var bad := 0

func want(what: String, ok: bool) -> void:
	if not ok:
		bad += 1
		printerr("  X ", what)

func put(path: String, raw: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(raw)
	f.close()

func clean() -> void:
	for s in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(P + s):
			DirAccess.remove_absolute(P + s)

func _init() -> void:
	clean()
	want("파일 없음", not SafeFile.read(P).ok)
	var a := "[stars2]\n\nnormal_1=7\nnormal_2=7\n".to_utf8_buffer()
	var b := "[stars2]\n\nnormal_1=7\nnormal_2=7\nnormal_3=5\n".to_utf8_buffer()
	# 예전 버전 파일도 읽고, 새로 쓸 때 예비로 남긴다
	put(P, a)
	want("예전 파일 읽기", SafeFile.read(P).old and SafeFile.read(P).body == a)
	want("쓰기", SafeFile.write(P, b, true))
	want("읽기", SafeFile.read(P).body == b)
	want("예비 파일", SafeFile.check(P + ".bak").body == a)
	want("임시 파일 정리", not FileAccess.file_exists(P + ".tmp"))
	want("설정 파일 형식 유지", ConfigFile.new().load(P) == OK)
	# 어느 글자에서 잘려도 망가진 파일을 정상으로 읽지 않고 예비 파일을 쓴다
	var full := FileAccess.get_file_as_bytes(P)
	for n in full.size():
		put(P, full.slice(0, n))
		want("%d글자에서 잘림" % n, SafeFile.read(P).body == a)
	want("망가진 뒤 쓰기", SafeFile.write(P, b, true))
	want("멀쩡한 예비 파일 유지", SafeFile.check(P + ".bak").body == a)
	want("다시 읽기", SafeFile.read(P).body == b)
	# 쓰다가 꺼짐: 임시 파일만 반쯤 남고 원본은 그대로
	put(P + ".tmp", full.slice(0, 20))
	want("쓰던 중 꺼짐", SafeFile.read(P).body == b)
	clean()
	print("저장 보호 검사: 문제 %d개" % bad)
	quit(1 if bad else 0)
