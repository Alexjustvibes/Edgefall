extends SceneTree
## Renders every synthesized sound and reports timing, length and peak level.

const SfxScript := preload("res://scripts/sfx.gd")


func _init() -> void:
	var s := SfxScript.new()
	var t0 := Time.get_ticks_usec()
	var worst := 0.0
	var count := 0
	while not s.warmed():
		var t1 := Time.get_ticks_usec()
		s._process(0.016)
		worst = maxf(worst, (Time.get_ticks_usec() - t1) / 1000.0)
		count += 1
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var out := []
	for key: String in ["swingfalse", "swingtrue", "hit6falsefalse", "hit27truetrue", "jumpfalse", "ko", "beeptrue", "endtrue"]:
		var w: AudioStreamWAV = s._cache[key]
		var peak := 0
		for i in range(0, w.data.size(), 2):
			peak = maxi(peak, absi(w.data.decode_s16(i)))
		out.append("%s %.2fs peak %d%%" % [key, w.data.size() / 2.0 / s.RATE, roundi(peak / 327.67)])
	print("SFX %d sounds pre-rendered in %.0f ms (worst single frame %.1f ms) | %s" % [count, ms, worst, " · ".join(out)])
	s.hit(27.4, true, true)   # a real hit after warm-up: must come from the cache
	print("SFX cache hit ok: ", s._cache.has("hit27truetrue"))
	s.free()
	quit()
