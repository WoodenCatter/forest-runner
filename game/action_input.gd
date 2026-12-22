extends Node
## All sources emit discrete actions here; no gameplay cooldown is added.
signal action_received(action: String)
signal headset_disconnected

const ACTIONS := ["look_left", "look_right", "clench"]
const MAX_RECENT_EVENTS := 4096
var recent_ids: Dictionary = {}
var event_order: Array[String] = []
var held_keys: Dictionary = {}
var local_sequence := 0
var host_bridge: Object

func _ready() -> void:
	if Engine.has_singleton("InputDsGameBridge"):
		bind_host(Engine.get_singleton("InputDsGameBridge"))

func bind_host(bridge: Object) -> bool:
	if bridge == null or not bridge.has_signal("classification_received"):
		return false
	if is_instance_valid(host_bridge):
		host_bridge.disconnect("classification_received", receive_host_event)
		if host_bridge.has_signal("headset_disconnected"):
			host_bridge.disconnect("headset_disconnected", on_headset_disconnected)
	host_bridge = bridge
	host_bridge.connect("classification_received", receive_host_event)
	if host_bridge.has_signal("headset_disconnected"):
		host_bridge.connect("headset_disconnected", on_headset_disconnected)
	return true

func receive_host_event(payload: String) -> bool:
	if is_instance_valid(host_bridge) and host_bridge.has_method("isHostReady") and not host_bridge.isHostReady():
		return false
	var parser := JSON.new()
	if parser.parse(payload) != OK:
		return false
	var data: Variant = parser.data
	if not data is Dictionary or not data.get("action") is String or not data.get("event_id") is String:
		return false
	# Discard events queued before Android paused this activity, even after resume.
	if is_instance_valid(host_bridge) and host_bridge.has_method("getInputGeneration"):
		var generation: Variant = data.get("input_generation")
		if not (generation is int or generation is float) or generation != host_bridge.getInputGeneration():
			return false
	return submit_event(data.action, data.event_id)

func on_headset_disconnected() -> void:
	clear_held_keys()
	headset_disconnected.emit()

func read_host_settings() -> Dictionary:
	if is_instance_valid(host_bridge) and host_bridge.has_method("getScanSettings"):
		var parser := JSON.new()
		if parser.parse(str(host_bridge.getScanSettings())) == OK and parser.data is Dictionary:
			return parser.data
	return {}

func exit_to_host() -> bool:
	if is_instance_valid(host_bridge) and host_bridge.has_method("exitToHost"):
		host_bridge.exitToHost()
		return true
	return false

func submit_event(action: String, event_id: String) -> bool:
	if action not in ACTIONS or event_id.is_empty() or event_id.length() > 128:
		return false
	if recent_ids.has(event_id):
		return false
	recent_ids[event_id] = true
	event_order.append(event_id)
	if event_order.size() > MAX_RECENT_EVENTS:
		recent_ids.erase(event_order.pop_front())
	action_received.emit(action)
	return true

func local_action(action: String) -> void:
	local_sequence += 1
	submit_event(action, "local-%d" % local_sequence)

func keyboard(event: InputEventKey) -> bool:
	var code := event.physical_keycode if event.physical_keycode != 0 else event.keycode
	var action := ""
	match code:
		KEY_LEFT: action = "look_left"
		KEY_RIGHT: action = "look_right"
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER: action = "clench"
	if action.is_empty():
		return false
	if not event.pressed:
		held_keys.erase(code)
	elif not event.echo and not held_keys.has(code):
		held_keys[code] = true
		local_action(action)
	return true

func clear_held_keys() -> void:
	held_keys.clear()
