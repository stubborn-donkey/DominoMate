# weekly_maps.gd 의 맵 목록 → 깃허브 페이지에 올릴 weekly.json 만들기
# godot --headless -s tests/weekly_feed_export.gd -- 나갈파일 [지금 올라가 있는 파일]
# 지금 파일을 주면, 이미 열린 주(이번 주까지)의 맵이 하나라도 달라질 때 멈춤. 사람마다 다른 맵으로 순위를 겨루지 않게 함
extends SceneTree
const Weekly = preload("res://weekly.gd")
const Feed = preload("res://weekly_feed.gd")
const Code = preload("res://arena_code.gd")

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var letters := "".join(Weekly.TILE.keys() + Weekly.PIECE.keys())
	var lines := []
	for m in Weekly.Maps.MAPS:
		var row: Dictionary = m.duplicate()
		row.rules = Code.RULES
		lines.append(JSON.stringify(row))
	var text := "{\"format\": %d, \"maps\": [\n%s\n]}\n" % [Feed.FORMAT, ",\n".join(lines)]
	var got := Feed.parse(text, letters)
	var bad := got.size() != Weekly.Maps.MAPS.size()
	for i in got.size():
		if got[i] != Weekly.Maps.MAPS[i]: bad = true
	if a.size() > 1:
		var old := Feed.parse(FileAccess.get_file_as_string(a[1]), letters)
		if old.is_empty(): bad = true
		for i in mini(Weekly.this_week() + 1, maxi(old.size(), got.size())):
			# 지금 파일에 없는 주는 1~8주차를 돌려 쓰고 있었으니 그것과 같아야 함
			var was: Dictionary = old[i] if i < old.size() else Weekly.Maps.MAPS[i % Weekly.LOOP]
			if i >= got.size() or got[i] != was:
				bad = true
				print("이미 열린 %d주차 맵이 바뀜" % (i + 1))
	if bad:
		print("맵 파일: 문제 있음, 안 만듦")
		return quit(1)
	FileAccess.open(a[0], FileAccess.WRITE).store_string(text)
	print("맵 파일: %d주치, 문제 0개" % got.size())
	quit()
