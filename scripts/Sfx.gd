class_name Sfx
extends Object

## Tiny synthesized sound effects (no audio assets needed).

static func blip(freq := 880.0, duration := 0.08, volume := 0.35) -> AudioStreamWAV:
	var rate := 22050
	var n := int(duration * rate)
	var bytes := PackedByteArray()
	bytes.resize(n)
	for i in n:
		var t := float(i) / float(rate)
		var env := 1.0 - float(i) / float(n)
		var sample := sin(TAU * freq * t) + 0.35 * sin(TAU * freq * 2.0 * t)
		bytes[i] = clampi(int(128.0 + volume * env * 100.0 * sample), 0, 255)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = rate
	wav.data = bytes
	return wav

static func play(parent: Node, freq := 880.0, duration := 0.08, volume := 0.35) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var p := AudioStreamPlayer.new()
	p.stream = blip(freq, duration, volume)
	p.volume_db = -6.0
	p.bus = "Master"
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
