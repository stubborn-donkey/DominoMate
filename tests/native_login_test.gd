extends SceneTree
class Picker:
	extends RefCounted
	var started := false
	func begin(_client): started = true
	func cancel(): started = false
	func poll(): return "cancel" if started else ""
class Account:
	extends "res://account.gd"
	var reply := {}
	var signed := ""
	func ask(url: String, _method: int, body := "", _headers: Array = []) -> Dictionary:
		assert(url.ends_with("/v1/accounts:signInWithIdp?key=test"))
		assert(JSON.parse_string(body).postBody == "id_token=a%2Bb&providerId=google.com")
		return reply
	func adopt(uid: String, _refresh: String, _id_token: String) -> void:
		signed = uid
func _initialize():
	var a=Account.new()
	a.key="test"
	a.project="demo"
	a.game = {test_session=true}
	a.google_ok = true
	a.native_login = Picker.new()
	a.google_login()
	assert(not a.native_login.started)
	a.game.test_session = false
	a.google_login()
	assert(a.native_login.started and a.state=="google")
	a._process(0)
	assert(a.state=="idle")
	a.google_login()
	a.cancel_google()
	assert(not a.native_login.started and a.state=="idle")
	a.state="google"
	await a.native_result("error",a.login_request-1)
	assert(a.state=="google")
	a.login_request=0
	await a.native_result("cancel",0)
	assert(a.state=="idle" and a.signed=="")
	a.state="google"
	a.reply={code=400,data={}}
	await a.native_result("a+b",0)
	assert(a.state=="error" and a.signed=="")
	a.state="google"
	a.reply={code=200,data={localId="new",idToken="token",refreshToken="refresh"}}
	await a.native_result("a+b",-1)
	assert(a.signed=="")
	await a.native_result("a+b",0)
	assert(a.signed=="new")
	a.free()
	print("PASS Android sign-in exchange, cancellation, failure and late reply")
	quit()
