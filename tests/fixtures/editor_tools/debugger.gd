@tool
extends EditorDebuggerPlugin

var label: Label


func _has_capture(capture: String) -> bool:
	return capture == "kit"


func _capture(message: String, data: Array, session_id: int) -> bool:
	if message == "kit:score":
		label.text = "Score: %s" % data[0]
		return true
	return false


func _setup_session(session_id: int) -> void:
	label = Label.new()
	label.name = "Kit"
	label.text = "Waiting"
	var session: EditorDebuggerSession = get_session(session_id)
	session.started.connect(func() -> void: print("Session started"))
	session.stopped.connect(func() -> void:
		label.text = "Stopped"
		print("Session stopped"))
	session.add_session_tab(label)
