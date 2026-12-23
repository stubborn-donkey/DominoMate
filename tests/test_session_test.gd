# XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 30 --script tests/test_session_test.gd
extends SceneTree

func _initialize():
	var data := OS.get_environment("XDG_DATA_HOME")
	if not data.begins_with("/tmp/") or not OS.get_user_data_dir().begins_with(data+"/"):
		quit(1)
		return
	run.call_deferred()

func run():
	var paths := ["save.cfg","save.cfg.bak","run.save","stage_record.bin","telemetry_id.cfg","telemetry_queue.json"]
	for name in paths:
		if FileAccess.file_exists("user://"+name):
			quit(1)
			return
	for name in paths:
		var f := FileAccess.open("user://"+name,FileAccess.WRITE)
		f.store_string("original "+name)
		f.close()
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	if g.logo_layer: g.leave_logo()
	assert(g.test_session and not g.tele.enabled and g.tele.uid.is_empty())
	assert(not g.has_run_save() and g.read_save() == null)
	g.start_level(12)
	g.stars[12]=7
	g.best.stage=99
	g.fails[13]=true
	g.write_save()
	assert(g.read_save().get_value("best","stage")==99)
	g.save_play_time()
	g.show_screen("menu")
	g.new_run()
	g.save_run("stage")
	assert(g.has_run_save() and g.read_run_save().stage == 1)
	g.clear_run_save()
	assert(not g.has_run_save())
	# 일반 세션에서 개발자 메뉴를 열 때도 이후의 저장과 전송을 차단한다.
	g.test_session=false
	g.tele.testing=false
	g.tele.enabled=true
	g.unlock_dev()
	assert(g.test_session and not g.tele.enabled)
	g.tele.log_event("board",{"result":"test"})
	g.write_save()
	g.clear_run_save()
	assert(g.tele.fs_queue.is_empty() and g.tele.ga_queue.is_empty())
	g.queue_free()
	for i in 4: await process_frame
	for name in paths:
		assert(FileAccess.get_file_as_string("user://"+name)=="original "+name)
	print("PASS test mode and developer unlock preserve progress, run, checkpoint, ID and queues")
	quit()
