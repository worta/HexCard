extends TextureButton

class_name LevelButton

@export var next:Array[LevelButton]
var cleared:bool


func _ready():	
	await(get_parent().ready)
	z_index = 1
	for n in next:
		var l = Line2D.new()
		l.width = 3
		l.add_point(size/2)
		l.add_point(n.global_position-global_position+n.size/2)
		add_child(l)
		l.z_index = -1

   # HEre I could randomize the kind, would give me less control overall, but is ieasiest
	

