extends Button

# 30×29 도트 프레임 주위의 여백도 터치 영역으로 쓴다.
enum Symbol { MENU, RESET, TOP, TILT, WHOLE, FOLLOW }
var symbol: Symbol:
	set(value):
		symbol = value
		queue_redraw()

func _init(kind: Symbol, label: String, callback: Callable) -> void:
	symbol = kind
	tooltip_text = label
	accessibility_name = label
	focus_mode = FOCUS_NONE
	custom_minimum_size = Vector2(38, 36)
	size_flags_horizontal = SIZE_SHRINK_BEGIN
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	pressed.connect(callback)

func _box(x, y, w, h, color):
	draw_rect(Rect2(x, y, w, h), Color(color))

func _bevel(x, y, w, h, color):
	_box(x+2, y, w-4, h, color)
	_box(x, y+2, w, h-4, color)

func _draw():
	var down := get_draw_mode() in [DRAW_PRESSED, DRAW_HOVER_PRESSED]
	draw_set_transform(Vector2(4, 4 if down else 2))
	_bevel(0, 0, 30, 29, "191321")
	_bevel(1, 1, 28, 26, "9e623e")
	_bevel(2, 2, 26, 23, "4f2930")
	_box(3, 3, 24, 18, "592d2d" if down else "382028")
	_box(4, 1, 22, 1, "ecb16a")
	_box(4, 24, 22, 1, "743530")
	var c := "fff0bf" if is_hovered() else "ffda88"
	match symbol:
		Symbol.MENU:
			for j in 3:
				_box(8, 8+4*j, 14, 2, c)
		Symbol.RESET:
			# 반시계 방향 화살표와 카메라 중심점
			_box(12, 5, 8, 2, c)
			_box(10, 7, 3, 2, c)
			_box(8, 9, 3, 2, c)
			for step in 4:
				_box(6, 7+step*2, 2+step*2, 2, c)
			_box(19, 7, 3, 2, c)
			_box(21, 9, 2, 8, c)
			_box(19, 17, 3, 2, c)
			_box(11, 19, 9, 2, c)
			_box(9, 17, 3, 2, c)
			_box(15, 12, 3, 3, c)
		Symbol.TOP, Symbol.TILT:
			for i in 3:
				for j in 3:
					var tile := c if (i+j)%2 == 0 else "ac7248"
					if symbol == Symbol.TOP:
						_box(7+i*6, 6+j*6, 5, 5, tile)
					else:
						for row in 5:
							var inset := absi(row-2)*2
							_box(10+(i-j)*5+inset, 5+(i+j)*3+row, 10-2*inset, 1, tile)
		Symbol.WHOLE:
			# 전체 보기: 네 귀퉁이 꺾쇠 (판 전체를 화면에 담기)
			for cx in [0, 1]:
				for cy in [0, 1]:
					var x0: int = 6 + cx * 13
					var y0: int = 4 + cy * 11
					_box(x0, y0 + (3 if cy else 0), 5, 2, c)
					_box(x0 + (3 if cx else 0), y0, 2, 5, c)
		Symbol.FOLLOW:
			# 따라가기: 돋보기 (연쇄를 가까이 따라가며 보기)
			_box(9, 5, 7, 2, c)
			_box(9, 14, 7, 2, c)
			_box(7, 7, 2, 7, c)
			_box(16, 7, 2, 7, c)
			_box(17, 15, 2, 2, c)
			_box(19, 17, 2, 2, c)
			_box(21, 19, 2, 2, c)
