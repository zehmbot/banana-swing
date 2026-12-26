extends Node
## Gives the browser version window.game.state(), so testers can read the game.
## The node in the group "game" answers with its own state() -> Dictionary.

var _answer: JavaScriptObject


func _ready() -> void:
	if not OS.has_feature("web"):
		return
	_answer = JavaScriptBridge.create_callback(_on_asked)
	JavaScriptBridge.get_interface("window").askGame = _answer
	JavaScriptBridge.eval(
		"window.game = { state() { window.askGame(); return JSON.parse(window.gameAnswer); } }", true
	)


func _on_asked(_arguments: Array) -> void:
	var game := get_tree().get_first_node_in_group("game")
	var state: Dictionary = game.state() if game else {}
	JavaScriptBridge.get_interface("window").gameAnswer = JSON.stringify(state)
