extends "res://popup_panel.gd"

var balance: int
var cost_after_free: int
var cost: int
var forfeits: bool
var star: Texture2D

func present(game, price: int, warn: bool, confirm: Callable) -> void:
	font = game.font_bold
	balance = game.challenge_stars
	cost_after_free = game.STAGE_HINT_STARS
	cost = price
	forfeits = warn
	star = game.icon_big("star_e" if warn else "star")
	custom_minimum_size = Vector2(304,170)
	var accept := tr("도전 별 %d개 사용") % cost if cost else tr("무료 힌트 보기")
	for i in 2:
		var button: Button = game.menu_btn("취소" if i==0 else accept,i==0,game.close_modal if i==0 else confirm,self)
		button.position = Vector2(16+i*115,117)
		button.size = Vector2(107 if i==0 else 157,38)
		buttons.append(button)

func _draw() -> void:
	Frame.frame(self)
	txt(152,26,"추가 힌트" if cost else "첫 힌트","ffe6ae",14)
	bevel(15,43,274,67,"251925",3)
	if cost:
		txt(152,61,"보유 도전 별","e8cdfa",12)
		for i in 2:
			var amount := str(balance-i*cost)
			var x := roundi(94+i*116-(34+font.get_string_size(amount,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)/2)
			draw_texture(star,Vector2(x,71))
			box(x+8,81,10,10,"803dc2")
			box(x+10,81,4,4,"fff3ff")
			draw_string(font,Vector2(x+32,90),amount,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("fff1cb" if i==0 else "ffcc69"))
		box(141,83,16,2,"ffdd91")
		for i in 6: box(155+i,78+i,2,12-2*i,"ffdd91")
	elif forfeits:
		draw_texture(star,Vector2(37,52))
		txt(169,70,"‘첫 도전’ 별 획득 불가","ffc595",13)
		txt(152,96,"나머지 별 2개는 획득 가능","ffefd0",12)
	else:
		txt(152,70,"스테이지마다 첫 힌트 무료","ffe6ae",13)
		txt(152,96,tr("두 번째부터 도전 별 %d개씩 사용") % cost_after_free,"ffefd0",12)
