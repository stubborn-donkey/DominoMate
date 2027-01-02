# 번역 검사: godot --headless --script tests/i18n_test.gd
#  1) 코드에 있는 한글이 번역표(i18n/en.po)에 다 있는지  2) %d %s 자리가 한글과 같은지
#  3) 자리가 정해진 글이 영어로도 칸을 넘지 않는지
extends SceneTree

const SKIP_FILES := ["telemetry.gd"]
# 화면에 안 나오거나 개발자만 보는 글
const SKIP := ["(?i:위클리|weekly)", "개발자", "켜기", "게임을 다시 켤 때까지", "정답", "꾸밈 ", "유물 고르기", "유물은 ", "지금 판에도", "가방에 %d", "도전, ", "스테이지 모두",
	"스테이지 기록", "스테이지 전부", "스테이지 초기화", "이동", "새 도전 시작 시", "모두 빼기", "돌아가기", "적 그림 확인",
	"도미노 +10", "숨기기", "경로 미리보기", "연쇄 따라가기", "도트 느낌"]
var table := {}
var bad := 0
var font: FontFile

func fail(why: String) -> void:
	bad += 1
	printerr("  X ", why)

func fits(where: String, text: String, room: float, px := 12) -> void:
	var en := tr(text)
	var w := font.get_string_size(en, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if w > room:
		fail("%s: '%s' 폭 %d > 칸 %d" % [where, en, w, room])

func fits_icon(where: String, text: String, room: float) -> void:
	var editor = preload("res://arena_editor.gd")
	fits(where, text, room, editor.icon_size(font, tr(text), room))

func _init() -> void:
	font = load("res://fonts/GmarketSansTTFBold.ttf")
	font.hinting = TextServer.HINTING_LIGHT
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	var po: Translation = load("res://i18n/en.po")
	for k in po.get_message_list():
		table[String(k)] = String(po.get_message(k))
	TranslationServer.set_locale("ko")
	if tr("설정") != "설정":
		fail("한국어인데 글이 바뀜")
	TranslationServer.set_locale("en")
	if tr("설정") != "Settings":
		fail("영어 번역표가 안 읽힘 (project.godot 의 locale/translations)")
	check_sources()
	check_slots()
	check_widths()
	print("번역 검사: 글 %d개, 문제 %d개" % [table.size(), bad])
	quit(1 if bad else 0)

func check_sources() -> void:
	var literal := RegEx.create_from_string('"((?:[^"\\\\]|\\\\.)*)"')
	var tip := RegEx.create_from_string('tip = "[^"]*"')
	var hangul := RegEx.create_from_string("[가-힣]")
	var missing := {}
	for f in DirAccess.get_files_at("res://"):
		if not f.ends_with(".gd") or f in SKIP_FILES:
			continue
		var n := 0
		var in_themes := false
		for line in FileAccess.get_file_as_string("res://" + f).split("\n"):
			n += 1
			if line.strip_edges().begins_with("#"):
				continue
			if f == "rules.gd":
				# 안내 글(tip)은 튜토리얼 판에서만 보임, THEMES 설명은 안 씀
				if line.contains("tip = ") and not line.contains('tm = "tutorial"'):
					line = tip.sub(line, "")
				if line.contains("normal = \"기본 블럭"): in_themes = true
				if in_themes:
					if line.begins_with("}"): in_themes = false
					continue
			line = without_note(line)
			for m in literal.search_all(line):
				var s := m.get_string(1).c_unescape()
				if hangul.search(s) == null or table.has(s) or SKIP.any(func(k): return s.contains(k)):
					continue
				missing[s] = "%s:%d" % [f, n]
	for s in missing:
		fail("번역 없음 %s  \"%s\"" % [missing[s], s.c_escape()])

# 따옴표 밖의 # 부터는 주석이라 뺌
func without_note(line: String) -> String:
	var quoted := false
	for i in line.length():
		if line[i] == '"' and (i == 0 or line[i - 1] != "\\"):
			quoted = not quoted
		elif line[i] == "#" and not quoted:
			return line.left(i)
	return line

func check_slots() -> void:
	var slot := RegEx.create_from_string("%[+]?[ds%]")
	for k in table:
		var a := slot.search_all(k).map(func(m): return m.get_string())
		var b := slot.search_all(table[k]).map(func(m): return m.get_string())
		if a != b:
			fail("%%d·%%s 자리가 다름: '%s' → '%s'" % [k, table[k]])

func check_widths() -> void:
	var Guide = load("res://guide_book.gd")
	for t in Guide.TABS: fits("가이드 탭", t, Guide.TAB_W - 3, Guide.tab_px(font))
	for t in ["화면을 누르면 다시보기", "이전 테마 클리어 시 공개", "마지막 스테이지 클리어 시 공개"]: fits("가이드 스토리", t, 280)
	for i in Guide.GROUPS.size():
		for j in Guide.GROUPS[i].size():
			fits("가이드 항목", Guide.GROUPS[i][j], 57 if i in Guide.PAIRED and j < 4 else 116)
	# 목록 글: "-" 표시와 이름 칸을 뺀 나머지 폭 안에 들어가는지
	var K: Dictionary = load("res://main.gd").get_script_constant_map()
	for locale in ["ko", "en"]:
		TranslationServer.set_locale(locale)
		var pages: Array = [Guide.FIRST_STEPS, Guide.ROYAL_NOTES] + Guide.NOTES + Guide.PIECE_NOTES
		for i in Guide.GROUPS.size():
			for j in Guide.GROUPS[i].size():
				var words: Array = Guide.text_page(i, j, K)
				if words: pages.append(words[1])
		for rows in pages:
			for entry in rows:
				if entry is Array: fits("가이드 목록", entry[1], Guide.RIGHT - Guide.body_left(font, rows))
				else: fits("가이드 목록", entry, Guide.RIGHT - Guide.LEFT - 13)
		for k in K.RELIC_EFFECT:
			fits("가이드 유물", Guide.relic_line(tr(K.RELIC_EFFECT[k]), k), Guide.RIGHT - 224)
	for k in ["도미노를 놓은 칸, 위쪽으로 넘어질 때", "타격하는 칸"]: fits("가이드 도미노 종류", k, 230)
	for L in Rules.LEVELS:
		fits("판 이름(명패)", L.n, 90, 11)
		if L.get("kind", "") != "": fits("보스 이름", L.n, 226, 20)
	for t in ["모두 처치", "첫 도전", "%d개 이하", "획득 불가"]: fits("별 메달", t, 64, 11)
	fits("별 조건", tr("현재 배치  %d / %d개") % [12, 12], 200, 11)
	fits("별 회수 안내", tr("%d / %d개  ·  %d개 회수 필요") % [14, 12, 2], 200, 11)
	for t in ["무료 힌트", "무료 재시도", "대각선 감전", "불 피해 +1", "코인 +%d", "체력 +1", "피해 -1", "부활", "특수 회수"]:
		fits("유물 알림", t, 80, 11)
	for k in Rules.RELICS: fits("유물 이름", Rules.RELICS[k].n, 112)
	for t in ["통과한 판", "전멸 보너스", "적 처치", "보스 격파", "최고 연쇄", "남은 도미노", "힌트 사용", "다시 하기"]: fits("배점 줄", t, 80)
	for t in ["스테이지 통과", "적 처치", "보너스", "힌트·재시도"]: fits("점수 줄", t, 96, 14)
	for t in ["도달 단계", "최고 연쇄", "처치한 적", "모은 코인", "보스 격파", "다시 하기", "힌트 사용"]: fits("기록 줄", t, 78)
	for k in Rules.TNAME:
		fits("테마 이름", Rules.TNAME[k], 136)
		fits("테마 약칭", Rules.TSHORT[k], 60)
	var Editor = load("res://arena_editor.gd")
	for t in Editor.TABS + ["되돌리기", "지우개"]: fits("맵 만들기 단추", t, 48 if t == "지우개" else 56)
	fits("맵 만들기 단추", "나가기", 54)
	for t in Editor.SHORT: fits_icon("맵 만들기 그림 이름", tr(Editor.SHORT[t], "icon") if t == "ball" else Editor.SHORT[t], 42 if t in Editor.GROUND + ["push"] else (39 if t == "sw" else 38))
	for t in Editor.EL_NAMES.values(): fits_icon("맵 만들기 그림 이름", t, 45)
	for t in Editor.PIECE_NAMES.values(): fits_icon("맵 만들기 그림 이름", t, 42)
	fits_icon("맵 만들기 그림 이름", "중립", 38)
	fits("맵 만들기 단추", "가방", 56, 11)
	fits("맵 만들기 단추", "완성 시험", 66)
	fits("맵 만들기 단추", "밀기", 80, 17)
	for t in ["메이트 아레나", "위클리 메이트", "스테이지", "도전"]: fits("모드 단추", t, 86)
	for t in [tr("최고 %d단계") % 99, tr("진행 %d단계") % 99, "150 / 150", tr("내 맵 %d") % 20, tr("최고 %d개") % 31]: fits("모드 기록", t, 76)
	for t in ["퍼즐을 풀고\n별 모으기", "무작위 8판\n뒤 보스전", "서로 만든\n맵에 도전", "하루 한 판\n새로운 퍼즐"]:
		for one in tr(t).split("\n"): fits("모드 소개", one, 94, 11)
	for t in ["가로", "세로", "체력"]: fits("맵 만들기 숫자", t, 34, 11)
	for th in ["normal","pond","elec","lava","mix"]:
		fits_icon("맵 만들기 테마", Rules.TSHORT[th], 47 if th == "elec" else 39)
	fits("편집기 밀기", "밀어 보기", 86, 13)
	fits("아레나 관리", "관리", 58)
	fits("아레나 수량", tr("도미노 %d개 · 제작자 %d개로 성공") % [16,16], 178, 11)
	for t in ["직접 만든 맵을 코드로 공유", "다른 사람이 만든 맵에 도전"]: fits("아레나 홈", t, 170, 11)
	for t in ["코드 복사", "삭제", "붙여넣기"]: fits("아레나 단추", t, 78)
	for line in FileAccess.get_file_as_string("res://arena.gd").split("\n"):   # 알림창 본문: 줄마다 262점 안
		if line.contains("show_modal("):
			for m in RegEx.create_from_string('"([^"]*[가-힣][^"]*)"').search_all(line):
				for t in tr(m.get_string(1).c_unescape()).split("\n"): fits("아레나 알림창", t, 262)
	for t in ["판 보기", "다시보기", "결과 보기", "목록", "배치 수정", "다시 시작", "재도전", "다시 도전", "처음 화면", "이어하기", "처음부터"]: fits("결과 버튼", t, 76)
	for t in ["남은 도미노는 최대 10개까지 반영", "감점 후 최저 점수는 0점", "최저 점수는 0점"]: fits("점수 설명", t, 201)
	for L in Rules.LEVELS:
		if L.get("tm", "") == "tutorial": fits("튜토리얼 안내(한 줄)", L.tip, 368)
	var effects: Dictionary = load("res://main.gd").get_script_constant_map().RELIC_EFFECT
	for k in effects:
		for t in tr(effects[k]).split("\n"): fits("유물 효과(카드)", t, 116)
