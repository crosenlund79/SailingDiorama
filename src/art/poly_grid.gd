class_name PolyGrid
extends VoxelGrid
## Stands in for a VoxelGrid so the harbour's prop recipes (written as
## HarbourBuilder.box() calls) emit bevelled polygon boxes into a PolyKit
## instead of voxels, in Traditional mode. Holds no cells.

var kit: PolyKit


func _init(k: PolyKit) -> void:
	super(Vector3i(1, 1, 1), 1.0, Vector3.ZERO)
	kit = k
