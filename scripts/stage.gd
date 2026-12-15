class_name Stage
## The floating arena: one source of truth for collision AND visuals.
## Same layout as the prototype. Each entry: x, top y, z, width, height, depth, color, soft.

const LAYOUT := [
	[0.0, 0.0, 0.0, 28.0, 3.0, 22.0, "#4b5d73", false],   # main stage
	[-9.0, 4.5, 0.0, 6.0, 0.5, 4.0, "#6c7f99", true],     # left float
	[9.0, 4.5, 0.0, 6.0, 0.5, 4.0, "#6c7f99", true],      # right float
	[0.0, 8.5, 0.0, 6.0, 0.5, 4.0, "#6c7f99", true],      # top float
]


static func platforms() -> Array:
	var out: Array = []
	for p in LAYOUT:
		var x: float = p[0]
		var y: float = p[1]
		var z: float = p[2]
		var w: float = p[3]
		var h: float = p[4]
		var d: float = p[5]
		out.append(Phys.Plat.new(Vector3(x - w / 2, y - h, z - d / 2), Vector3(x + w / 2, y, z + d / 2), p[7]))
	return out
