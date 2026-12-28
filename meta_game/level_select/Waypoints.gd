extends Node


var enabled:Array[LevelButton]

func _ready():
	for c in get_children():
		if not c.disabled:
			enabled.push_back(c)
			(c as LevelButton).pressed.connect(_enable_next.bind(c))

			

func _enable_next(l:LevelButton):
	for e in enabled:
		e.disabled = true
	for e in l.next:
		e.pressed.connect(_enable_next.bind(e))
		e.disabled = false
		e.visible=true
	
	l.pressed.disconnect(_enable_next.bind(l))
	enabled = l.next


