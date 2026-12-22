# 저장 파일을 안전하게 쓰고 읽는 도구.
#  쓰기: 옆에 임시 파일(.tmp)을 끝까지 쓴 뒤 이름을 바꿔 끼운다. 도중에 앱이 꺼져도 원래 파일은 그대로 남는다.
#  읽기: 첫 줄의 확인 값(내용으로 계산한 md5)이 맞는지 본다. 내용이 잘렸으면 값이 달라져서 알아챌 수 있다.
#  예비: backup 을 켜면 바로 전 파일을 .bak 으로 하나 남기고, 원본이 망가졌을 때 대신 읽는다.
extends RefCounted

const HEAD := ";dm2 "   # ConfigFile 에서 ; 는 주석이라 설정 파일 형식도 그대로 유지된다
const HEAD_LEN := 38    # HEAD 5글자 + md5 32글자 + 줄바꿈

static func write(path: String, body: PackedByteArray, backup := false) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer((HEAD + md5(body) + "\n").to_ascii_buffer())
	f.store_buffer(body)
	f.close()
	if not check(tmp).ok:   # 저장 공간 부족 등으로 덜 써졌으면 원래 파일을 건드리지 않는다
		return false
	# 망가진 파일이 멀쩡한 예비 파일을 덮지 않게 원본이 정상일 때만 복사
	if backup and check(path).ok:
		DirAccess.copy_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp, path) == OK

# 읽은 내용. 쓸 수 있는 파일이 없으면 빈 값. old = 확인 값이 없던 예전 버전 파일
static func read(path: String) -> Dictionary:
	for p in [path, path + ".bak"]:
		var r := check(p)
		if r.ok:
			return r
	return {ok = false, old = false, body = PackedByteArray()}

static func check(path: String) -> Dictionary:
	var raw := FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	if raw.is_empty():
		return {ok = false, old = false, body = raw}
	if raw.slice(0, HEAD.length()).get_string_from_ascii() != HEAD:
		# 머리글이 쓰이다 만 파일은 예전 파일로 착각하지 않는다
		return {ok = raw.size() >= HEAD.length(), old = true, body = raw}
	var body := raw.slice(HEAD_LEN)
	var ok := raw.size() >= HEAD_LEN and raw.slice(HEAD.length(), HEAD_LEN - 1).get_string_from_ascii() == md5(body)
	return {ok = ok, old = false, body = body}

static func md5(body: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	if not body.is_empty():
		h.update(body)
	return h.finish().hex_encode()
