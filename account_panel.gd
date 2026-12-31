# 닉네임·계정 창 (내용은 account.gd). 처음에는 시작 화면의 로그인 단추(main.gd welcome)에서, 그 뒤에는 설정의 "계정"에서 엶
extends "res://popup_panel.gd"

const W := 304
const H := 216
var game
var acc
var page := ""        # name 닉네임 · account 계정 · erase 삭제 확인
var from_start := false
var after: Callable   # 다 끝나면 이어서 할 일
var close: Button
var note := ""         # 직접 쓴 닉네임을 못 쓰는 이유

func present(g, first: String, done := Callable()) -> void:
	game = g
	acc = g.account
	font = g.font_bold
	after = done
	from_start = not acc.me.ready
	custom_minimum_size = Vector2(W, H)
	texture_filter = TEXTURE_FILTER_NEAREST
	close = g.icon_btn("close", back, self)
	close.position = Vector2(W - 44, 5)
	close.size = Vector2(36, 30)
	close.accessibility_name = "닫기"
	acc.changed.connect(update)
	acc.found = false
	if acc.state == "error": acc.state = "idle"
	acc.prepare_google()
	show_page(first)

func show_page(n: String) -> void:
	page = n
	note = ""
	update()

func waiting() -> bool:
	return acc.state in ["google", "busy"]

func button(label: String, wood: bool, cb: Callable, at: Rect2) -> void:
	var b: Button = game.menu_btn(label, wood, cb, self)
	b.position = at.position
	b.size = at.size
	buttons.append(b)

func update() -> void:
	if is_queued_for_deletion(): return
	if page == "erase" and acc.me.uid == "" and not waiting(): page = "account"
	for b in buttons: b.queue_free()
	buttons.clear()
	close.visible = acc.state != "busy" and can_leave()
	if acc.state == "google":
		button("취소", true, acc.cancel_google, Rect2(92, 150, 120, 38))
	elif not waiting():
		match page:
			"name":
				button("직접 입력", true, write, Rect2(24, 122, 124, 34))
				button("다시 뽑기", true, draw_name, Rect2(156, 122, 124, 34))
				button("이 닉네임으로 시작" if from_start else "확인", false, finish, Rect2(24, 162, 256, 40))
			"account":
				button("바꾸기", true, show_page.bind("name"), Rect2(218, 50, 64, 30))
				if not acc.me.blocked.is_empty(): button("차단 해제", true, game.ask_unblock, Rect2(10, 5, 74, 30))
				if acc.me.google:
					button("로그아웃", true, acc.logout, Rect2(18, 158, 130, 38))
					button("계정 삭제", true, show_page.bind("erase"), Rect2(156, 158, 130, 38))
				else:
					if acc.can_google(): button("구글로 기록 지키기", false, acc.google_login, Rect2(18, 158, 268 if acc.me.uid == "" else 158, 38))
					if acc.me.uid != "": button("서버 기록 삭제", true, show_page.bind("erase"), Rect2(184, 158, 102, 38) if acc.can_google() else Rect2(92, 158, 120, 38))
			"erase":
				button("취소", false, show_page.bind("account"), Rect2(18, 158, 130, 38))
				button("삭제", true, acc.erase, Rect2(156, 158, 130, 38))
	queue_redraw()

# 처음에는 닉네임을 정해야 넘어감. 로그인 없이 시작을 골랐을 때만 로그인 단추로 돌아갈 수 있음
func can_leave() -> bool:
	return not from_start or (acc.can_google() and not acc.me.google)

func draw_name() -> void:
	note = ""
	acc.reroll()

func write() -> void:
	var now: String = acc.me.name if acc.me.name is String else ""
	game.arena.ask_text("닉네임 (2~8자)", now, acc.NAME_MAX, func(t: String):
		note = acc.write_name(t)
		queue_redraw(), game.modal)

func finish() -> void:
	if not from_start and not after.is_valid(): return show_page("account")
	acc.me.ready = true
	acc.save()
	acc.save_soon()
	game.close_modal()
	if after.is_valid(): after.call()

func back() -> void:
	if game.arena.asking or game.arena.web_field.pending != null: return game.arena.close_ask()
	if acc.state == "busy": return
	if acc.state == "google": return acc.cancel_google()
	if page == "erase": return show_page("account")
	if page == "name" and not from_start and not after.is_valid(): return show_page("account")
	if not can_leave(): return
	game.close_modal()

func _draw() -> void:
	Frame.frame(self)
	var mid := W / 2
	txt(mid, 26, {name = "닉네임", account = "계정", erase = "삭제 확인"}[page], "ffe6ae", 14)
	if waiting():
		txt(mid, 92, "구글 로그인 창에서 계정 선택" if acc.state == "google" else "잠시 대기", "fff0cd", 12)
		if acc.state == "google" and OS.has_feature("web"): txt(mid, 114, "창이 안 보이면 팝업 차단 확인", "c9ad8a", 12)
		return
	var bad: bool = acc.state == "error"
	var lost := "브라우저 기록 삭제 시 게임 기록도 사라짐" if OS.has_feature("web") else "앱 삭제 시 기록 사라짐"
	match page:
		"name":
			bevel(24, 46, W - 48, 42, "1b1220", 3)
			txt(mid, 73, acc.name_text(acc.me.name), "ffe08a", 16)
			if note != "": txt(mid, 108, note, "ff9d84", 12)
			elif from_start and not acc.me.google: txt(mid, 108, lost, "f0b27a", 12)
			else: txt(mid, 108, "랭킹에 보이는 이름", "eadccd", 12)
		"account":
			bevel(18, 46, 196, 38, "1b1220", 3)
			txt(116, 70, acc.name_text(acc.me.name), "ffe08a", 12)
			if bad: txt(mid, 114, "서버 연결 실패 · 다시 시도", "ff9d84", 12)
			elif acc.me.google:
				txt(mid, 108, "구글 계정 연결됨", "8ffadc", 12)
				txt(mid, 130, "다시 설치해도 기록 유지", "eadccd", 12)
			else:
				txt(mid, 108, "이 기기에만 기록 보관 중", "eadccd", 12)
				txt(mid, 130, lost, "f0b27a", 12)
		"erase":
			txt(mid, 74, "계정·순위·공개한 맵·보관 기록 삭제" if acc.me.google else "순위·공개한 맵 삭제", "fff0cd", 12)
			txt(mid, 96, "되돌릴 수 없음", "ff9d84", 12)
			txt(mid, 118, "이 기기의 진행 기록은 유지", "eadccd", 12)
			if bad: txt(mid, 142, "삭제 실패 · 다시 시도", "ff9d84", 12)
