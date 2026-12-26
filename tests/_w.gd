extends SceneTree
func _init() -> void:
	var above := 0
	var unreachable := 0
	for s in 2000:
		var r := Rules.of_seed(s)
		var y: float = r.bananas[0][0].at.y
		if y > r.climb_limit(): above += 1
		if y > r.climb_limit() + Rules.BANANA_REACH: unreachable += 1
	print("above ", above, " unreachable ", unreachable)
	quit()
