# ===== 맵 만들기: 칸과 말을 납작하게 그리는 도구 (고르는 칸과 작은 맵 그림이 함께 씀) =====
# 모든 함수는 그림판(c)을 받아 그 위에 그려요. 크기는 정수 점으로만 써서 도트가 뭉개지지 않아요.
extends RefCounted

const Code = preload("res://arena_code.gd")
const EL := {"": "fff0cd", "fire": "ff763c", "water": "4ddfff", "elec": "ffdc35"}
const FLOOR := {normal = ["8d8794", "7b7583"], pond = ["6f8f8a", "5f7f7b"], elec = ["8a8078", "786f68"],
	lava = ["7d5f5b", "6d504e"], boss = ["6f6286", "5f5375"]}
# 지형마다 [바탕색, 무늬색]
const TILE := {rock = ["57505c", "8b8391"], hole = ["0b070e", "1d1524"], water = ["2a6fc4", "6cc0f5"],
	lily = ["2a6fc4", "c5bba9"], lava = ["c43d1c", "ffb03a"], wood = ["252331", "707891"],
	wire = ["3c3a46", "f2b83c"], puddle = ["7b7583", "79b4dc"], sw = ["4b4452", "e4523c"], door = ["6b4428", "d8a24c"]}

static func box(c: CanvasItem, x: float, y: float, w: float, h: float, col: String) -> void:
	c.draw_rect(Rect2(x, y, w, h), Color(col))

# 지형 한 칸. s = 한 변의 점 수
static func tile(c: CanvasItem, x: float, y: float, s: int, id: int, theme: String, odd := false) -> void:
	var t: String = Code.TILES[id]
	box(c, x, y, s, s, FLOOR[theme][1 if odd else 0])
	if t == "f":
		return
	var u := maxi(1, s / 6)
	if t.begins_with("mir"):   # 비스듬한 거울: "/" 또는 "\"
		for i in s - 2 * u:
			var dx := s - 2 * u - 1 - i if t == "mir0" else i
			box(c, x + u + dx, y + u + i, maxi(1, u), 1, "b9f0ff")
			box(c, x + u + dx, y + u + i + 1, maxi(1, u), 1, "3e6f8c")
		return
	box(c, x, y, s, s, TILE[t][0])
	var hi: String = TILE[t][1]
	match t:
		"rock":
			box(c, x + u, y + u, s - 2 * u, s / 2, hi)
		"hole":
			box(c, x, y, s, u, hi)
		"water", "lava":
			box(c, x + u, y + 2 * u, s / 2, u, hi)
			box(c, x + s - u - s / 2, y + s - 2 * u, s / 2, u, hi)
		"lily":
			box(c, x + u, y + u, s - 2 * u, s - 2 * u, hi)
			box(c, x + u, y + s - 2 * u, s - 2 * u, u, "5c5560")
			box(c, x + u, y + u, s - 2 * u, maxi(1,u/2), "fff1cc")
		"wood":
			for pt in [[1,4],[4,4],[2,1]]:
				box(c,x+pt[0]*u,y+pt[1]*u,2*u,u,hi)
				box(c,x+pt[0]*u,y+(pt[1]+1)*u,2*u,u,"10101c")
		"wire":
			for j in 5:
				box(c,x+s*j/5,y+s/2+([0,-1,0,1,0][j]*u),maxi(u,s/5+1),u,hi)
			box(c,x+s/2-u,y+s/2-u,2*u,2*u,"ffea80")
		"puddle":
			box(c, x, y, s, s, FLOOR[theme][1 if odd else 0])
			box(c, x + u, y + 2 * u, s - 2 * u, s - 4 * u, hi)
		"sw":
			box(c, x + s / 4, y + s / 4, s / 2, s / 2, hi)
		"door":
			box(c, x + u, y, u, s, hi)
			box(c, x + s - 2 * u, y, u, s, hi)

