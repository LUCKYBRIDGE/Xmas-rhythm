extends RefCounted
## The four shared motions (planning/design-review.md, step 5). Every screen uses these instead of its own tweens.
##   enter    a panel fades in while growing from 96%
##   press    a button squashes to 96% while held
##   count    a number counts up from zero
##   breathe  the one thing to tap next gently swells, so the eye finds it
## All of them stand still when the player turned effects down (Motion.reduced).

const ENTER_TIME := 0.18
const PRESS_SCALE := 0.96
const BREATHE_SCALE := 1.03

static var reduced := false

static func enter(element: Control) -> void:
	_stop(element, "motion_enter")
	element.modulate.a = 1.0
	element.scale = Vector2.ONE
	if reduced or not element.is_inside_tree():
		return
	element.pivot_offset = element.size * 0.5
	element.modulate.a = 0.0
	element.scale = Vector2.ONE * 0.96
	var tween := element.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(element, "modulate:a", 1.0, ENTER_TIME)
	tween.tween_property(element, "scale", Vector2.ONE, ENTER_TIME)
	element.set_meta("motion_enter", tween)

static func pressable(button: BaseButton) -> void:
	if button.has_meta("motion_press"):
		return
	button.set_meta("motion_press", true)
	button.button_down.connect(_squash.bind(button, PRESS_SCALE, 0.06))
	button.button_up.connect(_squash.bind(button, 1.0, 0.12))

static func _squash(button: BaseButton, target: float, time: float) -> void:
	if reduced or not button.is_inside_tree():
		return
	if button.has_meta("motion_breathe"):
		return
	button.pivot_offset = button.size * 0.5
	var tween := button.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(button, "scale", Vector2.ONE * target, time)

## Calls `display` with values from 0 to `to`; with effects reduced it shows `to` at once.
static func count(owner: Node, display: Callable, to: float, time := 0.6, delay := 0.0) -> void:
	_stop(owner, "motion_count")
	if reduced or to <= 0.0 or not owner.is_inside_tree():
		display.call(to)
		return
	display.call(0.0)
	var tween := owner.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_interval(delay)
	tween.tween_method(display, 0.0, to, time)
	owner.set_meta("motion_count", tween)

static func breathe(element: Control, on := true) -> void:
	_stop(element, "motion_breathe")
	element.scale = Vector2.ONE
	if not on or reduced or not element.is_inside_tree():
		return
	element.pivot_offset = element.size * 0.5
	var tween := element.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func(): element.pivot_offset = element.size * 0.5)
	tween.tween_property(element, "scale", Vector2.ONE * BREATHE_SCALE, 0.9)
	tween.tween_property(element, "scale", Vector2.ONE, 0.9)
	element.set_meta("motion_breathe", tween)

static func _stop(element: Node, key: String) -> void:
	if element.has_meta(key):
		var tween: Tween = element.get_meta(key)
		if tween and tween.is_valid():
			tween.kill()
		element.remove_meta(key)
