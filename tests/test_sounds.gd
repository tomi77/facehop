extends GutTest


func test_sounds_are_audible_short_and_not_clipped() -> void:
	var sounds: Sounds = autofree(Sounds.new())
	for sound: StringName in sounds._players:
		var stream: AudioStreamWAV = sounds._players[sound].stream
		assert_between(stream.get_length(), 0.1, 1.0, sound)
		var peak := 0
		for i in range(0, stream.data.size(), 2):
			peak = maxi(peak, absi(stream.data.decode_s16(i)))
		assert_between(peak, 2000, 32000, sound)
		var last := absi(stream.data.decode_s16(stream.data.size() - 2))
		assert_lt(last, 400, "%s nie może kończyć się trzaskiem" % sound)
