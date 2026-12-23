extends SceneTree
const Tray = preload("res://domino_tray.gd")

func _initialize():
	check.call_deferred()

func check():
	var tray := Tray.new()
	root.add_child(tray)
	var status := GridContainer.new()
	status.custom_minimum_size = Vector2(163,32)
	tray.add_child(status)
	var push := Button.new()
	tray.add_child(push)
	tray.size = Vector2(480,38)
	tray.setup(ThemeDB.fallback_font,status,push)
	var groups := []
	for kind in ["n","big","split"]:
		for element in ["","fire","water","elec"]:
			groups.append({k=kind+"|"+element,p={k=kind,el=element},n=12})
	tray.refresh([], "", true, 6)
	assert(tray.count == 0 and not tray.prev.visible)
	tray.refresh(groups.slice(0,6), "big|fire", true, 6)
	assert(tray.count == 6 and not tray.next.visible)
	assert(tray.cells[5].size.x == 43)
	for stage in [true,false]:
		for width in [480,600]:
			tray.size.x = width
			tray.refresh(groups, groups[0].k, stage, 6)
			assert(tray.first == 0 and tray.prev.disabled)
			tray.reveal_hint(groups.back().k)
			assert(tray.first+tray.count == groups.size() and tray.current == groups[0].k)
			tray.reveal_hint(groups[0].k)
			assert(tray.first == 0)
			for i in groups.size()-tray.count:
				tray.next.pressed.emit()
				assert(tray.first == i+1)
			assert(tray.next.disabled)
			assert(tray.next.get_rect().end.x <= (width-204 if stage else status.position.x))
			tray.prev.pressed.emit()
			assert(not tray.next.disabled)
			tray.refresh(groups, groups.back().k, stage, 6)
			assert(tray.first+tray.count == groups.size())
			tray.refresh(groups, groups[0].k, stage, 6)
	for width in [480,600,460,440,420,408,384,712]:
		tray.size.x = width
		for n in range(1,8):
			tray.enter_stage(42,n)
			tray.refresh(groups.slice(0,n),groups[0].k,true,6)
			var left := tray.plaque_left()
			if width>=480: assert(left == (148 if n<=3 else (240 if n<=5 else 272)))
			var end := tray.next if tray.next.visible else tray.cells[tray.count-1]
			assert(end.get_rect().end.x <= width-480+left)
			assert(tray.goal.position.x == width-178 and push.position.x == width-96)
			tray.refresh([], "", true,6,7,1,true)
			assert(tray.placed==7 and tray.plaque_left()==left)
			tray.goal.pressed.emit()
			assert(tray.details.visible)
			tray.details.pressed.emit()
			assert(not tray.details.visible)
	status.custom_minimum_size = Vector2(128,28)
	tray.size.x = 480
	tray.refresh(groups.slice(0,6), groups[0].k, false,0)
	assert(tray.count == 6 and not tray.next.visible)
	assert(tray.cells[5].get_rect().end.x <= status.position.x)
	tray.refresh(groups.slice(0,8), groups[0].k, false,0)
	assert(tray.count == 5 and tray.next.visible)
	assert(tray.next.get_rect().end.x <= status.position.x)
	tray.next.pressed.emit()
	assert(tray.first == 1)
	tray.refresh([], "", false,0)
	assert(not tray.goal.visible)
	tray.free()
	print("PASS: tray sizes, overflow, paging and selected item")
	quit()
