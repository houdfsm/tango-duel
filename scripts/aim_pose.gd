class_name AimPose extends SkeletonModifier3D
## Runs right after the animation and hands the skeleton to the fighter for the final pose.

var fighter: Fighter

func _process_modification_with_delta(delta: float) -> void:
	if fighter:
		fighter.pose(delta)
