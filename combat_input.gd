class_name CombatInput
extends RefCounted

# Combat actions are registered at runtime so the shared project.godot input map stays untouched.
const ACTIONS := {
	"brace": [KEY_SHIFT],
	"heavy": [KEY_X, MOUSE_BUTTON_MIDDLE],
	"shoulder": [KEY_V],
	"grab": [KEY_G],
}

static func ensure() -> void:
	for action in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for code in ACTIONS[action]:
			var ev: InputEvent
			if code == MOUSE_BUTTON_MIDDLE:
				var mb := InputEventMouseButton.new()
				mb.button_index = MOUSE_BUTTON_MIDDLE
				ev = mb
			else:
				var k := InputEventKey.new()
				k.physical_keycode = code
				ev = k
			InputMap.action_add_event(action, ev)
