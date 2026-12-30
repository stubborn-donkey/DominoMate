# 만든 사람들 · 라이선스 창. 엔진 글은 고도에서 바로 꺼내 와서 엔진을 올려도 따로 고칠 필요가 없다.
extends Control

const Frame = preload("res://menu_art.gd")
const FONT_LICENSE := "res://fonts/Galmuri-OFL.md"
const SOUND_MAKERS := ["Universfield", "Dragon Studio", "freesound_community", "SamuelFJohanns", "DavidDumaisAudio",
	"lordsonny", "floraphonic", "freesound_gamestudio", "freesoundeffects", "driken5482", "u_scysdwddsp", "u_vfd6lcdzng",
	"Chisper", "PebblesPengu1", "SectionSound", "KoiRoylers", "photos_"]
const SIZE := Vector2(400, 250)
const CHUNK := 24   # 긴 글은 이만큼의 줄로 나눠서 화면에 보이는 칸만 그리게 함

var game
var tabs := []
var pages := []

func setup(g, close: Callable) -> void:
	game = g
	custom_minimum_size = SIZE
	var names := ["만든 사람들", "라이선스"]
	for i in names.size():
		var b: Button = game.menu_btn(names[i], true, select.bind(i), self)
		b.position = Vector2(14 + i * 112, 8)
		b.size = Vector2(106, 30)
		tabs.append(b)
		pages.append(null)
	var x: Button = game.icon_btn("close", close, self)
	x.position = Vector2(SIZE.x - 40, 8)
	select(0)

func select(i: int) -> void:
	if pages[i] == null:
		pages[i] = make_page(people() if i == 0 else licenses())
	for j in tabs.size():
		tabs[j].modulate = Color.WHITE if j == i else Color(0.62, 0.58, 0.62)
		if pages[j]:
			pages[j].visible = j == i

func _draw() -> void:
	Frame.frame(self)

# rows = [[제목 또는 "", 글], ...]
func make_page(rows: Array) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.position = Vector2(16, 44)
	sc.size = SIZE - Vector2(30, 56)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	sc.add_child(v)
	for r in rows:
		if r[0] != "":
			line(v, r[0], Color("#ffda78"))
		var lines: PackedStringArray = r[1].split("\n")
		for k in range(0, lines.size(), CHUNK):
			line(v, "\n".join(lines.slice(k, k + CHUNK)), Color("#fff0cd"))
		line(v, "", Color.WHITE)
	return sc

func line(parent: Node, text: String, col: Color) -> void:
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)

func people() -> Array:
	return [
		["Domino Mate", "STUBBORN DONKEY"],
		[tr("감수"), "녀허"],
		[tr("소리"), "Pixabay\n" + ", ".join(SOUND_MAKERS)],
		[tr("글꼴"), "Gmarket Sans, eBay Korea Co., Ltd.\nGalmuri, Lee Minseo (quiple)"],
		[tr("게임 엔진"), "Godot Engine"],
	]

func licenses() -> Array:
	var out := [
		["Godot Engine", "This game uses Godot Engine, available under the following license:\n\n" + Engine.get_license_text().strip_edges()],
		["Gmarket Sans", FileAccess.get_file_as_string("res://fonts/GmarketSans-OFL.md").strip_edges()],
		["Galmuri", FileAccess.get_file_as_string(FONT_LICENSE).strip_edges()],
	]
	# 엔진 안에 들어 있는 다른 사람들의 부품: 이름, 저작권, 쓰는 라이선스
	var parts := PackedStringArray()
	for c in Engine.get_copyright_info():
		parts.append(c.name)
		for p in c.parts:
			for who in p.copyright:
				parts.append("  (c) " + who)
			parts.append("  " + p.license)
	out.append([tr("엔진에 포함된 부품"), "\n".join(parts)])
	var texts := Engine.get_license_info()
	for k in texts:
		out.append([k, String(texts[k]).strip_edges()])
	return out
