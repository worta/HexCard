extends CanvasLayer

@onready var rect: ColorRect = $ColorRect
var _tween: Tween

func _ready():
	rect.color = Color(0.05, 0.02, 0.04, 0.0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

func fade_out(duration: float = 0.25) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(rect, "color:a", 1.0, duration)
	await _tween.finished

func fade_in(duration: float = 0.25) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(rect, "color:a", 0.0, duration)
	await _tween.finished
