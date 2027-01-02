# ===== 게임 본체 =====
# 판 진행(스테이지, 체력, 코인, 캡슐 뽑기), 화면 버튼, 터치 입력, 넘어짐 연출 시계를 맡아요.
#  - 규칙 계산은 rules.gd, 3D 그림은 board.gd, 소리는 sfx.gd에 있어요.
#  - 화면 버튼은 모두 코드로 만들어요(아래 build_ui). 그래서 main.tscn은 거의 비어 있어요.
extends Node

const STEP := 560.0    # 연쇄 1박자 = 0.56초
const COST := 4
const MAX_CAPSULE_PRICE := 8
const HINT_COST := 2   # 도전 모드 힌트 값 (코인): 정답의 첫 도미노 하나를 보여 줌
const SafeFile = preload("res://safe_file.gd")
const RUN_PATH := "user://run.save"   # 도전 모드 중간 저장 (앱을 꺼도 이어하기)
const RETRY_COST := 3  # 도전 모드 다시 하기 값 (코인). 체력은 판이 끝날 때 남은 적만큼만 줄어요
const NAV_BTN := Vector2(92, 26)   # 화면 위 이동 버튼(← 처음 화면 · ← 모드 고르기 · ← 테마 고르기) 공통 크기
const MSG_H := 24
const LEFT_W := 112    # (예전 왼쪽 패널 너비: 결과 창 폭 등에 씀)
const DOCK_H := 38     # 아래 얇은 줄 높이: 손패 · 목표/체력 · PUSH (사용자 A안)
const SIDE_W := 220    # 오른쪽 메뉴 패널 너비
const CHAIN_SIZE := 4.2  # 연쇄 따라가기 때 화면 세로에 보이는 칸 수 (작을수록 크게 보임)

# ----- 게임 상태 -----
var hp := 5
var max_hp := 5
var coins := 0
var stage := 1
var hand := []           # 가방(손패) 도미노들 {k, el, id}
var relics := {}         # 가진 유물
var uid := 0
var map := {}            # 지금 판의 맵
var kills := 0
var phase := "place"     # place 배치 중 / anim 연출 중 / result 결과
var sel_key := ""        # 고른 도미노 종류 ("n|fire" 같은 글자)
var show_sol := false
var snap := {}
var pre_push := {}
var anim = null          # 연출 정보 (연출 중이 아니면 null)
var last_dir := 0
var view := 1            # 1 = 3/4 시점, 0 = 위에서 보기
var prev := true         # 경로 미리보기 (개발자 설정에서만 바꿈)
var dev_on := false
# 테스트 중 저장·이어하기는 같은 실행 안에서만 유지한다.
var test_session := false
var test_save := ""
var test_run_data := PackedByteArray()
var fails := {}          # 판 번호 → 처음 깨기 전에 실패한 적 있음 (별 "한 번에"는 첫 클리어 전 실패가 없어야)
var follow := true       # 연쇄 따라가기 카메라
var down = null          # 손가락을 댄 곳
var drag_dir = null
var hover = null
var side_open := false
var side_t := 0.0
var dock_t := 1.0
var hud_t := 1.0
var coins_fly := []
var cap_th := "normal"
var clock := 0.0         # 게임 시계(밀리초). 프레임마다 흐른 시간을 더함
var msg_t := 0.0         # 안내 글이 나온 때 (몇 초 뒤 흐려짐)
# 직접 움직인 카메라 {focus 보는 곳, size 확대, yaw 좌우 회전, pitch 내려다보는 각도}. null이면 자동 카메라
var cam_man = null
var deny_c := Vector2i(-1, -1)   # 못 놓는 칸을 눌렀을 때: 그 칸에 빨간 X 잠깐
var deny_t := -1e9
var push_shake: Tween
var push_hint_t := -1e9   # PUSH를 눌렀는데 밀기 칸이 비었을 때: 밀기 칸 반짝임 시작 시각
var inspect_e = null
var piece_info := preload("res://piece_info.gd").new()
var no_final := false     # 시험용: 전멸 연출 끄기 (가이드 장면 찍을 때)
var touches := {}        # 화면에 닿은 손가락들 (번호 → 위치)
var gesture = null       # 두 손가락 제스처 직전 상태
var gesture_lock := false
var rdrag = null         # 한 손가락/오른쪽 버튼으로 카메라 돌리는 중
# 게임 모드: "stage" = 스토리 모드(정해진 맵, 별 3개), "challenge" = 도전 모드(로그라이크)
var mode := "challenge"
var level := 0           # 스토리 모드에서 지금 판 번호 (0부터)
var tries := 0           # 이번 스테이지에서 다시 한 횟수
var stars := {}          # 스테이지별로 얻은 별 (비트: 1=전멸, 2=한 번에, 4=도미노 목표)
var level_cache := {}    # 한 번 만든 스테이지 맵 (같은 번호는 항상 같은 맵)
var title: Control       # 처음 화면
var title_main: VBoxContainer   # (예전 모드 고르기, 지금은 안 씀)
var title_sel: VBoxContainer
var screen := ""         # 처음 화면 단계: menu 메인 / intro 영상 / modes 모드 고르기 / themes 테마 고르기 / levels 스테이지 고르기 / "" 게임 중
var title_bg: Control
var menu_box: Control
var intro_box: Control
var intro_player: VideoStreamPlayer
var modes_box: Control
var modes_content := Control.new()
var mode_cards: Array[Control] = []
var mode_entry: Tween
var themes_box: Control  # 테마 고르기 화면
const ThemeRing = preload("res://theme_ring.gd")
var theme_ring: ThemeRing
const ThemeEntry = preload("res://theme_entry.gd")
var theme_entry: ThemeEntry   # 회전판 ↔ 스테이지 지도를 잇는 연출
var theme_frame := 0
var theme_total: Label
var theme_heading: Label
var pending_theme := ""
const ThemeReveal = preload("res://theme_reveal.gd")
var theme_reveal: ThemeReveal
var gate_memory: Control
var memories_seen := {}
var cur_theme := "normal"  # 스테이지 고르기에서 보고 있는 테마
var title_head: Label
var flash_rect: ColorRect
var flash_t := -1.0      # 화면 전환 시작한 때
var menu_yaw := 0.0
var title_grid: HBoxContainer
var lv_strip: Control
var lv_board: Control
var lv_token: TextureRect
var lv_pos: Array = []       # 칸마다 판 안 위치(가운데)
var lv_cur := -1             # 내 말이 서 있는 칸 (판 안 순서)
var lv_last := {}            # 테마별로 마지막에 말이 서 있던 칸 (깨고 돌아오면 거기서 폴짝)
var lv_bob: Tween
const LV_T := 46             # 판 칸 크기
var lv_page := 0
var lv_drag := {}          # 넘기기: {x = 누른 곳, off = 그때 위치, moved = 끌었는지}
var lv_dots: Label
const LV_W := 96          # 스테이지 칸 크기
const LV_H := 116
const LV_GAP := 8
const LV_PER := 4          # 한 쪽에 보이는 칸 수
var title_info: Label
var title_progress_icon: TextureRect

# ----- 노드 -----
var board: Board
var view3d: SubViewportContainer
var pixel := true        # 도트 느낌 (3D를 절반 해상도로 + 계단 명암 + 외곽선)
var sfx: Sfx
var first_light_pending := false
var stall_watch := preload("res://web_stall.gd").new()
var account: Node   # 번호표·구글 로그인·기록 보관 (account.gd)
var rank: Node   # 도전 랭킹 (rank.gd)
var weekly_rank: Node   # 주간 대결 순위 (weekly_rank.gd)
var tele: Node   # 플레이 기록 보내기 (telemetry.gd, Firebase)
var ui_root: Control
var overlay: Control
var hud: VBoxContainer          # 왼쪽 패널 맨 위: 상태 칩들
var chip_top: VBoxContainer     # 첫 칩(스테이지 이름)은 한 줄 통째로
var chip_grid: GridContainer    # 나머지 칩은 두 칸씩
var msg: Label
var msg_width := 0.0
const DominoTray = preload("res://domino_tray.gd")
var dock: DominoTray
var dir_btn: Button
const BoardButton = preload("res://board_button.gd")
var view_btn: BoardButton
var push_btn: Button
var side: PanelContainer
var side_btn: Button
var cam_btn: Button
var push_hint: Control   # 튜토리얼 PUSH 강조 (금빛 테두리 + 큰 화살표)
var push_focus_frame := -100
var whole_btn: Button   # 연쇄 중 전체 보기 ↔ 따라가기 (오른쪽 아래)
var cam_box: VBoxContainer   # 판 오른쪽 아래에 떠 있는 시점 버튼들
var bag_list: GridContainer
var bag_sub: Label
var relic_lbl: Label
# 네 장일 때도 카드 안에 들어가는 두 줄 설명. 메뉴에서도 같은 문구를 쓴다.
const RelicRules = preload("res://relic_rules.gd")
const RelicRail = preload("res://relic_rail.gd")
var rail: RelicRail
const RELIC_EFFECT := {
	fire = "불 공격 시\n피해 1 추가",
	pearl = "물 처치로 1회복\n한 바퀴에 1회",
	shock = "젖은 칸 대각선\n적도 감전",
	feather = "체력 1로 부활\n도전당 1회",
	coin = "매 판 정산 시\n코인 1개 추가",
	lucky = "다음 뽑기부터\n4장 중 1장 선택",
	shield = "피해 2 이상 -1\n한 바퀴에 1회",
	bounty = "한 판에 3기 처치\n코인 2개 추가",
	gear = "8개 이상 넘어짐\n코인 1개 추가",
	hourglass = "3판마다 1회\n다시 하기 무료",
	book = "3판마다 1회\n힌트 무료",
	twin = "넘어진 특수 블록\n1개 회수",
	recycle = "판 종료 시 넘어진\n도미노 1개 회수",
	vital = "최대 체력 +3\n획득 시 3 회복"
}
var relic_tip := ""   # 메뉴에서 마지막으로 누른 유물 (설명 유지용)
var relic_row: HBoxContainer   # 메뉴의 유물 아이콘 6칸
var shop_btn: Button
var tool_btns := {}
var stage_result: Control
const RoundResult = preload("res://round_result.gd")
var res_panel: CenterContainer
# 결과 패널: 메뉴와 같은 크기로 오른쪽에서 밀려 나옴. 스테이지 결과처럼 위에 "판 보기"·"다시보기"가 뜸
var res_hidden := false
var res_k := 0.0
var res_board: Button    # 판 보기 ↔ 결과 보기
var res_replay: Button
var modal: Control
var modal_panel: PanelContainer
var modal_box: VBoxContainer
var help: Control
var logo_font: FontFile
var caption_font: FontVariation
var font: FontFile
var font_bold: FontFile   # 굵은 글씨 (제목, 밀기 버튼)
var font_big: FontFile    # 큰 글씨 (처음 화면 제목, 연쇄 숫자, 전멸!)
var coin_chip: Control
var _tex := {}

func _ready() -> void:
	randomize()
	get_tree().node_added.connect(_on_node_added)
	# 3D 판은 작은 화면(SubViewport)에 그려서 키워 보여줌 → 도트가 더 커 보임
	#  글씨·화살표·버튼은 원래 해상도 그대로라 또렷해요
	view3d = SubViewportContainer.new()
	view3d.stretch = true
	view3d.stretch_shrink = 1
	view3d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view3d.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(view3d)
	var sv := SubViewport.new()
	sv.msaa_3d = Viewport.MSAA_DISABLED
	sv.handle_input_locally = false
	view3d.add_child(sv)
	board = Board.new()
	sv.add_child(board)
	sfx = Sfx.new()
	add_child(sfx)
	tele = preload("res://telemetry.gd").new()
	add_child(tele)
	test_session = tele.testing
	account = preload("res://account.gd").new()
	add_child(account)
	account.setup(self)
	rank = preload("res://rank.gd").new()
	add_child(rank)
	rank.setup(self)
	if not test_session: stall_watch.start(tele)
	recover_stage_record()
	load_lang()
	build_ui()
	weekly_rank = preload("res://weekly_rank.gd").new()
	add_child(weekly_rank)
	weekly_rank.setup(self)
	set_dir(0)
	load_save()
	load_drafts()
	board.skin_eq = skin_eq
	# 시험용: 실행할 때 -- --demo 를 붙이면 정답을 놓고 자동으로 밀어 봄
	if "--demo" in OS.get_cmdline_user_args():
		new_run()
		add_child(load("res://tests/demo.gd").new())
	elif "--reel" in OS.get_cmdline_user_args():   # 인트로 영상 장면 찍기 (tests/intro_reel.gd)
		add_child(load("res://tests/intro_reel.gd").new())
	elif "--shot" in OS.get_cmdline_user_args():
		# 시험용 화면 찍기: 처음 화면을 건너뛰고 도전 모드로 바로 시작 (--side 를 붙이면 메뉴를 연 채로)
		new_run()
		if "--foes" in OS.get_cmdline_user_args():   # 적 그림 확인용: 모든 종류를 판에 한 줄로 세움
			var base: Dictionary = map.enemies[0]
			var types := ["slime", "flame", "drop", "spark", "ice", "shell", "iron", "boss"]
			map.enemies = []
			for i in types.size():
				var e := base.duplicate(true)
				e.type = types[i]
				e.x = i % map.W
				e.y = 1 if i < map.W else 3
				map.enemies.append(e)
			map.doms = []
			begin_map("적 그림 확인")
			board.spin = "--spin" in OS.get_cmdline_user_args()
		if "--relics" in OS.get_cmdline_user_args():   # 유물 칸 모양 확인용: 유물 셋, 코인 5개
			for k in ["fire", "shock", "lucky"]:
				relics[k] = true
			coins = 5
			ui()
		if "--side" in OS.get_cmdline_user_args():
			toggle_side()
			if "--relics" in OS.get_cmdline_user_args():
				relic_tip = "fire"
				ui()
	else:
		show_screen("menu")
		var ua := OS.get_cmdline_user_args()
		if ua.is_empty() or "--logo" in ua:
			show_logo()
		for a in OS.get_cmdline_user_args():   # 시험용: -- --screen=modes 로 그 화면부터
			if a == "--prologue":   # 시험용: 시작 장면(마지막 한 수) 틀기
				open_first_level.call_deferred()
			if a.begins_with("--gate="):   # 시험용: 땅 입구 장면 틀기
				cur_theme = a.substr(7)
				play_gate.call_deferred(cur_theme)
			if a.begins_with("--card="):   # 시험용: 새 도미노·보석 카드 띄우기
				show_new_card.call_deferred(a.substr(7))
			if a.begins_with("--theme="):   # 시험용: --screen=levels 앞에 두면 그 테마의 스테이지 고르기
				cur_theme = a.substr(8)
			if a.begins_with("--screen="):
				show_screen(a.substr(9))
			if a == "--dev" and OS.has_feature("editor"):   # 시험용: 개발자 모드 켜기. 내보낸 게임에서는 안 됨
				unlock_dev()
			if a == "--skins":   # 시험용: 도미노 꾸미기 화면 열기
				open_skins()
			if a == "--credits":   # 시험용: 만든 사람들 창 열기
				open_credits()
			if a == "--settings":   # 시험용: 설정 창 열기
				open_settings()
			if a.begins_with("--guide="):   # 시험용: 가이드 N번 탭 열기
				open_guide()
				guide_tab(int(a.substr(8)))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--snap="):
			add_child(load("res://tests/snap.gd").new())
		if a.begins_with("--clip="):
			add_child(load("res://tests/clip.gd").new())

# =====================================================================
# 판 진행
# =====================================================================
static func pk(p: Dictionary) -> String:
	return p.k + "|" + p.el

func add_piece(k: String, el: String) -> void:
	hand.append({k = k, el = el, id = uid})
	uid += 1

func sort_hand() -> void:
	hand.sort_custom(func(a, b): return a.id < b.id)

# ----- 도전 모드 중간 저장 -----
#  판을 시작할 때, 캡슐을 뽑을 때, PUSH 할 때, 판이 끝나 캡슐 고르기 전에 저장
#  kind: "stage" = 판 시작 상태, "pushed" = 민 뒤(이어하면 다시 하기 값 냄), "between" = 판 끝나고 캡슐 고르기 전
func save_run(kind: String) -> void:
	if mode != "challenge" or snap.is_empty():
		return
	var between := kind == "between"
	var d := {kind = kind, stage = stage, hp = hp, max_hp = max_hp, coins = coins, relics = relics, run = run, uid = uid,
		hint = hint_list, map = map if between else snap.map, hand = hand if between else snap.hand}
	if not between and visit_on and record.get("mode") == "challenge":
		update_record()
		d.record = record
		if kind == "stage" and not attempt_done: d.unfinished = BoardRecord.layout(map.doms)
		d.visit_ms = visit_ms
		d.try_ms = try_ms
	if test_session:
		test_run_data = var_to_bytes(d)
	else:
		SafeFile.write(RUN_PATH, var_to_bytes(d))

# ----- 힌트 (도전 모드만, 코인 HINT_COST개): 정답 도미노를 하나씩 반투명하게 보여 줌 -----
#  이미 맞게 놓은 칸은 건너뛰고 다음 정답 칸을 보여 줌. 한 번 산 힌트는 다시 하기·이어하기에도 남음
const HintPrompt = preload("res://hint_prompt.gd")
const HintBurst = preload("res://hint_burst.gd")
var hint_burst: HintBurst
var hint_list := []
var active_hint := []
# 스토리 모드에서 막혔을 때: 놓는 중에 메뉴에서 힌트, 여러 번 실패하면 결과 화면에 건너뛰기
const STAGE_SKIP_FAILS := 4
const STAGE_HINT_STARS := 1   # 판마다 첫 힌트는 무료, 두 번째부터 내는 도전 별
var stage_hints := {}   # 판 번호 → 지금까지 본 힌트 (저장됨)
var skipped := {}       # 판 번호 → 깨지 않고 건너뜀 (별은 없고 다음 판만 열림)

# 이 정답 칸을 맞혔는지. 저장된 정답과 똑같지 않아도, 놓은 도미노로 바꿔서 깨지면 맞힌 것으로 봄
#  (흰 도미노 자리에 불 도미노를 놓아도 깨지는 판이 많음. 12-24 사용자: 맞게 놓았는데 힌트가 그 칸으로 나옴)
func hint_matches(s: Dictionary) -> bool:
	var d = dom_at(s.x, s.y)
	if d == null or d.get("fixed", false):
		return false
	if d.dir == s.dir and pk(d.p) == pk(s.p):
		return true
	return right_cells(map.doms).has(Vector2i(s.x, s.y))

var _right_memo := {}   # 배치 → 맞힌 칸들 (화면을 그릴 때마다 다시 계산하지 않게)

func right_cells(doms: Array) -> Dictionary:
	var bag := {}   # 가방과 판 위를 합친 종류별 개수
	for p in hand + map.doms.filter(func(d): return not d.get("fixed", false)).map(func(d): return d.p):
		bag[pk(p)] = bag.get(pk(p), 0) + 1
	var memo := str(BoardRecord.layout(doms), bag, relics, map.sol.hash())
	if _right_memo.has(memo):
		return _right_memo[memo]
	var plan := []   # 정답 배치. 놓은 도미노로 하나씩 바꿔 보며 여전히 깨지는지 확인
	for line in map.sol:
		for s in line:
			plan.append({x = s.x, y = s.y, dir = s.dir, p = s.p})
	var right := {}
	var swaps := []
	for i in plan.size():
		for d in doms:
			if d.get("fixed", false) or d.x != plan[i].x or d.y != plan[i].y:
				continue
			if d.dir == plan[i].dir and pk(d.p) == pk(plan[i].p):
				right[Vector2i(d.x, d.y)] = true
			else:
				swaps.append([i, d])
	var lacking := plan_lacking(plan, bag)
	for swap in swaps:
		var trial := plan.duplicate()
		var d: Dictionary = swap[1]
		trial[swap[0]] = {x = d.x, y = d.y, dir = d.dir, p = d.p}
		# 여기서 쓴 도미노가 다른 칸에 꼭 필요하면 맞힌 것이 아님
		if plan_lacking(trial, bag) <= lacking and plan_wins(trial):
			plan = trial
			right[Vector2i(d.x, d.y)] = true
	if _right_memo.size() > 60:
		_right_memo.clear()
	_right_memo[memo] = right
	return right

# 이 배치를 만들기에 모자란 도미노 수
func plan_lacking(plan: Array, bag: Dictionary) -> int:
	var need := {}
	for s in plan:
		need[pk(s.p)] = need.get(pk(s.p), 0) + 1
	var lacking := 0
	for k in need:
		lacking += maxi(0, need[k] - bag.get(k, 0))
	return lacking

# 복사본에서 밀어 봄. 실제 판과 유물은 그대로
func plan_wins(plan: Array) -> bool:
	var trial := map.duplicate(true)
	trial.doms = trial.doms.filter(func(d): return d.get("fixed", false))
	trial.doms.append_array(plan.duplicate(true))
	Rules.simulate(trial, find_push_starts(trial), true, relics.duplicate(true))
	return trial.enemies.all(func(e): return e.get("dead", false))

func update_hints() -> void:
	var key := ""
	active_hint = []
	if phase == "place" and show_sol:
		for hk in board.sol_only:
			var s: Dictionary = map.sol[hk[0]][hk[1]]
			var pending := not hint_matches(s)
			if board.hint_nodes.has(hk):
				var revealing: bool = hint_burst != null and hint_burst.key == hk
				if revealing and not pending:
					hint_burst = null
					revealing = false
				board.hint_nodes[hk].visible = pending and (not revealing or hint_burst.age >= HintBurst.FLASH)
			if pending:
				active_hint = hk
				key = pk(s.p)
	dock.mark_hint(key)

# 다음에 보여 줄 정답 칸 [줄 번호, 몇째]. 없으면 null (스토리·도전 모드 공통)
#  이미 보여 준 칸과 지금 맞게 놓은 칸은 빼고, 바로 앞 시도에서 맞혔던 칸은 다른 칸이 없을 때만 줌
func next_hint() -> Variant:
	var known: Variant = null
	for ti in map.sol.size():
		for si in map.sol[ti].size():
			var s: Dictionary = map.sol[ti][si]
			if hint_list.has([ti, si]) or hint_matches(s):
				continue
			if not was_right(s, pre_push.get("doms", [])):
				return [ti, si]
			if known == null:
				known = [ti, si]
	return known

func was_right(s: Dictionary, tried: Array) -> bool:
	return right_cells(tried).has(Vector2i(s.x, s.y))

func stage_skip_ready() -> bool:
	return mode == "stage" and not passed(level) and lv_stat(level).fails >= STAGE_SKIP_FAILS and level + 1 < Rules.LEVELS.size()

func stage_hint_price() -> int:
	return 0 if hint_list.is_empty() else STAGE_HINT_STARS

func can_pay_stage_hint() -> bool:
	return challenge_stars >= stage_hint_price()

# 도미노를 놓는 중에 메뉴에서 쓰는 힌트: 도전 모드처럼 못 맞힌 칸 하나를 반투명 도미노로 보여 주기만 함 (대신 놓지 않음)
func ask_stage_hint() -> void:
	if mode != "stage" or phase != "place" or modal.visible: return
	var nxt: Variant = next_hint()
	if nxt == null: return say("더 볼 힌트 없음")
	if not can_pay_stage_hint(): return say("도전 모드에서 별 획득")
	var price := stage_hint_price()
	var warn: bool = price == 0 and not cleared(level) and not fails.get(level,false)
	var prompt := HintPrompt.new()
	var target_level := level
	var confirm := func():
		if popup != prompt: return
		close_modal()
		if mode != "stage" or phase != "place" or level != target_level: return
		if price != stage_hint_price() or not can_pay_stage_hint() or next_hint() != nxt: return
		give_stage_hint(nxt)
	modal_panel.hide()
	popup = prompt
	modal.get_child(1).add_child(prompt)
	prompt.present(self,price,warn,confirm)
	modal.show()

func give_stage_hint(nxt: Array) -> void:
	var had_failed: bool = fails.get(level, false)
	var price := stage_hint_price()
	hint_list.append(nxt)
	stage_hints[level] = hint_list
	challenge_stars -= price
	if not cleared(level):
		fails[level] = true
	if write_save() != OK:   # 저장이 안 되면 별도 힌트도 없던 일로
		challenge_stars += price
		if not had_failed:
			fails.erase(level)
		hint_list.pop_back()
		say("저장 실패 · 도전 별 사용 취소")
		return ui()
	record.hints = int(record.get("hints", 0)) + 1
	reveal_new_hint(nxt)

func skip_stage(point: Vector2) -> void:
	var next := level + 1
	var following := Rules.group_of(next)
	var was_open := theme_open(following)
	skipped[level] = true
	write_save()
	if following == Rules.group_of(level):
		return enter_next_stage(next, point)
	if not was_open:
		pending_theme = following
	show_screen("themes")

func buy_hint() -> void:
	if mode != "challenge" or phase != "place":
		return
	var nxt: Variant = next_hint()
	if nxt == null:
		return say("더 볼 힌트 없음")
	var cost := RelicRules.price(relics,run,"book",HINT_COST)
	if coins < cost:
		return say(tr("코인 부족 (힌트 %d)") % HINT_COST)
	coins -= cost
	if cost == 0:
		RelicRules.consume(run,"book")
		rail.notify_effect("book","무료 힌트")
	hint_list.append(nxt)
	run.hints += 1
	if visit_on: record.hints += 1
	save_run("stage")
	reveal_new_hint(nxt)

func reveal_new_hint(nxt: Array) -> void:
	hint_burst = HintBurst.new(nxt)
	show_hint()
	update_hints()
	sfx.play("hint")
	var piece: Dictionary = map.sol[nxt[0]][nxt[1]].p
	var note := tr("힌트   ·   ") + Rules.pname(piece)
	if mode == "challenge": note += tr(" · 잔액 %d코인") % coins
	say(note)
	ui()
	dock.reveal_hint(pk(piece))

func show_hint() -> void:
	board.sol_only = hint_list.duplicate()
	show_sol = true
	board.show_solution(true)

# 도전 랭킹 창: 도전 결과에서 엶 (모드 고르기에서는 도전 모드 창 안에 순위가 있음)
func open_rank() -> void:
	if modal.visible or tr_t0 >= 0: return
	if title.visible: finish_mode_entry()
	remove_popup()
	modal_panel.hide()
	var panel := preload("res://rank_panel.gd").new()
	popup = panel
	modal.get_child(1).add_child(panel)
	panel.present(self)
	modal.move_to_front()   # 도전 결과 창보다 위로
	modal.show()

# 처음 한 번은 시작 방법과 닉네임을 정하고 들어감
func start_game() -> void:
	if modal.visible or tr_t0 >= 0: return
	var enter := func():
		close_modal()
		go(func(): show_screen("intro"), "gate")
	if agreed(): enter.call()
	else: ask_terms(enter, enter)

# ----- 이용 규칙·신고·차단 (구글 플레이: 남에게 보이는 글과 맵이 있으면 필요) -----
# 규칙이 크게 바뀌면 TERMS 를 1 올림 → 모두에게 다시 물어봄
const TERMS := 1
const TERMS_URL := "https://stubborn-donkey.github.io/terms/domino-mate/"

func agreed() -> bool:
	return test_session or account.me.terms >= TERMS

# 동의하지 않아도 게임은 할 수 있고, 순위와 맵만 올라가지 않음
func ask_terms(yes: Callable, later: Callable) -> void:
	show_modal("이용 규칙", "순위와 공개한 맵은 모두에게 보임\n욕설·음란물·비방·개인정보 금지\n어기면 닉네임과 맵 삭제", [["동의", func():
		account.me.terms = TERMS
		account.save()
		close_modal()
		yes.call()], ["규칙 보기", func(): OS.shell_open(TERMS_URL)], ["나중에", later]])

# 순위표에서 누른 사람. back = 보던 순위표 다시 열기
func about_user(row: Dictionary, back: Callable) -> void:
	var again := func():
		close_modal()
		back.call()
	var set_block := func(on: bool):
		account.block(row.uid, on)
		again.call()
	if account.me.blocked.has(row.uid):
		return show_modal("차단한 사용자", "닉네임과 맵을 숨기는 중", [["확인", again], ["차단 해제", set_block.bind(false)]])
	show_modal(account.name_text(row.name), "나쁜 닉네임은 신고\n차단하면 닉네임과 맵 숨김", [["취소", again], ["차단", set_block.bind(true)], ["신고", func():
		show_modal("닉네임 신고", "보내는 중", [])
		var ok: bool = await arena.online.report_user(row.uid)
		show_modal("닉네임 신고", "신고 완료" if ok else "서버 연결 실패 · 다시 시도", [["확인", again]])]])

func ask_unblock() -> void:
	var again := func():
		close_modal()
		open_account("account")
	show_modal("차단 해제", tr("차단한 사용자 %d명 모두 다시 보기") % account.me.blocked.size(), [["취소", again], ["차단 해제", func():
		for uid in account.me.blocked.keys(): account.block(uid, false)
		again.call()]])

# 처음 켰을 때: "게임 시작" 줄에 로그인 단추가 먼저 있고, 닉네임을 정하면 원래 단추들로 바뀜.
# 그래야 되찾은 꾸미기와 진행이 시작 화면부터 맞음
func welcome() -> void:
	if screen != "menu" or not title.visible: return
	var ready_to_play: bool = test_session or account.me.ready
	for b in home_buttons: b.visible = ready_to_play
	var asks: bool = not ready_to_play and not account.me.google and account.can_google()
	var resting: bool = account.state in ["idle", "error"]
	if asks and not login_box.visible: account.prepare_google()
	login_box.visible = not ready_to_play and (asks or not resting)
	for b in login_buttons: b.visible = resting
	login_cancel.visible = account.state == "google"
	login_note.text = {google = "구글 로그인 창에서 계정 선택", busy = "잠시 대기", error = "로그인 실패 · 다시 시도"}.get(account.state, "")
	login_note.add_theme_color_override("font_color", Color("#ff9d84" if account.state == "error" else "#8ffadc"))
	# 구글로 들어왔거나 로그인을 못 쓰는 곳이면 바로 닉네임
	if not ready_to_play and not asks and resting and logo_layer == null and tr_t0 < 0 and not modal.visible: open_account("name")

func build_login_row() -> void:
	login_box = Control.new()
	login_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	login_box.visible = false
	title_stage.add_child(login_box)
	var google := menu_btn("구글로 시작", false, func(): account.google_login(), login_box)
	google.position = Vector2(50, 212)
	var guest := menu_btn("로그인 없이 시작", true, open_account.bind("name"), login_box)
	guest.position = Vector2(244, 212)
	login_cancel = menu_btn("취소", true, func(): account.cancel_google(), login_box)
	login_cancel.position = Vector2(150, 212)
	login_buttons = [google, guest]
	for b in [google, guest, login_cancel]:
		b.size = Vector2(186 if b != login_cancel else 180, 48)
		b.draw.connect(CourtArt.trim.bind(b, b == google))
		b.add_theme_font_override("font", font_bold)
	login_note = Label.new()
	login_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	login_note.position = Vector2(0, 196)
	login_note.size = Vector2(480, 16)
	login_note.add_theme_font_override("font", font_bold)
	login_note.add_theme_font_size_override("font_size", 12)
	login_note.add_theme_color_override("font_outline_color", Color("#18101d"))
	login_note.add_theme_constant_override("outline_size", 4)
	login_box.add_child(login_note)

func open_account(page: String, after := Callable()) -> void:
	if modal.visible or tr_t0 >= 0: return
	remove_popup()
	modal_panel.hide()
	var panel := AccountPanel.new()
	popup = panel
	modal.get_child(1).add_child(panel)
	panel.present(self, page, after)
	modal.move_to_front()
	modal.show()

func has_run_save() -> bool:
	return not test_run_data.is_empty() if test_session else FileAccess.file_exists(RUN_PATH)

func read_run_save() -> Dictionary:
	var r := {ok=has_run_save(),old=false,body=test_run_data} if test_session else SafeFile.read(RUN_PATH)
	var d = null
	if r.ok:
		# 예전 파일은 내용 앞에 길이 4바이트가 더 있음
		d = bytes_to_var(r.body.slice(4) if r.old else r.body)
	if not d is Dictionary or not d.has_all(["kind","stage","hp","max_hp","coins","relics","run","uid","hand","map"]):
		return {}
	if d.kind not in ["pushed","stage","between"] or not d.relics is Dictionary or not d.run is Dictionary:
		return {}
	if not d.map is Dictionary or not d.map.has_all(["sol","cells","doms","enemies"]) or not d.hand is Array:
		return {}
	return d

# 미리보기와 실제 차감은 같은 저장 기록과 계산식을 쓴다.
static func resume_price(d: Dictionary) -> Dictionary:
	if d.kind != "pushed":
		return {coins=0,free=false}
	var price := RelicRules.price(d.relics,d.run,"hourglass",RETRY_COST)
	return {coins=mini(d.coins,price),free=price==0}

# ----- 메이트 아레나(맵 만들기와 코드로 주고받기)와 위클리 메이트 -----
# 스토리 모드의 마지막 판을 깨면 둘 다 열림 (중간에 건너뛴 판이 있어도 됨). 게임 주인에게는 처음부터 열려 있음
func more_modes() -> bool:
	return is_dev() or cleared(Rules.theme_levels(Rules.THEME_ORDER[-1])[-1])

func locked_mode(name_: String, about: String) -> bool:
	if more_modes(): return false
	show_modal(name_, tr(about) + "\n" + tr("스토리 모드를 끝까지 깨면 열림"), [["확인", close_modal]])
	return true

# 마지막 판을 깬 결과 창에서 모드 고르기로 감. 처음 깼으면 새로 열린 모드를 알려 줌
var modes_opened := false
func leave_last_stage() -> void:
	show_screen("modes")
	if not modes_opened: return
	modes_opened = false
	finish_mode_entry()
	show_modal("새 모드 열림", "메이트 아레나\n위클리 메이트", [["확인", close_modal]])

const Arena = preload("res://arena.gd")
var arena: Arena

# 위클리 메이트: 순위 창에서 이번 주 맵을 시작함
func open_daily() -> void:
	if modal.visible or tr_t0 >= 0: return
	finish_mode_entry()
	if locked_mode("위클리 메이트", "매주 새 맵에서 총점을 겨루는 곳"): return
	open_weekly()

func open_weekly(week := -1) -> void:
	arena.weekly.roll()
	arena.weekly.pull()
	remove_popup()
	modal_panel.hide()
	var panel := preload("res://weekly_panel.gd").new()
	popup = panel
	modal.get_child(1).add_child(panel)
	panel.present(self, week)
	modal.move_to_front()
	modal.show()

func show_popup(panel: Control) -> void:
	remove_popup()
	modal_panel.hide()
	popup = panel
	modal.get_child(1).add_child(panel)
	modal.move_to_front()
	modal.show()

# 명예의 전당: 끝난 주의 1위들
func open_hall() -> void:
	var panel := preload("res://hall_panel.gd").new()
	show_popup(panel)
	panel.present(self)

func open_win(win: Dictionary) -> void:
	weekly_rank.tell()
	var panel := preload("res://win_panel.gd").new()
	show_popup(panel)
	panel.present(self, win)

func open_arena() -> void:
	if modal.visible or tr_t0 >= 0: return
	finish_mode_entry()
	if locked_mode("메이트 아레나", "서로 만든 맵에 도전하는 곳"): return
	var enter := func(): go(func(): show_screen("arena"))
	if mode_briefed.has("arena"):
		enter.call()
	else:
		arena.guide(enter)

# 도전 모드 창: 하던 도전·내 기록·랭킹을 보고 시작함
func open_challenge() -> void:
	if modal.visible or tr_t0 >= 0: return
	finish_mode_entry()
	show_challenge()

func show_challenge() -> void:
	var panel := preload("res://challenge_panel.gd").new()
	show_popup(panel)
	panel.present(self)

func clear_run_save() -> void:
	if test_session:
		test_run_data.clear()
	elif has_run_save():
		DirAccess.remove_absolute(RUN_PATH)

func resume_run(d: Dictionary = {}) -> void:
	if d.is_empty(): d = read_run_save()
	if d.is_empty(): return
	var cost := resume_price(d)
	mode = "challenge"
	title.visible = false
	screen = ""
	close_modal()
	stage = d.stage
	hp = d.hp
	max_hp = d.max_hp
	coins = d.coins
	relics = d.relics
	run = ChallengeScore.restore(d.run)
	if not run.has("star_id"): run.star_id = str(Time.get_unix_time_from_system(), "-", randi())
	if run.star_id == last_star_run:
		run.stars = last_star_count
	uid = d.uid
	hand = d.hand.duplicate(true)
	map = d.map.duplicate(true)
	if d.kind == "between":
		phase = "result"
		anim = null
		res_panel.visible = false
		board.build_terrain(map)
		board.build_dynamic()
		board.build_trail([])
		settle_board()
		ui()
		return gacha("free")
	for t in map.sol:
		for x in t:
			if x.pi >= 0:   # -1 = 가방에 없는 도미노 (도전 2바퀴부터)
				x.p = hand[x.pi]
	var note := stage_name() + tr(" 이어하기")
	if d.kind == "pushed":
		# 민 뒤에 껐다 켜면 다시 하기와 같음: 다시 하기 값을 냄 (모자라면 있는 만큼)
		var c: int = cost.coins
		if cost.free: RelicRules.consume(run,"hourglass")
		coins -= c
		run.retries += 1
		note += tr(", 코인 -%d") % c if c > 0 else tr(", 무료 재도전")
	tele_board_start({saved=d})
	begin_map(note, d.get("hint", []), d.get("try_ms",0.0) if d.kind == "stage" else 0.0)
	if not hint_list.is_empty():
		show_hint()

# 새 도전: 킹이 닉네임을 부르는 동안 뒤에서 첫 판을 준비함
func call_challenger() -> void:
	boss_entry = preload("res://challenge_entry.gd").new()
	add_child(boss_entry)
	boss_entry.begin(self)
	new_run()

func new_run(start := true) -> void:
	tele_visit_end("menu")
	if tele and has_run_save():
		var saved := read_run_save()
		if saved.has("record"):
			if saved.has("unfinished"):
				BoardRecord.attempt(saved.record,int(saved.try_ms/1000.0),saved.unfinished,false)
			tele.log_event("board", saved.record)
	ui_last_coins = -1
	ui_last_hp = -1
	clear_run_save()
	mode = "challenge"
	run = ChallengeScore.new_run()
	run.star_id = str(Time.get_unix_time_from_system(), "-", randi())
	title.visible = false
	screen = ""
	hp = 5
	max_hp = 5
	coins = 0
	stage = 1
	hand = []
	relics = {}
	if dev_on:   # 개발자 모드에서 고른 유물은 새 도전에도 처음부터 가짐
		for k in dev_relics:
			run.practice = true
			relics[k] = 1
			RelicRules.acquired(run, k)
	uid = 0
	for p in [["n", ""], ["n", ""], ["n", ""], ["n", ""], ["n", "fire"], ["n", "water"], ["n", "elec"], ["big", ""], ["split", ""]]:
		add_piece(p[0], p[1])
	if start:
		start_stage()

# ----- 도전 모드는 끝없이: 9판(8판 + 보스)이 한 바퀴, 보스를 잡으면 다음 바퀴로 -----
#  stage 는 계속 올라가는 판 번호(1, 2, ... 10, 11 ...). 바퀴가 돌수록 판이 넓어지고 적이 세짐
func slot() -> int:   # 바퀴 안에서 몇째 판인지 (1~9, 9 = 보스)
	return (stage - 1) % 9 + 1

@warning_ignore("integer_division")
func lap() -> int:    # 몇째 바퀴인지 (0부터)
	return (stage - 1) / 9

func is_boss() -> bool:
	return slot() == 9

func stage_name(st: int = stage) -> String:
	if st == 9:
		return "BOSS"
	return "STAGE %d" % st + (" BOSS" if (st - 1) % 9 == 8 else "")

func sel_p():
	for p in hand:
		if pk(p) == sel_key:
			return p
	return null

# 표식은 맵과 함께 저장하여 다시하기와 이어하기에서 다시 추첨하지 않는다.
const BOSS_STAR_STAGE := 9   # 첫 바퀴 보스를 처치하면 도전 별 1개 확정 (12-24 사용자)

func mark_challenge_star() -> void:
	if run.practice or run.get("stars", 0) >= 2 or map.enemies.is_empty(): return
	if stage == BOSS_STAR_STAGE:   # 추첨 없이 보스에게 별 표시
		for e in map.enemies:
			if e.type == "boss": e["star_target"] = true
		return
	if run.get("star_roll_stage", 0) == stage:
		if run.get("star_roll", false): map.enemies.pick_random()["star_target"] = true
		return
	run.star_roll_stage = stage
	var chance := 0.005 if stage <= 8 else minf(0.25, 0.05 + (stage-9)*0.01)
	run.star_roll = randf() < chance
	if run.star_roll:
		map.enemies.pick_random()["star_target"] = true

func wins_challenge_star() -> bool:
	if mode != "challenge" or run.practice or run.get("stars", 0) >= 2: return false
	var id: String = run.get("star_id", "")
	if id.is_empty() or (id == last_star_run and stage <= last_star_stage): return false
	if stage == BOSS_STAR_STAGE:   # 졸개가 남아도 보스만 쓰러뜨리면 받음
		return map.enemies.any(func(e): return e.type == "boss" and e.get("dead", false))
	return kills == map.enemies.size() and map.enemies.any(func(e): return e.get("star_target", false) and e.get("dead", false))

func award_challenge_star() -> void:
	if not wins_challenge_star(): return
	var id: String = run.star_id
	last_star_run = id
	last_star_stage = stage
	last_star_count = run.get("stars", 0) + 1
	run.stars = last_star_count
	challenge_stars += 1
	stars_earned += 1
	if write_save() != OK: say("도전 별 저장 실패")

# 웹에서도 작업 스레드 없이 후보 단위로 양보한다. 한 후보의 검증은 중단하지 않는다.
var generating := false

func start_stage() -> void:
	if generating: return
	stall_watch.mark(self,"next_challenge","c%d" % stage)
	tele_visit_end("next")
	var note := ""
	# 새 맵에서만 구매 횟수를 초기화한다. 다시하기와 이어하기는 이 함수를 거치지 않는다.
	run.shop_draws = 0
	var th: String = Rules.STAGES[slot() - 1].th
	var te: String = Rules.THE.get(th, "")
	if te != "" and not hand.any(func(p): return p.el == te):
		add_piece("n", te)
		note += tr(" %s 테마: %s 도미노 1개 받음") % [tr(Rules.TNAME[th]), tr(Rules.EL[te].n)]
	sort_hand()
	var need := Rules.need_curve(stage)
	var map_seed := randi()
	stall_watch.mark(self,"generate","c%d" % stage)
	seed(map_seed)
	if is_inside_tree(): clear_board_input()
	generating = true
	var made := await make_map(need)
	generating = false
	if made.is_empty():
		push_error("No challenge board for seed %d" % map_seed)
		if is_inside_tree(): show_screen("modes")
		return
	map = made
	mark_challenge_star()
	tele_board_start({need=need,seed=map_seed})
	var bs = null
	for e in map.enemies:
		if e.type == "boss":
			bs = e
	if bs:
		var names := []
		for x in bs.cyc:
			names.append(tr(Rules.EL[x].n))
		begin_map((tr("%d바퀴 ") % (lap() + 1) if lap() > 0 else "") + tr("보스 등장! 체력 %d, 약점이 %s 순서로 바뀜%s") % [bs.hp, "→".join(names), note])
	else:
		begin_map((stage_name() + " " + note).strip_edges())   # 판 번호만 잠깐 (테마 설명 글은 뺌)

# 도전 맵 만들기. 금방 끝나면 바로 돌려주고, 오래 걸리면 체스판 전환으로 화면을 덮고 로딩 그림을 보여 줌
const MAKE_SLICE := 8   # 이만큼(ms) 만들 때마다 화면을 한 번 그림
var make_t := 0

func make_map(need: int) -> Dictionary:
	if is_inside_tree() and stage > 1 and not OS.get_cmdline_user_args().has("--demo"):
		make_t = Time.get_ticks_msec()
		Rules.breath = make_breath
	var made: Dictionary = await Rules.gen_slow(slot(), hand, relics, lap(), need)
	Rules.breath = Callable()
	if not is_inside_tree():
		return made
	while tr_hold and tr_hold_ms <= 0.0:   # 다 덮이기 전에 새 판이 비치지 않게
		await get_tree().process_frame
	tr_hold = false
	view3d.visible = true
	return made

func make_breath() -> void:
	if Time.get_ticks_msec() - make_t < MAKE_SLICE:
		return
	if not tr_hold:
		tr_hold = true
		tr_hold_ms = 0.0
		if tr_t0 < 0:
			go(func(): pass)
		elif clock - tr_t0 > tr_cover:   # 다른 전환이 막 다 덮은 참이면 덮은 채로 멈춤
			tr_t0 = clock - tr_cover
	await get_tree().process_frame
	make_t = Time.get_ticks_msec()

# 스토리 모드: 정해진 맵과 정해진 가방으로 시작
const StageArrival = preload("res://stage_arrival.gd")
var arrival: StageArrival
var boss_entry: CanvasLayer
var story: Control
var story_seen := false
var mode_briefed := {}

const StoryFilm = preload("res://story_film.gd")

func open_first_level() -> void:
	story_seen = true
	if write_save() != OK: push_warning("Failed to persist prologue")
	play_story("first", start_level.bind(0))

func play_story(key: String, after := Callable()) -> void:
	story = StoryFilm.new()
	ui_root.add_child(story)
	story.begin(self,key,after)

# 가이드의 스토리 갈래에서 다시 봄. 끝나면 보던 가이드가 그대로 보임
func replay_story(key: String) -> void:
	if story == null and story_open(key): play_story(key)

func story_open(key: String) -> bool:
	if key == "first": return true
	if key == "ending": return cleared(Rules.LEVELS.size()-1)
	return memories_seen.has(key)

func play_gate(key: String) -> void:
	gate_memory = StoryFilm.new()
	ui_root.add_child(gate_memory)
	gate_memory.begin(self,key,func(): enter_levels(theme_ring.picture(theme_ring.front())))

func clear_film(i: int) -> String:
	if i == Rules.LEVELS.size()-1: return "ending"
	var following := Rules.group_of(i+1)
	if following == Rules.group_of(i) or memories_seen.has(following): return ""
	return following

func enter_stage(i: int, icon: Control = null) -> void:
	mate_caption.message = ""
	if boss_entry != null or story != null: return
	if i == 0 and not story_seen and not cleared(i):
		if icon: go(open_first_level, "piece")
		else: open_first_level()
		return
	if Rules.LEVELS[i].get("kind","") in ["mid","boss"]:
		boss_entry = preload("res://boss_entry.gd").new()
		add_child(boss_entry)
		boss_entry.begin(self,i,icon)
	elif icon:
		go(func(): arrive_level(i, .22), "piece")
	else:
		arrive_level(i)

func arrive_level(i: int, delay := 0.) -> void:
	start_level(i)
	dock_t = 1.
	board.update_frame(1e9,false,clock/1000.)
	arrival = StageArrival.new(board,delay)
	dock.hide()
	overlay.queue_redraw()

func finish_arrival() -> void:
	if not arrival: return
	arrival.finish()
	arrival = null
	dock.position.y = get_viewport().get_visible_rect().size.y - DOCK_H
	dock.show()
	overlay.queue_redraw()
	greet_player()

# 스토리 모드: 테마마다 처음 들어간 판에서 닉네임을 한 번 부름
const GREETINGS := {
	tutorial = "「%s, 첫 도미노를 부탁해」",
	normal = "「%s, 성문을 열자」",
	pond = "「%s, 물길을 따라가자」",
	elec = "「%s, 불빛을 이어 줘」",
	lava = "「%s, 용암 너머로 가자」",
	mix = "「%s, 이제 왕궁이야」",
}
var greeted := {}

func greet_player() -> void:
	var th: String = Rules.LEVELS[level].get("th", "")
	if mode != "stage" or phase != "place" or title.visible or greeted.has(th) or not GREETINGS.has(th): return
	greeted[th] = true
	say(tr(GREETINGS[th]) % account.call_name())

# ----- 스테이지에서 놓던 배치 저장 -----
#  도미노를 놓거나 돌리거나 회수할 때마다 기억하고, 손을 멈춘 0.5초 뒤나 앱이 뒤로 갈 때 파일에 씀
#  판이 끝나거나 다시 하기를 누르면 지움. 별 기록(save.cfg)과는 파일을 따로 둬서 서로 영향을 주지 않음
const DRAFT_PATH := "user://stage_draft.bin"
var drafts := {}          # 판 이름표 → {sign = 판 모양, doms = [[x, y, 방향, 종류, 속성], ...]}
var draft_due := -1.0     # 파일에 쓸 시각 (없으면 -1)
var draft_sign := 0       # 지금 판의 모양. 업데이트로 판이 바뀌면 옛 배치를 쓰지 않으려고 비교

func load_drafts() -> void:
	drafts = {}
	if test_session:
		return
	var r := SafeFile.read(DRAFT_PATH)
	var saved = bytes_to_var(r.body) if r.ok and not r.old else null
	if saved is Dictionary:
		drafts = saved

func note_draft() -> void:
	if mode != "stage" or phase != "place":
		return
	var mine := layout_rows(map.doms)
	if mine.is_empty():
		drafts.erase(Rules.level_id(level))
	else:
		drafts[Rules.level_id(level)] = {sign = draft_sign, doms = mine}
	draft_due = clock + 500.0

func drop_draft() -> void:
	if mode == "stage" and drafts.erase(Rules.level_id(level)):
		draft_due = clock

func flush_drafts() -> void:
	if draft_due < 0.0:
		return
	draft_due = -1.0
	if not test_session:
		SafeFile.write(DRAFT_PATH, var_to_bytes(drafts))

# 적어 둔 배치 [x, y, 방향, 종류, 속성] 들을 판에 다시 놓고 놓은 개수를 돌려줌. 가방에 없는 도미노나 겹치는 칸은 건너뜀
func place_rows(rows: Array) -> int:
	var count := 0
	for row in rows:
		var k := hand.find_custom(func(p): return p.k == row[3] and p.el == row[4])
		if k < 0 or dom_at(row[0], row[1]) != null:
			continue
		map.doms.append({x = row[0], y = row[1], dir = row[2], p = hand[k]})
		hand.remove_at(k)
		count += 1
	return count

# 내가 놓은 도미노만 적어 둠 (회색 고정 도미노 제외)
static func layout_rows(doms: Array) -> Array:
	var rows := []
	for d in doms:
		if not d.get("fixed", false):
			rows.append([d.x, d.y, int(d.dir), d.p.k, d.p.el])
	return rows

# 저장된 배치를 판에 다시 놓음
func restore_draft() -> void:
	draft_sign = str(map.W, map.H, map.cells, map.enemies, map.balls).hash()
	var saved = drafts.get(Rules.level_id(level))
	if not saved is Dictionary or saved.get("sign") != draft_sign:
		return
	var count := place_rows(saved.doms)
	if count == 0:
		return
	first_light_pending = false
	board.build_dynamic()
	settle_board()
	say("놓던 배치 이어하기")
	ui()

func start_level(i: int) -> void:
	stall_watch.mark(self,"next_level",Rules.level_id(i))
	tele_visit_end("menu")
	mode = "stage"
	level = i
	tries = 0
	title.visible = false
	screen = ""
	close_modal()
	relics = {}
	hand = Rules.level_hand(i)
	uid = hand.size()
	if not level_cache.has(i):
		level_cache[i] = Rules.gen_level(i)
	map = level_cache[i].duplicate(true)
	for t in map.sol:
		for x in t:
			if x.pi >= 0:   # -1 = 가방에 없는 도미노 (도전 2바퀴부터)
				x.p = hand[x.pi]
	var L: Dictionary = Rules.LEVELS[i]
	cur_theme = Rules.group_of(i)
	map.stage_boss = L.has("kind")
	map.decor = cur_theme  # 튜토리얼도 바닥 테마와 별개로 구분한다.
	dock.enter_stage(i, groups().size())
	if L.has("lesson"): map.lesson = L.lesson
	if L.has("mechanic"): map.mechanic = L.mechanic
	if cur_theme == "tutorial": set_dir(0)
	# 판이 새로 만들어져 정답 줄 수가 달라졌으면 없는 칸의 힌트는 버림
	var seen_hints: Array = stage_hints.get(i, []).filter(func(h): return h[0] < map.sol.size() and h[1] < map.sol[h[0]].size())
	begin_map("", seen_hints)
	restore_draft()
	if not hint_list.is_empty():
		show_hint()
		ui()
	lv_stat(i).visits += 1
	tele_board_start({})
	# 새 요소가 처음 나오는 판: 한 번만 새 도미노 카드 (이미 깬 판이면 안 띄움)
	var card: String = L.get("card", "")
	if card != "" and not cards_seen.has(card) and not cleared(i) and not OS.get_cmdline_user_args().has("--nocard"):
		show_new_card(card)

const NewCard = preload("res://new_domino_card.gd")
var cards_seen := {}   # 이미 본 새 도미노 카드 (저장됨)
func show_new_card(key: String) -> void:
	cards_seen[key] = true
	write_save()
	remove_popup()
	modal_panel.hide()
	var c := NewCard.new()
	popup = c
	modal.get_child(1).add_child(c)
	c.setup_card(self, key, close_modal)
	modal.show()

# ----- 플레이 기록 (Firebase로 보내서 어디서 막히고 얼마나 걸렸는지 분석) -----
#  시간은 "플레이 시계"로 잼: 판 위에서 놓기·연출 중일 때만 흐르고,
#  앱이 뒤로 숨겨졌을 때, 메뉴·일시정지 창이 열렸을 때, 다시보기, 결과 화면에서는 멈춤
var play_away := false   # 앱이 뒤로 숨겨짐 (홈 버튼·전화 등)
var replaying := false   # 다시보기 중
var try_ms := 0.0        # 이번 시도(판 시작 또는 다시 하기부터) 플레이 시간
var visit_ms := 0.0      # 이번에 판에 들어와서 지금까지 (다시 하기 포함)
const BoardRecord = preload("res://board_record.gd")
const STAGE_RECORD := "user://stage_record.bin"
var record := {}
var visit_on := false
var attempt_done := false
var push_try_sec := 0
var pushed_this_try := false
var lv_stats := {}

func lv_stat(i: int) -> Dictionary:
	if not lv_stats.has(i):
		lv_stats[i] = {}
	var st: Dictionary = lv_stats[i]
	st.merge({sec = 0.0, visits = 0, pushes = 0, retries = 0, fails = 0, clear_sec = -1, clear_pushes = -1, best_sec = -1})
	return st

func play_clock_on() -> bool:
	return visit_on and clock_running()

func clock_running() -> bool:
	return not arrival and screen == "" and not play_away and not paused and not replaying \
		and not side_open and not help.visible and stage_result == null and phase in ["place", "anim"]

func tick_play_clock(delta: float) -> void:
	if not play_clock_on():
		return
	try_ms += delta * 1000.0
	visit_ms += delta * 1000.0
	if mode == "stage":
		lv_stat(level).sec += delta
	else:
		run.sec = float(run.get("sec", 0.0)) + delta

# 스테이지 방문은 화면을 떠날 때, 도전은 정산할 때 한 번만 전송한다.
func tele_board_start(extra: Dictionary) -> void:
	var saved: Dictionary = extra.get("saved",{})
	visit_on = true
	visit_ms = saved.get("visit_ms",0.0)
	if saved.has("record"):
		record = saved.record.duplicate(true)
		BoardRecord.ensure_history(record)
		if saved.kind == "pushed": record.retries += 1
		record.result = "leave"
		record.remaining = map.enemies.size()
	else:
		record = BoardRecord.start(self,extra)
	if mode == "stage": checkpoint_stage()

func tele_try_start() -> void:
	try_ms = 0.0
	replaying = false
	pushed_this_try = false
	attempt_done = false

func update_record() -> void:
	record.play_sec = int(visit_ms / 1000.0)
	record.dev = record.dev or dev_on
	if record.mode == "challenge":
		record.hp[1] = hp
		record.relics = relics.keys()
		record.practice = run.practice

func tele_push() -> void:
	push_try_sec = int(try_ms / 1000.0)
	pushed_this_try = true
	if mode == "stage": lv_stat(level).pushes += 1
	if mode == "arena": arena.record.push(BoardRecord.layout(map.doms).size())
	if not visit_on: return
	update_record()
	BoardRecord.attempt(record,push_try_sec,BoardRecord.layout(map.doms),true)
	if mode == "stage": checkpoint_stage()

func checkpoint_stage() -> void:
	if test_session or not visit_on or record.mode != "stage" or not tele.enabled: return
	update_record()
	var pending := record.duplicate(true)
	if not attempt_done and not pushed_this_try:
		BoardRecord.attempt(pending,int(try_ms/1000.0),BoardRecord.layout(map.doms),false)
	SafeFile.write(STAGE_RECORD,var_to_bytes(pending))

func recover_stage_record() -> void:
	if test_session or not tele.enabled or not FileAccess.file_exists(STAGE_RECORD): return
	var saved := SafeFile.read(STAGE_RECORD)
	if saved.ok:
		var pending = bytes_to_var(saved.body)
		if pending is Dictionary and pending.has("board_id"):
			tele.log_event("board",pending)
	DirAccess.remove_absolute(STAGE_RECORD)

func finish_record() -> void:
	if not visit_on: return
	update_record()
	visit_on = false
	tele.log_event("board",record)
	if not test_session and record.mode == "stage" and FileAccess.file_exists(STAGE_RECORD):
		DirAccess.remove_absolute(STAGE_RECORD)
	record = {}

func tele_visit_end(reason: String) -> void:
	if arena: arena.record.finish()
	if not visit_on: return
	if record.mode == "challenge" and reason == "menu":
		save_play_time()
		visit_on = false
		return
	if not attempt_done and not pushed_this_try:
		BoardRecord.attempt(record,int(try_ms/1000.0),BoardRecord.layout(map.doms),false)
	finish_record()
	if mode == "stage": write_save()

func save_play_time() -> void:
	if mode == "stage":
		checkpoint_stage()
		write_save()
	elif visit_on:
		save_run("pushed" if pushed_this_try else "stage")

func log_level_end(alive_n: int) -> void:
	if attempt_done or not visit_on: return
	attempt_done = true
	var seconds := push_try_sec if pushed_this_try else int(try_ms/1000.0)
	if not pushed_this_try:
		BoardRecord.attempt(record,seconds,BoardRecord.layout(map.doms),false)
	BoardRecord.resolve(record,alive_n,pushed_this_try)
	if mode == "stage":
		var st := lv_stat(level)
		if alive_n > 0: st.fails += 1
		elif st.best_sec < 0 or seconds < st.best_sec: st.best_sec = seconds
		checkpoint_stage()
	else:
		save_run("pushed" if pushed_this_try else "stage")

func log_first_clear() -> void:
	var st := lv_stat(level)
	if st.clear_sec >= 0: return
	st.clear_sec = int(st.sec)
	st.clear_pushes = st.pushes

# 정답에 쓰인 내 도미노 수 (별 목표)
func par() -> int:
	var n := 0
	for t in map.get("sol", []):
		n += t.size()
	return n

# 결과창이나 다른 앱이 손을 뗀 이벤트를 받아도 이전 판의 카메라 조작을 이어가지 않는다.
func clear_board_input() -> void:
	rdrag = null
	down = null
	drag_dir = null
	hover = null
	inspect_e = null
	gesture = null
	gesture_lock = false
	touches.clear()
	if is_instance_valid(board) and board.is_node_ready():
		board.set_ghost(null, 0, null)

# 맵을 화면에 올리고 배치를 시작
func begin_map(text: String, saved_hints: Array = [], elapsed_ms := 0.0) -> void:
	finish_arrival()
	stall_watch.mark(self,"build_board")
	clear_board_input()
	close_stage_result()
	cam_man = null
	kills = 0
	phase = "place"
	first_light_pending = mode == "stage" and level == 0 and tries == 0 and map.doms.is_empty() and not cleared(0)
	show_sol = false
	anim = null
	res_panel.visible = false
	snap = {map = map.duplicate(true), hand = hand.duplicate(true), coins = coins}
	tele_try_start()
	try_ms = elapsed_ms
	hint_burst = null
	hint_list = saved_hints
	pre_push = {}   # 앞 판에서 민 배치가 이 판의 힌트에 섞이지 않게
	board.sol_only = []
	save_run("stage")
	board.build_terrain(map)
	board.build_dynamic()
	board.build_trail([])
	board.show_solution(false)
	snap_camera()
	settle_board()
	if mode == "challenge" and map.enemies.any(func(e): return e.get("star_target", false)):
		text = "보스를 처치하면 도전 별 +1" if stage == BOSS_STAR_STAGE else "별이 붙은 말을 포함해 모두 처치하면 도전 별 +1"
	say(text)
	ui()

# 새로 만든 말과 도미노는 판 구석(0,0)에 모여 있다가 다음 화면 갱신 때 제자리로 감.
#  보상 카드를 고른 직후처럼 갱신이 끝난 뒤에 판을 만들면 구석에 겹친 모습이 한 번 보여서, 만들자마자 자리를 잡음
func settle_board() -> void:
	board.update_frame(1e9, false, clock / 1000.0)
	board.apply_camera(get_viewport().get_visible_rect().size)
	overlay.queue_redraw()

func reset_stage() -> void:
	mate_caption.message = ""
	drop_draft()
	hint_burst = null
	finish_arrival()
	clear_board_input()
	sfx.play("retry")
	close_stage_result()
	map = snap.map.duplicate(true)
	hand = snap.hand.duplicate(true)
	tele_try_start()
	# 코인은 되돌리지 않음: 판 중에 뽑은 캡슐은 가챠라서 그대로 남고, 쓴 코인도 그대로 빠져 있음
	for t in map.sol:
		for x in t:
			if x.pi >= 0:   # -1 = 가방에 없는 도미노 (도전 2바퀴부터)
				x.p = hand[x.pi]
	kills = 0
	phase = "place"
	anim = null
	res_panel.visible = false
	board.build_terrain(map)
	board.build_dynamic()
	board.build_trail([])
	settle_board()
	if mode == "stage":
		if cur_theme == "tutorial":
			set_dir(0)
			say("")
		else:
			say("처음 상태로 되돌림")
	elif mode == "arena":
		say("처음 상태로 되돌림")
	ui()

# 다시 하기 (스토리 모드는 공짜, 도전 모드는 코인 RETRY_COST개)
#  지금 가진 코인에서 값을 냄. 판 중에 뽑은 캡슐(도미노·유물)은 그대로 가지고 다시 시작
func retry_price() -> int:
	return RelicRules.price(relics, run, "hourglass", RETRY_COST)

func can_retry() -> bool:
	return mode != "challenge" or coins >= retry_price()

func retry() -> void:
	stall_watch.mark(self,"retry")
	if mode == "arena":
		return reset_stage()
	if visit_on:
		if not attempt_done and not pushed_this_try:
			BoardRecord.attempt(record,int(try_ms/1000.0),BoardRecord.layout(map.doms),false)
		record.retries += 1
		record.result = "leave"
		record.remaining = map.enemies.size()
	if mode == "stage":
		tries += 1
		lv_stat(level).retries += 1
		reset_stage()
		if not hint_list.is_empty():
			show_hint()
			ui()
		checkpoint_stage()
		return
	reset_stage()
	var cost := retry_price()
	coins -= cost
	if cost == 0:
		RelicRules.consume(run,"hourglass")
		rail.notify_effect("hourglass","무료 재시도")
	say((tr("처음 상태로, 코인 -%d") % cost if cost else tr("무료 다시 하기")) + tr(" · 잔액 %d코인") % coins)
	run.retries += 1
	save_run("stage")
	if not hint_list.is_empty():
		show_hint()
	ui()

# 이어하기: 다시 하기와 같지만, 방금 민 배치를 그대로 놓아 두어 틀린 곳만 고치면 됨 (값도 다시 하기와 같음)
func retry_kept() -> void:
	var rows := layout_rows(pre_push.get("doms", []))
	retry()
	if place_rows(rows) == 0:
		return
	note_draft()
	board.build_dynamic()
	settle_board()
	if mode == "stage":   # 도전 모드는 코인이 얼마 빠졌는지 알리는 글을 남겨 둠
		say("앞서 놓은 배치 그대로")
	ui()

func dom_at(x: int, y: int):
	for d in map.doms:
		if not d.get("fell", false) and d.x == x and d.y == y:
			return d
	return null

func take_back(d: Dictionary) -> void:
	map.doms.erase(d)
	sfx.play("recall")
	hand.append(d.p)
	sort_hand()
	note_draft()
	sel_key = pk(d.p)
	say(tr("%s 회수") % Rules.pname(d.p))
	board.build_dynamic()
	ui()

func set_dir(d: int) -> void:
	last_dir = d
	if dir_btn:
		dir_btn.text = ["→", "↘", "↓", "↙", "←", "↖", "↑", "↗"][d]

# 못 놓는 칸을 눌렀을 때: 칸에 빨간 X + 낮은 두 음 + 짧은 진동 + 이유 한 줄
func deny(x: int, y: int, why: String) -> void:
	deny_c = Vector2i(x, y)
	deny_t = clock
	sfx.play("blocked", -12.)
	buzz(20, 0.3)
	say(why)

# 칸을 눌렀을 때. dir: null=그냥 누름, 0~3=끈 방향, "rot"=돌리기
func click_cell(x: int, y: int, dir) -> void:
	if hint_burst:
		var target: Dictionary = map.sol[hint_burst.key[0]][hint_burst.key[1]]
		if x == target.x and y == target.y: hint_burst = null
	finish_arrival()
	if phase != "place":
		return
	stall_watch.mark(self,"board_tap")
	var c: Dictionary = map.cells[y * map.W + x]
	var d = dom_at(x, y)
	if d and d.get("fixed", false):
		return deny(x, y, "회색 도미노는 고정, 옮기기·돌리기 불가")
	if d:
		if dir == null:
			take_back(d)
			return
		var next_dir: int = (d.dir + 1) % 8 if typeof(dir) == TYPE_STRING else dir
		if next_dir != d.dir:
			d.dir = next_dir
			note_draft()
			play_ready_cue()
			sfx.play("turn", 0.0, 1.055 if next_dir % 2 == 0 else 1.0)
		set_dir(next_dir)
		return
	if typeof(dir) == TYPE_STRING:
		return
	if dir != null:
		set_dir(dir)
	match c.t:
		"hole": return deny(x, y, "구멍엔 세우기 불가, 2칸 도미노로 넘기")
		"rock": return deny(x, y, "바위 위엔 세우기 불가")
		"water": return deny(x, y, "물칸엔 세우기 불가, 디딤돌 위는 가능")
		"lava": return deny(x, y, "용암칸엔 세우기 불가, 불 연쇄만 건넘")
		"wood": return deny(x, y, "석탄 더미엔 세우기 불가, 불이 닿으면 번짐")
		"mir": return deny(x, y, "반사벽엔 세우기 불가, 구슬만 튕김")
		"door": return deny(x, y, "닫힌 문, 버튼이 눌리면 열림")
		"sw": return deny(x, y, "버튼 위엔 세우기 불가, 쳐서 누르기")
	for e in map.enemies:
		if not e.get("dead", false) and e.x == x and e.y == y:
			return deny(x, y, "적이 있는 칸")
	for b in map.balls:
		if not b.get("gone", false) and b.x == x and b.y == y:
			return deny(x, y, "구슬이 있는 칸")
	var p = sel_p()
	if p == null:
		return say("보관함에 남은 도미노 없음")
	# 노말 테마: 속성 없는 1칸·2칸만 (2칸은 열린 문을 넘을 때 써요)
	if mode != "arena" and map.get("theme", "") == "normal" and (p.k == "split" or p.el != ""):
		return say("봉쇄된 성문에서는 흰색 도미노만 사용")
	if dir == null:
		var ad = auto_dir(x, y)
		if ad != null:
			set_dir(ad)
	map.doms.append({x = x, y = y, dir = last_dir, p = p})
	hand.erase(p)
	note_draft()
	say("")
	sfx.play("place", -5.0, randf_range(0.95, 1.08))
	play_ready_cue()
	buzz(12, 0.4)
	board.build_dynamic()
	board.play_placement(map.doms.size() - 1)
	ui()
	# 목표 수는 별 조건일 뿐이다. 배치 방향이나 정답은 검사하지 않는다.
	if mode == "stage" and (dock.placed == dock.goal_count or hand.is_empty()) and push_ready():
		dock.highlight_push()

# 자동 방향: 이 칸을 칠 도미노가 옆에 있으면 그 연쇄가 이어지는 쪽을 보게 함
#  (내 도미노가 이 칸을 향하고 있으면 같은 방향, 회색 도미노가 붙어 있으면 그 반대쪽)
func auto_dir(x: int, y: int):
	for d in map.doms:
		if d.get("fell", false) or d.get("fixed", false):
			continue
		for t in targets_of(d):
			if t.x == x and t.y == y:
				# Y자는 두 갈래가 45도씩 벌어져 있어서, 이 칸을 치는 갈래 쪽을 봐야 함 (Y자 방향 그대로면 대각선이 됨)
				if d.p.k == "split":
					return Rules.D8.find(Vector2i(x - d.x, y - d.y))
				return d.dir
	for i in 8:
		var n = dom_at(x - Rules.D8[i].x, y - Rules.D8[i].y)
		if n != null and n.get("fixed", false):
			return i
	return null

func push_starts() -> Array:
	return find_push_starts(map)

static func find_push_starts(m: Dictionary) -> Array:
	var a := []
	for i in m.doms.size():
		var d: Dictionary = m.doms[i]
		if not d.get("fell", false) and m.cells[d.y * m.W + d.x].push:
			a.append(i)
	return a

func no_challenge_move() -> bool:
	if mode != "challenge" or coins >= capsule_price(): return false
	if map.doms.any(func(d): return not d.get("fixed", false)): return false
	if map.theme != "normal": return hand.is_empty()
	return not hand.any(func(p): return p.el == "" and p.k != "split")

func try_push() -> void:
	finish_arrival()
	if phase != "place":
		return
	var ds := push_starts()
	if ds.is_empty():
		if no_challenge_move():
			show_modal("도미노 부족", "놓을 도미노가 없어 남은 적의 피해를 받습니다.", [
				["취소",close_modal], ["정산",func():
					close_modal()
					if phase != "place" or not no_challenge_move(): return
					tele_push()
					save_run("pushed")
					end_stage()]])
			return
		# 밀 도미노가 없음: 글만으로는 놓치기 쉬워서, PUSH 버튼을 흔들고 밀기 칸을 반짝임
		# 돌리면 도트가 뭉개져서 좌우로 2점씩 흔듦
		if push_shake: push_shake.kill()
		var px0 := dock.size.x - 96.0
		push_btn.position.x = px0
		push_shake = push_btn.create_tween()
		var tw := push_shake
		for k in 4:
			tw.tween_property(push_btn, "position:x", px0 + (2.0 if k % 2 == 0 else -2.0), 0.04)
		tw.tween_property(push_btn, "position:x", px0, 0.04)
		sfx.play("blocked", -12.)
		push_hint_t = clock
		return say("금색 시작 칸에 도미노 먼저 놓기")
	stall_watch.mark(self,"push")
	pre_push = map.duplicate(true)
	tele_push()
	save_run("pushed")
	sfx.play("knock", -2.0, 0.75)   # PUSH: 묵직한 '쿵'
	show_sol = false
	board.show_solution(false)
	phase = "anim"
	run_chain(ds, false)
	stall_watch.mark(self,"chain")
	if mode != "arena":   # 직접 만든 쉬운 맵으로 꾸미기를 여는 것을 막음
		record_skin_kills(anim.hits)
	say("")   # 밀 때는 안내 글 없음
	ui()

# 실제 밀기 한 번당 한 번만 기록한다. 낙사는 전체 처치에만 포함한다.
func record_skin_kills(hits: Array) -> void:
	for hit in hits:
		if hit.kill:
			var key := skey(hit.el)
			if skin_kills.has(key):
				skin_kills[key] += 1

func replay() -> void:
	stall_watch.mark(self,"replay")
	clear_board_input()
	close_stage_result()
	if pre_push.is_empty():
		return
	map = pre_push.duplicate(true)
	replaying = true
	phase = "anim"
	res_panel.visible = false
	board.m = map
	board.build_dynamic()
	run_chain(push_starts(), true)
	say("느리게 다시보기")
	ui()

# 연쇄를 계산하고, 그 결과를 시간 순서대로 보여줄 연출 정보를 만듦
func run_chain(ds: Array, slow: bool) -> void:
	var o := Rules.simulate(map, ds, true, relics)
	# 앞 칸에 넘어진 도미노가 있으면, 이 도미노는 그 위에 기대어 멈춤
	for f in o.falls:
		var d: Dictionary = map.doms[f.d]
		d.lean = false
		for t in targets_of(d):
			var o2 = null
			for d2 in map.doms:
				if d2 != d and d2.x == t.x and d2.y == t.y and d2.get("fell", false):
					o2 = d2
			if o2 != null:
				d.lean = true
	board.build_dynamic()
	var step := STEP * (1.7 if slow else 1.0)
	var delay := 0.45
	var kill_fx := []
	var last_kill = null
	var last_kill_pos := Vector3.ZERO
	var all_dead = map.enemies.all(func(e): return e.get("dead", false))
	var brk_ev := []   # 말이 부서지는 순간 (소리용)
	for h in o.hits:
		var e: Dictionary = map.enemies[h.e]
		if h.kill:
			# '쾅!'은 말이 쓰러져 다음 칸을 친 뒤 부서지는 때에 맞춤
			var brk: float = e.get("brk", h.t + Board.BREAK_T)
			var off: Vector2 = board.slide_off(e, brk)
			kill_fx.append({x = e.x + off.x, y = e.y + off.y, t = brk, txt = "쾅!"})
			var pc: String = "boss" if e.type == "boss" else Rules.FOES.get(e.type, {}).get("pc", "pawn")
			brk_ev.append({t = brk, k = "break", pc = pc, king = e.get("kind","boss") == "boss"})
			if all_dead and (last_kill == null or brk >= last_kill):
				last_kill = brk   # 전멸 연출은 마지막 말이 부서지는 순간
				last_kill_pos = Vector3(e.x + 0.5, 0.4, e.y + 0.55)
	var ev := brk_ev.duplicate()
	for i in o.falls.size():
		var f: Dictionary = o.falls[i]
		ev.append({t = f.t, k = "fall", f = f, n = i + 1})
		ev.append({t = f.t + 1, k = "land", f = f, n = i + 1})
	for h in o.hits:
		ev.append({t = h.t, k = "hit", h = h, kill = h.kill})
	if relics.has("shock"):
		for line in o.lines:
			if line.k == "shock" and line.x1 != line.x2 and line.y1 != line.y2:
				ev.append({t=line.t+0.5,k="shock"})
				break
	# 글자 효과(딸깍!, 덜컹 등)에 맞춰 나는 소리
	for f in o.fx:
		if FX_SOUND.has(f.txt):
			ev.append({t = f.t, k = "fxs", s = FX_SOUND[f.txt]})
	for r in o.rolls:   # 구슬이 굴러가기 시작
		if r.path.size() > 1:
			ev.append({t = r.path[0].t, k = "fxs", s = ["roll", -4.0, 1.0]})
	if mode == "stage":
		last_kill = null  # 스테이지의 마지막 일격과 승리 연출은 한 화면에서 이어진다.
	if no_final:   # 가이드 장면 찍기: 전멸 연출 없이
		last_kill = null
	if last_kill != null:
		ev.append({t = last_kill + 0.02, k = "final"})
	ev.sort_custom(func(a, b): return a.t < b.t)
	var now := clock
	anim = {at = -delay * 1000.0 / step, last = now, stop = 0.0, ev = ev, ei = 0, combo = 0, combo_time = now, flash = 0.0, banner = 0.0,
		last_kill = last_kill, last_kill_pos = last_kill_pos, end = o.maxT + (4.2 if last_kill != null else 3.5), maxT = o.maxT,
		fx = o.fx + kill_fx, hits = o.hits, falls = o.falls, rolls = o.rolls, step = step, focus = null}
	if mode == "stage" and not no_final:
		# 마지막 타격까지 점수와 처치 처리를 마친 뒤, 같은 시계로 낙하를 이어 간다.
		anim.end = 0.0
		for event in ev:
			if event.k in ["hit", "land", "fxs", "roll"]:
				anim.end = maxf(anim.end, event.t + 0.12)
		if not all_dead:
			anim.end = o.maxT + 0.6
	var tr := []
	for f in o.falls:
		if f.el != "":
			var d: Dictionary = map.doms[f.d]
			tr.append({x = d.x, y = d.y, el = f.el, t = f.t})
	for l in o.lines:
		if l.el != "" and l.k != "rock" and l.k != "out":
			tr.append({x = l.x2, y = l.y2, el = l.el, t = l.t + 0.6})
	board.build_trail(tr, o.fx, o.terrain_fx)
	board.set_ghost(null, 0, null)

# 글자 효과 → [소리 이름, 크기(dB), 높낮이]
const FX_SOUND := {
	"딸깍!": ["switch", -2.0, 1.0], "덜컹": ["door", -3.0, 1.0], "툭": ["knock", -8.0, 1.25],
	"팅!": ["ting", -10.0, 1.6], "퐁당!": ["water", -10.0, 1.3], "첨벙!": ["water", -10.0, 1.2],
	"치익!": ["fire", -8.0, 1.2], "지글!": ["fire", -8.0, 1.2],
}

# 연출 사건 하나가 일어날 때 (소리, 콤보 숫자, 히트스톱, 전멸 연출)
func fire_event(e: Dictionary, now: float) -> void:
	match e.k:
		"shock":
			rail.notify_effect("shock","대각선 감전")
		"fxs":
			sfx.play(e.s[0], e.s[1], e.s[2])
		"fall":
			anim.combo += 1
			anim.combo_time = now
		"land":
			buzz(12, 0.25)   # 도미노가 넘어져 닿을 때마다 약하게
			# 연쇄가 길어질수록 조금씩 높아지고(신나게), 매번 살짝 다르게(기계음 같지 않게)
			sfx.landing(e.n)
			# 부딪힌 자리에 파편 (꾸밈 단계가 높을수록 화려하게)
			var ld: Dictionary = map.doms[e.f.d]
			if board.dom_nodes[e.f.d].has_meta("chain_fx") and (ld.p.k == "n" or ld.get("fallEl", "") != "" or board.dom_nodes[e.f.d].has_meta("skin_fx")):
				return  # 블록 자체 효과가 있는 경우 같은 충돌을 두 번 그리지 않는다.
			var fv2: Vector2i = Rules.D8[ld.dir]
			board.debris(Vector3(ld.x + 0.5 + fv2.x * 0.55, 0.55, ld.y + 0.5 + fv2.y * 0.55), Board.FIXED_COL if ld.get("fixed", false) else Rules.EL[ld.p.el].c, ld.p.el, int(ld.p.get("skin", 0)))
		"hit":
			if e.h.el == "fire" and e.h.dmg >= 2 and relics.has("fire"):
				rail.notify_effect("fire", "불 피해 +1")
			if e.h.dmg and not e.kill:
				sfx.play("enemy_crack", -2.0, randf_range(0.95, 1.05))   # 체력이 남은 말: 금 가는 소리
			else:
				sfx.play("enemy_hit", -3.5 if e.h.dmg else -9.0, randf_range(0.95, 1.05))
			match e.h.get("el", ""):
				"fire":
					sfx.play("fire", -3.0)
				"elec":
					sfx.play("elec", -4.0)
				"water":
					sfx.play("water", -5.0)
			buzz(70 if e.kill else 25, 1.0 if e.kill else 0.5)   # 처치는 크게
			if e.h.dmg:
				anim.stop = now + (140 if e.kill else 80)   # 히트스톱: 맞는 순간 잠깐 멈춤
		"break":
			# 말 모양마다 다른 부서짐 소리
			if e.pc == "boss":
				sfx.boss_break(e.king)
			else:
				sfx.play("break_" + e.pc, -5.0, randf_range(0.95, 1.05))
		"final":
			anim.flash = now
			anim.banner = now
			sfx.play("fanfare", -2.0, 1.0, 0.1)
			buzz(350, 1.0)   # 전멸은 가장 크고 길게
			if mode == "challenge":
				coin_burst(now)

func coin_burst(now: float) -> void:
	var i := 0
	for e in map.enemies:
		if e.get("dead", false):
			var from = board.to_screen(Vector3(e.x + 0.5, 0.6, e.y + 0.5))
			for j in (5 if e.type == "boss" else 2):
				coins_fly.append({from = from, jx = randf_range(-35, 35), t0 = now + 600 + i * 90 + j * 60})
			i += 1

func end_stage() -> void:
	if no_final and test_session:  # 가이드 촬영은 결과창과 기록이 필요 없다.
		phase = "result"
		return
	stall_watch.mark(self,"settle")
	if mode == "arena":
		return arena.finish()
	write_save()   # 처치 수(스킨 조건) 저장 + 새로 열린 스킨 알림
	if mode == "stage":
		return end_level()
	var alive = map.enemies.filter(func(e): return not e.get("dead", false))
	kills = map.enemies.size() - alive.size()
	phase = "result"
	ui()
	var result := RelicRules.outcome(relics,run,lap(),hp,max_hp,map)
	log_level_end(alive.size())
	for old in res_panel.get_children():
		res_panel.remove_child(old)   # 지워지기 전에 새 판의 말 목록으로 한 번 더 그려지지 않게 바로 떼어 냄
		old.queue_free()
	var panel := RoundResult.new()
	res_panel.add_child(panel)
	panel.setup_round(self, result)
	res_hidden = false
	res_panel.show()
	rail.show_result(result)

func boss_survived() -> bool:
	return map.enemies.any(func(e): return e.type == "boss" and not e.get("dead", false))

func boss_heal(remaining: int) -> int:
	return mini(2, max_hp - remaining) if remaining > 0 and is_boss() and not boss_survived() else 0

func settle(result: Dictionary) -> void:
	if phase != "result": return
	phase = "between"
	var stars_before := challenge_stars
	award_challenge_star()
	if visit_on: record.challenge_star = challenge_stars > stars_before
	var left: int = result.loss
	var gain: int = result.gain
	RelicRules.commit(run,result,lap())
	hp = result.hp
	if not result.special.is_empty():
		var special: Dictionary = Rules.pick(result.special)
		add_piece(special.k, special.el)
	var fell = map.doms.filter(func(d): return d.get("fell", false))
	coins += gain
	run.coins += gain
	for d in map.doms:
		if not d.get("fell", false) and not d.get("fixed", false):
			hand.append(d.p)
	map.doms = []
	if relics.has("recycle") and fell.size() > 0:
		var p: Dictionary = Rules.pick(fell).p
		add_piece(p.k, p.el)
	sort_hand()
	board.build_dynamic()
	ui()
	var boss_alive := boss_survived()
	ChallengeScore.commit_board(run, kills, map.enemies.size(), fell.size(), boss_alive, hp)
	if hp <= 0:
		return run_over(false)
	if is_boss() and not boss_alive:
		# 끝없이 이어짐: 보스를 잡으면 체력 2 회복하고 다음 바퀴로 (판이 넓어지고 적이 세짐)
		best.clears += 1
		run.bosses += 1
		write_save()
		var heal := boss_heal(hp)
		hp += heal
		finish_record()
		save_run("between")
		ui()
		# 한 바퀴 깨도 따로 창 없이 바로 캡슐로 (사용자 요청 12-17). 회복만 안내 띠에 짧게
		if heal > 0:
			say(tr("보스 처치, 체력 +%d") % heal)
		return gacha("free")
	finish_record()
	save_run("between")
	if is_boss():
		return show_modal("보스 생존", tr("체력 -%d, 남은 체력 %d\n캡슐 하나 받고 보스판 재도전") % [left, hp], [["계속", func(): gacha("free")]])
	gacha("free")

# ----- 스토리 모드 결과: 별 3개 -----
#  ★ 전멸  ★ 처음 도전에 바로(첫 클리어 전 실패 없음)  ★ 도미노 목표 개수 이하로 전멸 (가방엔 여유 2개)
func end_level() -> void:
	phase = "result"
	drop_draft()
	flush_drafts()
	show_sol = false   # 밀지 않고 끝내도 결과 화면에는 힌트 실루엣을 남기지 않음
	board.show_solution(false)
	ui()
	var alive = map.enemies.filter(func(e): return not e.get("dead", false))
	var used = map.doms.filter(func(d): return not d.get("fixed", false)).size()
	var pr := par()
	if alive.size() > 0:
		log_level_end(alive.size())
		say(tr("남은 적 %d") % alive.size())
		if not cleared(level):   # 처음 깨기 전 실패 기록 → 이 판의 "한 번에" 별은 더 못 얻음
			fails[level] = true
			write_save()
		open_stage_result(alive, used, 0)
		return
	var got := 1
	var before0: int = stars.get(level, 0)
	if before0 == 0 and not fails.get(level, false):   # 처음 깰 때, 그 전에 한 번도 실패 안 했으면
		got |= 2
	if used <= pr:
		got |= 4
	var before: int = stars.get(level, 0)
	if before0 == 0 and level + 1 == Rules.LEVELS.size(): modes_opened = true
	if before0 == 0 and level + 1 < Rules.LEVELS.size():
		var following := Rules.group_of(level + 1)
		if following != Rules.group_of(level) and not theme_open(following):
			pending_theme = following
	stars[level] = before | got
	if not (before & 1) and all_stages_cleared(): pending_collapse = true
	if visit_on and not attempt_done:
		record.stars = maxi(record.stars,star_n(got))
		record.first_clear = record.first_clear or before0 == 0
	log_level_end(0)
	if before0 == 0:
		log_first_clear()
	write_save()
	ui()
	open_stage_result([], used, got, before0 == 0)

func open_stage_result(alive: Array, used: int, earned: int, first_clear := false) -> void:
	clear_board_input()
	side_open = false
	say("")
	dock.hide()
	hud.hide()
	pause_btn.hide()
	whole_btn.hide()
	cam_box.hide()
	overlay.hide()
	stage_result = preload("res://stage_result.gd").new()
	ui_root.add_child(stage_result)
	stage_result.begin(self, alive, used, earned, result_beat)
	if alive.is_empty() and first_clear:
		stage_result.film = clear_film(level)
	elif alive.is_empty() and level == Rules.theme_levels("mix")[-1]:
		stage_result.start_ending(false)

func close_stage_result() -> void:
	if stage_result == null:
		return
	if story is StoryFilm and story.key != "first": story.close()
	stage_result.hide()
	stage_result.queue_free()
	stage_result = null
	overlay.show()
	snap_camera()

var result_beat := 0.0

func star(mask: int, bit: int) -> String:
	return "★" if mask & bit else "☆"

func star_n(mask: int) -> int:
	return (mask & 1) + ((mask >> 1) & 1) + ((mask >> 2) & 1)

# =====================================================================
# 손맛: 버튼 눌림, 폰 진동, 음량, 일시정지
# =====================================================================
var volume := 0.8      # 전체 음량 0~1
var vib_on := true     # 진동 켜기
var paused := false    # 연출 일시정지
var pause_btn: Button
var pause_box: Control

# 폰 진동 (안드로이드·안드로이드 웹. 아이폰 웹은 지원 안 함)
func buzz(ms: int, amp := 0.5) -> void:
	if vib_on:
		Input.vibrate_handheld(ms, amp)

func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(0, volume <= 0.001)

# 모든 버튼: 누르면 살짝 눌려 작아졌다가, 떼면 통 튀어 돌아옴 + 딸깍 + 짧은 진동
func _on_node_added(n: Node) -> void:
	if n is ScrollContainer:
		scrolls.append(n)
	if n is BaseButton and not n.has_meta("pop"):
		n.set_meta("pop", true)
		n.button_down.connect(_btn_down.bind(n))
		n.button_up.connect(_btn_up.bind(n))

func _btn_down(b: Control) -> void:
	if b is BaseButton and b.disabled:
		return
	b.pivot_offset = b.size / 2
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(0.9, 0.9), 0.05)
	if not b.has_meta("action_sfx"):
		sfx.play("click", -4.0, randf_range(0.97, 1.03))
	buzz(8, 0.3)

func _btn_up(b: Control) -> void:
	b.pivot_offset = b.size / 2
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(1.08, 1.08), 0.06)
	tw.tween_property(b, "scale", Vector2.ONE, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# 우측 상단에서 판 쪽으로 터치 영역을 더 확보한다.
class PauseButton extends Button:
	func _has_point(point: Vector2) -> bool:
		return Rect2(-8, -4, 36, 36).has_point(point)

func build_pause() -> void:
	pause_btn = PauseButton.new()
	pause_btn.accessibility_name = "일시정지"
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.pressed.connect(func(): set_paused(true))
	ui_root.add_child(pause_btn)
	pause_btn.custom_minimum_size = Vector2(24, 20)
	# 일시정지 모양: 세로 막대 두 개를 도트로 직접 그림 (글꼴에 기호가 없어서)
	var ic := Control.new()
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(func():
		var c := (ic.size / 2).floor()
		for dx in [-5, 1]:
			ic.draw_rect(Rect2(c + Vector2(dx - 1, -6), Vector2(6, 12)), Color("#301a0b"))
			ic.draw_rect(Rect2(c + Vector2(dx, -5), Vector2(4, 10)), Color("#faf0ce")))
	pause_btn.add_child(ic)
	pause_btn.anchor_left = 1.0
	pause_btn.anchor_right = 1.0
	pause_btn.offset_left = -28
	pause_btn.offset_right = -4
	pause_btn.offset_top = 4
	pause_btn.visible = false
	pause_box = ColorRect.new()
	(pause_box as ColorRect).color = Color(0, 0, 0, 0.55)
	pause_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_box.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_box.visible = false
	ui_root.add_child(pause_box)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_box.add_child(cc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	cc.add_child(v)
	var t := shadow_label("일시정지", Color("#facb42"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	mk_btn("▶ 계속", func(): set_paused(false), v).custom_minimum_size = Vector2(120, 24)
	mk_btn("결과로 건너뛰기", skip_anim, v).custom_minimum_size = Vector2(120, 24)

# ----- 안드로이드: 뒤로가기 버튼, 앱이 내려갈 때 -----
# 뒤로가기: 열린 창 닫기 → 연출 중이면 일시정지/계속 → 게임 중이면 메뉴 열고 닫기
#           → 처음 쪽 화면은 한 단계 뒤로 → 맨 처음 화면에선 "게임 끄기?" 확인
# 앱이 뒤로 숨겨지면(홈 버튼·전화 등) 연출을 일시정지
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back_pressed()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		clear_board_input()
		flush_drafts()
		if arena:
			arena.flush()
			arena.record.checkpoint()
		account.save_now()
		play_away = true
		if visit_on:
			save_play_time()
		if anim != null and not paused:
			set_paused(true)
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		play_away = false

const AccountPanel = preload("res://account_panel.gd")
const NoticePanel = preload("res://popup_panel.gd")
var popup: NoticePanel

func back_pressed() -> void:
	if story:
		story.finish()
		return
	if popup is HintPrompt:
		close_modal()
		return
	if popup is AccountPanel:
		popup.back()
		return
	if generating: return
	if theme_entry:
		theme_entry.finish()
		return
	if gate_memory:
		gate_memory.finish()
		return
	if theme_reveal:
		theme_reveal.finish()
		return
	if rail and rail.dismiss(): return
	if dock.details.visible:
		dock.details.hide()
		return
	if stage_result != null:
		stage_result.back()
		return
	if boss_entry != null:
		boss_entry.finish()
		return
	if logo_layer and logo_layer.visible:
		return
	if popup:
		if title.visible or end_prompt or final_box: close_modal()
		return
	if help.visible:
		help.hide()
		return
	if skin_dialog:
		close_skin_dialog()
		return
	if skins_box and skins_box.visible:
		skins_box.visible = false
		return
	if credits_box and credits_box.visible:
		credits_box.hide()
		return
	if settings and settings.visible:
		settings.visible = false
		return
	if final_box and final_box.visible:
		return
	if title.visible:
		if arena.back(): return
		match screen:
			"levels":
				leave_levels()
			"themes":
				show_screen("modes")
			"modes":
				show_screen("menu")
			"menu":
				if OS.has_feature("web"): return   # 웹에서는 종료하면 멈춘 화면만 남음. 창을 닫는 것은 브라우저 몫
				show_modal("게임 종료", "", [["취소",close_modal],["종료",func(): get_tree().quit()]])
		return
	if modal.visible:
		return   # 캡슐 고르기 같은 창은 버튼으로만
	if anim != null:
		set_paused(not paused)
		return
	toggle_side()

func set_paused(on: bool) -> void:
	paused = on and anim != null
	pause_box.visible = paused
	if anim != null:
		anim.last = clock

# 연출을 끝까지 건너뜀 (남은 소리·연출은 생략하고 결과로)
func skip_anim() -> void:
	set_paused(false)
	if anim == null:
		return
	anim.at = anim.end + 0.01
	anim.stop = 0.0
	anim.ei = anim.ev.size()

# =====================================================================
# 도전 모드 최종 결과
const ChallengeScore = preload("res://challenge_score.gd")
const ChallengeResult = preload("res://challenge_result.gd")
var run := ChallengeScore.new_run()
var best := {stage = 0, kills = 0, chain = 0, clears = 0, score = 0, score_stage = 0}   # score_stage = 최고 점수를 낸 도전의 단계
var final_box: Control

func run_over(_won: bool) -> void:
	if final_box != null: return
	clear_run_save()
	res_panel.visible = false
	var previous := best.duplicate()
	var score := ChallengeScore.calculate(run, stage, hand.size())
	if visit_on:
		record.score = score.total
		finish_record()
	if not run.practice:
		best.stage = maxi(stage, best.stage)
		best.kills = maxi(run.kills, best.kills)
		best.chain = maxi(run.chain, best.chain)
		if not run.get("legacy", false):
			if score.total > best.score:
				best.score = score.total
				best.score_stage = stage
	write_save()
	if rank.unsent(): rank.refresh()
	final_box = dim_layer()
	var view := ChallengeResult.new()
	final_box.get_child(1).add_child(view)
	view.setup_view(self, previous, score)
	final_box.show()
	sfx.play("box_thud", -3.0)
	buzz(120, 0.6)

func leave_run_result(restart: bool) -> void:
	if final_box == null: return
	final_box.queue_free()
	final_box = null
	if restart:
		go(call_challenger, "piece")
	else:
		go(func(): show_screen("menu"))

# ----- 저장 (기기 안에 별 기록을 남김. 웹에서는 브라우저 저장소) -----
const SAVE_PATH := "user://save.cfg"
const Cloud = preload("res://cloud_save.gd")
# 별은 판 이름표(예: normal_3)로 저장해서, 판 순서가 바뀌어도 기록이 섞이지 않아요
func read_save() -> ConfigFile:
	var cf := ConfigFile.new()
	if test_session:
		return cf if not test_save.is_empty() and cf.parse(test_save) == OK else null
	var r := SafeFile.read(SAVE_PATH)
	return cf if r.ok and cf.parse(r.body.get_string_from_utf8()) == OK else null

func load_save() -> void:
	var cf := read_save()
	if cf == null:
		challenge_stars = START_STARS   # 처음 시작
		return
	mode_briefed.clear()
	for key in ["stage","challenge","arena"]:
		if cf.get_value("mode_guide",key,false): mode_briefed[key] = true
	Cloud.upgrade(cf)   # 판 배치 개편(12-29) 전 저장은 옛 이름표를 새 자리로 옮긴다
	for i in Rules.LEVELS.size():
		stars[i] = int(cf.get_value("stars2", Rules.level_id(i), 0))
		if cf.get_value("fails", Rules.level_id(i), false):
			fails[i] = true
		if cf.get_value("skipped", Rules.level_id(i), false):
			skipped[i] = true
		var seen = cf.get_value("stage_hints", Rules.level_id(i), [])
		if seen is Array and not seen.is_empty():
			stage_hints[i] = seen
	for k in best:
		best[k] = int(cf.get_value("best", k, 0))
	for i in Rules.LEVELS.size():
		var st = cf.get_value("stage_stats", Rules.level_id(i), {})
		if st is Dictionary and not st.is_empty():
			lv_stats[i] = st
	cards_seen.clear()
	if cf.has_section("cards"):
		for k in cf.get_section_keys("cards"): cards_seen[k] = true
	story_seen = cf.get_value("story","prologue",false)
	memories_seen.clear()
	for th in Rules.THEME_ORDER:
		if th == "tutorial": continue
		if cf.get_value("story", th + "_gate", false):
			memories_seen[th] = true
			continue
		for i in Rules.theme_levels(th):
			if cleared(i) or fails.has(i) or lv_stats.get(i,{}).get("visits",0)>0:
				memories_seen[th] = true
				break
	volume = float(cf.get_value("settings", "volume", 0.8))
	vib_on = bool(cf.get_value("settings", "vibrate", true))
	follow = bool(cf.get_value("settings", "follow", true))
	sfx.mute = bool(cf.get_value("settings", "mute", false))
	sfx.music_on = bool(cf.get_value("settings", "music", true))
	# 예전 효과음 스위치는 음악과 진동도 함께 차단했다.
	if sfx.mute and not cf.has_section_key("settings", "separate"):
		sfx.music_on = false
		vib_on = false
	for k in SKIN_KEYS:
		skin_kills[k] = int(cf.get_value("skin_kills", k, 0))
		skin_eq[k] = int(cf.get_value("skin_eq", k, 0))
		# 구버전은 최고 단계만 저장했다. 2단계를 먼저 얻은 경우 처치 기록으로 1단계를 복원한다.
		var old := int(cf.get_value("skin_seen", k, 0))
		var mask := int(old == 1 or (old == 2 and skin_kills[k] >= SKIN_KILLS)) | (2 if old == 2 else 0)
		skin_seen[k] = int(cf.get_value("skin_seen_bits", k, mask))
	challenge_stars = maxi(0, cf.get_value("skins", "wallet", 0))
	stars_earned = maxi(challenge_stars, cf.get_value("skins", "earned", 0))
	if not cf.get_value("skins", "starter", false):   # 시작 선물이 생기기 전부터 하던 사람도 한 번 받음
		challenge_stars += START_STARS
	last_star_run = cf.get_value("skins", "star_run", "")
	last_star_stage = cf.get_value("skins", "star_stage", 0)
	last_star_count = cf.get_value("skins", "star_count", 0)
	final_skins = cf.get_value("skins", "final", {})
	if not cf.has_section_key("skins", "final") and not cf.get_value("dev", "skins_all", false):
		for k in SKIN_KEYS:
			var score := theme_star_count(SKIN_THEME[k])
			if skin_eq[k] == 2 or (skin_seen[k] & 2) or best.stage >= 18 or score.x == score.y:
				final_skins[k] = true
	skin_reveals = cf.get_value("skins", "pending", {})
	skin_dev_all = bool(cf.get_value("dev", "skins_all", false)) and not OS.has_feature("store")
	apply_volume()
	if title_ruins and screen == "menu":
		var finished := all_stages_cleared()
		if title_ruins.complete != finished: title_ruins.show_progress(finished)

func write_save() -> Error:
	var cf := ConfigFile.new()
	for key in mode_briefed: cf.set_value("mode_guide",key,true)
	for k in stars:
		if stars[k] != 0:
			cf.set_value("stars2", Rules.level_id(k), stars[k])
	for k in fails:
		cf.set_value("fails", Rules.level_id(k), true)
	for k in stage_hints:
		if not stage_hints[k].is_empty():
			cf.set_value("stage_hints", Rules.level_id(k), stage_hints[k])
	for k in skipped:
		cf.set_value("skipped", Rules.level_id(k), true)
	for k in best:
		cf.set_value("best", k, best[k])
	for k in lv_stats:
		cf.set_value("stage_stats", Rules.level_id(k), lv_stats[k])
	if story_seen: cf.set_value("story","prologue",true)
	for th in memories_seen: cf.set_value("story", th + "_gate", true)
	for k in cards_seen: cf.set_value("cards", k, true)
	cf.set_value("meta", "layout", Cloud.LAYOUT)
	cf.set_value("settings", "volume", volume)
	cf.set_value("settings", "lang", lang)
	cf.set_value("settings", "vibrate", vib_on)
	cf.set_value("settings", "follow", follow)
	cf.set_value("settings", "separate", true)
	cf.set_value("settings", "mute", sfx.mute)
	cf.set_value("settings", "music", sfx.music_on)
	check_skin_unlocks()
	for k in SKIN_KEYS:
		cf.set_value("skin_kills", k, skin_kills[k])
		cf.set_value("skin_eq", k, skin_eq[k])
		cf.set_value("skin_seen_bits", k, skin_seen[k])
	cf.set_value("skins", "pending", skin_reveals)
	cf.set_value("skins", "wallet", challenge_stars)
	cf.set_value("skins", "starter", true)
	cf.set_value("skins", "earned", stars_earned)
	cf.set_value("skins", "final", final_skins)
	cf.set_value("skins", "star_run", last_star_run)
	cf.set_value("skins", "star_stage", last_star_stage)
	cf.set_value("skins", "star_count", last_star_count)
	if skin_dev_all:
		cf.set_value("dev", "skins_all", true)
	if test_session:
		test_save = cf.encode_to_text()
		return OK
	account.save_soon()
	return OK if SafeFile.write(SAVE_PATH, cf.encode_to_text().to_utf8_buffer(), true) else ERR_CANT_CREATE

func preview_on() -> bool:
	if dev_on:
		return prev
	# 튜토리얼 판 전부 + 각 테마의 첫 판(스테이지 1)에서만 (사용자 결정 12-13)
	if mode != "stage":
		return false
	if Rules.LEVELS[level].get("tm", "") == "tutorial":
		return true
	var ls: Array = Rules.theme_levels(Rules.group_of(level))
	return ls.size() > 0 and ls[0] == level

func cleared(i: int) -> bool:
	return (int(stars.get(i, 0)) & 1) != 0

# 깼거나 건너뛴 판: 다음 판을 여는 데만 씀 (별·꾸밈·완료 표시는 cleared 로 봄)
func passed(i: int) -> bool:
	return cleared(i) or skipped.has(i)

# 테마가 열렸는지: 노말은 처음부터, 다음 테마는 앞 테마의 마지막 판(보스)을 깨면 열려요
func theme_open(th: String) -> bool:
	var k: int = Rules.THEME_ORDER.find(th)
	if k <= 0:
		return true
	var prev: Array = Rules.theme_levels(Rules.THEME_ORDER[k - 1])
	if prev.size() > 0 and passed(prev[-1]):
		return true
	# 앞 테마에 판이 새로 늘어나도 이미 깨 본 테마는 다시 잠그지 않음
	return Rules.theme_levels(th).any(passed)

# 판이 열렸는지: 테마가 열렸고, 같은 테마의 앞 판을 깼으면
func unlocked(i: int) -> bool:
	var th: String = Rules.group_of(i)
	if not theme_open(th):
		return false
	var ls: Array = Rules.theme_levels(th)
	var k := ls.find(i)
	if k <= 0 or passed(ls[k - 1]):
		return true
	# 앞쪽에 새 판이 들어와도, 이미 깬 판과 그 앞까지 깬 판은 잠그지 않음
	for j in range(k, ls.size()):
		if passed(ls[j]):
			return true
	return false

# ----- 처음 화면 흐름 -----
#  메인(왼쪽 버튼 3개, 뒤에 판이 천천히 돎) → [Game Start] → 게임 영상 2초 → 하얗게 밝아짐 → 모드 고르기(좌우 두 칸)
#  → 스토리 모드면 스테이지 고르기
func show_title(select: bool) -> void:
	show_screen("levels" if select else "menu")

func show_screen(n: String) -> void:
	if theme_entry: theme_entry.finish()
	finish_arrival()
	if gate_memory: gate_memory.close()
	stall_watch.mark(self,"navigate",n)
	if theme_reveal:
		theme_reveal.finish()
	tele_visit_end("menu")
	close_stage_result()
	anim = null
	close_modal()
	res_panel.visible = false
	side_open = false
	var from_modes := screen == "modes"
	var from_intro := screen == "intro"
	if screen == "modes": finish_mode_entry()
	screen = n
	title.visible = true
	title_bg.visible = n not in ["menu", "modes", "themes", "arena", "arena_edit"]
	menu_box.visible = n == "menu"
	intro_box.visible = n == "intro"
	modes_box.visible = n == "modes"
	themes_box.visible = n == "themes"
	title_sel.visible = n == "levels"
	if levels_head:
		levels_head.visible = n == "levels"
	if n == "menu":
		title_ruins.show_progress(all_stages_cleared(),pending_collapse)
		pending_collapse = false
		load_showcase()
	if n == "intro":
		curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE  # 전환이 열리는 중에도 건너뛰기
		intro_player.volume_db = -80.0 if sfx.mute else 0.0
		intro_player.play()
		intro_player.paused = tr_t0 >= 0
	else:
		intro_player.stop()
		intro_player.paused = false
	if n == "levels":
		refresh_levels()
	if n == "themes":
		refresh_themes()
	arena.show_page(n, from_modes)
	if n == "modes":
		refresh_modes()
		if from_intro: begin_mode_entry()

# 인트로의 흰빛이 걷히는 동안 두 나무판을 차례로 올린다.
func begin_mode_entry() -> void:
	finish_mode_entry()
	mode_entry = create_tween().set_parallel()
	for i in mode_cards.size():
		var card := mode_cards[i]
		var delay := .16 + .14 * i
		card.position.y = 84
		card.modulate.a = 0
		mode_entry.tween_property(card,"modulate:a",1.,.16).set_delay(delay)
		mode_entry.tween_method(move_mode_card.bind(card),84.,-4.,.29).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		mode_entry.tween_method(move_mode_card.bind(card),-4.,0.,.10).set_delay(delay+.29).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		mode_entry.tween_callback(sfx.play.bind("place",-12.,1.06 if i==0 else .88)).set_delay(delay+.39)

func move_mode_card(y: float, card: Control) -> void:
	card.position.y = roundf(y)

func finish_mode_entry() -> void:
	if mode_entry: mode_entry.kill()
	mode_entry = null
	for card in mode_cards:
		card.position.y = 0
		card.modulate.a = 1

# 모드 칸의 내 기록: 스토리 = 모은 별 / 전체 별, 도전 = 최고 도달 STAGE
var name_plate: Button   # 모드 선택 오른쪽 위의 내 닉네임. 누르면 계정 창

func show_name() -> void:
	name_plate.text = account.name_text(account.me.name)
	name_plate.accessibility_name = tr("닉네임") + " " + name_plate.text

func refresh_modes() -> void:
	show_name()
	if mode_rec.has("stage"):
		var score := collection_stars()
		mode_rec.stage[0].texture = icon_tex("star")
		mode_rec.stage[1].text = "%d / %d" % [score.x, score.y]
	if mode_rec.has("challenge"):
		mode_rec.challenge[0].texture = icon_tex("flag")
		var has_rec: bool = best.stage > 0
		mode_rec.challenge[1].text = tr("최고 %d단계") % best.stage if has_rec else "첫 도전"
		var saved := read_run_save()
		if not saved.is_empty():
			mode_rec.challenge[1].text = tr("진행 %d단계") % saved.stage
			has_rec = true
		mode_rec.challenge[1].add_theme_color_override("font_color", Color("#facb42") if has_rec else Color("#e5cfa1"))
	var open := more_modes()
	mode_rec.arena[0].texture = icon_tex("chest" if open else "lock")
	mode_rec.arena[1].text = tr("내 맵 %d") % arena.maps.size() if open else "잠김"
	arena.weekly.roll()
	mode_rec.daily[0].texture = icon_tex("flag" if open else "lock")
	mode_rec.daily[1].text = "잠김" if not open else tr("내 기록 %d") % arena.weekly.best if arena.weekly.best > 0 else "첫 도전"

# 메인 화면 뒤에 보이는 판: 마지막 스테이지 맵에 정답 도미노를 세워 둔 모습
func load_showcase() -> void:
	var i := Rules.LEVELS.size() - 1
	if not level_cache.has(i):
		level_cache[i] = Rules.gen_level(i)
	map = level_cache[i].duplicate(true)
	for t in map.sol:
		for x in t:
			map.doms.append({x = x.x, y = x.y, dir = x.dir, p = x.p})
	phase = "place"
	show_sol = false
	board.build_terrain(map)
	board.build_dynamic()
	board.build_trail([])
	board.show_solution(false)
	snap_camera()
	menu_yaw = 0.0
	cam_man = null

# 메인 화면: 판이 천천히 돌아가는 카메라 (오른쪽 빈 곳에 판이 보이게 살짝 옆으로)
func menu_camera(delta: float) -> void:
	menu_yaw += delta * 0.12
	var vp := get_viewport().get_visible_rect().size
	var full = board.fit_params(Rect2(vp.x * 0.36, 10, vp.x * 0.62, vp.y - 20), vp, 38.0)
	var sz: float = maxf(map.W, map.H) * 1.05 * vp.y / (vp.x * 0.6)
	var shift: float = (vp.x * 0.68 - vp.x / 2.0) * sz / vp.y   # 판을 화면 오른쪽에 두려면 카메라가 보는 곳을 왼쪽으로
	var bx := Vector3(cos(menu_yaw), 0, -sin(menu_yaw))
	cam_man = {focus = Vector3(map.W / 2.0, 0.3, map.H / 2.0) - bx * shift, size = sz, yaw = menu_yaw, pitch = 38.0}

func intro_done(natural := false) -> void:
	if screen != "intro" or flash_t >= 0:
		return
	flash_rect.color = Color("#faf0ce00") if natural or intro_player.stream_position >= 3.55 else Color("#07040900")
	flash_t = clock - (120.0 if natural else 0.0)

# 마지막 빛을 모드 선택 화면 위에서 걷어낸다.
func update_flash() -> void:
	if screen == "intro":
		intro_box.get_node("SkipPrompt").modulate.a = 1.0 - smoothstep(2.88, 3.32, intro_player.stream_position)
	if flash_t < 0:
		flash_rect.visible = false
		return
	var q := clock - flash_t
	flash_rect.visible = true
	if q < 120.0:
		flash_rect.color.a = q / 120.0
	else:
		if screen == "intro":
			show_screen("modes")
		flash_rect.color.a = maxf(0.0, 1.0 - (q - 120.0) / 600.0)
		if q > 720.0:
			flash_t = -1.0

# 개발자 버튼: 게임 주인의 구글 계정으로 로그인했을 때만 처음 화면에 보임 (account.gd OWNER)
var dev_btn: Button
var dev_side_btn: Button

func is_dev() -> bool:
	return dev_on or account.is_owner

# 로그인·로그아웃할 때마다 다시 맞춤
func show_dev() -> void:
	dev_btn.visible = is_dev()
	refresh_modes()

# 켜면 게임을 다시 켤 때까지 저장·순위·통계를 모두 멈추므로, 잘못 눌러 켜지지 않게 한 번 물어봄
func press_dev() -> void:
	if dev_on: return open_dev()
	if not is_dev(): return
	show_modal("개발자 모드", "게임을 다시 켤 때까지\n진행 저장·순위·통계 멈춤", [["켜기", func():
		close_modal()
		unlock_dev()
		open_dev()], ["취소", close_modal]])

func unlock_dev() -> void:
	if dev_on: return
	dev_on = true
	test_session = true
	tele.enter_test()
	stall_watch.stop()
	if tool_btns.has("prev"):
		tool_btns.prev.get_parent().visible = true
	if dev_btn:
		dev_btn.visible = true
	if dev_side_btn:
		dev_side_btn.visible = true

func open_dev() -> void:
	clear_modal("개발자")
	add_text("도전 모드", true)
	var row := HBoxContainer.new()
	modal_box.add_child(row)
	var opt := OptionButton.new()
	# 도전 모드 STAGE 고르기 (끝없는 모드라 5바퀴, STAGE 45까지)
	for i in range(1, 46):
		opt.add_item("도전, " + stage_name(i), i)
	row.add_child(opt)
	mk_btn("이동", func():
		close_modal()
		new_run(false)
		stage = opt.get_selected_id()
		run.practice = true
		dev_fill()
		start_stage(), row)
	mk_btn("유물 고르기 (%d)" % dev_relics.size(), func(): open_dev_relics(open_dev), row)
	add_text("스토리 모드", true)
	var r2 := HBoxContainer.new()
	modal_box.add_child(r2)
	mk_btn("스테이지 전부 열기", func():
		for i in Rules.LEVELS.size():
			stars[i] = int(stars.get(i, 0)) | 1
		write_save()
		dev_refresh_screen()
		say("스테이지 모두 열림"), r2)
	mk_btn("스테이지 초기화", func():
		pending_theme = ""
		stars.clear()
		fails.clear()
		skipped.clear()
		stage_hints.clear()
		drafts.clear()
		draft_due = clock
		lv_stats.clear()
		write_save()
		dev_refresh_screen()
		say("스테이지 기록 초기화, 왕실 훈련장 1부터"), r2)
	add_text("도미노 꾸미기", true)
	var r3 := HBoxContainer.new()
	modal_box.add_child(r3)
	mk_btn("꾸밈 전부 열기", func():
		skin_dev_all = true
		skin_reveals.clear()
		for k in SKIN_KEYS:
			skin_seen[k] = 3   # 알림 8개가 한꺼번에 뜨지 않게
		write_save()
		say("꾸밈 전부 열림"), r3)
	mk_btn("꾸밈 처음 상태로", func():
		skin_dev_all = false
		final_skins.clear()
		skin_reveals.clear()
		for k in SKIN_KEYS:
			skin_kills[k] = 0
			skin_eq[k] = 0
			skin_seen[k] = 0
		board.skin_eq = skin_eq
		write_save()
		say("꾸밈 잠김, 처치 수 0"), r3)
	mk_btn("닫기", close_modal, modal_box)
	modal.visible = true

# 개발자: 테마·스테이지 고르기 화면이 떠 있으면 바뀐 기록으로 다시 그림
func dev_refresh_screen() -> void:
	if screen == "levels":
		refresh_levels()
	elif screen == "themes":
		refresh_themes()

# 개발자: 유물 고르기. 고른 유물은 새 도전을 시작할 때마다 처음부터 가짐
#  도전 판 안에서 열면 지금 가진 유물도 바로 바뀜
var dev_relics := {}
func open_dev_relics(back: Callable) -> void:
	clear_modal("유물 고르기  %d/%d" % [dev_relics.size(), RelicRules.LIMIT])
	add_text("새 도전 시작 시 적용" + (", 지금 판에도 바로 적용" if in_challenge() else ""), true)
	var grid := GridContainer.new()
	grid.columns = 3
	modal_box.add_child(grid)
	for k in Rules.RELICS:
		var on := dev_relics.has(k)
		var b := mk_btn(("■ " if on else "□ ") + Rules.RELICS[k].n, func():
			if dev_relics.has(k):
				dev_relics.erase(k)
			elif dev_relics.size() < RelicRules.LIMIT:
				dev_relics[k] = true
			else:
				say("유물은 %d개까지" % RelicRules.LIMIT)
				return
			dev_apply_relics()
			open_dev_relics(back), grid)
		b.custom_minimum_size = Vector2(136, 0)
		if on:
			b.add_theme_color_override("font_color", Color("#facb42"))
	var row := HBoxContainer.new()
	modal_box.add_child(row)
	mk_btn("모두 빼기", func():
		dev_relics.clear()
		dev_apply_relics()
		open_dev_relics(back), row)
	mk_btn("돌아가기", back, row)
	modal.visible = true

func in_challenge() -> bool:
	return mode == "challenge" and screen == "" and not snap.is_empty()

func dev_apply_relics() -> void:
	if not in_challenge():
		return
	run.practice = true
	for k in relics.keys():
		if not dev_relics.has(k):
			relics.erase(k)
	for k in dev_relics:
		if not relics.has(k):
			relics[k] = 1
			RelicRules.acquired(run, k)
	ui()

var level_note: Control
const LEVEL_TIPS := [
	["먼저 밀 도미노를", "고르고 길을 이어 봐"],
	["말이 쓰러질 방향도", "길의 일부야"],
	["물 위를 건너려면", "물 연쇄가 필요해"],
	["낙뢰 자국이 이어진 곳엔", "전기도 함께 흘러"],
	["용암을 건널 땐", "불 연쇄를 이어 가"],
	["왕에게 닿으려면", "세 속성을 활용해"],
]

var note_pic: Control      # 안내 칸 위쪽의 땅 그림 (회전판과 같은 그림)
var map_frame: Control
var map_slot: Control
var note_frame: Control
# 테마에 들어갈 때 스테이지 칸이 모두 한꺼번에 떨어져 쿵 놓이는 연출
const TILE_FALL := 210.0   # 떨어지는 시간 (밀리초)
const TILE_REST := 170.0   # 놓인 뒤 눌렸다가 돌아오는 시간
const TILE_HIGH := 58.0    # 떨어지기 시작하는 높이
var tiles_t := INF         # 흐른 시간. INF = 다 놓임(평소), 0 = 아직 시작 전
var tiles_go := false
var tile_parts: Array = [] # [칸 번호, 그림, 판 위 자리, 부모 자리]
func draw_note_pic() -> void:
	var k := Rules.THEME_ORDER.find(cur_theme)
	if k >= 0: note_pic.draw_texture_rect_region(ThemeRing.SHEET,Rect2(Vector2.ZERO,note_pic.size),ThemeRing.cell(k,theme_frame))

# 지도를 제자리 한가운데에서 q배 크기로 놓음. 1이면 평소 모습
func grow_map(q: float) -> void:
	var room := map_slot.custom_minimum_size
	map_frame.scale = Vector2.ONE * room.x / 454.0 * q
	map_frame.position = room * (1. - q) * .5

# 땅을 고르면 화면을 덮지 않고 그 땅으로 다가가 지도가 나타남
func enter_levels(from: Rect2, gate: Control = null) -> void:
	show_screen("levels")
	tiles_t = 0.
	pose_tiles()
	start_theme_entry(from, false, gate)

# 칸이 떨어진 정도: 0 = 높이 떠 있음, 1 = 바닥에 닿음
func tile_down() -> float:
	return pow(clampf(tiles_t / TILE_FALL, 0., 1.), 2.)

# k번 칸의 지금 모양. 떠 있을 땐 조금 크고 위에 있다가, 바닥에 닿는 순간 살짝 눌림
func tile_shape(k: int) -> Transform2D:
	if tiles_t == INF: return Transform2D.IDENTITY
	var down := tile_down()
	var grow := Vector2.ONE * lerpf(1.22, 1., down)
	if tiles_t > TILE_FALL:
		var u := minf((tiles_t - TILE_FALL) / TILE_REST, 1.)
		var press := sin(u * PI * 2.) * (1. - u) * .13
		grow = Vector2(1. + press, 1. - press)
	var foot: Vector2 = lv_pos[k] + Vector2(0, 26)
	return Transform2D(0., grow, 0., foot - foot * grow - Vector2(0, TILE_HIGH * (1. - down)))

func tiles_shown() -> bool:
	return tiles_t > 0.

func pose_tiles() -> void:
	for part in tile_parts:
		if not is_instance_valid(part[1]): continue
		var shape := tile_shape(part[0])
		part[1].visible = tiles_shown()
		part[1].scale = shape.get_scale()
		part[1].position = shape * part[2] - part[3]
	lv_board.queue_redraw()

func drop_tiles(delta: float) -> void:
	var before := tiles_t
	tiles_t += minf(delta, .05) * 1000.
	if before < TILE_FALL and tiles_t >= TILE_FALL: sfx.play("knock", -11., .9)
	if tiles_t >= TILE_FALL + TILE_REST: settle_tiles()
	else: pose_tiles()

# 연출을 끝내고 모든 칸을 제자리에
func settle_tiles() -> void:
	tiles_t = INF
	tiles_go = false
	pose_tiles()

func start_theme_entry(from: Rect2, back: bool, gate: Control = null) -> void:
	theme_entry = ThemeEntry.new()
	ui_root.add_child(theme_entry)
	theme_entry.begin(self, cur_theme, from, back, gate)

# 스테이지 고르기 → 테마 고르기
func leave_levels() -> void:
	if theme_entry or tr_t0 >= 0: return
	show_screen("themes")
	if not theme_reveal: start_theme_entry(Rect2(), true)

func draw_level_note() -> void:
	var k := Rules.THEME_ORDER.find(cur_theme)
	if k < 0: return
	var card := level_note
	var tint: Color = THEME_COL[cur_theme]
	card.draw_rect(Rect2(0,0,136,140),Color("261a26"))
	card.draw_rect(Rect2(0,64,136,1),tint.darkened(0.35))
	card.draw_string(font_bold,Vector2(0,84),tr(Rules.TNAME[cur_theme]),HORIZONTAL_ALIGNMENT_CENTER,136,12,tint.lightened(0.38))
	for j in 2:
		card.draw_string(font,Vector2(0,105+17*j),tr(LEVEL_TIPS[k][j]),HORIZONTAL_ALIGNMENT_CENTER,136,12,Color("fff1cc"))

func refresh_levels() -> void:
	tile_parts.clear()
	tiles_t = INF
	tiles_go = false
	level_note.queue_redraw()
	note_pic.queue_redraw()
	for c in lv_board.get_children():
		if c != lv_token and c != title_grid:
			c.queue_free()
	var ls: Array = Rules.theme_levels(cur_theme)
	title_head.text = Rules.TNAME[cur_theme]
	# 뱀 모양 길: 윗줄 왼→오, 아랫줄 오→왼 (끝 칸이 보스)
	var n := ls.size()
	# 칸 수: 튜토리얼 8, 노말·연못·능선·용암 13, 왕궁 11 (끝 두 칸은 중간보스·보스)
	match n:
		8: lv_pos=[Vector2(62,44),Vector2(162,56),Vector2(262,42),Vector2(372,52),Vector2(380,142),Vector2(272,134),Vector2(165,146),Vector2(60,140)]
		11: lv_pos=[Vector2(52,33),Vector2(118,48),Vector2(184,56),Vector2(250,48),Vector2(316,56),Vector2(386,36),Vector2(386,146),Vector2(305,138),Vector2(225,146),Vector2(135,147),Vector2(55,147)]
		_: lv_pos=[Vector2(44,33),Vector2(101,50),Vector2(158,40),Vector2(215,52),Vector2(272,40),Vector2(329,52),Vector2(390,36),Vector2(392,146),Vector2(328,136),Vector2(264,146),Vector2(200,136),Vector2(135,147),Vector2(55,147)]
	if lv_pos.size() != n:   # 판 수가 바뀌면 칸을 고르게 다시 깜
		lv_pos = []
		var top := ceili(n / 2.0)
		for k in n:
			var row := 0 if k < top else 1
			var j := k if row == 0 else n - 1 - k
			var cnt := top if row == 0 else n - top
			lv_pos.append(Vector2(48 + j * 344.0 / maxi(1, cnt - 1), 40 + row * 105))
	lv_cur = -1
	for k in n:
		var i: int = ls[k]
		var L: Dictionary = Rules.LEVELS[i]
		var m: int = stars.get(i, 0)
		var ok := unlocked(i)
		if ok and not passed(i) and lv_cur < 0:
			lv_cur = k
		var kind: String = L.get("kind", "")
		# 축소한 지도에서도 손가락으로 누르는 영역은 유지한다.
		var sz := 64 if kind != "" else 60
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size = Vector2(sz, sz)
		b.position = lv_pos[k] - b.size / 2.0
		b.disabled = not ok
		for state in ["disabled","hover","pressed","normal"]:
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		b.accessibility_name = "%d. %s" % [k+1,tr(L.n)]
		lv_board.add_child(b)
		if kind != "":   # 보스 칸: 체스 말 그림
			var ic := TextureRect.new()
			var sheet := AtlasTexture.new()
			sheet.atlas = preload("res://art/title/boss_map.png")
			var row := maxi(0, ["","water","elec","fire"].find(L.get("bweak","")))
			var column := (2 if kind=="boss" else 0) + int(ok)
			sheet.region = Rect2(column*64,row*64,64,64)
			ic.texture = sheet
			ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ic.size = ic.texture.get_size()
			ic.position = Vector2(floor((sz-ic.size.x)/2), sz/2+14-52)
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(ic)
		else:
			var num := shadow_label(str(k + 1), (Color("#fff1cc") if m != 0 else Color("#301a0b")) if ok else Color("#918698"))
			num.add_theme_font_size_override("font_size", 24)
			if m == 0 and ok:
				num.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
			num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			num.size = b.size
			num.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(num)
		tile_parts.append([k, b.get_child(0), b.position + b.get_child(0).position, b.position])
		if ok and m!=0:   # 칸 아래 별 세 개: 얻은 별은 금색, 아직 못 얻은 별은 빈 별
			var bits := [1, 4, 2]
			for j in 3:
				var st := TextureRect.new()
				st.texture = icon_tex("star" if m & bits[j] else "star_e")
				st.position = lv_pos[k] + Vector2(-23 + j * 16, 24)
				st.mouse_filter = Control.MOUSE_FILTER_IGNORE
				lv_board.add_child(st)
				tile_parts.append([k, st, st.position, Vector2.ZERO])
		var idx := i
		var kk := k
		b.pressed.connect(func():
			lv_last[cur_theme] = kk
			enter_stage(idx, b.get_child(0)))
	title_head.text = tr(Rules.TNAME[cur_theme])+("  ·  "+tr(Rules.LEVELS[ls[lv_cur]].n) if lv_cur>=0 else "")
	title_head.add_theme_font_size_override("font_size",head_size(title_head.text))
	lv_token.visible = false   # 사용자 요청: 판 위 내 말 표시 뺌 (다음 판은 열린 칸으로 보임)
	lv_board.queue_redraw()
	var score := theme_progress(cur_theme)
	title_progress_icon.texture = icon_tex("check" if cur_theme == "tutorial" else "star")
	title_info.text = "%d / %d" % [score.x, score.y]
	lv_dots.text = ""

# 내 말: 지난번 칸에서 지금 칸까지 한 칸씩 폴짝폴짝 이동한 뒤, 제자리에서 살짝 들썩임
func lv_tok_at(k: int) -> Vector2:
	return lv_pos[k] + Vector2(-13.5, -LV_T / 2.0 - 27)

func lv_place_token() -> void:
	if lv_bob:
		lv_bob.kill()
	var from: int = clampi(lv_last.get(cur_theme, lv_cur), 0, lv_pos.size() - 1)
	lv_last[cur_theme] = lv_cur
	lv_token.position = lv_tok_at(from)
	var tw := create_tween()
	lv_bob = tw
	if from < lv_cur:
		tw.tween_interval(0.35)
		for k in range(from + 1, lv_cur + 1):
			var a := lv_tok_at(k - 1)
			var b := lv_tok_at(k)
			tw.tween_method(func(t: float): lv_token.position = a.lerp(b, t) + Vector2(0, -16 * sin(PI * t)), 0.0, 1.0, 0.28)
	tw.tween_callback(func():
		var bt := create_tween().set_loops()
		lv_bob = bt
		var p := lv_tok_at(lv_cur)
		bt.tween_property(lv_token, "position", p + Vector2(0, -3), 0.45).set_trans(Tween.TRANS_SINE)
		bt.tween_property(lv_token, "position", p, 0.45).set_trans(Tween.TRANS_SINE))

# 판 그림: 바탕 체스판 무늬 + 칸 사이를 잇는 점선 길

func px(x,y,w,h,c):
	var r := Rect2(round(x),round(y),w,h).intersection(Rect2(0,0,440,196))
	if r.has_area(): lv_board.draw_rect(r,Color(c))

func slab_px(x,y,w,h,c):
	if w<11 or h<11:
		px(x-w/2+2,y-h/2,w-4,h,c)
		px(x-w/2,y-h/2+2,w,h-4,c)
		return
	px(x-w/2+5,y-h/2,w-10,h,c)
	px(x-w/2+2,y-h/2+2,w-4,h-4,c)
	px(x-w/2,y-h/2+5,w,h-10,c)

func pillar(x,y,h):
	slab_px(x,y+3,24,10,"0f4457")
	px(x-10,y-4,20,8,"37394d")
	px(x-8,y-h,16,h,"4b5263")
	px(x-8,y-h,10,h,"838493")
	px(x-5,y-h,2,h-2,"b0ab9f")
	px(x-10,y-h-2,20,6,"434259")
	px(x-10,y-h-4,20,5,"bbb29b")
	px(x-9,y-h-5,9,4,"8da855")
	px(x-9,y-h-2,4,6,"607b44")

const REGIONS={
	"tutorial":["435f41","517447","978353","e9c48a","587b40","d5d690"],
	"normal":["343040","403949","827473","c7b59a","805541","e2b77f"],
	"elec":["1e2638","293449","6c7589","9aaec0","35626b","78cacf"],
	"lava":["542338","762f35","443546","a87a69","864233","e77943"],
	"mix":["281e39","352747","932a48","ffbd56","8b304f","ffd675"],
	"pond":["1d5f97","2a72ab","b0a48f","e6dabf","537b71","bfd8ac"]}
func evergreen(x,y):
	slab_px(x,y,24,9,"304637")
	px(x-2,y-12,5,13,"643c2e")
	for j in 3:
		for i in 5:
			var w=10-j*2-i
			px(x-w,y-9-j*7-i*2,w*2,3,"203e39")
			px(x-w,y-10-j*7-i*2,w+3,2,"72a548" if j<2 else "94b949")

func torch_at(x,y):
	px(x-2,y-11,5,12,"402331")
	px(x-5,y-14,10,5,"c28649")
	var dy=round(2*sin(clock*.008+x))
	px(x-4,y-22+dy,8,9,"ef542b")
	px(x-1,y-26+dy,4,13,"ff962d")
	px(x-2,y-19,4,6,"ffe887")

func arch():
	var palace=cur_theme=="mix"
	var forge=cur_theme=="lava"
	if cur_theme=="elec":
		for x in [19,91]:
			for i in 19:
				var w=3+i/2
				px(x-w,77+i*4,w*2,4,"201d34")
				px(x-w,77+i*4,w,4,"57516d")
				px(x-w,77+i*4,2,4,"9097bd")
		return
	var stone="463141" if forge else ("645686" if palace else "66617a")
	var trim="efbc62" if palace else ("c66232" if forge else "b7a797")
	for x in [19,91]:
		px(x-10,88,20,65,"282134")
		px(x-8,88,16,61,stone)
		px(x-6,93,4,49,trim)
		for y in [90,135,145]:
			px(x-11,y,22,5,"372434")
			px(x-11,y,22,3,trim)
		if palace:
			for j in 5: px(x-10+j*2,85-j*3,20-j*4,3,trim)
		elif forge: torch_at(x,90)
		else:
			for j in [-1,0,1]: px(x+j*8-3,79,6,10,stone)
	px(9,87,92,12,"241729")
	px(9,85,92,10,stone)
	px(9,85,92,3,trim)
	for x in [30,72]:
		px(x,95,8,21,"b63243")
		px(x,111,8,2,"ffd26b")
	slab_px(55,89,22,16,"392038")
	px(49,89,12,4,"ffc248")
	for x in [49,54,59]: px(x,86,2,5,"ffe480")

func landscape():
	var pal=REGIONS[cur_theme]
	px(0,0,440,196,pal[0])
	match cur_theme:
		"tutorial":
			for i in 220:
				var x=(i*71)%440
				var y=(i*i*13+i*29)%193
				px(x,y,11,3,pal[1])
				px(x+3,y-2,2,3,"86a650")
				if i%8==0: px(x+5,y-3,3,3,"f7d47a")
			for p in [[13,43],[33,27],[112,30],[218,103],[314,35],[420,57],[405,29],[19,180],[110,189],[321,192],[421,184],[182,98]]:
				evergreen(p[0],p[1])
			for x in [5,85,188,270,393]:
				px(x,10,42,4,"8b5634")
				for j in 3: px(x+j*20,5,4,11,"c89961")
			for x in [16,91]:
				px(x,85,4,65,"543728")
				px(x,81,4,4,"ffdf64")
				for j in range(13): px(x+4,86+j,19-abs(6-j),1,"ffcd42" if j==6 else "bd413b")
		"normal":
			for j in 13:
				for i in 16: px(i*32-16*(j%2),16*j,30,14,pal[1] if (i+j)%4 else "49414e")
			for y in [0,184]:
				px(0,y,440,12,"231e30")
				for i in 22:
					px(i*20,y,18,9,"776674")
					px(i*20,y,18,2,"b49a82")
			for x in [14,172,257,423]:
				pillar(x,106,20)
				torch_at(x,84)
		"elec":
			for layer in 2:
				for i in 110:
					var y=roundi((56+layer*32+sin(i*.19+layer)*23+cos(i*.37)*12+sin(i*1.8)*4)/3)*3
					px(i*4,y,4,196-y,["45435f","28263e"][layer])
					px(i*4,y,4,3,["676980","4b4c68"][layer])
			for x in [85,273,398]:
				for i in 18:
					var bx=x-i*2+(14 if i>8 else 0)
					px(bx,i*3,4,3,"ababd9")
					if i==8: px(bx,i*3,16,3,"dbe2ff")
		"lava":
			for i in 85:
				var x=(i*53)%440
				var y=(i*37)%196
				slab_px(x,y,50,21,pal[1])
				px(x,y,15,2,"be4731")
			for i in 110:
				var x=i*4
				if x<105: continue
				var y=round(93+7*sin(x*.046)+3*cos(x*.18))
				px(x,y,4,13,"ee5623")
				px(x,y+3,4,5,"ffae32")
				if i%4==0: px(x,y+3,4,2,"ffef7d")
			for i in 36:
				var x=(i*71)%440
				var h=7+(i*37)%22
				var y=0 if i%2 else 196-h
				px(x,y,25,h,"281c2e")
				px(x+3,y,18,h-4,"453041")
			for i in 40: px(i*83%440,192-fmod(clock*.025+i*49,192),2,3,"ffb344")
		"mix":
			for i in 23:
				for j in 11:
					if (i+j)%2: px(i*20,j*20,20,20,pal[1])
			for y in [5,184]:
				px(0,y,440,6,"6e4b54")
				px(0,y,440,2,"cc964e")
			for x in [12,173,260,427]:
				for j in 4:
					px(x-11+j*2,107-j*4,22-j*4,4,"966152" if j%2 else "eec672")
				px(x-4,76,8,23,"e1c9b3")
				px(x,76,4,23,"9c8385")
				px(x-7,74,14,5,"e4b158")
				torch_at(x,75)
			for x in [107,214,325]:
				px(x,7,16,22,"a42950")
				px(x,25,16,2,"ffd172")
				px(x+6,13,4,7,"ffd172")
	if cur_theme!="tutorial": arch()

# 침수된 정원: 물에 잠긴 바둑판 돌길 위로 분수, 화단, 무너진 아치만 드러남
func planter(x,y,w,bloom):
	px(x-1,y+2,w+2,11,"123c5a")
	px(x,y,w,10,"6f6a78")
	px(x,y,w,3,"c9bda6")
	px(x+2,y-4,w-4,5,"4f7f4b")
	for i in range(0,w-6,6):
		px(x+3+i,y-7-(i*5)%4,6,5,"6f9f4f" if (i/6)%2 else "88b257")
		if bloom and i%12==0: px(x+5+i,y-9-(i*5)%4,3,3,"ffd35a")

func fountain(x,y):
	var t=clock*.001
	for j in 3:   # 둘레로 번지는 물결
		var q=fmod(t*.45+j/3.,1.)
		var half=26+roundi(18*q)
		for side in [-1,1]: px(x+side*half-3,y+5,6,1,"8fd4f2" if q<.5 else "3f8fc0")
		px(x-half*.5,y+12+roundi(3*q),half,1,"5fb0dc" if q<.5 else "2f78a8")
	slab_px(x,y+5,54,19,"123c5a")
	slab_px(x,y+2,50,17,"6f6a78")
	slab_px(x,y-1,50,13,"c9bda6")
	slab_px(x,y-1,42,8,"3fa4e6")
	px(x-4,y-13,8,13,"8c8790")
	px(x-4,y-13,3,13,"c9bda6")
	slab_px(x,y-13,26,7,"8c8790")
	slab_px(x,y-15,26,6,"d9cdb4")
	px(x-9,y-16,18,2,"7fd0ff")
	px(x+17,y-5,9,6,"123c5a")   # 깨진 테두리
	for j in 6:
		var q=fmod(t*1.1+j*.37,1.)
		var side=-1 if j%2 else 1
		px(x+side*(6+8*q),y-17+roundi(-10*q+26*q*q),2,3,"c9efff")

func pond_scene():
	px(0,0,440,196,"1d5f97")
	for j in 9:   # 물속으로 비치는 바둑판 돌바닥
		for i in 19:
			if (i*7+j*5)%11==0: continue   # 떠내려가고 없는 돌
			var wobble=roundi(1.2*sin(clock*.0015+j*.9+i*.3))
			px(i*24-8+wobble,j*23-4,22,21,"2a72ab" if (i+j)%2 else "195487")
	for y in 13:   # 수면의 반짝이는 물살
		for x in 11:
			var dx=(x*47+y*23)%440
			var dy=y*15+(x*11)%9
			if (x+y)%3: continue
			px(dx+roundi(3*sin(clock*.002+x)),dy,9+(x*y)%11,1,"6fc3ee")
			px(dx+14,dy+3,4,1,"a6e2fb")
	# 위아래 둘레: 군데군데 무너진 정원 담
	for i in 22:
		var gone=(i*5)%7==0
		for side in 2:
			if gone and side==i%2: continue
			var y=0 if side==0 else 185
			px(i*20,y,19,11,"4c4a5c" if i%2 else "5b586b")
			px(i*20,y if side==0 else 185,19,3,"b9ad98" if i%2 else "a3988a")
			if (i*3+side)%5==0: px(i*20+3,y+2,9,4,"5f8d4c")
	for p in [[78,8,46,true],[192,8,46,false],[306,8,46,true],[177,186,46,true],[305,186,46,false]]:   # 칸과 별에 안 가리는 자리
		planter(p[0],p[1],p[2],p[3])
	for p in [[146,98,18],[176,104,12],[211,99,20],[330,97,20],[420,94,16],[424,62,11],[8,62,12]]:   # 떠다니는 깨진 돌판
		var bob=roundi(sin(clock*.0018+p[0]))
		slab_px(p[0],p[1]+bob+3,p[2]+4,11,"123c5a")
		slab_px(p[0],p[1]+bob,p[2],9,"857c84")
		slab_px(p[0],p[1]+bob-1,p[2],6,"d1c5ad")
	fountain(268,100)   # 5번 칸의 별과 10번 칸 사이의 가장 넓은 틈. 칸 자리(lv_pos)를 바꾸면 함께 옮김
	# 왕 앞의 아치: 덩굴이 덮인 돌 기둥과 둥근 돌 테
	for x in [19,91]:
		px(x-11,143,22,7,"123c5a")
		px(x-8,109,16,36,"6f6a78")
		px(x-8,109,9,36,"a49b98")
		px(x-5,109,3,36,"d9cdb4")
		for y in [106,140]: px(x-10,y,20,5,"d9c9a9")
	for j in 13:
		var a=PI*(j+.5)/13.
		var c=Vector2(55-36*cos(a),108-15*sin(a))
		slab_px(c.x,c.y,13,12,"5d576a")
		slab_px(c.x,c.y-1,11,9,"d9c9a9" if j%2==0 else "a49b98")
	for p in [[14,102],[18,97],[25,93],[11,109],[13,118],[33,90],[94,107],[96,115]]:
		px(p[0],p[1],8,6,"5f8d4c")
		px(p[0]+1,p[1]-1,5,3,"8cb85a")
	slab_px(55,93,18,14,"51485c")
	slab_px(55,92,14,10,"2f7fc4")
	px(49,92,12,4,"ffc94c")
	for x in [49,54,59]: px(x,89,2,4,"ffe480")

func roads():
	var colors=REGIONS[cur_theme]
	for k in range(1,lv_pos.size()):
		var a:Vector2=lv_pos[k-1]
		var b:Vector2=lv_pos[k]
		var cleared_path = k<=lv_cur or lv_cur<0
		if cur_theme=="mix":
			for j in 3:
				lv_board.draw_line(a,b,[Color("#26172e"),Color("#d49c54"),Color("#9c294a") if cleared_path else Color("#562440")][j],[23,20,16][j])
			for j in range(1,6):
				var center=a.lerp(b,j/6.0)
				for dy in range(-3,4):
					var width=7-abs(dy)*2
					px(center.x-width*.5,center.y+dy,width,1,"de864b" if cleared_path else "80415a")
			continue
		var steps=roundi(a.distance_to(b)/8)
		for j in range(1,steps):
			var p=a.lerp(b,float(j)/steps)
			var turn: bool = absf(b.y-a.y) > absf(b.x-a.x)   # 윗줄에서 아랫줄로 꺾이는 길
			var w=17 if turn else 7
			var h=7 if turn else 15
			if cur_theme=="lava":
				slab_px(p.x,p.y,13,13,"231826")
				slab_px(p.x,p.y,11,10,"f2a434" if cleared_path else "93666a")
				slab_px(p.x,p.y,7,6,"442638")
				continue
			if cur_theme=="tutorial":
				slab_px(p.x,p.y,10,10,"815938" if cleared_path else "48503d")
				slab_px(p.x,p.y-2,9,8,"ffdf8c" if cleared_path else "af9c78")
				continue
			px(p.x-w/2,p.y-h/2+3,w,h,"182b40")
			px(p.x-w/2,p.y-h/2,w,h,colors[2] if cleared_path else "585568")
			px(p.x-w/2,p.y-h/2,w,2,colors[3] if cleared_path else "93818a")
			if cur_theme=="elec":
				px(p.x-2,p.y-2,4,4,"ffda61" if cleared_path else "192931")
			elif cur_theme=="pond": px(p.x-w/2+(j*5)%maxi(1,w-4),p.y+1,4,1,"6f6a78")   # 돌판의 금
	if tiles_t < TILE_FALL and tiles_shown():   # 떨어지는 칸 밑 그림자: 가까워질수록 커지고 진해짐
		var near := tile_down()
		for p in lv_pos:
			var dark := Vector2(50, 40) * lerpf(.55, 1., near)
			lv_board.draw_rect(Rect2((p + Vector2(0, 6) - dark * .5).round(), dark.round()), Color(0, 0, 0, lerpf(.12, .45, near)))
	for k in lv_pos.size():
		if not tiles_shown(): break
		lv_board.draw_set_transform_matrix(tile_shape(k))
		var p:Vector2=lv_pos[k]
		var done=k<lv_cur or lv_cur<0
		var focus=k==lv_cur
		var boss_k := lv_pos.size()-2   # 테마의 끝 두 칸은 중간보스·보스 (튜토리얼은 보스 없음)
		var w=56 if k>=boss_k and cur_theme!="tutorial" else 48
		if k>=boss_k and cur_theme!="tutorial":
			var king := k==boss_k+1
			var w2 := 56 if king else 48
			if focus:
				for j in range(3,0,-1):
					var glow := Color("#ffc74d",.10)
					lv_board.draw_circle(p+Vector2(0,-9),16+4*j,glow)
			if not king:
				for side in [-1,1]:
					px(p.x+side*18-1,p.y-18,2,25,"383349")
					px(p.x+side*18-2,p.y-21,4,4,"ffc758" if focus else "898b92")
					px(p.x+side*18-4,p.y-16,8,11,"c4782c" if focus else "596878")
					px(p.x+side*18-4,p.y-15,8,7,"ffe09d" if focus else "bec6b9")
			slab_px(p.x,p.y+12,w2+4,24,"102c42")
			slab_px(p.x,p.y+9,w2,24,"241d32")
			slab_px(p.x,p.y+7,w2-2,22,"bd6928" if focus else "58516a")
			slab_px(p.x,p.y+4,w2-2,22,"ffe068" if focus else ("e4ae55" if king else "a6b8c0"))
			slab_px(p.x,p.y+4,w2-8,17,"923846" if king else "354f65")
			if done: slab_px(p.x,p.y+31,48,16,"172237")
			continue
		slab_px(p.x,p.y+6,w+8,48,"102e45")
		slab_px(p.x,p.y+3,w+4,46,"252536")
		slab_px(p.x,p.y+3,w,43,"92552e" if focus else "414456")
		slab_px(p.x,p.y-2,w,42,"ffdf72" if focus else (colors[5] if done else "7f8993"))
		slab_px(p.x,p.y-1,w-4,38,"ffb837" if focus else (colors[4] if done else "39445b"))
		if not focus and cur_theme in ["tutorial","pond"]:
			px(p.x-w/2+4,p.y-22,9,3,"88ad52")
			px(p.x-w/2+3,p.y-20,4,6,"648544")
		if not done: continue
		slab_px(p.x,p.y+31,48,16,"172237")

func lv_draw() -> void:
	if cur_theme=="pond": pond_scene()
	else: landscape()
	roads()
	lv_board.draw_set_transform_matrix(Transform2D.IDENTITY)
	if tiles_t < INF: return   # 칸이 다 놓인 뒤에 다음 판 화살표
	if lv_cur >= lv_pos.size()-2 and cur_theme != "tutorial":
		var p:Vector2 = lv_pos[lv_cur]
		var py:float = p.y- (44 if lv_cur==lv_pos.size()-1 else 39) + roundf(sin(clock/270.0))
		for j in 4:
			px(p.x-7+j*2,py+j*2,14-j*4,2,"ffda62")
	elif lv_cur >= 0:
		var point: Vector2 = lv_pos[lv_cur].round() - Vector2(0,(38 if lv_cur >= lv_pos.size()-2 and cur_theme != "tutorial" else (29 if lv_cur==0 else 34))+round(1.5*sin(clock/290.0)))
		for j in 4:
			lv_board.draw_rect(Rect2(point+Vector2(-7+j*2,j*2),Vector2(14-j*4,2)),Color("#ffda62"))

# 스테이지 칸 줄 넘기기
func lv_pages() -> int:
	return maxi(1, ceili(title_grid.get_child_count() / float(LV_PER)))

func lv_go(p: int, instant := false) -> void:
	lv_page = clampi(p, 0, lv_pages() - 1)
	var maxoff := maxf(0.0, title_grid.get_child_count() * (LV_W + LV_GAP) - LV_GAP - lv_strip.custom_minimum_size.x)
	var x := -minf(lv_page * LV_PER * (LV_W + LV_GAP), maxoff)
	if instant:
		title_grid.position.x = x
	else:
		create_tween().tween_property(title_grid, "position:x", x, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var dots := ""
	for i in lv_pages():
		dots += "●" if i == lv_page else "○"
	lv_dots.text = dots if lv_pages() > 1 else ""

func lv_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			lv_drag = {x = ev.position.x, off = title_grid.position.x, moved = false}
		elif not lv_drag.is_empty():
			var dx: float = ev.position.x - lv_drag.x
			if lv_drag.moved:
				lv_go(lv_page + (1 if dx < -30 else (-1 if dx > 30 else 0)))
			# moved 표시는 이번 놓기(눌림 판정)가 끝난 뒤 지움
			var was: bool = lv_drag.moved
			lv_drag = {moved = was}
			get_tree().process_frame.connect(func(): lv_drag = {}, CONNECT_ONE_SHOT)
	elif ev is InputEventMouseMotion and lv_drag.has("x"):
		var dx: float = ev.position.x - lv_drag.x
		if absf(dx) > 6:
			lv_drag.moved = true
		if lv_drag.moved:
			title_grid.position.x = lv_drag.off + dx
	elif ev is InputEventScreenDrag and lv_drag.has("x"):
		lv_drag.moved = true

# 테마 고르기: 둥근 회전판을 돌려 한 테마씩 (theme_ring.gd)
const THEME_COL := {tutorial = Color("#a8dbc6"), normal = Color("#faf0ce"), pond = Color("#3aa0ff"), elec = Color("#facb42"), lava = Color("#ff6b3d"), mix = Color("#a3827c")}

# 제목 글자 크기: 뒤로 버튼과 별 개수 사이에 들어가는 가장 큰 크기
func head_size(t: String) -> int:
	for px in [23, 19, 16, 14]:
		if font_bold.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= 240:
			return px
	return 12

func select_theme(th: String) -> void:
	if gate_memory or theme_reveal or theme_entry or tr_t0 >= 0: return
	if theme_open(th):
		cur_theme = th
		if th != "tutorial" and not memories_seen.has(th) and screen == "themes":
			memories_seen[th] = true
			if write_save() != OK: push_warning("Failed to persist gate memory")
			play_gate(th)
			return
		enter_levels(theme_ring.picture(theme_ring.front()))
		sfx.play("domino", -8.)
		return
	theme_ring.refuse()   # 잠긴 땅: 창을 띄우지 않고 흔들리며 이름 아래 조건이 번쩍임

func refresh_themes() -> void:
	if theme_reveal:
		theme_reveal.finish()
	theme_ring.refresh()
	var total := collection_stars()
	theme_total.text = "%d / %d" % [total.x, total.y]
	if pending_theme != "" and theme_open(pending_theme):
		theme_reveal = ThemeReveal.new()
		themes_box.add_child(theme_reveal)
		theme_reveal.begin(self, pending_theme)
		pending_theme = ""

# =====================================================================
# 화면 전환 (저주받은 보드게임 컨셉), 세 가지:
#  "flip"  평소: 누른 곳부터 체스판 칸이 물결처럼 뒤집히며 덮었다가, 다시 뒤집히며 새 화면이 드러남
#  "gate"  Game Start: 미노킹 무늬가 달린 왕궁 철창이 '쿵' 내려왔다가 다시 끌려 올라감
#  "piece" 스테이지 입장: 거대한 체스말 그림자가 화면 쪽으로 '쿵' 쓰러져 덮고, 먼지가 걷히며 판이 나타남
# 공통 흐름: 덮기(tr_cover ms) → 다음 화면으로 바꾸기(cb) → 걷기(tr_open ms)
# =====================================================================
const TR_CELL := 30.0            # 체스판 한 칸 크기 (480x270 화면이 16x9칸)
const TR_FLIP := 110.0           # 칸 하나가 뒤집히는 시간(ms)
const TR_WAVE := 16.0            # 물결이 한 칸 퍼지는 데 걸리는 시간(ms)
const TR_FALL := 420.0           # 성문이 화면 위 바깥에서 떨어져 닫히는 시간(ms)
const TR_HEAVE := 150.0          # 다시 열릴 때 먼저 '덜컹' 하고 조금 들리는 시간(ms)
const GATE_RAIL := 30.0          # 성문 아래 가로대 높이. 그 밑은 바닥에 박히는 창살 끝
const GATE_DARK := Color(0.02, 0.012, 0.035)   # 창살 사이의 어둠
const GATE_ART := preload("res://art/title/gate.png")           # tools/title/make_gate.py 로 만듦
const GATE_RAIL_ART := preload("res://art/title/gate_rail.png")
const TR_DARK := Color(0.10, 0.075, 0.06)
const TR_LIGHT := Color(0.24, 0.18, 0.13)
const TR_GOLD := Color(0.66, 0.52, 0.30)
var curtain: Control
var tr_t0 := -1.0
var tr_cb = null
var tr_kind := "flip"
var tr_org := Vector2.ZERO       # 물결이 시작되는 곳(누른 자리)
var tr_cover := 360.0
var tr_open := 360.0
var tr_sounds := {}              # 이미 낸 소리 (한 번씩만)
var tr_hold := false             # 맵을 만드는 중: 다 덮은 채로 기다리며 로딩 그림을 보여 줌
var tr_hold_ms := 0.0            # 덮은 채로 기다린 시간 (0이면 아직 다 안 덮임)

func go(cb: Callable, kind := "flip") -> void:
	if tr_t0 >= 0:
		return
	tr_t0 = clock
	tr_cb = cb
	tr_kind = kind
	tr_sounds = {}
	tr_org = curtain.get_local_mouse_position()
	match kind:
		"flip":
			# 가장 먼 칸까지 물결이 닿는 시간 + 뒤집히는 시간
			var far := 0.0
			for c in [Vector2.ZERO, Vector2(curtain.size.x, 0), Vector2(0, curtain.size.y), curtain.size]:
				far = maxf(far, tr_org.distance_to(c) / TR_CELL)
			tr_cover = far * TR_WAVE + TR_FLIP
			tr_open = tr_cover
		"gate":
			tr_cover = TR_FALL + 320.0     # 떨어져 닫힘 + 쿵 하고 잠깐 멈춤 (문장이 보일 만큼)
			tr_open = 620.0
		"piece":
			tr_cover = 520.0 + 140.0
			tr_open = 650.0
	curtain.visible = true
	curtain.mouse_filter = Control.MOUSE_FILTER_STOP

# =====================================================================
# 개발사 로고 화면: 어두운 바탕에 로고가 서서히 나타났다가 (0.8초), 잠시 머문 뒤
# 체스판 칸 뒤집기 전환으로 메인 화면으로 넘어감. 아무 데나 누르면 바로 넘어감
# =====================================================================
const LOGO_IN := 800.0
const LOGO_HOLD := 2200.0
const LOGO_BG := Color8(253, 253, 253)   # 로고 그림 바탕색과 똑같이
var logo_layer: CanvasLayer
var logo_img: TextureRect
var logo_t0 := 0.0
var logo_left := false

func show_logo() -> void:
	logo_layer = CanvasLayer.new()
	logo_layer.layer = 45          # 메뉴보다 위, 화면 전환(50)보다 아래
	add_child(logo_layer)
	var bg := ColorRect.new()
	bg.color = LOGO_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.gui_input.connect(func(ev):
		if (ev is InputEventMouseButton or ev is InputEventScreenTouch) and ev.pressed:
			leave_logo())
	logo_layer.add_child(bg)
	logo_img = TextureRect.new()
	logo_img.texture = load("res://art/brand/logo.png")
	logo_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo_img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # 로고는 도트 그림이 아니라 부드럽게
	logo_img.set_anchors_preset(Control.PRESET_FULL_RECT)
	logo_img.offset_top = 68
	logo_img.offset_bottom = -68
	logo_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo_img.modulate.a = 0.0
	logo_layer.add_child(logo_img)
	logo_t0 = clock

func update_logo() -> void:
	if logo_layer == null or logo_left:
		return
	var q := clock - logo_t0
	var r := clampf(q / LOGO_IN, 0.0, 1.0)
	logo_img.modulate.a = r * r * (3.0 - 2.0 * r)
	if q > LOGO_IN + LOGO_HOLD:
		leave_logo()

func leave_logo() -> void:
	if logo_left:
		return
	logo_left = true
	logo_img.modulate.a = 1.0
	go(func():
		logo_layer.queue_free()
		logo_layer = null)
	tr_org = curtain.size / 2   # 물결은 화면 가운데서 퍼짐
	# 가운데서 퍼지면 덮는 시간이 짧아지므로 다시 계산
	var far := 0.0
	for c in [Vector2.ZERO, Vector2(curtain.size.x, 0), Vector2(0, curtain.size.y), curtain.size]:
		far = maxf(far, tr_org.distance_to(c) / TR_CELL)
	tr_cover = far * TR_WAVE + TR_FLIP
	tr_open = tr_cover

func build_curtain() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	curtain = Control.new()
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	curtain.visible = false
	curtain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # 성문 그림의 도트를 또렷하게
	curtain.draw.connect(_draw_curtain)
	layer.add_child(curtain)

func tr_sound(key: String, f: Callable) -> void:
	if not tr_sounds.has(key):
		tr_sounds[key] = true
		f.call()

func tr_thud() -> void:
	sfx.play("box_thud", -2.0)

# 매 프레임: 소리, 덮기가 끝나면 화면 바꾸기, 다 걷히면 끝
func update_curtain() -> void:
	if tr_t0 < 0:
		return
	var q := clock - tr_t0
	match tr_kind:
		"flip":
			tr_sound("wave", func(): sfx.play("menu_wave", -7.0))
		"gate":
			if q > TR_FALL - 210:   # 소리 파일의 '쿵'이 0.2초쯤 뒤에 나서 미리 틀어 문이 닿는 때에 맞춤
				tr_sound("thud", tr_thud)
			if q > tr_cover + 60:
				tr_sound("creak", func(): sfx.play("creak", -8.0, 1.1))
		"piece":
			if q > 60:
				tr_sound("creak", func(): sfx.play("creak", -6.0, 0.9))
			if q > 320:   # 킹이 쓰러지는 '쿠웅' (소리 앞부분이 0.2초쯤 깔려서 미리 틂)
				tr_sound("thud", func(): sfx.play("break_boss", -3.0))
	if tr_hold and q >= tr_cover:
		tr_hold_ms += q - tr_cover
		view3d.visible = false   # 안 보이는 판은 그리지 않아서 맵을 더 빨리 만듦
		tr_t0 = clock - tr_cover
		q = tr_cover
	if q >= tr_cover and tr_cb != null:
		var cb: Callable = tr_cb
		tr_cb = null
		cb.call()
	if q > tr_cover + tr_open:
		if screen == "intro": intro_player.paused = false
		tr_t0 = -1.0
		curtain.visible = false
		curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.queue_redraw()

func _draw_curtain() -> void:
	if tr_t0 < 0:
		return
	var q := clock - tr_t0
	match tr_kind:
		"flip": _draw_flip(q)
		"gate": _draw_gate(q)
		"piece": _draw_piece(q)
	if tr_hold:
		_draw_loading(tr_hold_ms)

# 로딩 그림: 도미노 다섯 개가 차례로 넘어졌다 다시 일어남 (금방 끝날 때 번쩍이지 않게 조금 뒤에 서서히 나타남)
func _draw_loading(ms: float) -> void:
	var a := clampf((ms - 120.0) / 160.0, 0.0, 1.0)
	if a <= 0.0:
		return
	var mid := (curtain.size / 2).floor()
	curtain.draw_rect(Rect2(mid + Vector2(-92, -48), Vector2(184, 92)), Color(0.05, 0.035, 0.03, 0.9 * a))
	curtain.draw_rect(Rect2(mid + Vector2(-89, -45), Vector2(178, 86)), Color(TR_GOLD, a), false, 1)
	var cols := [Color("4aa3ef"), Color("efe6cf"), Color("ef5b3c"), Color("efe6cf"), Color("f4b92e")]
	var t := fposmod(ms, 1700.0)
	for i in 5:
		var down := clampf((t - 150.0 - i * 110.0) / 170.0, 0.0, 1.0)
		var up := clampf((t - 1050.0 - (4 - i) * 70.0) / 200.0, 0.0, 1.0)
		var lean := deg_to_rad(82.0 if i == 4 else 52.0) * (down * down - up)
		curtain.draw_set_transform(mid + Vector2(-54 + i * 22, 10), maxf(lean, 0.0), Vector2.ONE)
		curtain.draw_rect(Rect2(-10, -32, 10, 32), Color(0.05, 0.035, 0.03, a))
		curtain.draw_rect(Rect2(-9, -31, 8, 30), Color(cols[i], a))
		curtain.draw_rect(Rect2(-9, -17, 8, 1), Color(0.05, 0.035, 0.03, a))
		curtain.draw_rect(Rect2(-6, -25, 2, 2), Color(0.05, 0.035, 0.03, a))
		curtain.draw_rect(Rect2(-6, -10, 2, 2), Color(0.05, 0.035, 0.03, a))
	curtain.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	var txt := tr("판 준비 중")
	var tw := font_bold.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	curtain.draw_string(font_bold, Vector2(roundf(mid.x - tw / 2), mid.y + 31), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.94, 0.8, a))

# 흔들림: 쿵 한 뒤 잠깐 화면이 덜컹 (정수 칸으로 움직여 도트가 번지지 않게)
func tr_shake(q: float, at: float, amp: float) -> Vector2:
	var r := (q - at) / 220.0
	if r < 0.0 or r > 1.0:
		return Vector2.ZERO
	var k := amp * (1.0 - r)
	return Vector2(roundf(sin(q * 0.11) * k), roundf(cos(q * 0.083) * k * 0.6))

# --- 체스판 칸 뒤집기 ---
func _draw_flip(q: float) -> void:
	var vp := curtain.size
	var nx := int(ceilf(vp.x / TR_CELL))
	var ny := int(ceilf(vp.y / TR_CELL))
	var opening := q >= tr_cover
	var qq := q - tr_cover if opening else q
	for j in ny:
		for i in nx:
			var p := Vector2(i * TR_CELL, j * TR_CELL)
			var d := (p + Vector2(TR_CELL, TR_CELL) / 2).distance_to(tr_org) / TR_CELL
			var r := clampf((qq - d * TR_WAVE) / TR_FLIP, 0.0, 1.0)
			# 덮을 땐 0→1 (칸이 뒤집혀 나타남), 걷을 땐 1→0 (다시 뒤집혀 사라짐)
			var s := r if not opening else 1.0 - r
			if s <= 0.0:
				continue
			# 카드처럼 가로로 납작해졌다 펴짐: 폭을 정수로 맞춤
			var w := roundf(TR_CELL * s)
			if w < 2:
				continue
			var x := p.x + roundf((TR_CELL - w) / 2)
			var dark := (i + j) % 2 == 0
			var col := TR_DARK if dark else TR_LIGHT
			if s < 0.999:
				col = col.lightened(0.25 * (1.0 - s))   # 뒤집히는 중엔 옆면이 빛을 받음
			curtain.draw_rect(Rect2(x, p.y, w, TR_CELL), col)
			if s >= 0.999:
				# 칸 테두리 한 점 (아래·오른쪽 어둡게, 위·왼쪽 밝게) 로 돌판 느낌
				curtain.draw_rect(Rect2(x, p.y, w, 1), col.lightened(0.12))
				curtain.draw_rect(Rect2(x, p.y + TR_CELL - 1, w, 1), col.darkened(0.35))
				if not dark:
					curtain.draw_rect(Rect2(x + 13, p.y + 13, 4, 4), col.darkened(0.2))

# --- 왕궁 성문 ---
# off 만큼 밀린 자리에 성문을 그림. 문짝은 화면 가운데, 가로대는 화면 맨 아래에 맞춰서
# 어떤 화면 비율에서도 문장은 가운데에, 가로대는 바닥에 옴
func _draw_gate_at(off: Vector2) -> void:
	var vp := curtain.size
	var bottom := vp.y - GATE_RAIL + off.y
	var at := ((vp - GATE_ART.get_size()) / 2).floor() + off
	# 문짝에서 가로대보다 아래로 나온 부분은 잘라 냄
	var h := clampf(bottom + 2 - at.y, 0.0, GATE_ART.get_height())
	curtain.draw_texture_rect_region(GATE_ART, Rect2(at, Vector2(GATE_ART.get_width(), h)), Rect2(0, 0, GATE_ART.get_width(), h))
	curtain.draw_texture(GATE_RAIL_ART, Vector2(at.x, bottom))

func _draw_gate(q: float) -> void:
	var vp := curtain.size
	var far := vp.y + 24.0   # 창살 끝까지 화면 위로 다 숨는 거리
	if q < TR_FALL:
		# 화면 위 바깥에서 점점 빠르게 떨어짐. 창살 사이로 보이는 뒤 화면은 점점 어두워짐
		var r := q / TR_FALL
		var e := r * r
		curtain.draw_rect(Rect2(Vector2.ZERO, vp), Color(GATE_DARK, 0.7 * e))
		_draw_gate_at(Vector2(0, -roundf(far * (1.0 - e))))
	elif q < tr_cover:
		# 창살 사이가 완전히 캄캄해진 뒤에야 다음 화면으로 바뀌어서, 바뀌는 순간이 안 보임
		curtain.draw_rect(Rect2(Vector2.ZERO, vp), Color(GATE_DARK, minf(0.7 + 0.3 * (q - TR_FALL) / 180.0, 1.0)))
		_draw_gate_at(tr_shake(q, TR_FALL, 5))
		_draw_dust(q - TR_FALL, vp, 1.0)
		_draw_sparks(q - TR_FALL, vp)
	else:
		# 사슬에 걸려 '덜컹' 조금 들렸다가, 단숨에 위로 끌려 올라감
		var t := q - tr_cover
		var up := 10.0 * (1.0 - pow(1.0 - clampf(t / (TR_HEAVE * 0.6), 0.0, 1.0), 3.0))
		if t > TR_HEAVE:
			var r2 := clampf((t - TR_HEAVE) / (tr_open - TR_HEAVE), 0.0, 1.0)
			up += (far - 10.0) * r2 * r2 * (1.6 - 0.6 * r2)
		curtain.draw_rect(Rect2(Vector2.ZERO, vp), Color(GATE_DARK, 1.0 - clampf(t / (tr_open * 0.8), 0.0, 1.0)))
		_draw_gate_at(Vector2(0, -roundf(up)))
		_draw_dust(q - TR_FALL, vp, 1.0)

# 쇠가 돌바닥을 칠 때 튀는 불똥: 창살이 박힌 자리에서 위로 튀었다 떨어짐
func _draw_sparks(t: float, vp: Vector2) -> void:
	var r := t / 300.0
	if r >= 1.0:
		return
	for k in 26:
		var h1 := fposmod(sin(k * 17.137) * 43758.5453, 1.0)
		var h2 := fposmod(sin(k * 53.711) * 12543.137, 1.0)
		var x := vp.x / 2 + (floorf(h1 * 24.0) - 11.5) * 24.0 + (h2 - 0.5) * 70.0 * r
		var y := vp.y - (70.0 + 90.0 * h2) * r + 130.0 * r * r
		var sz := 3.0 if r < 0.35 else (2.0 if r < 0.7 else 1.0)
		var col := Color("ffec9e") if r < 0.3 else (Color("f4c43d") if r < 0.65 else Color("c4582c"))
		curtain.draw_rect(Rect2(Vector2(x, y).round(), Vector2(sz, sz)), col)

# 먼지: 화면 아래쪽에서 도트 알갱이가 퍼지며 사라짐 (같은 순서로 나오게 정해진 난수)
func _draw_dust(t: float, vp: Vector2, amount: float) -> void:
	var r := clampf(t / 600.0, 0.0, 1.0)
	if r >= 1.0:
		return
	var n := int(70 * amount)
	for k in n:
		var h1 := fposmod(sin(k * 12.9898) * 43758.5453, 1.0)
		var h2 := fposmod(sin(k * 78.233) * 12543.137, 1.0)
		var h3 := fposmod(sin(k * 39.425) * 24634.633, 1.0)
		var x0 := h1 * vp.x
		var y0 := vp.y - h2 * 30.0
		var dir := Vector2((h1 - 0.5) * 2.0, -0.4 - h3)
		var p := Vector2(x0, y0) + dir * 70.0 * (1.0 - (1.0 - r) * (1.0 - r))
		var sz := 2.0 + floorf(h3 * 3.0)
		curtain.draw_rect(Rect2(p.round(), Vector2(sz, sz)), Color(0.55, 0.50, 0.44, 0.75 * (1.0 - r)))

# --- 거대한 체스말(킹) 그림자: 네모 블록을 쌓아 만든 실루엣 ---
# 단위 하나 = 1, 바닥 가운데가 (0,0), 위가 -y
const KING_SHAPE := [
	Rect2(-9, -2, 18, 2), Rect2(-8, -4, 16, 2), Rect2(-6, -6, 12, 2),     # 받침
	Rect2(-4, -16, 8, 10), Rect2(-5, -18, 10, 2),                          # 몸통, 띠
	Rect2(-3, -22, 6, 4), Rect2(-5, -24, 10, 2), Rect2(-6, -26, 12, 2),    # 목, 왕관
	Rect2(-1, -31, 2, 5), Rect2(-3, -29.5, 6, 2),                          # 십자가
]

func _draw_king(base: Vector2, unit: float, col: Color, rim: Color) -> void:
	for rr in KING_SHAPE:
		var r: Rect2 = rr
		var a := Rect2(base + r.position * unit, r.size * unit)
		a.position = a.position.round()
		a.size = a.size.round()
		curtain.draw_rect(a.grow(1), rim)
	for rr in KING_SHAPE:
		var r: Rect2 = rr
		var a := Rect2(base + r.position * unit, r.size * unit)
		a.position = a.position.round()
		a.size = a.size.round()
		curtain.draw_rect(a, col)

func _draw_piece(q: float) -> void:
	var vp := curtain.size
	var col := Color(0.035, 0.03, 0.04)
	if q < 520:
		# 1) 화면 안쪽 멀리 서 있던 말이 흔들리다 (0~200ms)
		# 2) 화면 쪽으로 쓰러짐: 위쪽이 다가오며 점점 커져 화면을 덮음
		var dim := clampf(q / 300.0, 0.0, 1.0)
		curtain.draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.35 * dim))
		var r := clampf((q - 160.0) / 360.0, 0.0, 1.0)
		var e := r * r * r
		var wob := sin(q * 0.05) * 0.06 * (1.0 - r) * (1.0 if q < 200 else 0.4)
		var unit := 4.0 * pow(18.0, e)                     # 다가올수록 기하급수로 커짐
		var base := Vector2(vp.x / 2, vp.y - 6 + e * vp.y * 1.4)  # 쓰러지며 아래로 내려감(머리가 화면 쪽으로)
		curtain.draw_set_transform(base, wob, Vector2.ONE)
		_draw_king(Vector2.ZERO, unit, col, TR_GOLD.darkened(0.45))
		curtain.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		if r > 0.8:
			curtain.draw_rect(Rect2(Vector2.ZERO, vp), Color(col, (r - 0.8) / 0.2))
	elif q < tr_cover:
		var sh := tr_shake(q, 520, 5)
		curtain.draw_rect(Rect2(sh - Vector2(8, 8), vp + Vector2(16, 16)), col)
	else:
		# 먼지가 걷히며 판이 나타남: 어둠이 옅어지고 먼지 알갱이가 흩어짐
		var t := q - tr_cover
		var r2 := clampf(t / tr_open, 0.0, 1.0)
		curtain.draw_rect(Rect2(Vector2.ZERO, vp), Color(col, 1.0 - r2 * r2 * (3.0 - 2.0 * r2)))
		var n := 90
		for k in n:
			var h1 := fposmod(sin(k * 12.9898) * 43758.5453, 1.0)
			var h2 := fposmod(sin(k * 78.233) * 12543.137, 1.0)
			var h3 := fposmod(sin(k * 39.425) * 24634.633, 1.0)
			var p := Vector2(h1 * vp.x, h2 * vp.y) + Vector2((h3 - 0.5) * 60.0, -30.0 - h3 * 40.0) * r2
			var sz := 2.0 + floorf(h3 * 3.0)
			var a := clampf(1.0 - r2 * 1.1, 0.0, 1.0) * (0.4 + 0.5 * h2)
			curtain.draw_rect(Rect2(p.round(), Vector2(sz, sz)), Color(0.62, 0.56, 0.48, a))

# =====================================================================
# 게임 가이드: 탭 3개 (조작 / 속성 / 적)
# =====================================================================
const GuideBook = preload("res://guide_book.gd")
var book: GuideBook

# 첫 화면은 가로 480, 세로 270 기준으로 가운데를 고정하고 양옆 궁전을 더 보여 준다.
const CourtArt = preload("res://court_art.gd")
var title_stage: Control
const TitleRuins = preload("res://title_ruins.gd")
var title_ruins: TitleRuins
var pending_collapse := false
var title_settings: Button
var home_buttons: Array[Button] = []
var login_box: Control
var login_buttons: Array[Button] = []
var login_cancel: Button
var login_note: Label

func all_stages_cleared() -> bool:
	for i in Rules.LEVELS.size():
		if not cleared(i): return false
	return not Rules.LEVELS.is_empty()

func layout_title() -> void:
	var area := menu_box.size
	if area.x <= 0 or area.y <= 0:
		return
	var k := minf(area.x / 480.0, area.y / 270.0)
	title_stage.scale = Vector2.ONE * k
	title_ruins.resize_view(area/k)
	title_stage.position = ((area - title_stage.size * k) / 2).round()
	title_settings.position.x = floorf(480 + title_stage.position.x / k - title_settings.size.x - 16)

func update_title_fx(delta: float) -> void:
	if not menu_box.is_visible_in_tree() or logo_layer != null:
		return
	title_ruins.advance(delta, sfx, tr_t0 < 0 and not modal.visible and not (settings and settings.visible))

func build_home() -> void:
	menu_box = Control.new()
	menu_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.add_child(menu_box)
	var backing := ColorRect.new()
	backing.color = Color("#18101d")
	backing.set_anchors_preset(Control.PRESET_FULL_RECT)
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_box.add_child(backing)
	title_stage = Control.new()
	title_stage.size = Vector2(480, 270)
	title_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	menu_box.add_child(title_stage)
	title_ruins = TitleRuins.new()
	title_stage.add_child(title_ruins)
	title_ruins.crown_target.pressed.connect(func():
		if tr_t0 < 0 and title_ruins.tap(): sfx.play("ting",-14.0,1.25))
	if "--livebg" in OS.get_cmdline_user_args():
		backing.hide()
		title_ruins.hide()
	else:
		# 궁전으로 덮인 동안에는 뒤의 3D 뷰포트를 렌더링하지 않는다.
		menu_box.visibility_changed.connect(func(): view3d.visible = not menu_box.is_visible_in_tree())
		view3d.visible = not menu_box.is_visible_in_tree()
	var wordmark := Label.new()
	wordmark.text = "도미노 메이트"
	wordmark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wordmark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wordmark.add_theme_font_override("font", logo_font)
	wordmark.add_theme_font_size_override("font_size", 36)
	wordmark.add_theme_color_override("font_color", Color("#fff1cc"))
	wordmark.add_theme_color_override("font_shadow_color", Color("#140f1b"))
	wordmark.add_theme_constant_override("shadow_offset_y", 3)
	wordmark.position = Vector2(-3, 15)
	wordmark.size = Vector2(302, 52)
	title_stage.add_child(wordmark)
	var sub := Label.new()
	sub.text = "D O M I N O   M A T E"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", logo_font)
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color("#facb42"))
	sub.add_theme_color_override("font_outline_color", Color("#18101d"))
	sub.add_theme_constant_override("outline_size", 3)
	sub.position = Vector2(-92, 67)
	sub.size = Vector2(480, 18)
	title_sub = sub
	sub.visible = lang == "ko"   # 영어는 큰 제목이 이미 Domino Mate
	title_stage.add_child(sub)
	var guide := menu_btn("가이드", true, open_guide, title_stage)
	guide.icon = preload("res://art/title/book.png")
	guide.position = Vector2(40, 215)
	var skins := menu_btn("꾸미기", true, open_skins, title_stage)
	skins.icon = preload("res://art/title/tiles.png")
	skins.position = Vector2(344, 215)
	for b in [guide, skins]:
		b.size = Vector2(96, 44)
		b.draw.connect(CourtArt.trim.bind(b, false))
		b.add_theme_font_override("font", font_bold)
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_constant_override("h_separation", 7)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		for state in ["normal", "hover", "pressed"]:
			var face: StyleBox = b.get_theme_stylebox(state)
			face.content_margin_left = 17
			face.content_margin_right = 17
	var start := menu_btn("게임 시작", false, start_game, title_stage)
	start.add_theme_font_override("font", font_bold)
	start.add_theme_font_size_override("font_size", 24)
	start.position = Vector2(150, 210)
	start.size = Vector2(180, 52)
	start.draw.connect(CourtArt.trim.bind(start, true))
	title_settings = menu_btn("", true, open_settings, title_stage)
	title_settings.icon = preload("res://art/title/gear.png")
	title_settings.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_settings.accessibility_name = "설정"
	title_settings.position.y = 12
	title_settings.add_theme_constant_override("icon_max_width", 15)
	title_settings.size = Vector2(34, 34)
	home_buttons = [guide, skins, start, title_settings]
	build_login_row()
	menu_box.resized.connect(layout_title)
	layout_title()

# ----- 설정 창 (시작 화면에서 엶): 언어 · 음량 · 배경음악 · 효과음 · 진동 -----
# 언어: 처음 켤 땐 폰 언어(한국어면 한국어, 아니면 English)로 자동, 여기서 바꿈
#  코드의 글은 한글 그대로 두고, 화면에 보일 때 번역표 i18n/en.po에서 같은 한글을 찾아 영어로 바꿈
#  버튼·라벨은 고도가 알아서 바꾸고, 직접 그리는 글이나 숫자가 섞인 글은 tr("...")로 바꿈
var settings: Control
var lang := "ko"
var title_sub: Label

func load_lang() -> void:
	var cf := read_save()
	if cf == null:
		cf = ConfigFile.new()
	lang = cf.get_value("settings", "lang", "ko" if OS.get_locale_language() == "ko" else "en")
	for a in OS.get_cmdline_user_args():   # 시험용: -- --lang=en
		if a.begins_with("--lang="):
			lang = a.substr(7)
	TranslationServer.set_locale(lang)

func set_lang(to: String) -> void:
	if to == lang:
		return
	lang = to
	TranslationServer.set_locale(lang)
	caption_font.spacing_glyph = 1 if lang == "ko" else 0
	title_sub.visible = lang == "ko"
	write_save()
	refresh_settings()
	redraw_all(ui_root)   # 직접 그린 글은 다시 그려야 바뀜

func redraw_all(n: Node) -> void:
	if n is CanvasItem:
		n.queue_redraw()
	for c in n.get_children():
		redraw_all(c)

const Credits = preload("res://credits.gd")
var credits_box: Control

func open_credits() -> void:
	if credits_box == null:
		credits_box = dim_layer()
		var view := Credits.new()
		credits_box.get_child(1).add_child(view)
		view.setup(self, func(): credits_box.hide())
	credits_box.move_to_front()
	credits_box.show()

func open_settings() -> void:
	if settings == null:
		build_settings()
	refresh_settings()
	settings.visible = true

var set_btns := {}

const SettingsArt = preload("res://settings_art.gd")
const PRIVACY_URL := "https://stubborn-donkey.github.io/privacy/domino-mate/"

func build_settings() -> void:
	settings = dim_layer()
	var pc := PanelContainer.new()
	var margin := StyleBoxEmpty.new()
	margin.set_content_margin_all(12)
	margin.content_margin_top = 9
	pc.add_theme_stylebox_override("panel", margin)
	pc.custom_minimum_size = Vector2(304, 0)
	pc.draw.connect(func(): MenuArt.frame(pc))
	settings.get_child(1).add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	pc.add_child(v)
	var head := HBoxContainer.new()
	head.custom_minimum_size.y = 28
	v.add_child(head)
	var t := shadow_label("설정", Color("#ffe3a0"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.position = Vector2(0,3)
	t.size = Vector2(280,17)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label_layer := Control.new()
	label_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(label_layer)
	label_layer.add_child(t)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	icon_btn("close", func(): settings.visible = false, head)
	# 언어: 두 칸 중 고른 쪽이 금색
	var lr := set_row(v, "언어 / Language")
	for k in [["ko", "한국어"], ["en", "English"]]:
		var b := mk_btn(k[1], func():
			set_lang(k[0]), lr)
		b.custom_minimum_size = Vector2(64, 22)
		set_btns["lang_" + k[0]] = b
	# 음량
	var vr := Control.new()
	vr.custom_minimum_size.y = 40
	v.add_child(vr)
	var gauge := SettingsArt.new()
	vr.add_child(gauge)
	gauge.setup("음량", font)
	set_btns.gauge = gauge
	var sl := HSlider.new()
	sl.min_value = 0
	sl.max_value = 10
	sl.step = 1
	sl.value = round(volume * 10)
	sl.position = Vector2(83, 0)
	sl.size = Vector2(145,40)
	sl.accessibility_name = "음량"
	set_btns.slider = sl
	sl.focus_mode = Control.FOCUS_NONE
	pix_slider(sl)
	sl.value_changed.connect(func(x):
		gauge.level = int(x)
		gauge.queue_redraw()
		volume = x / 10.0
		apply_volume()
		sfx.play("domino", -4.0, 1.2))
	sl.drag_ended.connect(func(_c): write_save())
	vr.add_child(sl)
	set_btns.music = set_toggle(v, "배경음악", func():
		sfx.music_on = not sfx.music_on
		write_save())
	set_btns.sound = set_toggle(v, "효과음", func():
		sfx.mute = not sfx.mute
		write_save())
	set_btns.vib = set_toggle(v, "진동", func():
		vib_on = not vib_on
		write_save()
		buzz(30, 0.6))
	# 개인정보처리방침: 작은 글자 링크 (스토어 심사·이용자 확인용, 스튜디오 홈페이지)
	var pp := Button.new()
	pp.flat = true
	pp.focus_mode = Control.FOCUS_NONE
	pp.text = "개인정보처리방침"
	pp.accessibility_name = "개인정보처리방침 열기"
	pp.add_theme_font_size_override("font_size", 12)
	for st in ["font_color", "font_hover_color", "font_pressed_color"]:
		pp.add_theme_color_override(st, Color("#b9a27a") if st == "font_color" else Color("#ffe3a0"))
	pp.pressed.connect(func(): OS.shell_open(PRIVACY_URL))
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 12)
	v.add_child(foot)
	foot.add_child(pp)
	var tm: Button = pp.duplicate(0)
	tm.text = "이용 규칙"
	tm.accessibility_name = "이용 규칙 열기"
	tm.pressed.connect(func(): OS.shell_open(TERMS_URL))
	foot.add_child(tm)
	var cr: Button = pp.duplicate(0)
	cr.text = "만든 사람들"
	cr.accessibility_name = "만든 사람들 열기"
	cr.pressed.connect(open_credits)
	foot.add_child(cr)
	var ac: Button = pp.duplicate(0)
	ac.text = "계정"
	ac.accessibility_name = "계정 열기"
	ac.pressed.connect(func():
		settings.visible = false
		open_account("account"))
	foot.add_child(ac)

func set_row(parent: Node, label: String) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 3)
	parent.add_child(r)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(100, 0)
	l.add_theme_color_override("font_color", Color("#e5cfa1"))
	r.add_child(l)
	return r

func set_toggle(parent: Node, label: String, cb: Callable) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 36
	parent.add_child(b)
	var art := SettingsArt.new()
	b.add_child(art)
	art.setup(label, font)
	b.pressed.connect(func():
		cb.call()
		refresh_settings(b))
	return b

func refresh_settings(changed: Button = null) -> void:
	set_btns.slider.set_value_no_signal(round(volume*10))
	set_btns.gauge.level = roundi(volume*10)
	set_btns.gauge.queue_redraw()
	# 음량 막대는 글 뒤에서 시작 (영어 Volume 이 더 길어서)
	var bar_x := maxf(83, 48 + font.get_string_size(tr("음량"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
	set_btns.slider.position.x = bar_x
	set_btns.slider.size.x = 228 - bar_x
	for k in ["ko", "en"]:
		var b: Button = set_btns["lang_" + k]
		var on: bool = lang == k
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, pix_box(GOLD if on else WOOD))
		for fc in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(fc, Color("#301a0b") if on else Color("#faf0ce"))
	for k in [["music", sfx.music_on], ["sound", not sfx.mute], ["vib", vib_on]]:
		var button: Button = set_btns[k[0]]
		var art := button.get_child(0) as SettingsArt
		button.accessibility_name = tr("%s 켜짐" if k[1] else "%s 꺼짐") % tr(art.caption)
		art.update_switch(k[1], button == changed)

# =====================================================================
#  도미노 꾸밈(스킨): 속성마다 따로 3단계 (사용자 결정 12-15)
#   0 기본 = 처음부터
#   1 강화 = 그 속성 도미노로 적 30마리 처치
#   2 최종 = 누적 50처치 + 해당 테마 왕 + 테마 별 (부족분은 도전 별로 보충)
#   얻은 단계 중 하나를 골라 끼움 → 내 도미노 모양이 바뀜 (그림: art/skins, tools/skins/make_skins.py)
# =====================================================================
const SKIN_KEYS := ["none", "fire", "water", "elec"]
const SKIN_THEME := {none = "normal", fire = "lava", water = "pond", elec = "elec"}
const SKIN_KILLS := 30
const FINAL_KILLS := 50
# 단계 이름 (속성마다 다름)
const SKIN_NAMES := {none = ["석판", "금장", "왕관", "왕의 유산"], fire = ["불씨", "화염", "업화"], water = ["물방울", "물결", "심해"], elec = ["섬광", "번개", "뇌전"]}
var skin_kills := {none = 0, fire = 0, water = 0, elec = 0}
var skin_eq := {none = 0, fire = 0, water = 0, elec = 0}     # 끼운 단계
var skin_seen := {none = 0, fire = 0, water = 0, elec = 0}   # 단계별 알림 비트
var skins_box: Control
var skins_tab := "none"   # SKIN_KEYS 중 하나, 또는 "hidden"(히든 스킨: 개발자 모드에서만)
var skin_reveals := {}
var final_skins := {}
const START_STARS := 3   # 처음부터 가진 도전 별
var star_wallet: Control
var challenge_stars := START_STARS:
	set(value):
		challenge_stars = value
		if star_wallet: star_wallet.queue_redraw()
var stars_earned := 0
var skin_dialog: Control
var last_star_run := ""
var last_star_stage := 0
var last_star_count := 0
const SkinStand = preload("res://skin_stand.gd")

func skey(el: String) -> String:
	return "none" if el == "" else el

# 테마의 별: [얻은 수, 전체 수]
# 튜토리얼 별은 판별 기록에만 남기고 테마 진행도는 완료한 판 수로 표시한다.
func theme_progress(th: String) -> Vector2i:
	if th == "tutorial":
		var levels := Rules.theme_levels(th)
		return Vector2i(levels.filter(cleared).size(), levels.size())
	return theme_star_count(th)

func collection_stars() -> Vector2i:
	var total := Vector2i.ZERO
	for th in Rules.THEME_ORDER:
		total += theme_star_count(th)
	return total

func theme_star_count(th: String) -> Vector2i:
	if th == "tutorial":
		return Vector2i.ZERO
	var got := 0
	var ls: Array = Rules.theme_levels(th)
	for i in ls:
		got += star_n(int(stars.get(i, 0)))
	return Vector2i(got, ls.size() * 3)

var skin_dev_all := false   # 개발자: 꾸밈 전부 열기 (저장됨)
func final_ready(k: String) -> bool:
	return skin_kills[k] >= FINAL_KILLS and cleared(Rules.theme_levels(SKIN_THEME[k])[-1])

func skin_price(k: String) -> int:
	var score := theme_star_count(SKIN_THEME[k])
	return ceili(maxi(0, score.y - score.x) / 2.0)

func skin_open(k: String, tier: int) -> bool:
	if tier == 0: return true
	if tier == 3: return dev_on and k == "none"   # 히든 스킨: 여는 조건을 정하기 전까지 개발자 모드에서만
	if tier == 1: return skin_dev_all or skin_kills[k] >= SKIN_KILLS
	return tier == 2 and (skin_dev_all or final_skins.has(k) or (final_ready(k) and skin_price(k) == 0))

func can_buy_skin(k: String, price: int) -> bool:
	return not skin_open(k, 2) and final_ready(k) and price > 0 and price == skin_price(k) and price <= challenge_stars

func buy_skin(k: String, price: int) -> bool:
	if not can_buy_skin(k, price): return false
	challenge_stars -= price
	final_skins[k] = true
	var old: int = skin_seen[k]
	skin_seen[k] |= 2
	if write_save() == OK: return true
	challenge_stars += price
	final_skins.erase(k)
	skin_seen[k] = old
	say("저장 실패 · 도전 별 사용 취소")
	return false

func close_skin_dialog() -> void:
	if skin_dialog:
		skin_dialog.hide()
		skin_dialog.queue_free()
		skin_dialog = null

func show_skin_dialog(k: String, reveal: bool) -> void:
	var price := skin_price(k)
	if skin_dialog or (not reveal and not can_buy_skin(k, price)): return
	skin_dialog = dim_layer()
	var layer := skin_dialog
	var panel := preload("res://skin_unlock_panel.gd").new()
	layer.get_child(1).add_child(panel)
	var accept := func():
		if skin_dialog != layer: return
		close_skin_dialog()
		if reveal:
			equip_skin(k, 2)
		elif buy_skin(k, price):
			refresh_skins()
			sfx.play("ting")
			show_skin_dialog(k, true)
	panel.setup(self, k, 2, SKIN_NAMES[k][2], theme_star_count(SKIN_THEME[k]), challenge_stars, reveal, accept, close_skin_dialog)
	layer.show()

func equip_skin(k: String, tier: int) -> void:
	if not skin_open(k, tier): return
	var previous: int = skin_eq[k]
	skin_eq[k] = tier
	board.skin_eq = skin_eq
	if write_save() != OK:
		skin_eq[k] = previous
		say("장착 저장 실패")
		return
	sfx.equip_skin(k, tier)
	refresh_skins()

# 새로 열린 단계가 있으면 한 번만 알림
func check_skin_unlocks() -> void:
	for k in SKIN_KEYS:
		for tier in [1, 2]:
			if skin_open(k, tier) and (skin_seen[k] & tier) == 0:
				skin_seen[k] |= tier
				skin_reveals[k+str(tier)] = true
				say(tr("새 꾸밈: %s 도미노 '%s', 도미노 꾸미기에서 끼우기") % [tr(Rules.EL["" if k == "none" else k].n), tr(SKIN_NAMES[k][tier])])

func open_skins() -> void:
	if skins_box == null:
		skins_box = dim_layer()
	refresh_skins()
	skins_box.visible = true

func refresh_skins(animate_tab := false) -> void:
	var cc: Node = skins_box.get_child(1)
	for n in cc.get_children():
		n.hide()
		n.queue_free()
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", pix_box(WSLAB, Vector2(10, 7)))
	pc.custom_minimum_size = Vector2(440, 0)
	cc.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	pc.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := shadow_label("도미노 꾸미기", Color("#facb42"))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var badge := Control.new()
	var label_w := ceilf(font.get_string_size(tr("도전 별"),HORIZONTAL_ALIGNMENT_LEFT,-1,12).x)   # 영어는 길어서 칸을 글자에 맞춤
	var badge_w := maxf(96, label_w + 60)
	badge.custom_minimum_size = Vector2(badge_w + 5,22)
	head.add_child(badge)
	badge.draw.connect(func():
		badge.draw_rect(Rect2(0,1,badge_w,21),Color("181020"))
		badge.draw_rect(Rect2(1,2,badge_w-2,1),Color("705485"))
		badge.draw_texture(icon_tex("star_dare"),Vector2(6,5))
		badge.draw_string(font,Vector2(25,16),tr("도전 별"),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("eed8ff"))
		badge.draw_string(font_bold,Vector2(badge_w-35,16),str(challenge_stars),HORIZONTAL_ALIGNMENT_RIGHT,30,12,Color("ffe293")))
	icon_btn("close", func(): skins_box.visible = false, head)
	# 속성 탭
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	v.add_child(tabs)
	var keys: Array = SKIN_KEYS + (["hidden"] if dev_on else [])
	for k: String in keys:
		var on: bool = k == skins_tab
		var tab_name: String = "히든" if k == "hidden" else Rules.EL["" if k == "none" else k].n
		var unread := not on and (skin_reveals.has(k+"1") or skin_reveals.has(k+"2"))
		var b := mk_btn("", func():
			if skins_tab == k:
				return
			skins_tab = k
			sfx.play("click", -6.0)
			refresh_skins(true), tabs)
		b.accessibility_name = tab_name
		b.flat = true
		b.custom_minimum_size = Vector2(0, 30)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var gem := preload("res://skin_tab.gd").new()
		b.add_child(gem)
		gem.font = font
		gem.setup(keys.find(k), tab_name, on, unread, animate_tab)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var k: String = "none" if skins_tab == "hidden" else skins_tab
	var theme_key: String = SKIN_THEME[k]
	var revealed := false
	for tier: int in ([3] if skins_tab == "hidden" else [0, 1, 2]):
		var unlocked := skin_open(k, tier)
		var card := Button.new()
		card.flat = true
		if skin_eq[k] != tier:
			card.set_meta("action_sfx", true)
		card.disabled = not unlocked
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = Vector2(136, 174)
		row.add_child(card)
		var stand := SkinStand.new()
		stand.font = font
		card.add_child(stand)
		var fresh := unlocked and skin_reveals.erase(k+str(tier))
		revealed = revealed or fresh
		stand.setup(board, k, tier, SKIN_NAMES[k][tier], not unlocked, skin_eq[k] == tier, fresh)
		if not unlocked:
			var info := preload("res://skin_goal.gd").new()
			card.add_child(info)
			var boss := cleared(Rules.theme_levels(theme_key)[-1])
			var payable := tier == 2 and can_buy_skin(k, skin_price(k))
			info.star_icon = icon_tex("star_dare")
			info.setup(stand, theme_key, skin_kills[k], SKIN_KILLS if tier == 1 else FINAL_KILLS, theme_star_count(theme_key), boss, challenge_stars, skin_price(k), payable)
			if payable:
				card.disabled = false
				card.pressed.connect(show_skin_dialog.bind(k, false))
		else:
			card.pressed.connect(func():
				if skin_eq[k] == tier: stand.replay()
				else: equip_skin(k, tier))
	if revealed:
		write_save()

func open_guide() -> void:
	if not book:
		book = GuideBook.new()
		help.get_child(1).add_child(book)
		book.setup(self)
	help.move_to_front()
	help.show()
	guide_tab(0)

func guide_tab(i: int) -> void:
	book.select(i)

func selection_backdrop(parent: Control) -> void:
	var court := TextureRect.new()
	court.texture = preload("res://art/title/court.png")
	court.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	court.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	court.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	court.set_anchors_preset(Control.PRESET_FULL_RECT)
	court.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(court)

func selection_header(parent: Control, caption: String, back_text: String, target: String) -> Label:
	var back := menu_btn(back_text, true, leave_levels if target == "themes" else show_screen.bind(target), parent)
	back.icon = icon_tex("arrow_l")
	back.position = Vector2(10, 8)
	back.size = Vector2(90, 34)
	var heading := shadow_label(caption, Color("#fff1cc"))
	heading.add_theme_font_size_override("font_size", 23)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.anchor_right = 1.0
	heading.offset_top = 12
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(heading)
	return heading

# 3x5 점 글씨 (숫자·점·v만): 버전 번호처럼 아주 작게 보일 글에 씀
const TINY := {
	"0": "111101101101111", "1": "010110010010111", "2": "111001111100111", "3": "111001111001111",
	"4": "101101111001001", "5": "111100111001111", "6": "111100111101111", "7": "111001001001001",
	"8": "111101111101111", "9": "111101111001111", ".": "000000000000100", "v": "000000101101010",
}
func tiny_text(c: CanvasItem, t: String, col: Color) -> void:
	var x := 0.0
	for ch in t:
		var g: String = TINY.get(ch, "")
		for k in g.length():
			if g[k] == "1":
				c.draw_rect(Rect2(x + k % 3, k / 3, 1, 1), col)
		x += 2.0 if ch == "." else 4.0

func build_title() -> void:
	title = Control.new()
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(title)
	# 모드 고르기·스테이지 고르기 배경: 시작화면 그림을 어둡게 깔아 같은 분위기로
	title_bg = Control.new()
	title_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_child(title_bg)
	var tbg := TextureRect.new()
	tbg.texture = load("res://art/title/title_bg.png")
	tbg.set_anchors_preset(Control.PRESET_FULL_RECT)
	tbg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tbg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tbg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_bg.add_child(tbg)
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.05, 0.08, 0.68)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_bg.add_child(dim)
	build_home()
	dev_btn = mk_btn("개발자", press_dev, menu_box)
	dev_btn.anchor_left = 1.0
	dev_btn.anchor_right = 1.0
	dev_btn.anchor_top = 1.0
	dev_btn.anchor_bottom = 1.0
	dev_btn.offset_left = -64
	dev_btn.offset_right = -6
	dev_btn.offset_top = -76
	dev_btn.offset_bottom = -56
	dev_btn.visible = is_dev()
	# 버전 표시 (왼쪽 위, 3x5 점 글씨로 아주 작게): 메인에 올릴 때마다 웹 배포가 번호를 올림
	var bid: String = preload("res://build_info.gd").VERSION
	var ver := Control.new()
	ver.position = Vector2(4, 3)
	ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ver.draw.connect(func(): tiny_text(ver, "v" + bid, Color(0.98, 0.94, 0.81, 0.5)))
	menu_box.add_child(ver)
	if not "--livebg" in OS.get_cmdline_user_args():
		var ink := ColorRect.new()
		ink.set_anchors_preset(Control.PRESET_FULL_RECT)
		ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://title_palette.gdshader")
		ink.material = paint
		menu_box.add_child(ink)
	# --- 시작 영상 (누르면 건너뛰기) ---
	intro_box = Control.new()
	intro_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.add_child(intro_box)
	intro_player = VideoStreamPlayer.new()
	intro_player.stream = load("res://intro/intro.ogv")
	intro_player.expand = true
	intro_player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # 영상은 480x270 도트 그대로, 키울 때 뭉개지지 않게
	var cinema := ColorRect.new()
	cinema.color = Color("#100d15")
	cinema.set_anchors_preset(Control.PRESET_FULL_RECT)
	cinema.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_box.add_child(cinema)
	# 원본은 모두 보이고 남는 공간만 같은 장면의 색으로 채운다.
	var surround := TextureRect.new()
	surround.texture = intro_player.get_video_texture()
	surround.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	surround.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	surround.set_anchors_preset(Control.PRESET_FULL_RECT)
	surround.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tint := ShaderMaterial.new()
	tint.shader = preload("res://intro_fill.gdshader")
	surround.material = tint
	intro_box.add_child(surround)
	intro_box.resized.connect(func():
		surround.visible = absf(intro_box.size.x - intro_box.size.y * 16.0 / 9.0) > 1.0)
	var frame := AspectRatioContainer.new()
	frame.ratio = 16.0 / 9.0
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_box.add_child(frame)
	intro_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_player.finished.connect(intro_done.bind(true))
	# 상자 뚜껑이 열리는 동안 영상은 멈춰 있어 까맣게 비어 보였음 → 첫 장면 그림을 뒤에 깔아 둠
	var first := TextureRect.new()
	first.texture = preload("res://intro/first.png")
	first.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	first.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	first.set_anchors_preset(Control.PRESET_FULL_RECT)
	first.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(first)
	frame.add_child(intro_player)
	intro_box.gui_input.connect(func(ev):
		if (ev is InputEventMouseButton or ev is InputEventScreenTouch) and ev.pressed:
			intro_done())
	var skip := shadow_label("탭하여 건너뛰기", Color("#fff1cc"))
	skip.name = "SkipPrompt"
	skip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skip.add_theme_constant_override("outline_size", 3)
	skip.add_theme_color_override("font_outline_color", Color("#18101d"))
	skip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.offset_left = -104
	skip.offset_top = -26
	intro_box.add_child(skip)
	# --- 모드 고르기 ---
	modes_box = Control.new()
	modes_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.add_child(modes_box)
	selection_backdrop(modes_box)
	modes_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	modes_box.add_child(modes_content)
	var mcc := CenterContainer.new()   # 네 칸을 가운데에 모아, 둘레로 배경 그림이 보이게
	mcc.set_anchors_preset(Control.PRESET_FULL_RECT)
	mcc.offset_top = 32
	mcc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modes_content.add_child(mcc)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	mcc.add_child(hb)
	mcc.resized.connect(fit_modes.bind(mcc,hb))
	fit_modes(mcc,hb)
	mode_card(hb, "스토리", "퍼즐을 풀고\n별 모으기", [
		"적을 모두 쓰러뜨리면 별 1개",
		"힌트 없이 첫 시도에 성공하면 별 +1",
		"목표 개수 이내로 깨면 별 1개 추가",
		"스테이지마다 첫 힌트 무료",
	], func(): go(func(): show_screen("themes")), "stage")
	mode_card(hb, "도전", "무작위 8판\n뒤 보스전", [
		"무작위 8판 후 보스 등장",
		"남은 적마다 체력 1 감소 (보스는 3)",
		"캡슐 %d코인부터 · 1장 선택",
		"별이 붙은 말까지 모두 쓰러뜨리면",
	], open_challenge, "challenge")
	mode_card(hb, "메이트 아레나", "서로 만든\n맵에 도전", Arena.GUIDE, open_arena, "arena")
	mode_card(hb, "위클리 메이트", "매주 새 맵\n총점 겨루기", [
		"매주 월요일 오전 9시 새 맵 공개",
		"부순 말 하나 +10 · 전멸 +80",
		"도미노 -2 · 2칸과 갈래 -3 · 속성 -4",
		"못 깨도 총점이 순위에 남음",
	], open_daily, "daily")
	selection_header(modes_content,"모드 선택","처음 화면","menu")
	name_plate = menu_btn("", true, open_account.bind("account"), modes_content)
	name_plate.anchor_left = 1.0
	name_plate.anchor_right = 1.0
	name_plate.offset_left = -156
	name_plate.offset_right = -10
	name_plate.offset_top = 8
	name_plate.offset_bottom = 42
	name_plate.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	# 상자 없이 작은 글씨만. 누를 수 있는 자리는 넓게 둠
	name_plate.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	name_plate.add_theme_font_size_override("font_size", 12)
	for box in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		name_plate.add_theme_stylebox_override(box, StyleBoxEmpty.new())
	name_plate.add_theme_color_override("font_color", Color("#ffe08a"))
	name_plate.add_theme_color_override("font_outline_color", Color("#140a1a"))
	name_plate.add_theme_constant_override("outline_size", 4)
	account.changed.connect(show_dev)
	arena = Arena.new()
	title.add_child(arena)
	arena.setup(self)
	themes_box = Control.new()
	themes_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.add_child(themes_box)
	selection_backdrop(themes_box)
	theme_ring = ThemeRing.new()
	themes_box.add_child(theme_ring)
	theme_ring.setup(self)
	theme_heading = selection_header(themes_box,"테마 선택","모드 선택","modes")
	var totals := HBoxContainer.new()
	totals.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	totals.offset_left = -94
	totals.offset_top = 11
	totals.offset_right = -14
	totals.offset_bottom = 37
	totals.alignment = BoxContainer.ALIGNMENT_END
	themes_box.add_child(totals)
	var star_icon := TextureRect.new()
	star_icon.texture = icon_tex("star")
	star_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	totals.add_child(star_icon)
	theme_total = shadow_label("",Color("#fff1cc"))
	totals.add_child(theme_total)
	# --- 스테이지 고르기 ---
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_child(cc)
	title_sel = VBoxContainer.new()
	title_sel.add_theme_constant_override("separation", 6)
	cc.add_child(title_sel)
	cc.offset_top = 44
	levels_head = Control.new()
	levels_head.set_anchors_preset(Control.PRESET_FULL_RECT)
	levels_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_child(levels_head)
	title.move_child(levels_head,cc.get_index())
	selection_backdrop(levels_head)
	ThemeRing.dim(levels_head)
	title_head = selection_header(levels_head, "", "테마 선택", "themes")
	# 보드게임 판: 칸들이 뱀 모양 길로 이어지고, 내 말이 지금 칸 위에 서 있음
	lv_board = Control.new()
	lv_board.custom_minimum_size = Vector2(440, 196)
	lv_board.draw.connect(lv_draw)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	title_sel.add_child(row)
	var slot := Control.new()
	row.add_child(slot)
	map_slot = slot
	map_frame = slab(lv_board, Vector2(4, 4))
	slot.add_child(map_frame)
	level_note = Control.new()
	level_note.custom_minimum_size = Vector2(136,140)
	level_note.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	level_note.draw.connect(draw_level_note)
	note_pic = Control.new()
	note_pic.size = Vector2(136,64)
	note_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note_pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	note_pic.material = theme_ring.material
	note_pic.draw.connect(draw_note_pic)
	level_note.add_child(note_pic)
	note_frame = slab(level_note,Vector2(2,2))
	note_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(note_frame)
	var fit := func():
		var width := clampf(cc.size.x - 170,310,385)
		var ratio := width / 454.0
		map_frame.scale = Vector2.ONE * ratio
		slot.custom_minimum_size = Vector2(width,ceilf(210*ratio))
	cc.resized.connect(fit)
	fit.call()
	title_grid = HBoxContainer.new()   # (안 씀: 예전 이름 유지용)
	title_grid.hide()
	lv_board.add_child(title_grid)
	lv_token = TextureRect.new()
	lv_token.texture = icon_tex("token")
	lv_token.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lv_token.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lv_token.size = Vector2(27, 27)
	lv_token.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv_board.add_child(lv_token)
	var foot := HBoxContainer.new()
	levels_head.add_child(foot)
	foot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	foot.offset_left = -94
	foot.offset_top = 11
	foot.offset_right = -14
	foot.offset_bottom = 37
	foot.alignment = BoxContainer.ALIGNMENT_END
	title_progress_icon = TextureRect.new()
	title_progress_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	foot.add_child(title_progress_icon)
	foot.add_theme_constant_override("separation", 4)
	title_info = shadow_label("", Color("#e5cfa1"))
	title_info.add_theme_color_override("font_color",Color("#fff1cc"))
	foot.add_child(title_info)
	lv_dots = shadow_label("", Color("#facb42"))
	foot.add_child(lv_dots)
	# 인트로 전환용 막 (맨 위)
	flash_rect = ColorRect.new()
	flash_rect.color = Color("#07040900")
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.visible = false
	title.add_child(flash_rect)

# 고르기 화면 공통 머리: 왼쪽 위 뒤로 가기 버튼 + 가운데 어두운 나무 명패에 금색 제목
# (모드·테마·스테이지 고르기 세 화면이 같은 자리·같은 모양, 화면 통일 12-18)
var levels_head: Control
func screen_head(parent: Node, title_t: String, back_t: String, back_cb: Callable) -> Label:
	var back := mk_btn(back_t.trim_prefix("← "), back_cb, parent)
	back.icon = icon_tex("arrow_l")
	back.add_theme_constant_override("h_separation", 4)
	back.custom_minimum_size = NAV_BTN
	back.position = Vector2(8, 5)
	var cc := CenterContainer.new()
	cc.anchor_right = 1.0
	cc.offset_top = 5
	cc.offset_bottom = 31
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cc)
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", pix_box(DARKWOOD, Vector2(3, 3)))
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(plate)
	var inner := PanelContainer.new()
	inner.add_theme_stylebox_override("panel", pix_box(PAPER, Vector2(14, 2)))
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(inner)
	var l := shadow_label(title_t, HEAD_GOLD)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(l)
	return l

# 모드 소개 칸 하나 (칸 어디를 눌러도 들어감)
var mode_rec := {}   # 모드 칸 아래 내 기록 줄: "stage"/"challenge" → [아이콘, 글]
class ModeHelpButton extends Button:
	func _has_point(point: Vector2) -> bool:
		# 글자는 작아도 손가락으로 누르기 쉽게 36칸. 옆 카드를 침범하지 않게 카드 안쪽(왼쪽 아래)으로 넓힘
		return Rect2(size.x-33,-3,36,36).has_point(point)

func show_mode_guide(key: String, lines: Array, enter := Callable()) -> void:
	if modal.visible or tr_t0 >= 0: return
	finish_mode_entry()
	var guide := preload("res://mode_guide.gd").new()
	modal_panel.hide()
	popup = guide
	modal.get_child(1).add_child(guide)
	var confirm := func():
		if popup != guide: return
		close_modal()
		if not enter.is_valid(): return
		mode_briefed[key] = true
		write_save()
		enter.call()
	guide.present(self, key, lines, enter.is_valid(), confirm)
	modal.show()

func fit_modes(area: Control, row: HBoxContainer) -> void:
	# 16:9에서는 원래 폭을 유지하고 긴 화면에서는 그림과 터치 영역을 함께 넓힌다.
	var width := minf(area.size.x - 22, 782)
	row.custom_minimum_size.x = maxf(width,0)
	row.add_theme_constant_override("separation",clampi(roundi((width-458)/30)+6,6,14))

# 모드 칸의 그림. art/modes/이름.png (94×84, stage·challenge·arena·daily) 를 넣으면 그 그림을 씀
func mode_art(rec: String) -> Control:
	var frame := Control.new()
	frame.custom_minimum_size = Vector2(94, 84)
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path := "res://art/modes/%s.png" % rec
	if ResourceLoader.exists(path):
		var pic := TextureRect.new()
		pic.texture = load(path)
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(pic)
		pic.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	else:
		var scenes := {"stage": CourtArt.Scene.ROAD, "challenge": CourtArt.Scene.THRONE,
			"arena": CourtArt.Scene.WORKSHOP, "daily": CourtArt.Scene.CALENDAR}
		var art := CourtArt.new(scenes[rec], icon_tex("star"))
		art.set_anchors_preset(Control.PRESET_FULL_RECT)
		frame.add_child(art)
	return frame

func mode_card(parent: Node, name_: String, caption: String, lines: Array, cb: Callable, rec: String) -> void:
	var stage_mode := rec == "stage"
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pc := slab(v, Vector2(5, 6))
	pc.custom_minimum_size = Vector2(110, 198)
	# 고정된 칸은 등장 중에도 최종 위치에서 선택할 수 있다.
	var slot := Control.new()
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(slot)
	slot.add_child(pc)
	pc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pc.minimum_size_changed.connect(func(): slot.custom_minimum_size = pc.get_combined_minimum_size())
	slot.custom_minimum_size = pc.get_combined_minimum_size()
	mode_cards.append(pc)
	v.add_child(mode_art(rec))
	var label := shadow_label(caption, Color("#fff1cc"))
	label.add_theme_font_override("font", caption_font)
	label.custom_minimum_size = Vector2(94, 30)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 11)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(label)
	# 내 기록: 어두운 홈 안에 아이콘 + 한 줄 (모드 화면을 열 때마다 새로 채움)
	var rp := PanelContainer.new()
	rp.add_theme_stylebox_override("panel", pix_box(WSLAB_D, Vector2(3, 2)))
	rp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(rp)
	var rh := HBoxContainer.new()
	rh.add_theme_constant_override("separation", 4)
	rh.alignment = BoxContainer.ALIGNMENT_CENTER
	rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rp.add_child(rh)
	var ic := TextureRect.new()
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rh.add_child(ic)
	var rl := res_label("", Color("#facb42"))
	rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rh.add_child(rl)
	mode_rec[rec] = [ic, rl]
	var select := func():
		if modal.visible or tr_t0 >= 0: return
		finish_mode_entry()
		if rec in ["arena", "daily"] or mode_briefed.has(rec) or (not stage_mode and has_run_save()):
			cb.call()
		else:
			show_mode_guide(rec,lines,cb)
	var action := menu_btn(name_, not stage_mode, select, v)
	action.custom_minimum_size.y = 44
	if rec in ["arena", "daily"]:
		var palette := [JADE, JADE_H] if rec == "arena" else [VIOLET, VIOLET_H]
		for i in 3:
			action.add_theme_stylebox_override(["normal","hover","pressed"][i], push_box(1 if i == 2 else 4, i > 0, false, palette[mini(i, 1)]))
		action.add_theme_color_override("font_shadow_color", Color("#171522"))
	# 설명 및 버튼 외의 빈 공간을 눌러도 입장
	var tap := func(ev):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
			select.call()
	slot.gui_input.connect(tap)
	pc.gui_input.connect(tap)
	# 오른쪽 위 [?]: 누르면 설명 창
	var q := ModeHelpButton.new()
	q.accessibility_name = tr("%s 모드 설명") % tr(name_)
	q.text = "?"
	q.focus_mode = Control.FOCUS_NONE
	q.add_theme_font_size_override("font_size", 9)
	q.pressed.connect(func(): show_mode_guide(rec,lines))
	var qa := Control.new()   # 칸 안쪽 오른쪽 위에 겹쳐 놓기
	qa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qa.set_anchors_preset(Control.PRESET_FULL_RECT)
	pc.add_child(qa)
	q.anchor_left = 1.0
	q.anchor_right = 1.0
	q.offset_left = -10
	q.offset_right = 0
	q.offset_top = 0
	q.offset_bottom = 11
	qa.add_child(q)
	# 상자 없이 글자만. 어떤 그림 위에서도 보이게 어두운 외곽선을 두름
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		q.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	q.add_theme_color_override("font_color",Color("#fff1cc"))
	q.add_theme_color_override("font_hover_color",Color("#ffe08a"))
	q.add_theme_color_override("font_pressed_color",Color("#facb42"))
	q.add_theme_color_override("font_outline_color",Color("#140a1a"))
	q.add_theme_constant_override("outline_size",3)
	q.size = Vector2(10,11)

# 나무 테두리 안에 어두운 돌판 (시작화면 그림의 돌바닥·나무 상자 느낌)
func slab(inner: Control, pad: Vector2) -> PanelContainer:
	var outer := PanelContainer.new()
	outer.add_theme_stylebox_override("panel", pix_box(DARKWOOD, Vector2(3, 3)))
	var stone := PanelContainer.new()
	stone.add_theme_stylebox_override("panel", pix_box(PAPER, pad))
	stone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(stone)
	stone.add_child(inner)
	return outer

# 그림자 진 글씨 (어두운 배경 위 제목용)
func shadow_label(t: String, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font_bold)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color("#170d0e"))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l

# =====================================================================
# 캡슐 기계 뽑기
# =====================================================================
# 캡슐 속 도미노 속성: 일반(무속성)이 70%. 속성은 섞어서 효과만 주는 용도 (사용자 요청 12-17)
func r_el() -> String:
	if cap_th == "normal" or randf() < 0.7:
		return ""
	return r_el3()

func r_el3() -> String:
	if cap_th == "normal":
		return ""
	if Rules.THE.has(cap_th) and randf() < 0.45:
		return Rules.THE[cap_th]
	return Rules.pick(["fire", "water", "elec"])

# 유물은 카드 수와 무관하게 한 번만 판정한다. 나머지 보상은 종류별로 비복원 추출.
const RELIC_PERCENT := 7
var gacha_force := ""   # tests/demo.gd --relic 전용

func capsule_options() -> Array:
	var count := 4 if relics.has("lucky") else 3
	var options := []
	var missing := Rules.RELICS.keys().filter(func(k): return not relics.has(k))
	if relics.size() < RelicRules.LIMIT and (gacha_force == "relic" or randi_range(1, 100) <= RELIC_PERCENT):
		missing.shuffle()
		for k in missing.slice(0, mini(count, RelicRules.LIMIT-relics.size()) if gacha_force == "relic" else 1):
			options.append({relic = k, rar = "유물", cc = Color("#5cdbb0")})
	# 체력이 가득 찬 일반 테마에서도 네 가지 선택지를 보장한다.
	var weights := {single = 40, big = 25, split = 15, mixed = 6}
	if hp < max_hp:
		weights.heal = 8
	while options.size() < count:
		var total := 0
		for weight in weights.values():
			total += weight
		var roll := randi_range(1, total)
		for kind in weights.keys():
			roll -= weights[kind]
			if roll <= 0:
				options.append(capsule_reward(kind))
				weights.erase(kind)
				break
	options.shuffle()
	return options

func capsule_reward(kind: String) -> Dictionary:
	match kind:
		"heal":
			return {heal = mini(3, max_hp - hp), rar = "회복", cc = Color("#e2a940")}
		"big":
			return {items = [["big", r_el()], ["n", ""], ["n", ""]], rar = "2칸 꾸러미", cc = Color("#3aa0ff")}
		"split":
			return {items = [["split", r_el()], ["n", ""], ["n", ""]], rar = "갈래 꾸러미", cc = Color("#facb42")}
		"mixed":
			return {items = [["big", ""], ["split", ""]], rar = "혼합 꾸러미", cc = Color("#c7a4ff")}
		_:
			return {items = [["n", r_el3()], ["n", ""], ["n", ""], ["n", ""], ["n", ""]], rar = "1칸 꾸러미", cc = Color("#a8dbc6")}

func capsule_price() -> int:
	return mini(MAX_CAPSULE_PRICE, COST + int(run.get("shop_draws", 0)))

func pay_capsule() -> bool:
	var price := capsule_price()
	if coins < price: return false
	coins -= price
	run.shop_draws = int(run.get("shop_draws", 0)) + 1
	return true

func gacha(mode: String) -> void:
	if mode == "shop":
		if not pay_capsule(): return
		if visit_on: record.draws += 1
		ui()
	# 다음에 할 판의 테마 (보스가 살아 있으면 같은 판 다시)
	var nxt := stage + 1 if mode == "free" and not (is_boss() and boss_survived()) else stage
	var idx := (nxt - 1) % 9
	cap_th = Rules.STAGES[idx].th
	show_capsules(mode,capsule_options(),nxt)

func show_capsules(mode: String, opts: Array, nxt: int) -> void:
	capsule_cards.clear()
	clear_modal("스테이지 보상" if mode == "free" else "캡슐 뽑기")
	var banner := modal_box.get_child(-1) as Label
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.custom_minimum_size.y = 22
	banner.draw.connect(MenuArt.heading.bind(banner, font_bold, banner.text))
	banner.text = ""
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	modal_box.add_child(row)
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_BEGIN
	footer.add_theme_constant_override("separation", 8)
	modal_box.add_child(footer)
	var domino := preload("res://domino_icon.gd").new()
	domino.custom_minimum_size = Vector2(18,21)
	domino.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	domino.draw.connect(func():
		domino.draw_set_transform(Vector2.ZERO, 0, Vector2(0.75,0.75))
		domino.draw_piece({k="n",el=""},10,26))
	footer.add_child(domino)
	for key in ["domino","heart","coin2"]:
		if key != "domino":
			var icon := TextureRect.new()
			icon.texture = icon_tex(key)
			icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			footer.add_child(icon)
		var amount := res_label({"domino":str(hand.size()),"heart":"%d/%d"%[hp,max_hp],"coin2":str(coins)}[key], Color("ffe5ba"))
		amount.custom_minimum_size = Vector2(32,21)
		amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		footer.add_child(amount)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	details.add_theme_constant_override("separation", 0)
	footer.add_child(details)
	var note := tr("다음 뽑기 %d코인") % capsule_price()
	if mode == "free":
		var heading := res_label(("NEXT " if nxt > stage else "") + stage_name(nxt), Color("ffda8c"), 16)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		details.add_child(heading)
		note = tr("도미노 %d개 권장") % Rules.need_curve(nxt)
	var info := res_label(note, Color("c9b5a2"), 11)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	details.add_child(info)
	gacha_lock = false
	var n_opt := opts.size()
	for i in n_opt:
		var o: Dictionary = opts[i]
		var b := Button.new()
		b.custom_minimum_size = Vector2(124 if n_opt < 4 else 94, 128)
		b.focus_mode = Control.FOCUS_NONE
		b.clip_contents = true   # 캡슐은 카드 위 가장자리에서 떨어져 들어옴
		b.add_theme_stylebox_override("normal", pix_box(WSLAB, Vector2(4, 6)))
		b.add_theme_stylebox_override("hover", pix_box(WSLAB_H, Vector2(4, 6)))
		b.add_theme_stylebox_override("pressed", pix_box(WSLAB_D, Vector2(4, 6)))
		var card := CapsuleCard.new()
		b.add_child(card)
		card.setup(self,o,i,int(b.custom_minimum_size.x))
		capsule_cards.append(card)
		b.accessibility_name = Rules.RELICS[o.relic].n if o.has("relic") else o.rar
		b.pressed.connect(func():
			if gacha_lock: return
			if capsule_cards.any(func(c): return not c.revealed):
				gacha_skip()
				return
			gacha_lock = true
			var source := b.global_position + Vector2(b.size.x/2, 24)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for card_button in row.get_children():
				card_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sfx.play("get_item", -3.0)
			# 고른 카드: 금빛으로 번쩍 커짐, 나머지는 흐려짐 → 잠깐 뒤 받기
			for c in row.get_children():
				var tw0 := c.create_tween()
				tw0.tween_property(c, "modulate", Color(1.6, 1.4, 0.8) if c == b else Color(0.35, 0.35, 0.4), 0.18)
			b.pivot_offset = b.size / 2.0
			var tw1 := b.create_tween()
			tw1.tween_property(b, "position:y", b.position.y - 4.0, 0.08)   # 크기 대신 위로 톡 (점 크기 유지)
			if o.has("items"):
				tw1.tween_callback(card.collect.bind(domino))
				tw1.tween_interval(CapsuleCard.FLIGHT)
			else:
				tw1.tween_interval(0.3)
			tw1.tween_callback(func():
				gacha_lock = false
				if o.has("relic"):
					relics[o.relic] = 1
					RelicRules.acquired(run,o.relic)
					side_open = false
				elif o.has("heal"):
					hp = mini(max_hp, hp + o.heal)
				else:
					for it in o.items:
						add_piece(it[0], it[1])
						# 판 중에 뽑은 도미노는 다시 하기 때도 가방에 남게 시작 상태에도 넣어 둠
						if mode == "shop" and not snap.is_empty():
							snap.hand.append(hand[-1].duplicate(true))
				sort_hand()
				close_modal()
				if mode == "free":
					var boss_alive: bool = is_boss() and map.enemies.any(func(e): return e.type == "boss" and not e.get("dead", false))
					if not boss_alive:
						stage += 1
					await start_stage()
				else:
					if o.has("relic"):
						relic_tip = o.relic
						say("")
					else:
						say(tr("캡슐 획득 · ") + tr(o.rar))
					save_run("stage" if phase == "place" else "pushed")
					ui()
				if o.has("relic"):
					rail.acquire(o.relic,source - rail.global_position)))
		row.add_child(b)
	modal.visible = true
	sfx.play("click", -4.0)

const CapsuleCard = preload("res://capsule_card.gd")
var gacha_lock := false
var capsule_cards: Array[CapsuleCard] = []

func gacha_skip() -> void:
	for card in capsule_cards:
		if is_instance_valid(card): card.finish()

# 캡슐 반쪽 그림
func cap_half(c: Color, top: bool) -> ImageTexture:
	var key := "cap%s%s" % [c.to_html(), top]
	if _tex.has(key):
		return _tex[key]
	var w := 20
	var h := 12
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ol := Color("#170d0e")
	for y in h:
		for x in w:
			var fx := (x + 0.5 - w / 2.0) / (w / 2.0)
			var fy := (y + 0.5) / float(h) if not top else (h - y - 0.5) / float(h)
			var r := fx * fx + fy * fy * 0.92
			if r > 1.0:
				continue
			var edge := r > 0.72 or (top and y == h - 1) or (not top and y == 0)
			var col: Color
			if top:
				col = c.darkened(0.25) if fx > 0.35 else c
				if fx < -0.2 and fy > 0.35 and fy < 0.75 and fx > -0.65:
					col = c.lightened(0.45)   # 빛 반사
				if fx < -0.45 and fy > 0.45 and fy < 0.6:
					col = Color("#faf0ce")
				if y >= h - 2:
					col = Color("#f5c542") if y == h - 2 else Color("#ea8c2c")   # 금띠 윗쪽
			else:
				col = Color("#3e3541") if fx < 0.2 else Color("#3e3541")
				if fx < -0.4 and fy > 0.25 and fy < 0.6:
					col = Color("#5c5560")
				if y <= 1:
					col = Color("#ea8c2c") if y == 0 else Color("#a2642f")   # 금띠 아래쪽
			img.set_pixel(x, y, ol if edge and r > 0.8 else col)
	if not top:
		# 황동 걸쇠와 청록색 보석
		img.fill_rect(Rect2i(7,0,6,5),ol)
		img.fill_rect(Rect2i(8,0,4,5),Color("#b86732"))
		img.fill_rect(Rect2i(8,0,4,4),Color("#ffcf64"))
		img.fill_rect(Rect2i(9,1,2,2),Color("#238075"))
		img.set_pixel(9,1,Color("#abffe4"))
		for col in [4,15]:
			img.fill_rect(Rect2i(col,2,1,6),Color("#995234"))
			img.set_pixel(col,2,Color("#ffdd82"))
	img.resize(w * 2, h * 2, Image.INTERPOLATE_NEAREST)
	var tx := ImageTexture.create_from_image(img)
	_tex[key] = tx
	return tx

# 빛줄기 (32x32 도트를 2배): 가운데 둥근 빛 + 위아래좌우 긴 빛줄기 + 대각선 짧은 빛줄기 (계단 3단 밝기)
func rays_tex(c: Color) -> ImageTexture:
	var key := "rays" + c.to_html()
	if _tex.has(key):
		return _tex[key]
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := c.lightened(0.55)
	var mid := c.lightened(0.15)
	var lo := c.darkened(0.25)
	var put := func(x: int, y: int, col: Color) -> void:
		if x >= 0 and y >= 0 and x < n and y < n and img.get_pixel(x, y).a < col.a + 0.01:
			img.set_pixel(x, y, col)
	var cx := 16
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cx).length()
			if d < 4.0:
				put.call(x, y, Color(hi, 0.9))
			elif d < 6.5:
				put.call(x, y, Color(mid, 0.55))
			elif d < 8.5:
				put.call(x, y, Color(lo, 0.3))
	# 곧은 빛줄기 4개 (폭 2, 끝으로 갈수록 어둡게)
	for k in range(6, 16):
		var col := Color(hi, 0.85) if k < 10 else (Color(mid, 0.6) if k < 13 else Color(lo, 0.35))
		for w in [-1, 0]:
			put.call(cx + w, cx - k, col)
			put.call(cx + w, cx + k - 1, col)
			put.call(cx - k, cx + w, col)
			put.call(cx + k - 1, cx + w, col)
	# 대각선 짧은 빛줄기 4개
	for k in range(5, 11):
		var col2 := Color(mid, 0.6) if k < 8 else Color(lo, 0.35)
		put.call(cx + k - 1, cx + k - 1, col2)
		put.call(cx - k, cx - k, col2)
		put.call(cx + k - 1, cx - k, col2)
		put.call(cx - k, cx + k - 1, col2)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	var tx := ImageTexture.create_from_image(img)
	_tex[key] = tx
	return tx

# =====================================================================
# 매 프레임: 연출 시계, 카메라, 그림
# =====================================================================
const WeeklyPanel = preload("res://weekly_panel.gd")

func current_music() -> String:
	if story != null or gate_memory != null or screen == "intro" or (logo_layer != null and not logo_left):
		return ""
	if stage_result != null and stage_result.in_ending():
		return ""
	if popup is WeeklyPanel and popup.is_visible_in_tree():
		return "weekly"
	if title.visible:
		return "menu"
	if mode == "arena":
		return "weekly" if arena.playing.has("weekly") else "game"
	var theme_key: String = map.get("decor", map.get("theme", ""))
	if theme_key == "boss": return "mix"
	return theme_key if theme_key in Rules.THEME_ORDER else "game"

func _process(delta: float) -> void:
	stall_watch.tick(self)
	clock += delta * 1000.0
	if tiles_go: drop_tiles(delta)
	tick_play_clock(delta)
	if draft_due >= 0.0 and clock >= draft_due:
		flush_drafts()
	update_curtain()
	if generating: return
	update_logo()
	welcome()
	update_title_fx(delta)
	if theme_ring.is_visible_in_tree() or title_sel.visible:
		var frame := int((clock - theme_ring.since) / 100.0) % ThemeRing.FRAMES
		if theme_frame != frame:
			theme_frame = frame
			if title_sel.visible:
				note_pic.queue_redraw()
			else:
				theme_ring.queue_redraw()
	if lv_board and title_sel.visible:
		lv_board.queue_redraw()
	sfx.music(current_music())
	var on_board := not title.visible and not play_away and not paused and story == null and boss_entry == null and not map.is_empty() and phase in ["place","anim"]
	sfx.board_audio(map.get("decor",map.get("theme","")) if on_board else "", phase == "anim", delta)
	if board.ambience:
		board.ambience.advance(delta,on_board and phase=="place" and not arrival and not side_open and not modal.visible and not help.visible and not dock.details.visible and tr_t0<0)
	if first_light_pending and not arrival and on_board and tr_t0 < 0 and not modal.visible and not msg.visible:
		first_light_pending = false
		if phase == "place" and map.doms.is_empty(): sfx.play("guide_light",-14.)
	if map.is_empty():
		return
	if story != null: return
	if stage_result != null:
		stage_result.advance(delta)
		return
	var now := clock
	# 적을 0.35초 꾹 누르면 그 적의 쓰러지는 모양 표를 보여 줌
	if down != null and inspect_e == null and down.c != null and drag_dir == null and now - down.get("t", now) > 350:
		for e in map.enemies:
			if not e.get("dead", false) and e.x == down.c.x and e.y == down.c.y:
				inspect_e = e
				piece_info.begin(self,e)
				hover = null
				board.set_ghost(null, 0, null)
				buzz(15, 0.4)
	var at := 1e9
	var animating := false
	if anim != null:
		var dt := minf(50.0, now - anim.last)
		anim.last = now
		if paused:
			dt = 0.0
		# 안전장치: 히트스톱이 비정상으로 길면(0.5초 넘게 남음) 바로 풀어 줌 → 연출이 멈춰 버리지 않게
		if anim.stop - now > 500.0:
			anim.stop = 0.0
		# 연쇄가 이어질수록 빨라지고, 맞을 때 잠깐 멈추고(히트스톱), 마지막 처치 뒤엔 느려짐(슬로모션)
		if now >= anim.stop:
			var sp := 1.0 + 0.07 * minf(maxf(anim.at, 0.0), 10.0)
			if anim.last_kill != null and anim.at > anim.last_kill and anim.at < anim.last_kill + 1.2:
				sp = 0.28
			anim.at += dt / anim.step * sp
		at = anim.at
		animating = true
		while anim.ei < anim.ev.size() and anim.ev[anim.ei].t <= at:
			fire_event(anim.ev[anim.ei], now)
			anim.ei += 1
	# 흔들림: 도미노가 바닥에 닿을 때, 적이 맞을 때
	var sh := 0.0
	if animating:
		if now < anim.stop:
			sh = 4.0
		for d in map.doms:
			if d.get("fell", false):
				var L: float = d.fallT + 1
				if at >= L and at < L + 0.3:
					sh = maxf(sh, 1.5 * (1 - (at - L) / 0.3))
		for h in anim.hits:
			if at >= h.t and at < h.t + 0.4:
				var kl: bool = h.kill
				sh = maxf(sh, (9.0 if kl else (5.0 if h.dmg else 2.0)) * (1 - (at - h.t) / 0.4))
	board.shake = sh
	update_layout(delta, at, animating)
	board.update_frame(at, animating, now / 1000.0)
	if arrival and arrival.advance(delta,sfx):
		finish_arrival()
	if hint_burst:
		hint_burst.age += delta
		if hint_burst.age >= HintBurst.END or phase != "place" or not show_sol:
			hint_burst = null
	update_hints()
	if inspect_e != null:
		if down == null or phase != "place" or title.visible or side_open or modal.visible or help.visible:
			inspect_e = null
			down = null
		else:
			piece_info.locate(self)
	piece_info.visible = inspect_e != null
	overlay.queue_redraw()
	pause_btn.visible = animating and not paused and not title.visible
	if anim != null and at > anim.end:
		result_beat = at
		anim = null
		set_paused(false)
		end_stage()

# 지금 연쇄가 일어나는 곳들의 가운데 (카메라가 따라갈 곳)
func chain_focus(at: float):
	var sum := Vector3.ZERO
	var n := 0.0
	for f in anim.falls:
		if at >= f.t - 0.3 and at < f.t + 1.2:
			var d: Dictionary = map.doms[f.d]
			var fv: Vector2i = Rules.D8[d.dir]
			var q := clampf(at - f.t, 0, 1)
			sum += Vector3(d.x + 0.5 + fv.x * q * 0.6, 0.3, d.y + 0.5 + fv.y * q * 0.6)
			n += 1
	for h in anim.hits:
		if at >= h.t - 0.3 and at < h.t + 0.6:
			var e: Dictionary = map.enemies[h.e]
			var p = board.enemy_pos(e, at, true)
			sum += Vector3(p.x + 0.5, 0.4, p.y + 0.5) * 1.5
			n += 1.5
	# 쪼개져 날아가는 비숍·나이트 조각도 따라감 (나이트 L자 끝이 화면 밖으로 늦게 들어오던 것)
	for e in map.enemies:
		if e.get("fmode", "") != "split" or not e.has("ftc"):
			continue
		var t0: float = e.ftc - 0.45
		if at >= t0 - 0.1 and at < e.ftc + 0.6:
			var q := clampf((at - t0) / 0.45, 0.0, 1.0)
			for hf in e.fhalves:
				var to: Vector2 = hf.to
				sum += Vector3(e.x + 0.5 + to.x * q, 0.4, e.y + 0.5 + to.y * q) * 1.5
				n += 1.5
	# 굴러가는 구슬도 따라감 (굴러가는 동안 + 멈춘 뒤 조금)
	for i in map.balls.size():
		var b: Dictionary = map.balls[i]
		if not b.has("path") or b.path.size() < 2 or i >= board.ball_nodes.size():
			continue
		if at >= b.path[0].t and at < b.path[-1].t + 0.4:
			var bp: Vector3 = board.ball_nodes[i].position
			sum += Vector3(bp.x, 0.3, bp.z) * 2
			n += 2
	if n == 0:
		return null
	return sum / n

# 화면 좌표의 안전 영역을 게임 단위로 환산한다. 배경과 판의 해상도는 유지한다.
var edge_insets := Vector2.ZERO
var edge_check_at := 0.0

static func lateral_insets(screen_safe: Rect2, screen_transform: Transform2D, width: float) -> Vector2:
	if not screen_safe.has_area():
		return Vector2.ZERO
	var safe := screen_transform.affine_inverse() * screen_safe
	var left := maxf(0, ceilf(safe.position.x))
	var right := maxf(0, ceilf(width - safe.end.x - 0.001))
	if left + right >= width:
		return Vector2.ZERO
	return Vector2(left, right)

func update_layout(delta: float, at: float, animating: bool) -> void:
	var vp := get_viewport().get_visible_rect().size
	# 가로 방향을 반대로 돌리면 창 크기는 그대로여도 안전 영역이 바뀔 수 있다.
	if (OS.has_feature("android") or OS.has_feature("ios")) and clock >= edge_check_at:
		edge_check_at = clock + 500.0
		edge_insets = lateral_insets(DisplayServer.get_display_safe_area(), get_viewport().get_screen_transform(), vp.x)
	var left := edge_insets.x
	var right := edge_insets.y
	if modes_box.visible:
		var spare_width := maxf(0, vp.x - 480)
		var ratio := minf(1, spare_width / maxf(1,left+right))
		modes_content.offset_left = floorf(left * ratio)
		modes_content.offset_right = -floorf(right * ratio)
	rail.position.x = left
	pause_btn.position.x = vp.x - right - 28
	var k := 1.0 - exp(-delta * 5.0)
	# 연출 중에는 도구 줄을 내려 숨기고 화면 전체로 보여줌
	dock_t = lerpf(dock_t, 0.0 if (animating or res_panel.visible) else 1.0, 1.0 - exp(-delta * 10.0))   # 결과 중에도 숨김
	side_t = lerpf(side_t, 1.0 if side_open and not animating else 0.0, 1.0 - exp(-delta * 12.0))
	# 아래 줄과 위 메뉴 버튼: 연출 중에는 화면 밖으로 밀려 숨고, 판이 화면 전체를 씀
	var dh := DOCK_H * dock_t
	if dock.position.x != left:
		# 좌우 반전 시 보관함 폭이 같아도 전체 화면 설명창의 원점은 바뀐다.
		dock.details.position.x = -left
		dock.details.queue_redraw()
	dock.position = Vector2(left, vp.y - (roundf(dh*arrival.tray) if arrival else dh))
	dock.size = Vector2(vp.x - left - right, DOCK_H)
	if help.visible and book:
		var center := help.get_child(1) as CenterContainer
		var spare := maxf(0, vp.x - book.custom_minimum_size.x)
		var shift := clampf(roundf((left - right) / 2.0), -floorf(spare / 2), floorf(spare / 2))
		center.position.x = shift
	hud_t = lerpf(hud_t, 0.0 if animating or res_panel.visible else 1.0, 1.0 - exp(-delta * 10.0))   # 결과 중에는 메뉴 안의 단추가 듣지 않아서 메뉴 버튼도 숨김 (12-24 사용자)
	hud.position = Vector2(left, 2 - 62 * (1.0 - hud_t))
	hud.visible = not title.visible and hud_t > 0.01
	# 메뉴는 왼쪽에서 나와 덮음 (판은 그대로 보임)
	side.position = Vector2(left - (SIDE_W + left + 4) * (1.0 - side_t), 0)
	side.size = Vector2(SIDE_W, vp.y)
	side.visible = side_t > 0.01
	side_shade.visible = side.visible
	side_shade.color = Color(0.07, 0.04, 0.1, 0.46 * side_t)
	dock.visible = not title.visible and dock_t > 0.01
	update_flash()
	if title.visible and screen == "menu" and view3d.visible:
		menu_camera(delta)
	# 안내 글: 화면 위 가운데에 표시하고 긴 문장은 더 오래 유지
	var ma := 1.0 if (clock - msg_t < 2000.0 and not animating and not res_panel.visible) else 0.0
	msg.modulate.a = lerpf(msg.modulate.a, ma, k * (3 if ma > 0.5 else 8))
	msg.visible = msg.modulate.a > 0.02 and not title.visible and inspect_e == null
	if msg.visible:
		var available := vp.x - left - right - SIDE_W*side_t
		var width := minf(msg_width, available - 110)
		msg.size = Vector2(width, maxf(MSG_H,msg.get_combined_minimum_size().y+8))
		msg.position = Vector2(round(vp.x-right-(available+width)/2),3)
	# 결과 창: 오른쪽에 세로로 (아래 줄 위)
	push_btn.disabled = phase != "place"
	dock.update_push(push_ready())
	# 튜토리얼 안내가 "이제 밀기"를 가리키면(guide_push) PUSH 둘레에 금빛 테두리 + 큰 화살표
	push_hint.visible = Engine.get_process_frames() - push_focus_frame <= 2 and dock.visible and phase == "place"
	if push_hint.visible:
		var pr := push_btn.get_global_rect().grow(3)
		push_hint.position = pr.position - Vector2(0, 30)
		push_hint.size = pr.size + Vector2(0, 30)
		push_hint.queue_redraw()
	var rv := res_panel.visible and not res_hidden
	res_k = lerpf(res_k, 1.0 if rv else 0.0, 1.0 - exp(-delta * 12.0))
	res_panel.size = Vector2(SIDE_W, vp.y)
	res_panel.position = Vector2(vp.x - (SIDE_W + right) * res_k + (0.0 if res_panel.visible else SIDE_W), 0)
	res_board.visible = res_panel.visible
	res_board.text = "결과 보기" if res_hidden else "판 보기"
	res_board.position = Vector2(left + 6, 5)
	res_replay.visible = rv and not pre_push.is_empty()
	res_replay.position = res_board.position + Vector2(res_board.size.x + 4, 0)
	cam_btn.visible = cam_man != null
	whole_btn.visible = animating and not paused and not title.visible and cam_man == null and not res_panel.visible
	whole_btn.symbol = BoardButton.Symbol.WHOLE if follow else BoardButton.Symbol.FOLLOW
	whole_btn.tooltip_text = tr("전체 보기") if follow else tr("따라가기")
	whole_btn.size = Vector2.ZERO
	whole_btn.position = vp - whole_btn.get_combined_minimum_size() - Vector2(1 + right, 2)
	cam_box.visible = not arrival and dock.visible and not dock.details.visible and dock_t > 0.5 and not side_open and not res_panel.visible
	cam_box.size = Vector2.ZERO
	cam_box.position = vp - cam_box.get_combined_minimum_size() - Vector2(1 + right, dh + 2)
	# 카메라 목표: 기본은 판 전체가 화면에 꽉 차게
	var top_pad := 4 if mode == "challenge" else 11
	var pad := 39 if mode == "challenge" and not relics.is_empty() and not animating and not res_panel.visible else 2
	var area := Rect2(left + pad, top_pad, vp.x - left - right - 2 * pad - SIDE_W * res_k, vp.y - dh - top_pad - 2)   # 결과 패널이 나오면 왼쪽 남은 자리에 판을 맞춤
	if title.visible and screen == "arena_edit":
		area = arena.editor.board_area()
	var pit := stage_pitch()
	var tgt = board.fit_params(area, vp, pit)
	var yaw := 0.0
	if animating and follow and cam_man == null:
		var fc = chain_focus(at)
		if fc != null:
			anim.focus = fc if anim.focus == null else anim.focus.lerp(fc, 1.0 - exp(-delta * 5.0))   # 3 → 5: 연쇄를 더 바짝 따라감
		if anim.last_kill != null and at > anim.last_kill - 0.05:
			# 전멸: 마지막으로 쓰러뜨린 적을 화면 가운데로
			tgt = {size = CHAIN_SIZE * 1.15, focus = anim.last_kill_pos, off = Vector2.ZERO}
			pit = 42.0
		elif anim.last_kill == null and at > anim.maxT + 0.2:
			tgt = board.fit_params(Rect2(0, 10, vp.x, vp.y - 20), vp, 48.0)
			pit = 48.0
		elif anim.focus != null:
			var full = board.fit_params(Rect2(Vector2.ZERO, vp), vp, 42.0)
			tgt = {size = minf(CHAIN_SIZE, full.size), focus = anim.focus, off = Vector2.ZERO}
			pit = 42.0
	if cam_man != null:
		tgt = {size = cam_man.size, focus = cam_man.focus, off = Vector2.ZERO}
		pit = cam_man.pitch
		yaw = cam_man.yaw
	var kk := k if cam_man == null else 1.0 - exp(-delta * 18.0)
	board.size = lerpf(board.size, tgt.size, kk)
	board.focus = board.focus.lerp(tgt.focus, kk)
	board.off = board.off.lerp(tgt.off, kk)
	board.pitch = lerpf(board.pitch, pit, kk)
	board.yaw = lerp_angle(board.yaw, yaw, kk)
	board.apply_camera(vp)

func stage_pitch() -> float:
	if view != 1: return 89.9
	for boss in map.get("enemies",[]):
		if boss.type=="boss":
			for unit in map.enemies:
				if boss.x==unit.x and boss.y-unit.y in [1,2]: return 62.0
	return 52.0

func snap_camera() -> void:
	var vp := get_viewport().get_visible_rect().size
	var top_pad := 4 if mode == "challenge" else 11
	var pad := 39 if mode == "challenge" and not relics.is_empty() else 2
	var tgt = board.fit_params(Rect2(edge_insets.x + pad, top_pad, vp.x - edge_insets.x - edge_insets.y - 2 * pad, vp.y - DOCK_H - top_pad - 2), vp, stage_pitch())
	board.size = tgt.size
	board.focus = tgt.focus
	board.off = tgt.off
	board.pitch = stage_pitch()
	board.yaw = 0.0

# 카메라를 손으로 움직이기 시작: 지금 보이는 그대로에서 출발
func ensure_manual() -> void:
	if cam_man == null:
		# 보는 곳을 화면 가운데 그대로 둔 채 판 높이로 내림. 떠 있으면 돌릴 때 판이 옆으로 밀림
		var eye: Vector3 = board.cam.basis.z
		board.center_now -= eye * ((board.center_now.y - 0.35) / eye.y)
		cam_man = {focus = board.center_now, size = board.size, yaw = board.yaw, pitch = board.pitch}
		board.focus = board.center_now
		board.off = Vector2.ZERO

func cam_rotate(rel: Vector2) -> void:
	ensure_manual()
	cam_man.yaw -= rel.x * 0.012
	cam_man.pitch = clampf(cam_man.pitch + rel.y * 0.35, 18.0, 89.0)

func cam_pan(rel: Vector2) -> void:
	ensure_manual()
	var vp := get_viewport().get_visible_rect().size
	var u: float = cam_man.size / vp.y
	var bx := board.cam.basis.x
	var fwd := Vector3(-sin(cam_man.yaw), 0, -cos(cam_man.yaw))
	cam_man.focus += -bx * rel.x * u + fwd * rel.y * u / maxf(0.35, sin(deg_to_rad(cam_man.pitch)))

# 화면의 한 점이 보는 곳(focus)에서 판 위로 얼마나 떨어져 있는지
func cam_offset(p: Vector2) -> Vector3:
	var vp := get_viewport().get_visible_rect().size
	var d: Vector2 = (p - vp / 2) * cam_man.size / vp.y
	var right := Vector3(cos(cam_man.yaw), 0, -sin(cam_man.yaw))
	var back := Vector3(sin(cam_man.yaw), 0, cos(cam_man.yaw))
	return right * d.x + back * d.y / maxf(0.35, sin(deg_to_rad(cam_man.pitch)))

# 두 손가락: 지도 앱처럼 판이 손가락에 붙어 다님. 손가락을 돌린 쪽으로 판이 돌고,
# 두 손가락 가운데에 있던 곳은 확대하거나 돌려도 계속 손가락 가운데에 있음
func cam_two(from: Dictionary, to: Dictionary) -> void:
	ensure_manual()
	var held: Vector3 = cam_man.focus + cam_offset(from.c)
	if to.d > 1 and from.d > 1:
		cam_zoom(from.d / to.d)
	cam_man.yaw += wrapf(to.a - from.a, -PI, PI)
	cam_man.focus = held - cam_offset(to.c)

func cam_zoom(f: float) -> void:
	ensure_manual()
	cam_man.size = clampf(cam_man.size * f, 2.2, 22.0)

# =====================================================================
# 2D로 겹쳐 그리는 것 (화살표, 글씨, 체력, 효과)
# =====================================================================
func text_at(p: Vector2, t: String, col: Color, fsize := 16, outline := Color("#18101d")) -> void:
	var w := 400.0
	var pos := Vector2(round(p.x - w / 2), round(p.y))
	t = tr(t)
	# 점 크기는 1점(12px)·2점(24px) 두 가지만 (12-16 사용자: 점 크기 통일)
	var f := font
	var fs := 12
	if fsize > 16:
		f = font_bold
		fs = 24
	overlay.draw_string_outline(f, pos, t, HORIZONTAL_ALIGNMENT_CENTER, w, fs, 4, outline)
	overlay.draw_string(f, pos, t, HORIZONTAL_ALIGNMENT_CENTER, w, fs, col)

func arrow(a: Vector2, b: Vector2, col: Color, w := 1.0, dashed := false, c: CanvasItem = overlay) -> void:
	a = a.round()
	b = b.round()
	if dashed:
		c.draw_dashed_line(a, b, col, w, 4.0)
	else:
		c.draw_line(a, b, col, w)
	var ang := (b - a).angle()
	var hs := 5.0 + w
	c.draw_colored_polygon(PackedVector2Array([b, b - Vector2(hs, 0).rotated(ang - 0.5), b - Vector2(hs, 0).rotated(ang + 0.5)]), col)

# 말 모양 표시: 작은 칸 그림. 가운데 아래 회색 = 말, 노란 칸 = 쓰러지며 칠 곳 (아래에서 위로 맞았을 때)
const GLYPH := {
	pawn = [Vector2i(0, -1)],
	bishop = [Vector2i(-1, -1), Vector2i(1, -1)],
	knight = [Vector2i(-1, -2), Vector2i(1, -2)],
	rook = [Vector2i(0, -1), Vector2i(0, -2)],
}
func cpos(x: float, y: float, z := 0.0) -> Vector2:
	return board.to_screen(Vector3(x + 0.5, z, y + 0.5))

func targets_of(d: Dictionary) -> Array:
	var f: Vector2i = Rules.D8[d.dir]
	if d.p.k == "big":
		return [Vector2i(d.x, d.y) + f * 2]
	if d.p.k == "split":
		return [Vector2i(d.x, d.y) + Rules.D8[(d.dir + 1) % 8], Vector2i(d.x, d.y) + Rules.D8[(d.dir + 7) % 8]]
	return [Vector2i(d.x, d.y) + f]

func play_ready_cue() -> void:
	if mode == "stage" and level == 0 and first_step().cell.x < 0:
		sfx.play("guide_light", -13., 1.25)

# 튜토리얼 1은 현재 배치를 기준으로 다음 한 칸만 가리킨다.
func first_step() -> Dictionary:
	for d in map.doms:
		if d.y != 1 or d.x < 1 or d.x > 4:
			return {cell=Vector2i(d.x,d.y), text=tr("잘못 놓은 도미노를 눌러 회수해 줘")}
	for x in range(1,5):
		var d = dom_at(x,1)
		if d == null:
			return {cell=Vector2i(x,1), text=tr("금색 칸에 도미노를 놓아 줘") if x == 1 else tr("저 폰까지 이어 줘")}
		if d.dir != 0:
			return {cell=Vector2i(x,1), text=tr("도미노를 다음 칸 쪽으로 끌어 줘")}
	return {cell=Vector2i(-1,-1), text=tr("이제 밀어 봐!")}

var mate_caption = preload("res://mate_caption.gd").new()

func guide_caption(txt: String, cells: Array = []) -> void:
	mate_caption.draw(self,txt,cells)

func guide_push() -> void:
	push_focus_frame = Engine.get_process_frames()   # 그림은 push_hint 가 PUSH 위에 그림 (아래 줄보다 위에 보이게)

func draw_first_guide() -> void:
	var step := first_step()
	var cell: Vector2i = step.cell
	guide_caption(step.text,[cell] if cell.x >= 0 else [])
	if cell.x < 0:
		guide_push()
		return
	var target := cpos(cell.x,cell.y).round()
	var sy := target.y-30+roundf(3*sin(clock*.0063))
	for j in 6: overlay.draw_rect(Rect2(target.x-7+j,sy+j*2,15-2*j,2),Color("ffdc61"))
	for i in [-1,1]:
		for k in [-1,1]:
			var a := target+Vector2(i*23,k*16)
			overlay.draw_line(a,a-Vector2(i*9,0),Color("ffdd76"),2)
			overlay.draw_line(a,a-Vector2(0,k*7),Color("ffdd76"),2)
func _draw_overlay() -> void:
	if map.is_empty() or title.visible: return
	if arrival:
		arrival.draw_dust(overlay,board)
		return
	var now := clock
	var animating := anim != null
	var at: float = anim.at if animating else 1e9
	var W: int = map.W
	var guide := mode == "stage" and phase == "place" and not paused and not modal.visible and not msg.visible and not show_sol and inspect_e == null and active_hint.is_empty()
	if guide and level == 0: draw_first_guide()
	# 밀기 칸 반짝임 (PUSH를 눌렀는데 밀 도미노가 없을 때 1.2초)
	var ph := (now - push_hint_t) / 1200.0
	if ph >= 0.0 and ph < 1.0 and phase == "place" and not dock.can_push:
		for k in map.cells.size():
			if map.cells[k].push:
				var outline := PackedVector2Array()
				for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, Vector2.ZERO]:
					outline.append(board.to_screen(Vector3(k % W + corner.x, .03, int(k / W) + corner.y)).round())
				var a := (1.0 - ph) * (0.5 + 0.5 * sin(ph * 30.0))
				overlay.draw_polyline(outline, Color(1, .89, .27, a), 2.0)
	# 힌트 칸: 금색 테두리가 천천히 숨쉬듯 (반투명 도미노만으론 잘 안 보여서)
	if phase == "place" and show_sol and not board.sol_only.is_empty():
		var ha := 0.55 + 0.35 * sin(now / 260.0)
		for hk in board.sol_only:
			var hs: Dictionary = map.sol[hk[0]][hk[1]]
			if hint_matches(hs): continue
			if hint_burst and hint_burst.key == hk:
				hint_burst.draw(overlay,board,hs)
			var hp_ := PackedVector2Array()
			for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0)]:
				hp_.append(board.to_screen(Vector3(hs.x + c.x, 0.02, hs.y + c.y)).round())
			if dom_at(hs.x, hs.y) != null:   # 힌트 칸에 방향이나 종류가 다른 도미노를 놓음: 빨간 테두리로 틀렸음을 알림
				overlay.draw_polyline(hp_, Color(1, 0.3, 0.22, ha + 0.1), 2.0)
			elif hk == active_hint:
				DominoTray.hint_corners(overlay,hp_)
			else:
				overlay.draw_polyline(hp_, Color(1, 0.84, 0.25, ha), 2.0)
	# 못 놓는 칸: 빨간 테두리 + X 0.7초 (이유는 위 안내 글)
	var dnp := (now - deny_t) / 700.0
	if dnp >= 0.0 and dnp < 1.0 and deny_c.x >= 0:
		var a := 1.0 - dnp
		var pts := PackedVector2Array()
		for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0)]:
			pts.append(board.to_screen(Vector3(deny_c.x + c.x, 0.02, deny_c.y + c.y)).round())
		var red := Color(1, 0.25, 0.2, a)
		overlay.draw_polyline(pts, red, 2.0)
		overlay.draw_line(pts[0].lerp(pts[2], 0.25), pts[0].lerp(pts[2], 0.75), red, 2.0)
		overlay.draw_line(pts[1].lerp(pts[3], 0.25), pts[1].lerp(pts[3], 0.75), red, 2.0)
	if phase == "place":
		# (밀기 칸 글씨는 사용자 요청으로 뺌: 노란 줄무늬만으로 시작 칸 표시)
		# 누르고 있는 칸 테두리
		if hover != null:
			var pts := PackedVector2Array()
			for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0)]:
				pts.append(board.to_screen(Vector3(hover.x + c.x, 0.01, hover.y + c.y)).round())
			overlay.draw_polyline(pts, Color.WHITE, 1.0)
		var full_solution := show_sol and board.sol_only.is_empty()
		# 세운 도미노가 칠 곳 (흰 화살표)
		for d in map.doms:
			if full_solution or d.get("fell", false) or d.get("fixed", false):
				continue
			for t in targets_of(d):
				arrow(cpos(d.x, d.y), cpos(lerpf(d.x, t.x, 0.8), lerpf(d.y, t.y, 0.8)), Color(1, 1, 1, 0.45))
		# 끌고 있는 방향 미리보기
		if down != null and down.c != null and drag_dir != null:
			var g := {x = down.c.x, y = down.c.y, dir = drag_dir, p = sel_p() if sel_p() else {k = "n", el = ""}}
			var dd = dom_at(down.c.x, down.c.y)
			if dd:
				g.p = dd.p
			for t in targets_of(g):
				arrow(cpos(g.x, g.y), cpos(lerpf(g.x, t.x, 0.8), lerpf(g.y, t.y, 0.8)), Color(1, 1, 1, 0.9), 2.0)
		# 경로 미리보기 (점선) 와 예상 피해: 튜토리얼 판에서만 (사용자 결정 12-13). 개발자 모드에선 설정대로
		if not full_solution and preview_on():
			var lesson := guide and map.has("lesson")
			var mechanic := guide and map.has("mechanic")
			var sd := push_starts()
			var o := {}
			if sd.size() > 0:
				o = Rules.simulate(map, sd, false, relics)
				for l in o.lines:
					# 말의 타격은 금색으로만 표시한다. 나이트의 직선과 L자가 겹치지 않게 한다.
					if lesson and map.enemies.any(func(e): return e.x == l.x1 and e.y == l.y1):
						continue
					var col: Color = Color("#de442c") if (l.k == "rock" or l.k == "out") else (Rules.EL[l.el].c if l.el != "" else Color.WHITE)
					arrow(cpos(l.x1, l.y1), cpos(l.x2, l.y2), col, 1.0, true)
				# 옆면을 맞아 안 넘어지는 도미노: 빨간 X
				for w in o.wobbles:
					var wd: Dictionary = map.doms[w.d]
					var c0 := cpos(wd.x, wd.y, 0.7).round()
					overlay.draw_line(c0 + Vector2(-5, -5), c0 + Vector2(5, 5), Color("#de442c"), 2.0)
					overlay.draw_line(c0 + Vector2(-5, 5), c0 + Vector2(5, -5), Color("#de442c"), 2.0)
					text_at(c0 + Vector2(0, -8), "옆면", Color("#de442c"))
				for h in o.hits:
					if lesson and h.dmg == 1: continue
					var e: Dictionary = map.enemies[h.e]
					text_at(cpos(e.x, e.y, 1.15), "면역" if h.dmg == 0 else "-%d" % h.dmg, Color("#a49b98") if h.dmg == 0 else Color("#de442c"))
			if lesson:
				preload("res://piece_lesson.gd").draw(self,o)
			elif mechanic:
				preload("res://mechanic_lesson.gd").draw(self,o)
		if full_solution:   # 저장된 정답의 배치 방향. 유료 힌트에는 노출하지 않음
			for line in map.sol:
				for s in line:
					var f: Vector2i = Rules.D8[s.dir]
					var center := cpos(s.x, s.y)
					var step := (cpos(s.x + f.x, s.y + f.y) - center).normalized()
					arrow(center - step * 7, center + step * 9, Color("#211428"), 4.0)
					arrow(center - step * 6, center + step * 7, Color("#ffdc55"), 2.0)
	if inspect_e != null: piece_info.draw_routes(self)
	# 적 체력 칸
	for e in map.enemies:
		var dead: bool = e.get("dead", false)
		if dead and (not animating or at > e.deadT + 0.12):
			continue
		var hp_show: int = e.hp
		if animating and e.has("hits"):
			for h in e.hits:
				if h.t > at:
					hp_show += h.dmg
		var ep = board.enemy_pos(e, at, animating)
		var big: bool = e.type == "boss"
		var top = board.to_screen(Vector3(ep.x + 0.5, board.actor_height(e) + 0.08, ep.y + 0.55)).round()
		if big and not animating:
			for unit in map.enemies:
				if e.x==unit.x and e.y-unit.y in [1,2]:
					top.x-=19
		if e.get("star_target", false):
			overlay.draw_texture(icon_tex("star_dare"), top + Vector2(-8,-21))
		var n: int = e.max
		var pw := 6.0 if n <= 4 else 4.0
		for i in n:
			var r := Rect2(roundf(top.x - n * (pw + 2) / 2.0) + i * (pw + 2), top.y - 5, pw, 4)
			overlay.draw_rect(r.grow(1), Color("#18101d"))
			overlay.draw_rect(r, Color("#ff6b3d") if i < hp_show else Color("#3e3541"))
	if animating:
		# 물에 밀린 적: 지나간 자리에 물줄기와 물방울
		for e in map.enemies:
			if not e.has("path"):
				continue
			for i in range(1, e.path.size()):
				var a: Dictionary = e.path[i]
				var q: float = (at - a.t) / 0.5
				if q < 0 or q > 1.6:
					continue
				var p0: Dictionary = e.path[i - 1]
				var pc := board.enemy_pos(e, at, true)
				var s0 := cpos(p0.x, p0.y, 0.05)
				var s1 := cpos(pc.x, pc.y, 0.05) if q <= 1 else cpos(a.x, a.y, 0.05)
				var al := clampf(1.6 - q, 0, 1)
				overlay.draw_line(s0.round(), s1.round(), Color(0.23, 0.63, 1.0, 0.8 * al), 5.0)
				overlay.draw_line(s0.round(), s1.round(), Color(0.85, 0.95, 1.0, 0.9 * al), 1.0)
				for j in 4:
					var dp := s0.lerp(s1, j / 4.0) + Vector2(sin(j * 2.3 + at * 9) * 4, -absf(cos(j * 1.7 + at * 7)) * 6 * al)
					overlay.draw_rect(Rect2(dp.round(), Vector2(2, 2)), Color(0.85, 0.95, 1.0, al))
		# 효과 글씨 (첨벙!, 감전!, 쾅! ...)
		for f in anim.fx:
			if at < f.t or at > f.t + 1.6:
				continue
			var r: float = at - f.t
			var c := Color("#faf0ce")
			if f.txt == "철썩!" or f.txt == "첨벙!" or f.txt == "퐁당!":
				c = Color("#9fe0ff")
			elif f.txt == "감전!" or f.txt == "찌릿!":
				c = Color("#facb42")
			elif f.txt == "쾅!":
				c = Color("#ff6b3d")
			elif f.txt == "화르륵!" or f.txt == "지글!":
				c = Color("#ea8c2c")
			if f.txt == "쾅!":
				# 쾅: 크게 튀어나왔다가 줄어드는 글자 + 퍼지는 충격파 고리 + 흩어지는 별
				var cp := cpos(f.x, f.y, 0.5)
				# 크기는 2점 그대로, 처음엔 하얗게 번쩍 + 좌우로 떨림 (크기를 바꾸면 점 크기가 달라져서)
				var ca := Color.WHITE if r < 0.08 else c
				ca.a = clampf((1.6 - r) * 1.5, 0, 1)
				var jx := (2.0 if int(r * 40.0) % 2 == 0 else -2.0) if r < 0.2 else 0.0
				text_at(cp - Vector2(-jx, 22 + round(r * 10)), "쾅!", ca, 24)
				if r < 0.5:
					var rr := 6.0 + r * 90.0
					var wa := 1.0 - r / 0.5
					overlay.draw_arc(cp.round(), rr, 0, TAU, 24, Color(1, 0.95, 0.8, wa), 3.0)
					overlay.draw_arc(cp.round(), rr * 0.7, 0, TAU, 20, Color(1, 0.4, 0.3, wa * 0.8), 2.0)
					for j in 8:
						var an := j * TAU / 8 + 0.3
						var sp := cp + Vector2(cos(an), sin(an) * 0.7) * (rr * 1.1)
						overlay.draw_rect(Rect2(sp.round() - Vector2(2, 2), Vector2(4, 4)), Color(1, 0.9, 0.4, wa))
				continue
			text_at(cpos(f.x, f.y, 1.0) - Vector2(0, r * 14), f.txt, c)
		# 갈림길에서 동시에 넘어져도 한곳에 누적 개수만 표시한다.
		if anim.combo >= 2 and anim.banner == 0 and not no_final:
			overlay.draw_set_transform(Vector2(edge_insets.x, 0))
			var ink := Color("241723")
			var tone := Color("ff994e") if anim.combo >= 8 else Color("ffdb82")
			var digits := str(anim.combo)
			const NUMBER_SIZE := 18
			# 숫자는 "연쇄" 글 바로 뒤에 (영어는 글이 길어서 그만큼 오른쪽으로)
			var shift := maxi(0, ceili(font.get_string_size(tr("연쇄"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x) - 24)
			var w := 49 + shift + ceili(font.get_string_size(digits, HORIZONTAL_ALIGNMENT_LEFT, -1, NUMBER_SIZE).x)
			var progress := clampf((now - anim.combo_time) / 180.0, 0.0, 1.0)
			var lift := roundi(3.0 * sin(PI * progress))
			overlay.draw_rect(Rect2(6,4,w,27),ink)
			overlay.draw_rect(Rect2(7,5,w-2,25),Color("985337"))
			overlay.draw_rect(Rect2(8,6,w-4,23),Color("42232a"))
			overlay.draw_string(font,Vector2(13,22),tr("연쇄"),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("fff0ce"))
			overlay.draw_string(font,Vector2(42+shift,27-lift),digits,HORIZONTAL_ALIGNMENT_LEFT,-1,NUMBER_SIZE,tone)
			overlay.draw_set_transform(Vector2.ZERO)
	var vp := get_viewport().get_visible_rect().size
	# 전멸: 하얀 번쩍임과 큰 글자
	if animating and anim.flash > 0:
		var q: float = (now - anim.flash) / 350.0
		if q < 1:
			overlay.draw_rect(Rect2(Vector2.ZERO, vp), Color(1, 1, 1, 0.6 * (1 - q)))
	if animating and anim.banner > 0:
		var q: float = (now - anim.banner) / 1000.0
		# 전멸!: 2점 크기 고정. 처음엔 하얗게 번쩍이며 위아래로 쿵쿵 (크기 대신)
		var bc := Color.WHITE if q < 0.1 else Color("#facb42")
		var by := (-4.0 if q < 0.06 else (2.0 if q < 0.12 else 0.0))
		text_at(Vector2(vp.x / 2, vp.y * 0.2 + by), "전멸!", bc, 24, Color("#422a13"))
	# 날아가는 코인
	#  (판을 처음 여는 동안에는 코인 칸이 아직 없음. 웹에서는 없는 칸을 쓰면 게임 전체가 멈춤)
	var tg := coin_chip.get_global_rect().get_center() if is_instance_valid(coin_chip) else Vector2.ZERO
	var keep := []
	for c in coins_fly:
		var q: float = (now - c.t0) / 900.0
		if q < 0:
			keep.append(c)
			continue
		if q >= 1:
			sfx.play("coin", -10.0, randf_range(0.95, 1.1))   # 코인 도착 '찰랑' 
			continue
		keep.append(c)
		var p: Vector2
		if q < 0.3:
			p = c.from.lerp(c.from + Vector2(c.jx, -50), q / 0.3)
		else:
			p = (c.from + Vector2(c.jx, -50)).lerp(tg, (q - 0.3) / 0.7)
		overlay.draw_circle(p.round(), 4, Color("#ba7124"))
		overlay.draw_circle(p.round(), 3, Color("#facb42"))
	coins_fly = keep

# =====================================================================
# 입력 (터치는 마우스처럼 들어와요)
# =====================================================================
func _unhandled_input(ev: InputEvent) -> void:
	if generating or stage_result != null or repeated_next_tap(ev):
		return
	if side_open and not (ev is InputEventKey and ev.keycode in [KEY_B, KEY_H]):
		return
	if map.is_empty() or modal.visible or help.visible or dock.details.visible:
		return
	# --- 두 손가락: 옮기기(이동), 벌리기(확대), 비틀기(회전)
	if ev is InputEventScreenTouch:
		if touches.size() >= 2:
			gesture_lock = true
			inspect_e = null
			down = null
			rdrag = null
			hover = null
			board.set_ghost(null, 0, null)
			gesture = gesture_state()
		else:
			gesture = null
		return
	if ev is InputEventScreenDrag:
		if touches.size() >= 2:
			var g := gesture_state()
			if gesture != null:
				cam_two(gesture, g)
			gesture = g
		return
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
			cam_zoom(0.9)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
			cam_zoom(1.1)
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				if touches.size() <= 1:
					gesture_lock = false
				if gesture_lock:
					return
				if phase == "place":
					rdrag = null
					down = {c = board.cell_at(ev.position), p = ev.position, t = clock}
					drag_dir = null
					hover = down.c
					update_ghost()
				else:
					# 연출 중·결과 화면: 한 손가락으로 끌면 카메라가 돌아감
					rdrag = {p = ev.position, moved = false, btn = 1}
			else:
				if rdrag != null and rdrag.btn == 1:
					rdrag = null
				elif down != null:
					var c = down.c
					var dir = drag_dir
					down = null
					drag_dir = null
					hover = null
					board.set_ghost(null, 0, null)
					var was_inspect = inspect_e != null
					inspect_e = null
					if c != null and not gesture_lock and not was_inspect:
						click_cell(c.x, c.y, dir)
		elif ev.button_index == MOUSE_BUTTON_RIGHT or ev.button_index == MOUSE_BUTTON_MIDDLE:
			if ev.pressed:
				rdrag = {p = ev.position, moved = false, btn = 2 if ev.button_index == MOUSE_BUTTON_RIGHT else 3}
			elif rdrag != null:
				# 오른쪽 버튼을 끌지 않고 떼면: 도미노 돌리기
				if rdrag.btn == 2 and not rdrag.moved:
					var c = board.cell_at(ev.position)
					if c != null:
						click_cell(c.x, c.y, "rot")
				rdrag = null
	elif ev is InputEventMouseMotion:
		if gesture_lock:
			return
		if rdrag != null:
			if (ev.position - rdrag.p).length() > 4:
				rdrag.moved = true
			if rdrag.moved:
				if rdrag.btn == 3 or (ev.shift_pressed and rdrag.btn == 2):
					cam_pan(ev.relative)
				else:
					cam_rotate(ev.relative)
		elif down != null:
			var dv: Vector2 = ev.position - down.p
			if inspect_e != null:
				if dv.length() > 10:
					piece_info.set_source(self,screen_dir(down.c,dv))
				return
			if dv.length() > 10 and down.c != null:
				drag_dir = screen_dir(down.c, dv)
			update_ghost()
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		var kc: int = ev.keycode
		match kc:
			KEY_RIGHT: set_dir(0)
			KEY_DOWN: set_dir(2)
			KEY_LEFT: set_dir(4)
			KEY_UP: set_dir(6)
			KEY_SPACE: try_push()
			KEY_V: toggle_view()
			KEY_P: toggle_prev()
			KEY_B: toggle_side()
			KEY_H:
				if phase == "place": open_guide()
			KEY_C: reset_view()
			KEY_R: set_dir((last_dir + 1) % 8)
		if kc >= KEY_1 and kc <= KEY_9:
			var g := groups()
			var i := kc - KEY_1
			if i < g.size():
				sel_key = g[i].k
				ui()

# 손가락 기록은 버튼 위에서 뗀 경우까지 모두 보도록 _input에서 함
# (예전엔 버튼 위에서 손을 떼면 기록이 남아서, 두 손가락 조작 뒤 도미노가 안 놓였어요)
# 스크롤 칸 끌어서 내리기: 스크롤바 말고 칸 안 아무 데나 누른 채 위아래로 끌면 움직임.
# 6점 넘게 끌면 "끌기"로 보고, 눌렀던 버튼은 눌림을 취소해서 놓아도 안 눌리게 함.
var scrolls := []          # 화면에 있는 ScrollContainer 모음 (node_added 로 자동 등록)
var sdrag := {}            # 끌기 상태 {sc, y0, v0, on}

func scroll_at(pos: Vector2) -> ScrollContainer:
	var hit: ScrollContainer = null
	for sc in scrolls:
		if is_instance_valid(sc) and sc.is_visible_in_tree() and sc.get_global_rect().has_point(pos):
			var bar: VScrollBar = sc.get_v_scroll_bar()
			if bar.max_value - bar.page > 1.0:
				hit = sc   # 나중에 만든 칸(위에 떠 있는 창)이 우선
	return hit

func scroll_drag(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton or ev is InputEventMouseMotion) and ev.position.x < -1000.0:
		return   # 아래에서 만든 "눌림 취소" 신호는 그냥 통과
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			var sc := scroll_at(ev.position)
			sdrag = {} if sc == null else {sc = sc, y0 = ev.position.y, v0 = sc.scroll_vertical, on = false}
			# 스크롤바 자체를 누른 건 원래대로
			if sc and sc.get_v_scroll_bar().get_global_rect().has_point(ev.position):
				sdrag = {}
		elif not sdrag.is_empty():
			if sdrag.on:
				get_viewport().set_input_as_handled()   # 끈 뒤 놓은 건 버튼 누름으로 치지 않음
			sdrag = {}
	elif ev is InputEventMouseMotion and not sdrag.is_empty() and is_instance_valid(sdrag.sc):
		var dy: float = ev.position.y - sdrag.y0
		if not sdrag.on and absf(dy) > 6.0:
			sdrag.on = true
			# 눌려 있던 버튼은 손가락이 화면 밖으로 나가서 놓은 걸로 처리 → 눌림 취소
			var out := InputEventMouseMotion.new()
			out.button_mask = MOUSE_BUTTON_MASK_LEFT
			out.position = Vector2(-9999, -9999)
			out.global_position = out.position
			get_viewport().push_input.call_deferred(out)
			var up := InputEventMouseButton.new()
			up.button_index = MOUSE_BUTTON_LEFT
			up.pressed = false
			up.position = Vector2(-9999, -9999)
			up.global_position = up.position
			get_viewport().push_input.call_deferred(up)
		if sdrag.on:
			sdrag.sc.scroll_vertical = int(sdrag.v0 - dy)
			get_viewport().set_input_as_handled()

# 다음 버튼을 뗀 위치의 연타만 막는다. 다른 위치를 누르면 즉시 해제한다.
var next_tap_at := Vector2.ZERO
var next_tap_until := -1.

func enter_next_stage(i: int, point: Vector2) -> void:
	next_tap_at = point
	next_tap_until = clock + 240.
	enter_stage(i)

func repeated_next_tap(ev: InputEvent) -> bool:
	if clock >= next_tap_until: return false
	if not (ev is InputEventScreenTouch or (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT)): return false
	if not ev.pressed: return false
	if ev.position.distance_squared_to(next_tap_at) <= 24.*24.: return true
	next_tap_until = -1.
	return false

func _input(ev: InputEvent) -> void:
	if generating or repeated_next_tap(ev):
		get_viewport().set_input_as_handled()
		return
	if arrival and ((ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed) or ev.is_action_pressed("ui_accept") or ev.is_action_pressed("ui_cancel")):
		finish_arrival()
	var cinematic = gate_memory if gate_memory else story
	if cinematic != null:
		get_viewport().set_input_as_handled()
		if (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or ev.is_action_pressed("ui_accept") or ev.is_action_pressed("ui_cancel"):
			cinematic.tap()
		return
	if theme_reveal:
		if ev.is_action_pressed("ui_cancel") or ev.is_action_pressed("ui_accept") or (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed):
			theme_reveal.finish()
		get_viewport().set_input_as_handled()
		return
	# 말 정보를 보다가 보관함 위에서 손을 떼도 배치나 버튼 입력으로 넘기지 않는다.
	if inspect_e != null and ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
		inspect_e = null
		down = null
		drag_dir = null
		piece_info.hide()
		get_viewport().set_input_as_handled()
		return
	if stage_result != null:
		if stage_result.handle_event(ev):
			get_viewport().set_input_as_handled()
		return
	if boss_entry != null:
		get_viewport().set_input_as_handled()
		if (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT) or ev.is_action_pressed("ui_accept") or ev.is_action_pressed("ui_cancel"):
			boss_entry.finish()
		return
	scroll_drag(ev)
	if ev is InputEventScreenTouch:
		if ev.pressed:
			if ev.index == 0:
				touches.clear()   # 첫 손가락이 새로 닿음 = 다른 손가락은 모두 떨어진 상태
			touches[ev.index] = ev.position
		else:
			touches.erase(ev.index)
			if touches.is_empty():
				gesture = null
	elif ev is InputEventScreenDrag:
		touches[ev.index] = ev.position

func gesture_state() -> Dictionary:
	var ps := touches.values()
	var a: Vector2 = ps[0]
	var b: Vector2 = ps[1]
	return {c = (a + b) / 2, d = a.distance_to(b), a = (b - a).angle()}

# 화면에서 끈 방향 → 판의 방향 (카메라를 돌려도 맞게, 이웃 칸이 화면에서 어느 쪽인지 보고 고름)
func screen_dir(c: Vector2i, dv: Vector2) -> int:
	var o := cpos(c.x, c.y)
	var best := 0
	var bs := -2.0
	for i in 8:
		var v := cpos(c.x + Rules.D8[i].x, c.y + Rules.D8[i].y) - o
		var sc := v.normalized().dot(dv.normalized())
		if sc > bs:
			bs = sc
			best = i
	return best

# 끄는 동안 반투명 도미노로 미리 보여줌
func update_ghost() -> void:
	if down == null or down.c == null or phase != "place":
		board.set_ghost(null, 0, null)
		return
	var c: Vector2i = down.c
	if dom_at(c.x, c.y) != null:
		board.set_ghost(null, 0, null)
		return
	var cell: Dictionary = map.cells[c.y * map.W + c.x]
	if Rules.NOSTAND.has(cell.t):
		board.set_ghost(null, 0, null)
		return
	var ad = auto_dir(c.x, c.y)
	board.set_ghost(c, drag_dir if drag_dir != null else (ad if ad != null else last_dir), sel_p())

# =====================================================================
# 화면 버튼 만들기
# =====================================================================
func flat(bg: Color, border := Color(0, 0, 0, 0.55), bw := 1, pad := Vector2(6, 3)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.border_width_bottom = bw + 1
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	s.anti_aliasing = false
	return s

# ===== 양피지·나무 느낌의 도트 테두리 =====
# 8x8 그림 하나로 테두리(모서리 1점 깎음, 어두운 외곽선, 위·왼쪽 밝은 줄, 아래·오른쪽 그림자)를 만들고 늘려 씀
const INK := Color("#e5cfa1")
const HEAD_GOLD := Color("#facb42")   # 제목 금색 (모든 제목·강조는 이 색 하나)       # 돌판 위 글씨 색 (양피지 색 글씨)
# UI 재질 통일: 예전 양피지 칸 → 나무 테두리 느낌의 어두운 돌판 (시작화면 그림 톤)
const PAPER := [Color("#2b252f"), Color("#170d0e"), Color("#3e3541"), Color("#201b23")]
const PAPER2 := [Color("#3e3541"), Color("#170d0e"), Color("#3e3541"), Color("#2b252f")]
const WSLAB := [Color("#2b252f"), Color("#170d0e"), Color("#6c473e"), Color("#422a13")]   # 나무 테두리 돌판
const WSLAB_H := [Color("#3e3541"), Color("#170d0e"), Color("#a2642f"), Color("#422a13")]
const WSLAB_D := [Color("#201b23"), Color("#170d0e"), Color("#422a13"), Color("#301a0b")]
const WOOD := [Color("#a2642f"), Color("#301a0b"), Color("#ea8c2c"), Color("#6c473e")]
const WOOD_H := [Color("#ba7124"), Color("#301a0b"), Color("#e2a940"), Color("#a2642f")]
const WOOD_P := [Color("#a2642f"), Color("#301a0b"), Color("#6c473e"), Color("#a2642f")]
const WOOD_D := [Color("#6c473e"), Color("#301a0b"), Color("#6c473e"), Color("#5d3723")]
const DARKWOOD := [Color("#5d3723"), Color("#170d0e"), Color("#6c473e"), Color("#422a13")]
const TRAY := [Color("#422a13"), Color("#170d0e"), Color("#301a0b"), Color("#422a13")]
const STONE := [Color("#5c5560"), Color("#18101d"), Color("#6d6271"), Color("#3e3541")]
const STONE_H := [Color("#5c5560"), Color("#18101d"), Color("#817783"), Color("#3e3541")]
const STONE_P := [Color("#3e3541"), Color("#18101d"), Color("#2b252f"), Color("#5c5560")]
const STONE_D := [Color("#2b252f"), Color("#18101d"), Color("#3e3541"), Color("#2b252f")]
const SLAB := [Color("#2b252f"), Color("#170d0e"), Color("#3e3541"), Color("#201b23")]
const GOLD := [Color("#f5c542"), Color("#5d3723"), Color("#fff0a0"), Color("#ea8c2c")]
const GOLD_H := [Color("#facb42"), Color("#5d3723"), Color("#faf0ce"), Color("#e2a940")]
const GOLD_P := [Color("#e2a940"), Color("#5d3723"), Color("#ba7124"), Color("#f5c542")]
# PUSH 전용 두꺼운 금판 버튼: 위 밝은 줄, 금색 면, 아래 어두운 옆면(두께), 네 모서리 징.
# lip = 옆면 두께 (평소 4, 누르면 1 → 면이 아래로 쑥 들어감)
func push_box(lip: int, hot := false, wood := false, palette: Array = []) -> StyleBoxTexture:
	var key := "pushbox%d%s%s" % [lip, hot, wood]
	if not palette.is_empty(): key += str(hash(palette))
	var tex: ImageTexture = _tex.get(key)
	var n := 24
	if tex == null:
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var O := Color("#301a0b")
		var top := 4 - lip   # 눌리면 면이 내려감
		var face_hi := Color("#faf0ce") if hot else Color("#fff0a0")
		var face := Color("#facb42") if hot else Color("#f5c542")
		var face_lo := Color("#e2a940") if hot else Color("#e2a940")
		var side_hi := Color("#ba7124")
		var side := Color("#6c473e")
		var rim_lo := Color("#ba7124")
		var rim_r := Color("#ea8c2c")
		var stud := Color("#a2642f")
		var stud_hi := Color("#faf0ce")
		if wood:   # 나무판: 금판과 같은 모양, 색만 나무
			face_hi = Color("#e2a940") if hot else Color("#e2a940")
			face = Color("#ba7124") if hot else Color("#ba7124")
			face_lo = Color("#a2642f") if hot else Color("#a2642f")
			side_hi = Color("#6c473e")
			side = Color("#422a13")
			rim_lo = Color("#6c473e")
			rim_r = Color("#a2642f")
			stud = Color("#301a0b")
			stud_hi = Color("#e5cfa1")
		if not palette.is_empty():
			O = palette[1]
			face_hi = palette[2]
			face = palette[0]
			face_lo = face.darkened(.12)
			side_hi = palette[3]
			side = side_hi.darkened(.32)
			rim_lo = side_hi
			rim_r = face_lo
			stud = side
			stud_hi = face_hi
		for y in n:
			for x in n:
				var edge := x == 0 or x == n - 1 or y == top or y == n - 1
				var corner := (x == 0 or x == n - 1) and (y == top or y == n - 1)
				if y < top or corner:
					continue
				var c := face
				if edge:
					c = O
				elif y >= n - 1 - lip:   # 아래 옆면(두께)
					c = side_hi if y == n - 1 - lip else side
				elif y == n - 2 - lip:
					c = rim_lo   # 면 아래 테두리
				elif y == top + 1:
					c = face_hi
				elif x == 1 and y < n - 2 - lip:
					c = face_hi
				elif x == n - 2:
					c = rim_r
				elif y >= top + (n - top - lip) / 2 + 1:
					c = face_lo
				img.set_pixel(x, y, c)
		# 모서리 징 4개 (어두운 점 + 밝은 반짝)
		for pt in [Vector2i(3, top + 3), Vector2i(n - 4, top + 3), Vector2i(3, n - 4 - lip), Vector2i(n - 4, n - 4 - lip)]:
			img.set_pixel(pt.x, pt.y, stud)
			img.set_pixel(pt.x - 1, pt.y - 1, stud_hi)
		tex = ImageTexture.create_from_image(img)
		_tex[key] = tex
	var st := StyleBoxTexture.new()
	st.texture = tex
	st.texture_margin_left = 6
	st.texture_margin_right = 6
	st.texture_margin_top = 7
	st.texture_margin_bottom = 9
	st.content_margin_left = 6
	st.content_margin_right = 6
	st.content_margin_top = 4 - lip   # 글씨도 면과 같이 내려감
	st.content_margin_bottom = lip + 1
	return st

func pix_box(pal: Array, pad := Vector2(5, 2)) -> StyleBoxTexture:
	var key := "box%s%s%s%s" % [pal[0].to_html(), pal[1].to_html(), pal[2].to_html(), pal[3].to_html()]
	var tex: ImageTexture = _tex.get(key)
	if tex == null:
		var n := 8
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for y in n:
			for x in n:
				if (x == 0 or x == n - 1) and (y == 0 or y == n - 1):
					continue
				var c: Color = pal[0]
				if x == 0 or y == 0 or x == n - 1 or y == n - 1:
					c = pal[1]
				elif y == n - 2 or x == n - 2:
					c = pal[3]
				elif y == 1 or x == 1:
					c = pal[2]
				img.set_pixel(x, y, c)
		tex = ImageTexture.create_from_image(img)
		_tex[key] = tex
	var st := StyleBoxTexture.new()
	st.texture = tex
	st.set_texture_margin_all(3)
	st.content_margin_left = pad.x
	st.content_margin_right = pad.x
	st.content_margin_top = pad.y
	st.content_margin_bottom = pad.y
	return st

# 작은 도트 아이콘 (글자 그림 → 그림). 글자마다 색이 정해져 있음
const ICON_PAL := {o = "#170d0e", r = "#e8323c", w = "#e5cfa1", y = "#f5c542", l = "#fff0a0", d = "#ea8c2c",
	b = "#ba7124", h = "#e2a940", g = "#e2a940", p = "#e5cfa1", k = "#301a0b", f = "#e8323c", s = "#a49b98",
	n = "#86aecd", m = "#6d6271", e = "#ea8c2c", q = "#a49b98", u = "#a2642f", v = "#3e3541",
	c = "#3aa0ff", a = "#9fe0ff", z = "#faf0ce",
	x = "#803dc2", i = "#fff3ff"}   # x·i = 도전 별 가운데 보석
const ICONS := {
	trophy = [".ooooooooo.", "oolyyyyddoo", "oyolyyydoyo", "oyolyyydoyo", ".oolyyydoo.", "...olydo...", "....oyo....", "...oyydo...", "..ooooooo.."],
	play = ["kk.....", "kkkk...", "kkkkkk.", "kkkkkkk", "kkkkkk.", "kkkk...", "kk....."],
	book = ["ooooooooo", "okeeeeeeo", "okeyyyyeo", "okeeeeeeo", "okeyyyyeo", "okeeeeeeo", "okeeeeeeo", "ooooooooo", ".olllllll", ".oooooooo"],
	gear = ["...ll...", ".l.ll.l.", "..llll..", "llloolll", "llloolll", "..llll..", ".l.ll.l.", "...ll..."],
	# 유물 아이콘 (9x9)
	r_recycle = ["....o....", "...ono...", "..onnno..", "oooonoooo", "ommmnmmmo", "ommmmmmmo", "ommmmmmmo", "ooooooooo"],
	r_fire = ["....o....", "...oeo...", "...oeeo..", "..oeyeo..", ".oeyyyeo.", ".oeylyeo.", "oeyllyyeo", "oeyyyyyeo", ".ooooooo."],
	r_lucky = ["..ooooo..", ".oyyyyyo.", "oyyylyyyo", "oylllllyo", "oyylllyyo", "oyylylyyo", ".oyyyyyo.", "..ooooo.."],
	r_vital = ["...ooo...", "...owo...", "...oro...", "ooooroooo", "orrrrrrro", "ooooroooo", "...oro...", "...oro...", "...ooo..."],
	r_shock = ["....ooo..", "...oyyo..", "..oyyo...", ".oyyyoo..", "ooooyyo..", "...oyo...", "..oyo....", ".oyo.....", ".oo......"],
	r_coin = ["..o.o.o..", "...ooo...", "..obbbo..", ".obhhhbo.", "obhhyhhbo", "obhyyyhbo", "obhhyhhbo", ".obbbbbo.", "..ooooo.."],
	# 아래 줄용 금화: 앞면(밝은 테두리·가운데 홈) + 아래 두께(어두운 옆면) → 동전으로 보이게
	coin2 = ["...ooooooo...", "..ollllllyo..", ".ollyyyyyydo.", "olyyyydyyyydo", "olyyyydyyyydo", "olyyyydyyyydo", "olyyyydyyyddo", "oddyyyyyyddud", "ouddddddddduo", ".ouuuuuuuuuo.", "..ooooooooo.."],
	star = ["......o......", ".....oyo.....", ".....oyo.....", "....oyyyo....", "ooooylyyyoooo", "oyyyllyyyyyyo", ".oyylyyyyyyo.", "..oyyyyyydo..", "..oyyyyyydo..", ".oyyydodyyyo.", ".oyydo.odyyo.", "oydo.....odyo", "oo.........oo"],
	star_dare = ["......o......", ".....oyo.....", ".....oyo.....", "....oyyyo....", "ooooylyyyoooo", "oyyyxiixxyyyo", ".oyyxiixxyyo.", "..oyxxxxxdo..", "..oyxxxxxdo..", ".oyyxxxxxyyo.", ".oyydo.odyyo.", "oydo.....odyo", "oo.........oo"],   # 도전 별: 스테이지 별과 헷갈리지 않게 가운데가 보라색
	star_e = ["......o......", ".....ovo.....", ".....ovo.....", "....ovvvo....", "oooovvvvvoooo", "ovvvvvvvvvvvo", ".ovvvvvvvvvo.", "..ovvvvvvvo..", "..ovvvvvvvo..", ".ovvvvovvvvo.", ".ovvvo.ovvvo.", "ovvo.....ovvo", "oo.........oo"],
	heart = [".ooo.ooo.", "owwrorrro", "owrrrrrro", "orrrrrrro", ".orrrrro.", "..orrro..", "...oro...", "....o...."],
	coin = ["..ooooo..", ".oyyyyyo.", "oyllyyydo", "oylyyyydo", "oylyyyydo", "oyyyyyddo", "oydddddo.", ".ooooooo."],
	chest = [".ooooooooo.", "obhhhhhhhbo", "obbbbbbbbbo", "ooooooooooo", "obbbbybbbbo", "obbbbobbbbo", "obbbbbbbbbo", "ooooooooooo"],
	slime = ["...ooo...", "..oqqqo..", ".oqyqyqo.", ".oqqqqqo.", "..oqqqo..", "..ooooo..", "...oqo...", "..oqqqo..", ".oqqqqqo.", "ooooooooo"],   # 남은 적: 저주받은 폰
	token = ["...ooo...", "..olyyo..", "..oyyyo..", "...ooo...", "..oyyyo..", "...oyo...", "..oyyyo..", ".oyyyyyo.", "ooooooooo"],   # 내 말 (금색 폰)
	king = ["....o....", "...ooo...", "....o....", "..ooooo..", "..oqqqo..", "...oqo...", "..oqqqo..", ".oqqqqqo.", "ooooooooo"],
	rook = [".........", ".........", ".o.o.o.o.", ".ooooooo.", "..oqqqo..", "..oqqqo..", "..oqqqo..", ".oqqqqqo.", ".ooooooo."],   # 9x9 가운데 맞춤 (킹과 바닥 줄 같게)
	v_top = ["ooooooooooo", "osososososo", "ooooooooooo", "osososososo", "ooooooooooo", "osososososo", "ooooooooooo"],   # 위에서 보기
	v_tilt = ["...oooooooo", "..osososos.", ".oooooooo..", "osososos...", "oooooooo...", "...........", "..........."],   # 비스듬히 보기
	reset = ["..ooooo..", ".o.....o.", "o.......o", "o...o...o", "o.......o", "oo.....o.", "ooo.ooo..", "ooo......"],   # 시점 초기화 (돌아가는 화살표)
	drop = ["....o....", "...oco...", "..occco..", "..occco..", ".occccco.", "ocaccccco", "ocaacccco", "occccccco", ".occccco.", "..ooooo.."],   # 물방울 (연못 테마)
	lock = ["..ooooo..", ".oszzzso.", ".os...so.", ".os...so.", "ooooooooo", "oyyyyyyyo", "oyyyoyyyo", "oyyyoyyyo", "odddddddo", "ooooooooo"],   # 자물쇠 (잠긴 테마): 쇠 고리 + 금 몸통
	arrow_l = ["...o....", "..ozo...", ".ozzoooo", "ozzzzzzo", ".ozzoooo", "..ozo...", "...o...."],   # 뒤로 가기 (글꼴 ← 대신)
	stud = [".ooo.", "olyyo", "oyyyo", "oyydo", ".ooo."],   # 금 징 (칸 제목 앞)
	check = [".........oo..", "........ozzo.", ".......ozaao.", "......ozaao..", ".oo..ozaao...", "ozzoozaao....", "oazzzaao.....", ".oaaaao......", "..oaao.......", "...oo........"],
	flag = ["oo.......", "osffffo..", "osfffffo.", "osffffo..", "osoooo...", "os.......", "os.......", "oo......."],
}
const RelicArt = preload("res://relic_art.gd")
const JADE := [Color("#21605a"), Color("#120e18"), Color("#64c6a6"), Color("#153637")]
const VIOLET := [Color("#5a3f7d"), Color("#120e18"), Color("#a184cf"), Color("#352450")]
const VIOLET_H := [Color("#6d4e96"), Color("#120e18"), Color("#c3a6ee"), Color("#432e65")]
const JADE_H := [Color("#30766a"), Color("#120e18"), Color("#95edc6"), Color("#194641")]

func charm(key: String, scale := 1) -> ImageTexture:
	var id := "charm_%s_%d" % [key,scale]
	if not _tex.has(id):
		_tex[id] = RelicArt.texture({"lucky":"scepter","coin":"crown"}.get(key,key), scale)
	return _tex[id]

func icon_tex(name: String) -> ImageTexture:
	var key := "icon" + name
	if _tex.has(key):
		return _tex[key]
	var rows: Array = ICONS[name]
	var img := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in rows.size():
		for x in rows[y].length():
			var ch: String = rows[y][x]
			if ch != ".":
				img.set_pixel(x, y, Color(ICON_PAL[ch]))
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

# 아이콘 2배 크기 (버튼용)
# 시작 화면과 대화창에 쓰는 금판·나무판 버튼
func menu_btn(t: String, wood: bool, cb: Callable, parent: Node) -> Button:
	var b := mk_btn(t, cb, parent)
	b.custom_minimum_size = Vector2(0, 34)
	b.add_theme_stylebox_override("normal", push_box(4, false, wood))
	b.add_theme_stylebox_override("hover", push_box(4, true, wood))
	b.add_theme_stylebox_override("pressed", push_box(1, true, wood))
	var fc := Color("#faf0ce") if wood else Color("#301a0b")
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, fc)
	if wood:
		b.add_theme_color_override("font_shadow_color", Color("#301a0b"))
		b.add_theme_constant_override("shadow_offset_x", 1)
		b.add_theme_constant_override("shadow_offset_y", 1)
	return b

func icon_x(name: String, k: int) -> ImageTexture:
	var key := "iconx%d%s" % [k, name]
	if _tex.has(key):
		return _tex[key]
	var img := icon_tex(name).get_image()
	img.resize(img.get_width() * k, img.get_height() * k, Image.INTERPOLATE_NEAREST)
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

func icon_big(name: String) -> ImageTexture:
	var key := "icon2" + name
	if _tex.has(key):
		return _tex[key]
	var img := icon_tex(name).get_image()
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

func pixel_font(path: String) -> FontFile:
	var f: FontFile = load(path)
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	return f

func make_theme() -> Theme:
	logo_font = pixel_font("res://fonts/Galmuri11-Bold.ttf")
	font = load("res://fonts/GmarketSansTTFBold.ttf")
	font.hinting = TextServer.HINTING_LIGHT
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	font_bold = font
	font_big = font
	# 짧은 안내 문장만 넓게. 좁은 목록과 숫자에는 기본 자간을 유지한다.
	caption_font = FontVariation.new()
	caption_font.base_font = font
	caption_font.spacing_glyph = 1 if TranslationServer.get_locale().begins_with("ko") else 0
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 12
	th.set_stylebox("normal", "Button", pix_box(WOOD))
	th.set_stylebox("hover", "Button", pix_box(WOOD_H))
	th.set_stylebox("pressed", "Button", pix_box(WOOD_P))
	th.set_stylebox("disabled", "Button", pix_box(WOOD_D))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", Color("#faf0ce"))
	th.set_color("font_hover_color", "Button", Color("#faf0ce"))
	th.set_color("font_pressed_color", "Button", Color("#fff0a0"))
	th.set_color("font_disabled_color", "Button", Color("#a3827c"))
	th.set_color("font_outline_color", "Button", Color("#301a0b"))
	th.set_constant("outline_size", "Button", 0)
	th.set_constant("h_separation", "Button", 4)
	th.set_stylebox("panel", "PanelContainer", pix_box(WSLAB, Vector2(4, 1)))
	th.set_color("font_color", "Label", Color("#faf0ce"))
	th.set_color("font_outline_color", "Label", Color("#18101d"))
	th.set_stylebox("normal", "RichTextLabel", StyleBoxEmpty.new())
	th.set_color("default_color", "RichTextLabel", Color("#faf0ce"))
	th.set_stylebox("normal", "OptionButton", pix_box(PAPER2))
	# 스크롤 막대: 기본 회색 대신 어두운 홈 + 나무 손잡이 (화면 통일 12-18)
	for sb in ["VScrollBar", "HScrollBar"]:
		var track := pix_box(WSLAB_D, Vector2(2, 2))
		th.set_stylebox("scroll", sb, track)
		th.set_stylebox("scroll_focus", sb, track)
		th.set_stylebox("grabber", sb, pix_box(WOOD, Vector2(2, 2)))
		th.set_stylebox("grabber_highlight", sb, pix_box(WOOD_H, Vector2(2, 2)))
		th.set_stylebox("grabber_pressed", sb, pix_box(GOLD, Vector2(2, 2)))
	return th

func build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui_root = Control.new()
	ui_root.theme = make_theme()
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui_root)
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(_draw_overlay)
	ui_root.add_child(overlay)
	msg = Label.new()
	msg.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.add_theme_constant_override("line_spacing", 0)
	msg.add_theme_constant_override("outline_size", 2)
	msg.add_theme_color_override("font_outline_color",Color("24131c"))
	var strip := Control.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.show_behind_parent = true
	strip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strip.offset_left = -15
	strip.offset_right = 15
	strip.draw.connect(func(): MenuArt.notice(strip))
	msg.add_child(strip)
	msg.add_theme_color_override("font_color", Color("#faf0ce"))
	msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(msg)
	overlay.add_child(piece_info)
	piece_info.font = font_bold
	piece_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	piece_info.hide()
	# 위 왼쪽: 메뉴 버튼 하나만 (설명·전체 화면은 메뉴 안)
	hud = VBoxContainer.new()
	ui_root.add_child(hud)
	side_btn = BoardButton.new(BoardButton.Symbol.MENU, "메뉴", toggle_side)
	hud.add_child(side_btn)
	star_wallet = Control.new()
	star_wallet.custom_minimum_size = Vector2(38,18)
	star_wallet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star_wallet.draw.connect(func():
		var digits := str(challenge_stars)
		var w := maxi(36, 21 + ceili(font_bold.get_string_size(digits,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x))
		star_wallet.draw_rect(Rect2(2,0,w,18),Color("1a1025"))
		star_wallet.draw_rect(Rect2(3,1,w-2,1),Color("816091"))
		star_wallet.draw_texture(icon_tex("star_dare"),Vector2(4,2))
		star_wallet.draw_string(font_bold,Vector2(19,13),digits,HORIZONTAL_ALIGNMENT_CENTER,w-18,12,Color("ffe293")))
	hud.add_child(star_wallet)
	tool_btns.quick_sol = mk_btn("정답", toggle_dev_solution, hud)
	tool_btns.quick_sol.visible = false
	chip_top = VBoxContainer.new()   # (예전 판 이름 칩 자리: 이제 안 씀)
	chip_top.visible = false
	hud.add_child(chip_top)
	# 아래 얇은 줄: 왼쪽 손패 칸들 · 오른쪽 목표(도전 모드는 체력·코인) · PUSH
	dock = DominoTray.new()
	ui_root.add_child(dock)
	chip_grid = GridContainer.new()
	chip_grid.columns = 4
	chip_grid.add_theme_constant_override("h_separation", 4)
	chip_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock.add_child(chip_grid)
	# (방향 화살표 버튼은 뺌: 방향은 칸을 누른 채 끌어서 정하거나, 이어 놓으면 자동)
	# 시점 버튼: 패널이 아니라 판 화면 오른쪽 아래 구석에 떠 있음 (판을 보는 방법이라 판 옆에)
	cam_box = VBoxContainer.new()
	cam_box.add_theme_constant_override("separation", 0)
	ui_root.add_child(cam_box)
	cam_btn = BoardButton.new(BoardButton.Symbol.RESET, "시점 초기화", reset_view)
	cam_box.add_child(cam_btn)
	view_btn = BoardButton.new(BoardButton.Symbol.TOP, "위에서 보기", toggle_view)
	cam_box.add_child(view_btn)
	# 밀기 뒤 연쇄 중에만 보임: 누르면 판 전체를 보고, 다시 누르면 연쇄를 따라감 (고른 것은 저장)
	whole_btn = BoardButton.new(BoardButton.Symbol.WHOLE, "전체 보기", toggle_follow)
	whole_btn.visible = false
	ui_root.add_child(whole_btn)
	push_btn = mk_btn("", try_push, dock)
	# 튜토리얼에서 다 쓰러뜨릴 배치가 되면 PUSH 위에서 통통 튀는 금색 화살표
	push_hint = Control.new()
	push_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	push_hint.visible = false
	push_hint.draw.connect(func():
		var ink := Color("#211428")
		var gold := Color("#ffda68")
		var t := Time.get_ticks_msec()
		var a := 0.55 + 0.45 * sin(t / 140.0)
		var r := Rect2(Vector2(0, 30), push_hint.size - Vector2(0, 30))
		push_hint.draw_rect(r.grow(1), Color(ink, 0.8), false, 2.0)
		push_hint.draw_rect(r, Color(gold, a), false, 2.0)
		# 통통 튀는 큰 화살표 (버튼 가운데 위)
		var cx := roundf(r.get_center().x)
		var y := 2.0 + roundf(absf(sin(t / 170.0)) * 6.0)
		push_hint.draw_colored_polygon(PackedVector2Array([Vector2(cx - 6, y), Vector2(cx + 6, y), Vector2(cx + 6, y + 9), Vector2(cx + 12, y + 9), Vector2(cx, y + 22), Vector2(cx - 12, y + 9), Vector2(cx - 6, y + 9)]), ink)
		push_hint.draw_colored_polygon(PackedVector2Array([Vector2(cx - 4, y + 1), Vector2(cx + 4, y + 1), Vector2(cx + 4, y + 10), Vector2(cx + 9, y + 10), Vector2(cx, y + 19), Vector2(cx - 9, y + 10), Vector2(cx - 4, y + 10)]), gold))
	ui_root.add_child(push_hint)
	push_btn.tooltip_text = "도미노 밀기"
	push_btn.accessibility_name = "도미노 밀기"
	dock.setup(font_bold, chip_grid, push_btn)
	dock.selected.connect(func(key: String):
		sel_key = key
		ui())
	# 결과 줄
	res_panel = CenterContainer.new()
	res_panel.visible = false
	ui_root.add_child(res_panel)
	res_board = result_button("판 보기", func(): res_hidden = not res_hidden, ui_root)
	res_replay = result_button("다시보기", replay, ui_root)
	res_board.visible = false
	res_replay.visible = false
	rail = RelicRail.new()
	rail.game = self
	ui_root.add_child(rail)
	build_side()   # 메뉴 패널 (왼쪽에서 나옴)
	# 가운데 창 (캡슐, 게임 오버)
	modal = dim_layer()
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", pix_box(WSLAB, Vector2(10, 8)))
	pc.custom_minimum_size = Vector2(420, 0)
	modal.get_child(1).add_child(pc)
	modal_panel = pc
	modal_box = VBoxContainer.new()
	modal_box.add_theme_constant_override("separation", 6)
	pc.add_child(modal_box)
	# 설명 창
	help = dim_layer()
	build_title()
	build_curtain()
	build_pause()
	ui_root.move_child(title, modal.get_index())   # 설명·개발자 창이 처음 화면 위에 뜨도록

# ----- 오른쪽 메뉴 -----
# 카드(묶음) 여러 개: 가방 / 유물 / 설정 / 이번 판 / 개발자
func card(parent: Node, title: String) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", pix_box(PAPER, Vector2(6, 4)))
	parent.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	pc.add_child(v)
	# 제목 줄: 노란 네모 + 제목 + 아래 얇은 줄
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	v.add_child(h)
	var dot := TextureRect.new()   # 제목 앞 금 징 (예전 빨간 막대 대신)
	dot.texture = icon_tex("stud")
	dot.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(dot)
	var l := Label.new()
	l.text = title
	l.add_theme_color_override("font_color", Color("#facb42"))
	l.add_theme_font_override("font", font_bold)
	h.add_child(l)
	var line := ColorRect.new()
	line.color = Color("#6c473e")
	line.custom_minimum_size = Vector2(0, 1)
	v.add_child(line)
	return v

func wide_btn(t: String, cb: Callable, parent: Node) -> Button:
	var b := mk_btn(t, cb, parent)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return b

# 켜짐/꺼짐 줄: 이름 + 오른쪽 알약 버튼
func toggle_row(parent: Node, t: String, cb: Callable) -> Button:
	var r := HBoxContainer.new()
	parent.add_child(r)
	var l := Label.new()
	l.text = t
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_color_override("font_color", INK)
	r.add_child(l)
	var b := mk_btn("", cb, r)
	b.custom_minimum_size = Vector2(46, 32)
	b.accessibility_name = t
	return b

# 켜짐/꺼짐: 글씨 버튼 대신 도트로 그린 밀어 끼우는 스위치 (화면 통일 12-18)
#  켜짐 = 금 손잡이가 오른쪽, 홈 안이 금빛 / 꺼짐 = 돌 손잡이가 왼쪽, 홈 안이 어두움
func set_pill(b: Button, on: bool) -> void:
	b.text = ""
	b.icon = switch_tex(on)
	b.expand_icon = false
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size.x = 34
	b.tooltip_text = "켜짐" if on else "꺼짐"
	var st := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(k, st)

func switch_tex(on: bool) -> ImageTexture:
	var key := "switch%s" % on
	if _tex.has(key):
		return _tex[key]
	var w := 30
	var h := 14
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var O := Color("#170d0e")
	# 홈 (가운데 낮은 줄): 위 2줄·아래 2줄 비움
	for y in range(2, h - 2):
		for x in w:
			if (x == 0 or x == w - 1) and (y == 2 or y == h - 3):
				continue
			var c := O
			if x > 0 and x < w - 1 and y > 2 and y < h - 3:
				c = (Color("#6c473e") if y == 3 else Color("#ba7124")) if on else (Color("#170d0e") if y == 3 else Color("#2b252f"))
			img.set_pixel(x, y, c)
	# 손잡이 (두께 있는 작은 판): 켜짐은 금, 꺼짐은 돌
	var kx := w - 13 if on else 0
	var face: Color = Color("#f5c542") if on else Color("#817783")
	var hi: Color = Color("#fff0a0") if on else Color("#a49b98")
	var lo: Color = Color("#ea8c2c") if on else Color("#5c5560")
	var side: Color = Color("#6c473e") if on else Color("#2b252f")
	for y in h:
		for x in 13:
			if (x == 0 or x == 12) and (y == 0 or y == h - 1):
				continue
			var c := face
			if x == 0 or x == 12 or y == 0 or y == h - 1:
				c = O
			elif y >= h - 3:
				c = side
			elif y == 1 or x == 1:
				c = hi
			elif x == 11 or y == h - 4:
				c = lo
			img.set_pixel(kx + x, y, c)
	# 손잡이 가운데 홈 두 줄 (잡는 곳)
	for y in range(4, h - 5):
		img.set_pixel(kx + 5, y, lo)
		img.set_pixel(kx + 7, y, lo)
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

# 음량 막대: 기본 회색 막대·하얀 동그라미 대신 어두운 홈 + 금 채움 + 금 손잡이
func pix_slider(sl: HSlider) -> void:
	var groove := pix_box(WSLAB_D, Vector2(0, 0))
	groove.content_margin_top = 3
	groove.content_margin_bottom = 3
	var fill := pix_box(GOLD, Vector2(0, 0))
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3
	sl.add_theme_stylebox_override("slider", groove)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)
	sl.add_theme_icon_override("grabber", grip_tex(false))
	sl.add_theme_icon_override("grabber_highlight", grip_tex(true))
	sl.add_theme_icon_override("grabber_disabled", grip_tex(false))

func grip_tex(hot: bool) -> ImageTexture:
	var key := "grip%s" % hot
	if _tex.has(key):
		return _tex[key]
	var w := 10
	var h := 14
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		for x in w:
			if (x == 0 or x == w - 1) and (y == 0 or y == h - 1):
				continue
			var c := Color("#facb42") if hot else Color("#f5c542")
			if x == 0 or x == w - 1 or y == 0 or y == h - 1:
				c = Color("#301a0b")
			elif y >= h - 3:
				c = Color("#6c473e")
			elif y == 1 or x == 1:
				c = Color("#faf0ce") if hot else Color("#fff0a0")
			elif x == w - 2:
				c = Color("#ea8c2c")
			img.set_pixel(x, y, c)
	for y in range(4, h - 4):
		img.set_pixel(4, y, Color("#ea8c2c"))
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

const MenuArt = preload("res://menu_art.gd")
var side_options := false
var end_prompt := false
var side_shade: ColorRect

# 가격은 버튼의 일부다. 가격 영역도 같은 터치로 처리한다.
func draw_price(button: Button, amount: int, dy: int) -> void:
	var x := int(button.size.x)-39
	var y := floori(button.size.y/2)-9+dy
	button.draw_rect(Rect2(x,y+1,33,16), Color("#231724"))
	button.draw_rect(Rect2(x+1,y,31,18), Color("#231724"))
	button.draw_texture(icon_tex("coin2"),Vector2(x+4,y+3))
	button.draw_string(font_bold,Vector2(x+20,y+13),str(amount),HORIZONTAL_ALIGNMENT_LEFT,-1,11,
			Color("#ffdb81") if coins >= amount else Color("#ff9582"))

func draw_stage_hint_price(button: Button, dy: int) -> void:
	button.draw_string(font_bold, Vector2(0, 19 + dy), tr("힌트"), HORIZONTAL_ALIGNMENT_CENTER, int(button.size.x) - 38, 11, Color("#fff0d4"))
	var x := int(button.size.x) - 39
	if stage_hint_price() == 0:
		button.draw_string(font_bold, Vector2(x + 5, 19 + dy), tr("무료"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#8ffadc"))
		return
	var y := floori(button.size.y / 2) - 9 + dy
	button.draw_rect(Rect2(x, y, 33, 18), Color("#231724"))
	button.draw_texture(icon_tex("star_dare"), Vector2(x + 3, y + 2))
	button.draw_string(font_bold, Vector2(x + 21, y + 13), str(stage_hint_price()), HORIZONTAL_ALIGNMENT_LEFT, -1, 11,
			Color("#ffdb81") if can_pay_stage_hint() else Color("#ff9582"))

func price_action(button: Button, label: String, amount: int) -> void:
	button.draw.connect(func():
		var dy := 1 if button.button_pressed else 0
		if mode == "stage" and button == tool_btns.hint:
			draw_stage_hint_price(button, dy)
			return
		if mode != "challenge":
			return
		button.draw_string(font_bold,Vector2(0,19+dy),tr(label),HORIZONTAL_ALIGNMENT_CENTER,int(button.size.x)-38,11,Color("#fff0d4"))
		var price := RelicRules.price(relics,run,"book" if button==tool_btns.hint else "hourglass",amount)
		if price > 0:
			draw_price(button, price, dy)
		else:
			button.draw_string(font_bold,Vector2(button.size.x-34,19+dy),tr("무료"),HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("#8ffadc")))

func side_action(label: String, cb: Callable, parent: Container) -> Button:
	var b := mk_btn(label, cb, parent)
	b.custom_minimum_size.y = 29
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_stylebox_override("normal", pix_box(WSLAB))
	b.add_theme_stylebox_override("hover", pix_box(WSLAB_H))
	b.add_theme_stylebox_override("pressed", pix_box(WSLAB_D))
	return b

func side_page(options: bool) -> void:
	side_options = options
	tool_btns.side_scroll.scroll_vertical = 0
	tool_btns.play_page.visible = not options
	tool_btns.options_page.visible = options
	for tab in [tool_btns.play_tab, tool_btns.options_tab]:
		var active: bool = (tab == tool_btns.options_tab) == options
		tab.add_theme_stylebox_override("normal", pix_box(WOOD if active else WSLAB))
		tab.add_theme_stylebox_override("hover", pix_box(WOOD_H if active else WSLAB_H))
		tab.add_theme_color_override("font_color", Color("#fff0cc") if active else INK)

func toggle_full() -> void:
	var w := DisplayServer.window_get_mode()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if w == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)

# 화면을 크게 보는 방법: "full" = 전체 화면 버튼이 됨, "home" = 브라우저가 전체 화면을 막음(아이폰), "app" = 홈 화면에서 앱처럼 실행 중
func web_full_way() -> String:
	if not OS.has_feature("web"):
		return "full"
	return str(JavaScriptBridge.eval("""(function () {
		if (navigator.standalone === true || matchMedia('(display-mode: standalone)').matches) return 'app';
		return document.fullscreenEnabled || document.webkitFullscreenEnabled ? 'full' : 'home';
	})()""", true))

# 아이폰 브라우저는 동영상 말고는 전체 화면을 허락하지 않아서, 홈 화면에 추가하는 방법을 알려 줌
#  (홈 화면에서 연 게임은 저장 공간이 브라우저와 따로라 기록이 새로 시작됨)
func show_home_guide() -> void:
	show_modal("홈 화면에서 크게 보기", "브라우저의 공유 버튼 누르기\n'홈 화면에 추가' 고르기\n홈 화면의 아이콘으로 실행\n플레이 기록은 새로 시작", [["확인", close_modal]], [])

func confirm_end_turn() -> void:
	if phase != "place":
		return
	end_prompt = true
	var info := "이번 시도는 실패로 기록" if mode == "challenge" or not cleared(level) else "이미 획득한 별은 유지"
	var icons := ["star_e"]
	if mode == "challenge":
		var projected := RelicRules.outcome(relics,run,lap(),hp,max_hp,map)
		info = tr("예상 체력   %d / %d") % [maxi(0,projected.hp),max_hp]
		icons = ["heart"]
		if projected.revive:
			info += tr("  (깃털 사용)")
		elif projected.hp <= 0:
			info += tr("  (도전 종료)")
	show_modal("밀지 않고 끝내기", info, [["취소", close_modal], ["끝내기", func():
		close_modal()
		side_open = false
		end_stage()]], icons)

func build_side() -> void:
	side_shade = ColorRect.new()
	side_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	side_shade.hide()
	ui_root.add_child(side_shade)
	side_shade.gui_input.connect(func(event):
		if side_open and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			toggle_side())
	side = PanelContainer.new()
	side.add_theme_stylebox_override("panel", pix_box([Color("#39212a"), Color("#170f1c"), Color("#aa663f"), Color("#6c3832")], Vector2(10, 8)))
	side.draw.connect(MenuArt.frame.bind(side))
	ui_root.add_child(side)
	var outer := VBoxContainer.new()
	side.add_child(outer)
	var head := HBoxContainer.new()
	outer.add_child(head)
	var tl := Label.new()
	tool_btns.side_title = tl
	tl.add_theme_font_override("font", font_bold)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tl.add_theme_color_override("font_color", Color("#fff0a0"))
	head.add_child(tl)
	mk_btn("?", open_guide, head).custom_minimum_size = Vector2(24, 0)
	# 전체 화면 (웹·폰 브라우저에서 주소창을 숨김). 홈 화면에서 앱처럼 연 웹은 이미 주소창이 없어서 버튼을 뺌
	var full_way := web_full_way()
	if full_way != "app":
		icon_btn("full", toggle_full if full_way == "full" else show_home_guide, head)
	icon_btn("close", toggle_side, head)
	for button in head.get_children():
		if button is Button:
			button.custom_minimum_size = Vector2(28, 26)
			button.add_theme_stylebox_override("normal", pix_box(WSLAB))
	var tabs := HBoxContainer.new()
	outer.add_child(tabs)
	tool_btns.play_tab = side_action("이번 판", func(): side_page(false), tabs)
	tool_btns.options_tab = side_action("설정", func(): side_page(true), tabs)
	var ss := ScrollContainer.new()
	ss.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ss.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(ss)
	tool_btns.side_scroll = ss
	var sv := VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.add_theme_constant_override("separation", 3)
	ss.add_child(sv)
	tool_btns.play_page = sv
	var options := VBoxContainer.new()
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ss.add_child(options)
	tool_btns.options_page = options
	var summary := Control.new()
	summary.custom_minimum_size.y = 78
	summary.draw.connect(MenuArt.medals.bind(summary, font_bold, dock))
	sv.add_child(summary)
	tool_btns.summary = summary
	var chest := PanelContainer.new()
	chest.add_theme_stylebox_override("panel", pix_box(WSLAB_D, Vector2(4, 2)))
	sv.add_child(chest)
	var c1 := VBoxContainer.new()
	chest.add_child(c1)
	c1.add_theme_constant_override("separation", 1)
	bag_list = GridContainer.new()   # 예전 가방 목록 (메뉴에선 안 보임)
	bag_list.visible = false
	c1.add_child(bag_list)
	tool_btns.sel_name = small("")
	tool_btns.sel_name.visible = false
	c1.add_child(tool_btns.sel_name)
	shop_btn = Button.new()
	shop_btn.focus_mode = Control.FOCUS_NONE
	shop_btn.custom_minimum_size.y = 30
	c1.add_child(shop_btn)
	var capsule := capsule_tex(Color("#ff6552"), 24)
	shop_btn.draw.connect(func():
		var down := 1 if shop_btn.button_pressed else 0
		var ready := coins >= capsule_price() and phase == "place"
		var w := int(shop_btn.size.x)
		if ready:
			shop_btn.draw_rect(Rect2(2,2+down,w-4,3),Color("#a6f8d3"))
			shop_btn.draw_rect(Rect2(2,23+down,w-4,4),Color("#3bb89d"))
			for pt in [Vector2(9,10),Vector2(37,18)]:
				pt.y += down
				shop_btn.draw_rect(Rect2(pt-Vector2(2,0),Vector2(5,1)),Color("#fffbd3"))
				shop_btn.draw_rect(Rect2(pt-Vector2(0,2),Vector2(1,5)),Color("#fffbd3"))
		shop_btn.draw_texture(capsule,Vector2(13,2+down))
		shop_btn.draw_string(font_bold,Vector2(0,19+down),tr("캡슐 뽑기"),HORIZONTAL_ALIGNMENT_CENTER,w,11,
				Color("#152429") if ready else Color("#fff0d4"))
		draw_price(shop_btn, capsule_price(), down))
	shop_btn.pressed.connect(func():
		if phase != "place":
			return
		if coins >= capsule_price():
			gacha("shop")
		else:
			say(tr("코인 부족 (필요 %d, 보유 %d)") % [capsule_price(), coins]))
	relic_row = HBoxContainer.new()
	relic_row.add_theme_constant_override("separation", 2)
	c1.add_child(relic_row)
	bag_sub = Label.new()
	bag_sub.custom_minimum_size.y = 28
	bag_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bag_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bag_sub.add_theme_constant_override("line_spacing", 0)
	bag_sub.add_theme_color_override("font_color", Color("#efca96"))
	c1.add_child(bag_sub)
	tool_btns.shop_card = c1
	tool_btns.relic_card = c1
	relic_lbl = small("")
	relic_lbl.visible = false
	c1.add_child(relic_lbl)
	var c3 := card(options, "소리와 진동")
	tool_btns.prev = toggle_row(c3, "경로 미리보기", toggle_prev)
	tool_btns.prev.get_parent().visible = dev_on   # 미리보기는 튜토리얼 전용, 설정 줄은 개발자만
	tool_btns.follow = toggle_row(c3, "연쇄 따라가기", func():
		follow = not follow
		ui())
	tool_btns.pixel = toggle_row(c3, "도트 느낌", func():
		set_pixel(not pixel)
		ui())
	var vr := HBoxContainer.new()
	c3.add_child(vr)
	var vl := Label.new()
	vl.text = "음량"
	vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vl.add_theme_color_override("font_color", INK)
	vr.add_child(vl)
	var sl := HSlider.new()
	sl.min_value = 0
	sl.max_value = 10
	sl.step = 1
	sl.value = round(volume * 10)
	sl.custom_minimum_size = Vector2(124, 32)
	sl.focus_mode = Control.FOCUS_NONE
	pix_slider(sl)
	sl.value_changed.connect(func(v):
		volume = v / 10.0
		apply_volume()
		sfx.play("domino", -4.0, 1.2))
	sl.drag_ended.connect(func(_c): write_save())
	vr.add_child(sl)
	tool_btns.vol = sl
	tool_btns.music = toggle_row(c3, "배경음악", func():
		sfx.music_on = not sfx.music_on
		write_save()
		ui())
	tool_btns.mute = toggle_row(c3, "효과음", func():   # 처음 화면 설정 창과 같은 이름·순서
		sfx.mute = not sfx.mute
		write_save()
		ui())
	tool_btns.vib = toggle_row(c3, "진동", func():
		vib_on = not vib_on
		write_save()
		buzz(30, 0.6)
		ui())
	tool_btns.resume = menu_btn("계속하기", false, toggle_side, sv)
	var actions := HBoxContainer.new()
	sv.add_child(actions)
	tool_btns.retry = side_action("다시 하기", func():
		if phase != "place":
			return
		if not map.doms.any(func(d): return not d.get("fixed", false)):
			say("되돌릴 것 없음")
			return
		if not can_retry():
			say(tr("코인 부족 (필요 %d)") % RETRY_COST)
			return
		side_open = false
		retry(), actions)
	tool_btns.hint = side_action("", func():
		side_open = false
		if mode == "stage":
			ask_stage_hint()
		else:
			buy_hint(), actions)
	tool_btns.retry.set_meta("action_sfx", true)
	tool_btns.hint.set_meta("action_sfx", true)
	price_action(tool_btns.retry, "다시 하기", RETRY_COST)
	price_action(tool_btns.hint, "힌트", HINT_COST)
	tool_btns.hint.accessibility_name = tr("힌트 %d코인") % HINT_COST
	var exits := HBoxContainer.new()
	sv.add_child(exits)
	tool_btns.finish = side_action("밀지 않고 끝내기", confirm_end_turn, exits)
	tool_btns.finish.add_theme_color_override("font_color", Color("#ffab85"))
	tool_btns.leave = side_action("처음 화면으로", func():
		if mode == "arena": arena.leave()
		else: show_title(mode == "stage"), exits)
	tool_btns.sol = wide_btn("", toggle_dev_solution, sv)
	side_page(false)
	var dev := VBoxContainer.new()
	dev.visible = false
	var dt := wide_btn("개발자 도구 ▼", func(): dev.visible = not dev.visible, sv)
	dev_side_btn = dt
	dt.visible = dev_on
	dt.add_theme_color_override("font_color", Color("#a3827c"))
	sv.add_child(dev)
	var dv := HBoxContainer.new()
	dev.add_child(dv)
	var opt := OptionButton.new()
	for i in range(1, 46):
		opt.add_item(stage_name(i), i)
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dv.add_child(opt)
	mk_btn("이동", func():
		close_modal()
		anim = null
		mode = "challenge"
		stage = opt.get_selected_id()
		run.practice = true
		if hand.size() < 12:
			dev_fill()
		await start_stage()
		say("개발자 모드: %s로 이동" % stage_name()), dv)
	wide_btn("도미노 +10, 코인 +20", func():
		dev_fill()
		coins += 20
		ui(), dev)
	wide_btn("유물 고르기", func():
		side_open = false
		dev_relics = relics.duplicate()   # 지금 가진 유물에서 시작
		open_dev_relics(close_modal), dev)

func dim_layer() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.visible = false
	ui_root.add_child(c)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.72)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(bg)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(cc)
	# 창이 뿅 나타나지 않게: 어둠막은 0.12초에 깔리고, 창은 아래에서 살짝 튀어 올라와 자리에 앉음
	# (크기 연출은 안 씀: 점 크기 통일 규칙. 위치는 정수 점으로만 움직임)
	c.visibility_changed.connect(func():
		if not c.visible:
			return
		var tw := c.create_tween().set_parallel()
		bg.color.a = 0.0
		tw.tween_property(bg, "color:a", 0.72, 0.12)
		tw.tween_method(func(v: float): cc.position.y = roundf(v), 18.0, 0.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	return c

func mk_btn(t: String, cb: Callable, parent: Node) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

# 결과 화면의 보조 조작. 판 위에서도 글자가 묻히지 않게 한다.
func result_button(t: String, cb: Callable, parent: Node) -> Button:
	var b := mk_btn(t, cb, parent)
	for state in ["normal","hover","pressed"]:
		var hot: bool = state != "normal"
		var fill := Color("201929df") if not hot else Color("443047f5")
		var edge := Color("8c7780") if not hot else Color("ffd38b")
		b.add_theme_stylebox_override(state, pix_box([fill,Color("130f1c"),edge,Color("513d48")],Vector2(4,1)))
	b.size = Vector2(76,30)
	b.add_theme_font_size_override("font_size",12)
	b.add_theme_color_override("font_color",Color("fff0ca"))
	b.add_theme_color_override("font_shadow_color", Color("#130e20"))
	b.add_theme_constant_override("shadow_offset_y", 1)
	return b

# 글꼴에 없는 기호 대신 도트로 직접 그린 아이콘 버튼 (full = 전체 화면 네 모서리, close = X)
func icon_btn(kind: String, cb: Callable, parent: Node) -> Button:
	var b := mk_btn("", cb, parent)
	b.custom_minimum_size = Vector2(24, 20)
	var ic := Control.new()
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(func():
		var c := (ic.size / 2).floor()
		var col := Color("#faf0ce")
		var sh := Color("#301a0b")
		var rects := []
		if kind == "full":
			var x0 := c.x - 6
			var y0 := c.y - 5
			var x1 := c.x + 6
			var y1 := c.y + 5
			for p in [[x0, y0, 0, 0], [x1 - 4, y0, 2, 0], [x0, y1 - 4, 0, 2], [x1 - 4, y1 - 4, 2, 2]]:
				rects.append(Rect2(p[0], p[1] + p[3], 4, 2))      # 가로 획
				rects.append(Rect2(p[0] + p[2], p[1], 2, 4))      # 세로 획
		elif kind == "gear":
			# 톱니바퀴: 가운데 구멍 난 둥근 몸통 + 톱니 8개 (2점 단위 도트)
			for y in range(-6, 7, 2):
				for x in range(-6, 7, 2):
					var d := Vector2(x + 1, y + 1).length()
					if d <= 5.5 and d > 2.5:
						rects.append(Rect2(c.x + x, c.y + y, 2, 2))
			for t in [Vector2(0, -8), Vector2(0, 6), Vector2(-8, 0), Vector2(6, 0), Vector2(-6, -6), Vector2(4, -6), Vector2(-6, 4), Vector2(4, 4)]:
				rects.append(Rect2(c.x + t.x, c.y + t.y, 2, 2))
		else:
			for i in 8:
				rects.append(Rect2(c.x - 4 + i, c.y - 4 + i, 2, 2))
				rects.append(Rect2(c.x + 2 - i, c.y - 4 + i, 2, 2))
		for r in rects:
			ic.draw_rect(Rect2(r.position + Vector2(1, 1), r.size), sh)
		for r in rects:
			ic.draw_rect(r, col))
	b.add_child(ic)
	return b

func yellow(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", Color("#facb42"))
	return l

func small(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(SIDE_W - 30, 0)
	l.add_theme_color_override("font_color", Color("#a49b98"))
	return l

# 도미노 한 종류를 보여주는 네모 칸: 가운데 도미노 그림, 오른쪽 아래 개수 딱지 (아래 손패와 오른쪽 가방에서 같이 씀)
func piece_tile(p: Dictionary, n: int, on: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(30, 34)
	b.tooltip_text = "%s ×%d" % [Rules.pname(p), n]
	var pal: Array = GOLD if on else PAPER2
	for s in ["normal", "pressed", "disabled"]:
		b.add_theme_stylebox_override(s, pix_box(pal, Vector2.ZERO))
	b.add_theme_stylebox_override("hover", pix_box(GOLD_H if on else PAPER, Vector2.ZERO))
	var ic := TextureRect.new()
	ic.texture = piece_tex(p)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.offset_right = -4
	ic.offset_bottom = -2
	b.add_child(ic)
	var bl := Label.new()
	bl.text = str(n)
	bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bs := flat(Color("#de442c") if on else Color("#422a13"), Color("#301a0b"), 1, Vector2(2, 0))
	bs.border_width_bottom = 1
	bs.content_margin_top = -1
	bs.content_margin_bottom = -1
	bl.add_theme_stylebox_override("normal", bs)
	bl.add_theme_color_override("font_color", Color("#faf0ce"))
	bl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bl.offset_right = 1
	bl.offset_bottom = 1
	b.add_child(bl)
	return b

const HUD_HEART := [".oooo..oooo.","owwwroorrrro","owwrrrrrrrro","owrrrrrrrrro","orrrrrrrrrro",".orrrrrrrro.","..orrrrrro..","...orrrro...","....orro....",".....oo....."]

# 도전 모드에서도 여섯 종류의 손패가 한 줄에 들어가도록 한다.
func run_chip(health: bool) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(72 if health else 52,28)
	c.draw.connect(func():
		var w := int(c.size.x)
		c.draw_rect(Rect2(1,0,w-2,28), Color("a06140"))
		c.draw_rect(Rect2(0,1,w,26), Color("19131e"))
		c.draw_rect(Rect2(2,2,w-4,23), Color("35202a"))
		if health:
			var gap := mini(13, floori(64.0/maxi(max_hp,1)))
			var left := floori((w-gap*max_hp)*.5)
			for i in max_hp:
				var x := left+i*gap
				var heart := HUD_HEART
				for y in heart.size():
					for j in heart[y].length():
						var mark: String = heart[y][j]
						if mark == ".": continue
						var paint := Color(ICON_PAL[mark])
						if i >= hp: paint = Color("956265" if mark=="o" else "23131f")
						c.draw_rect(Rect2(x+j,8+y,1,1),paint)
		else:
			c.draw_texture(icon_tex("coin2"),Vector2(5,8))
			var label := str(coins) if coins < 100 else "99+"
			c.draw_string(font_bold, Vector2(19,20),label,HORIZONTAL_ALIGNMENT_CENTER,30,14,Color("ffdf82")))
	return c

func chip(t: String, icon := "", extra: Control = null) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", pix_box(PAPER, Vector2(4, 1)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	if icon != "":
		var ic := TextureRect.new()
		ic.texture = icon_tex(icon)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(ic)
	if extra != null:
		h.add_child(extra)
	if t != "":
		var l := Label.new()
		l.text = t
		l.add_theme_color_override("font_color", INK)
		h.add_child(l)
	return p

func clear_modal(title: String) -> void:
	remove_popup()
	modal_panel.custom_minimum_size = Vector2(420, 0)
	# 같은 프레임에 보상창을 다시 열어도 이전 카드가 최소 높이에 더해지지 않게 한다.
	for c in modal_box.get_children():
		c.hide()
		c.queue_free()
	var l := Label.new()
	l.text = title
	l.add_theme_color_override("font_color", Color("#facb42"))
	l.add_theme_font_override("font", font_bold)
	modal_box.add_child(l)

func add_text(t: String, dim := false) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(400, 0)
	if dim:
		l.add_theme_color_override("font_color", Color("#a3827c"))
	modal_box.add_child(l)

func remove_popup() -> void:
	if not popup: return
	popup.hide()
	popup.queue_free()
	popup = null
	modal_panel.show()

func show_modal(title: String, body: String, btns: Array, symbols: Array = []) -> void:
	remove_popup()
	modal_panel.hide()
	popup = NoticePanel.new()
	modal.get_child(1).add_child(popup)
	popup.setup(self,title,body,btns,symbols)
	modal.show()

func close_modal() -> void:
	remove_popup()
	end_prompt = false
	modal.visible = false

func res_label(t: String, col: Color, size := 12) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", col)
	if size != 12:
		l.add_theme_font_size_override("font_size", size)
	return l

func say(t: String) -> void:
	if t == "":   # 빈 글: 안내 띠를 바로 숨김
		msg_t = -1e9
		msg.modulate.a = 0.0
		return
	t = tr(t)
	# 한글 음절 사이의 자동 줄바꿈을 막고 띄어쓰기에서 먼저 나눈다.
	var words := t.split(" ")
	for i in words.size():
		words[i] = "\u2060".join(words[i].split(""))
	msg.text = " ".join(words)
	msg_t = clock
	msg_width = ceilf(font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x)+2
	msg.size = Vector2(msg_width,MSG_H)
	if msg_width > get_viewport().get_visible_rect().size.x-110:
		msg_t += 1300

func set_pixel(on: bool) -> void:
	pixel = on
	board.set_style(on, 1)
	if not map.is_empty():
		board.build_terrain(map)
		board.build_dynamic()
		board.show_solution(show_sol)

# 시점 초기화: 손으로 움직인 것과 '위에서 보기'를 모두 풀고, 판을 시작할 때의 비스듬한 각도로
func reset_view() -> void:
	cam_man = null
	view = 1
	ui()

# 연쇄 따라가기 켜고 끄기 (끄면 판 전체가 보이는 그대로 연쇄를 봄)
func toggle_follow() -> void:
	follow = not follow
	write_save()
	ui()

func toggle_view() -> void:
	view = 1 - view
	if cam_man != null:
		cam_man.pitch = stage_pitch()
		cam_man.yaw = 0.0
	ui()

func toggle_prev() -> void:
	prev = not prev
	ui()

func toggle_side() -> void:
	if res_panel.visible and not side_open:
		return   # 결과 창이 떠 있을 때는 뒤로 버튼·B 키로도 열지 않음
	side_open = not side_open
	if side_open:
		side_page(false)
	relic_tip = ""
	ui()

# 정답 배치만 복사본에서 밀어 본다. 실제 배치·코인·클리어 기록은 그대로 둔다.
static func check_solution(source: Dictionary, buffs: Dictionary, bag: Array) -> Dictionary:
	var trial := source.duplicate(true)
	trial.doms = trial.doms.filter(func(d): return d.get("fixed", false))
	var stock := {}
	for d in source.doms:
		if not d.get("fixed", false):
			var key := pk(d.p)
			stock[key] = stock.get(key, 0) + 1
	for p in bag:
		var key := pk(p)
		stock[key] = stock.get(key, 0) + 1
	var missing := 0
	for line in trial.sol:
		for s in line:
			trial.doms.append({x = s.x, y = s.y, dir = s.dir, p = s.p})
			var key := pk(s.p)
			if stock.get(key, 0) > 0:
				stock[key] -= 1
			else:
				missing += 1
	var starts := find_push_starts(trial)
	Rules.simulate(trial, starts, true, buffs.duplicate(true))
	var alive: int = trial.enemies.filter(func(e): return not e.get("dead", false)).size()
	return {alive = alive, missing = missing}

func toggle_dev_solution() -> void:
	if not dev_on or phase != "place":
		return
	side_open = false
	var reveal := not show_sol or not board.sol_only.is_empty()
	board.sol_only = []
	show_sol = reveal
	board.show_solution(reveal)
	if reveal:
		if mode == "challenge": run.practice = true
		var result := check_solution(map, relics, hand)
		var note := "정답 검증 성공" if result.alive == 0 else "정답 실패 · 적 %d 남음" % result.alive
		if result.missing:
			note += " · 가방에 %d개 부족" % result.missing
		say(note)
	else:
		if not hint_list.is_empty():
			show_hint()
		say("")
	ui()

func dev_fill() -> void:
	if mode == "challenge": run.practice = true
	for p in [["n", ""], ["n", ""], ["n", ""], ["n", "fire"], ["n", "water"], ["n", "elec"], ["big", ""], ["big", "elec"], ["split", ""], ["split", "water"]]:
		add_piece(p[0], p[1])
	sort_hand()

# ----- 도미노 아이콘과 캡슐 그림 (작은 도트 그림을 코드로 만듦) -----
func piece_tex(p: Dictionary) -> ImageTexture:
	var k := "p" + pk(p)
	if _tex.has(k):
		return _tex[k]
	var img := Image.create(12, 22, false, Image.FORMAT_RGBA8)
	img.fill(Color("#070409aa"))
	img.fill_rect(Rect2i(1, 1, 10, 20), Rules.EL[p.el].c)
	img.fill_rect(Rect2i(1, 17, 10, 4), Rules.EL[p.el].c * 0.8)
	var dk := Color("#201b23")
	if p.k == "big":
		img.fill_rect(Rect2i(4, 4, 4, 4), dk)
		img.fill_rect(Rect2i(4, 11, 4, 4), dk)
	elif p.k == "split":
		img.fill_rect(Rect2i(2, 4, 2, 4), dk)
		img.fill_rect(Rect2i(8, 4, 2, 4), dk)
		img.fill_rect(Rect2i(4, 8, 4, 2), dk)
		img.fill_rect(Rect2i(5, 10, 2, 5), dk)
	else:
		img.fill_rect(Rect2i(4, 8, 4, 4), dk)
	var t := ImageTexture.create_from_image(img)
	_tex[k] = t
	return t

func piece_x(p: Dictionary, k: int) -> ImageTexture:
	var key := "px%d%s" % [k, pk(p)]
	if _tex.has(key):
		return _tex[key]
	var img := piece_tex(p).get_image()
	img.resize(img.get_width() * k, img.get_height() * k, Image.INTERPOLATE_NEAREST)
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

func capsule_tex(c: Color, n := 28) -> ImageTexture:
	# 뽑기 화면 캡슐과 같은 모양(위 유리 뚜껑 + 아래 쇠 그릇)을 작게
	var k := "c%s%d" % [c.to_html(), n]
	if _tex.has(k):
		return _tex[k]
	var img := Image.create(40, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.blit_rect(cap_half(c, true).get_image(), Rect2i(0, 0, 40, 24), Vector2i(0, 0))
	img.blit_rect(cap_half(c, false).get_image(), Rect2i(0, 0, 40, 24), Vector2i(0, 24))
	img.resize(20, 24, Image.INTERPOLATE_NEAREST)
	if n < 24:
		img.resize(int(20.0 * n / 24.0), n, Image.INTERPOLATE_NEAREST)
	var t := ImageTexture.create_from_image(img)
	_tex[k] = t
	return t

# 밀기 칸에 도미노가 하나라도 서 있으면 밀 준비 완료 (PUSH 빛나기)
func push_ready() -> bool:
	if map.is_empty() or phase != "place":
		return false
	for d in map.doms:
		if not d.get("fell", false) and map.cells[d.y * map.W + d.x].push:
			return true
	return false

func groups() -> Array:
	var g := []
	for p in hand:
		var found = null
		for x in g:
			if x.k == pk(p):
				found = x
		if found == null:
			g.append({k = pk(p), p = p, n = 1})
		else:
			found.n += 1
	return g

# 화면 글자와 버튼을 지금 상태에 맞게 다시 씀
var ui_last_coins := -1
var ui_last_hp := -1
func flash_ctl(c: Control, col: Color) -> void:
	c.modulate = col
	c.create_tween().tween_property(c, "modulate", Color.WHITE, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func ui() -> void:
	# 보상 수령 직후에도 보관함 너비에 이전 체력·코인 칸이 합산되지 않도록 한다.
	for c in chip_top.get_children() + chip_grid.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	# 아래 줄 정보는 꼭 필요한 것만: 스토리 모드 = 목표 개수, 도전 모드 = 체력 · 코인
	var chips := []
	if mode != "challenge":
		coin_chip = side_btn
	else:
		chips = [run_chip(true), run_chip(false)]
		chips[0].tooltip_text = "체력"
		chips[1].tooltip_text = "코인"
		coin_chip = chips[1]
		# 숫자가 바뀌면 그 칸이 한 번 번쩍 (코인 늘면 금빛, 체력 줄면 붉게)
		if ui_last_coins >= 0 and coins != ui_last_coins:
			flash_ctl(chips[1], Color(1.9, 1.6, 0.8) if coins > ui_last_coins else Color(1.4, 1.4, 1.4))
		if ui_last_hp >= 0 and hp != ui_last_hp:
			flash_ctl(chips[0], Color(2.0, 0.7, 0.7) if hp < ui_last_hp else Color(0.9, 1.9, 0.9))
		ui_last_coins = coins
		ui_last_hp = hp
	for c in chips:
		chip_grid.add_child(c)
	var g := groups()
	if not g.any(func(x): return x.k == sel_key):
		sel_key = g[0].k if g.size() > 0 else ""
	var placed_count := 0
	if mode != "challenge":
		for d in map.get("doms", []):
			if not d.get("fixed",false): placed_count += 1
		if mode == "arena" and arena.playing.has("weekly"): placed_count = arena.weekly.total(arena.placed_now(map))
	if mode != "arena": dock.arena = {}
	dock.refresh(g, sel_key, mode != "challenge", arena.goal() if mode == "arena" else par(), placed_count, stars.get(level,0), fails.get(level,false))
	view_btn.symbol = BoardButton.Symbol.TOP if view == 1 else BoardButton.Symbol.TILT
	view_btn.tooltip_text = "위에서 보기" if view == 1 else "비스듬히 보기"
	push_btn.disabled = phase != "place"
	view_btn.accessibility_name = view_btn.tooltip_text
	# 오른쪽 메뉴: 가방 목록
	for c in bag_list.get_children():
		c.queue_free()
	for x in g:
		var r := piece_tile(x.p, x.n, x.k == sel_key)
		var key2: String = x.k
		r.pressed.connect(func():
			sel_key = key2
			ui())
		bag_list.add_child(r)
	if g.is_empty():
		bag_list.add_child(small("가방 비어 있음"))
	var placed := 0
	if not map.is_empty():
		placed = map.doms.filter(func(d): return not d.get("fell", false) and not d.get("fixed", false)).size()
	if relics.has(relic_tip):
		bag_sub.text = tr(RelicRules.info(relic_tip).n) + "\n" + tr(RELIC_EFFECT[relic_tip]).replace("\n", " ")
	elif relic_tip == "-":
		bag_sub.text = "빈 유물 칸"
	else:
		bag_sub.text = tr("유물 %d/6   ·   눌러서 효과 보기") % relics.size() if relics.size() else "유물 0/6   ·   캡슐에서 획득"
	var sp = sel_p()
	tool_btns.sel_name.text = (tr("고른 도미노: ") + Rules.pname(sp)) if sp != null else "" 
	var rl := []
	for k in relics:
		rl.append("%s: %s" % [tr(RelicRules.info(k).n), tr(RelicRules.info(k).d)])
	relic_lbl.text = "\n".join(rl) if rl.size() > 0 else "없음, 캡슐에서 획득"
	var can := phase == "place" and coins >= capsule_price()
	var mint := [Color("#66dfba"),Color("#151421"),Color("#c3ffe4"),Color("#166555")]
	var mint_hover := [Color("#85edc7"),Color("#151421"),Color("#efffdb"),Color("#22695c")]
	shop_btn.accessibility_name = tr("캡슐 뽑기 %d코인") % capsule_price()
	shop_btn.tooltip_text = shop_btn.accessibility_name
	shop_btn.add_theme_stylebox_override("normal", pix_box(mint if can else JADE))
	shop_btn.add_theme_stylebox_override("hover", pix_box(mint_hover if can else JADE_H))
	shop_btn.add_theme_stylebox_override("pressed", pix_box(mint if can else WSLAB_D))
	shop_btn.queue_redraw()
	# 유물 6칸: 가진 유물은 아이콘, 빈 칸은 어두운 네모. 누르면 설명이 위에 떠요
	for c in relic_row.get_children():
		c.queue_free()
	var owned := []
	for k in relics:
		owned.append(k)
	for i in RelicRules.LIMIT:
		var rb := Button.new()
		rb.focus_mode = Control.FOCUS_NONE
		rb.custom_minimum_size = Vector2(24, 25)
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if i < owned.size():
			var rk: String = owned[i]
			rb.icon = charm(rk)
			rb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rb.tooltip_text = "%s: %s" % [tr(RelicRules.info(rk).n), tr(RelicRules.info(rk).d)]
			for st in ["normal", "pressed"]:   # 누른 유물은 금색으로 표시 (이름은 금색 칸 + 아래 효과)
				rb.add_theme_stylebox_override(st, pix_box(GOLD if rk == relic_tip else WSLAB_H, Vector2.ZERO))
			rb.add_theme_stylebox_override("hover", pix_box(GOLD_H, Vector2.ZERO))
			rb.pressed.connect(func():
				relic_tip = rk
				ui())
		else:
			rb.tooltip_text = "빈 유물 칸"
			rb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rb.icon = icon_tex("stud")
			rb.modulate = Color(0.56,0.44,0.54)
			for st in ["normal", "pressed", "hover"]:
				rb.add_theme_stylebox_override(st, pix_box(WSLAB, Vector2.ZERO))
			rb.pressed.connect(func():
				relic_tip = "-"
				ui())
		relic_row.add_child(rb)
	set_pill(tool_btns.prev, prev)
	set_pill(tool_btns.follow, follow)
	set_pill(tool_btns.mute, not sfx.mute)
	set_pill(tool_btns.vib, vib_on)
	set_pill(tool_btns.music, sfx.music_on)
	tool_btns.vol.set_value_no_signal(round(volume * 10))
	set_pill(tool_btns.pixel, pixel)
	var full_solution := show_sol and board.sol_only.is_empty()
	tool_btns.quick_sol.visible = dev_on and phase == "place"
	tool_btns.quick_sol.text = "숨기기" if full_solution else "정답"
	tool_btns.sol.text = "정답 숨기기" if full_solution else "정답 보기 (테스트용)"
	# 시험용 항목은 개발자 모드(제목 10번 누르기)에서만 보임
	tool_btns.sol.visible = dev_on
	tool_btns.follow.get_parent().visible = dev_on
	tool_btns.pixel.get_parent().visible = dev_on
	tool_btns.prev.get_parent().visible = dev_on
	tool_btns.side_title.text = ("%02d  %s" % [level+1, tr(Rules.LEVELS[level].n)]) if mode == "stage" else (dock.arena.title if mode == "arena" else tr("도전  %s") % stage_name())
	tool_btns.summary.visible = mode == "stage"
	tool_btns.summary.queue_redraw()
	tool_btns.retry.text = "" if mode == "challenge" else "다시 하기"
	tool_btns.retry.accessibility_name = "다시 하기" if mode != "challenge" else tr("다시 하기 %d코인") % retry_price()
	if mode == "stage":
		tool_btns.hint.accessibility_name = tr("힌트 무료") if stage_hint_price() == 0 else tr("힌트 도전 별 %d개") % stage_hint_price()
	else:
		tool_btns.hint.accessibility_name = tr("힌트 %d코인") % RelicRules.price(relics,run,"book",HINT_COST)
	tool_btns.retry.queue_redraw()
	tool_btns.hint.queue_redraw()
	tool_btns.finish.visible = mode != "arena"
	tool_btns.leave.text = "나가기" if mode == "arena" else "처음 화면으로"
	star_wallet.visible = mode != "arena"
	tool_btns.hint.visible = mode != "arena"   # 두 모드 모두: 도전은 코인, 스테이지는 첫 번째 무료 뒤 도전 별 (12-24 사용자)
	tool_btns.shop_card.get_parent().visible = mode == "challenge"
	tool_btns.relic_card.get_parent().visible = mode == "challenge"
