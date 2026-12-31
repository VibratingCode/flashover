extends SceneTree
func _init():
	for k in ["box","tube","ball","quad"]:
		var b := MeshBatch.new()
		match k:
			"box": b.box(Vector3(1,2,3), Vector3(1,1.5,2), 0.1)
			"tube": b.tube(Vector3.ZERO, Vector3(0.3,1,0.2), 0.3, 0.2)
			"ball": b.ball(Vector3.ZERO, Vector3(1,0.5,1))
			"quad": b.quad(Vector3.ZERO, Vector3.UP, Vector3(1,1,0), Vector3.RIGHT)
		var bad := 0; var tot := 0
		for i in range(0, b.ix.size(), 3):
			var p := b.v[b.ix[i]]; var q := b.v[b.ix[i+1]]; var r := b.v[b.ix[i+2]]
			var g := (r-p).cross(q-p)
			if g.length() < 1e-8: continue
			tot += 1
			if g.dot(b.n[b.ix[i]] + b.n[b.ix[i+1]] + b.n[b.ix[i+2]]) < 0: bad += 1
		print(k, " bad ", bad, "/", tot)
	quit()
