extends Node3D
# Prints output peaks for the loudest sounds, one at a time and stacked (run with --audio-driver Dummy: silent)
var pk := -99.0
func _process(_d): pk = maxf(pk, AudioServer.get_bus_peak_volume_left_db(0,0))
func t(n, names, p, db):
	pk = -99.0
	for x in names: s.play_at(x, p, db, 0.0)
	await get_tree().create_timer(0.9).timeout; print("LOUD ", n, " ", snappedf(pk, 0.1)); 
	for a in s.pool: a.stop()
	await get_tree().create_timer(0.15).timeout
var s: Sfx
func _ready():
	var c := Camera3D.new(); add_child(c); c.current = true; s = Sfx.new(); add_child(s); await get_tree().process_frame
	await t("boom raw 1m", ["boom"], Vector3(0,0,-1), 4.0)
	for v in [1.0, 0.5, 0.25]:
		Sfx.master(v)
		await t("boom 1m vol %.2f" % v, ["boom"], Vector3(0,0,-1), 4.0)
		await t("boom 8m vol %.2f" % v, ["boom"], Vector3(0,0,-8), 4.0)
		await t("six blasts vol %.2f" % v, ["boom","boom","boom","glass","glass","glass"], Vector3(0,0,-1), 4.0)
		await t("step vol %.2f" % v, ["step0"], Vector3(0,-1.6,0), -9.0)
	get_tree().quit()
