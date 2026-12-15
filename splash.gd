extends GPUParticles3D

func _ready() -> void:
	add_to_group("splash")
	one_shot = true
	emitting = true
	finished.connect(queue_free)
	get_tree().create_timer(lifetime + 0.5).timeout.connect(queue_free)  # safety net
