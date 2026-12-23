extends SceneTree

func _init() -> void:
	var sample := {
		"at": 1797976533101, "version":"0.1.test", "family":"safari",
		"reason":"frame_gap", "mode":"stage", "phase":"result",
		"level":"tutorial_1", "board":"abc", "action":"next_level",
		"destination":"tutorial_2", "gap_ms":7654, "url":"excluded"
	}
	var watch = preload("res://web_stall.gd")
	var event = watch.decode(JSON.stringify(sample))
	assert(event.t == 1797976533 and event.stall_ms == 1797976533101)
	assert(event.destination == "tutorial_2" and not event.has("url"))
	assert(not event.has("board_id") and event.related_board == "abc")
	assert(watch.decode("{}").is_empty())
	assert(event.trace == "")
	sample.trace = "null_function.120ms.2736.58612"
	assert(watch.decode(JSON.stringify(sample)).trace == sample.trace)
	sample.trace = "https://invalid.example"
	assert(watch.decode(JSON.stringify(sample)).trace == "")
	sample.action = "https://invalid.example"
	assert(watch.decode(JSON.stringify(sample)).is_empty())
	print("PASS diagnostic field filtering and timestamp")
	quit()