# 칸 위에 놓인 것 (작은 맵 그림용)
static func thing(c: CanvasItem, x: float, y: float, s: int, v: Dictionary) -> void:
	var m := maxi(1, s / 5)
	match v.t:
		"push":
			# 판 위의 시작 칸과 같은 모습: 금 테두리 + 어두운 돌판 + 가운데 금 문양
			var edge := maxi(1, s / 9)
			box(c, x, y, s, s, "e0a13c")
			box(c, x + edge, y + edge, s - 2 * edge, s - 2 * edge, "1f1a26")
			var o := s / 2 - 1
			box(c, x + o, y + o, 2, 2, "ffe08a")
			if s >= 16:
				for q in [[-4, 0], [4, 0], [0, -4], [0, 4]]:
					box(c, x + o + q[0], y + o + q[1], 2, 2, "ffca45")
		"ball":
			box(c, x + s / 4, y + s / 4, s / 2, s / 2, "160f1c")
			box(c, x + s / 4 + 1, y + s / 4 + 1, s / 2 - 1, s / 2 - 1, "9fe0ff")
		"dom":
			var f: Vector2i = Rules.D8[v.dir]
			box(c, x + m, y + m, s - 2 * m, s - 2 * m, EL[v.el] if v.el != "" else "c9c0b0")
			box(c, x + s / 2 - m / 2 + f.x * (s / 2 - m), y + s / 2 - m / 2 + f.y * (s / 2 - m), m, m, "160f1c")
		"piece":
			var big := Code.is_boss(v)
			var w := s - 2 if big else s - 2 * m
			var at := Vector2(x + (s - w) / 2, y + (s - w) / 2)
			box(c, at.x, at.y, w, w, "160f1c")
			box(c, at.x + 1, at.y + 1, w - 2, w - 2, EL[v.el])
			if big:   # 퀸·킹: 가운데 어두운 점
				box(c, x + s / 2 - m / 2, y + s / 2 - m / 2, m, m, "8e2323")

# 맵 전체를 작게. area 안 가운데에 맞춤
static func map(c: CanvasItem, area: Rect2, d: Dictionary, keys: Array = []) -> void:
	var s := mini(int(area.size.x) / int(d.W), int(area.size.y) / int(d.H))
	var o := (area.position + (area.size - Vector2(d.W, d.H) * s) / 2).floor()
	box(c, o.x - 3, o.y - 3, d.W * s + 6, d.H * s + 8, "160f1c")
	box(c, o.x - 2, o.y - 2, d.W * s + 4, d.H * s + 6, FLOOR[d.theme][0])
	box(c, o.x-1,o.y-1,d.W*s+2,d.H*s+2,"302536")
	for i in d.tiles.size():
		var x: int = i % d.W
		var y: int = i / d.W
		var p := o + Vector2(x*s, y*s)
		if keys.is_empty():
			tile(c, p.x, p.y, s, d.tiles[i], d.theme, (x+y)%2 == 1)
			if d.things.has(i): thing(c,p.x,p.y,s,d.things[i])
			continue
		box(c,p.x,p.y,s-1,s-1,FLOOR[d.theme][(x+y)%2])
		var t: String = Code.TILES[d.tiles[i]]
		if t != "f": stamp(c,p,s,keys.find(t))
		if d.things.has(i):
			var obj: Dictionary = d.things[i]
			var key: String = obj.t
			if key == "piece": key = "piece_%s_%s" % [obj.pc,obj.el]
			if key == "dom": key = "dom_%s_%s" % [obj.k,obj.el]
			stamp(c,p,s,keys.find(key))

# 지도 미리보기에도 편집기의 실제 게임 그림을 쓴다. 풀이 배치는 그리지 않는다.
const ICON := Vector2i(40, 28)
const ICON_COLS := 10
const SHEET := preload("res://art/arena/icons.png")

static func icon_rect(index: int, width := ICON.x) -> Rect2:
	return Rect2(index % ICON_COLS * ICON.x + (ICON.x - width)/2, index/ICON_COLS * ICON.y, width, ICON.y)

static func stamp(c: CanvasItem, p: Vector2, s: int, index: int) -> void:
	if index < 0: return
	var src := icon_rect(index,ICON.y)
	c.draw_texture_rect_region(SHEET,Rect2(p,Vector2(s,s)),src)
