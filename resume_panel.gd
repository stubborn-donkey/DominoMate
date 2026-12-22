extends "res://domino_icon.gd"

const MenuArt = preload("res://menu_art.gd")
var confirm := false
var stage_label: String
var life: String
var wallet: String
var notice: String
var warning := false
var heart: Texture2D
var coin: Texture2D
var medals: Array[Texture2D] = []
var primary: Button
var secondary: Button
signal dismissed
signal chosen(restart: bool)

func setup(game, data: Dictionary, cost: Dictionary):
	custom_minimum_size = Vector2(320,208)
	font = game.font_bold
	heart = game.icon_big("heart")
	coin = game.icon_big("coin2")
	stage_label = tr("%d단계") % data.stage
	life = "%d / %d" % [data.hp,data.max_hp]
	wallet = str(data.coins)
	for key in data.relics:
		if medals.size() == game.RelicRules.LIMIT: break
		if not game.RelicRules.info(key).is_empty():
			medals.append(game.charm(key,2))
	match data.kind:
		"between":
			notice = "보상 선택부터 이어집니다"
		"pushed":
			warning = true
			if cost.free:
				notice = "재도전  ·  모래시계 사용으로 무료"
			elif cost.coins > 0:
				notice = tr("재도전  ·  %d코인 차감 후 %d코인") % [cost.coins,data.coins-cost.coins]
			else:
				notice = "재도전  ·  코인 차감 없음"
		_:
			notice = "도미노 배치부터 이어집니다"
	var close := game.icon_btn("close",back,self) as Button
	close.position = Vector2(280,8)
	close.size = Vector2(30,26)
	close.accessibility_name = "닫기"
	secondary = game.menu_btn("새로 시작",true,func():
		if confirm: chosen.emit(true)
		else: set_confirm(true),self)
	primary = game.menu_btn("이어하기",false,func():
		if confirm: set_confirm(false)
		else: chosen.emit(false),self)
	set_confirm(false)

func set_confirm(active: bool):
	confirm = active
	# 같은 위치를 연달아 눌러도 저장 기록이 삭제되지 않도록 한다.
	secondary.text = "삭제 후 시작" if active else "새로 시작"
	primary.text = "취소" if active else "이어하기"
	secondary.position = Vector2(162 if active else 16,156)
	secondary.size = Vector2(142 if active else 113,38)
	primary.position = Vector2(16 if active else 136,156)
	primary.size = Vector2(138 if active else 168,38)
	queue_redraw()

func back():
	if confirm: set_confirm(false)
	else: dismissed.emit()

func _draw():
	MenuArt.frame(self)
	txt(160,26,"새 도전 시작" if confirm else "진행 중인 도전","ffe6ae",14)
	if confirm:
		txt(160,74,tr("%s 기록을 삭제할까요?") % stage_label,"ffce63",16)
		txt(160,104,"새로 시작하면 지금까지 모은 코인과","fff3da",12)
		txt(160,123,"유물을 되돌릴 수 없어요.","fff3da",12)
		return
	bevel(16,43,288,40,"241825",3)
	txt(72,71,stage_label,"ffcf61",20 if stage_label.length()<6 else 15)
	box(126,50,1,26,"674047")
	draw_texture(heart,Vector2(143,55))
	txt(191,69,life,"fff2da",13)
	draw_texture(coin,Vector2(232,52))
	txt(279,69,wallet,"ffdb73",13)
	txt(43,111,"유물","ffdf9c",12)
	if medals.is_empty():
		txt(185,111,"보유 유물 없음","d6b8a0",11)
	else:
		for i in 6:
			var x := 74+i*39
			bevel(x,89,34,34,"784537",2)
			bevel(x+1,90,32,32,"281923",2)
			if i < medals.size(): draw_texture(medals[i],Vector2(x+2,91))
			else: box(x+14,105,6,2,"65414a")
	txt(160,144,notice,"ffbe77" if warning else "f6e2c5",12)
