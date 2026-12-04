class_name CasinoRng
extends RefCounted
## Random numbers for all casino games. Unbiased: uses rejection sampling, so
## every outcome of roll(n) is exactly equally likely. Seedable for tests.

var _rng := RandomNumberGenerator.new()


func _init(seed_value := -1) -> void:
	if seed_value < 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value


## Uniform integer in [0, n).
func roll(n: int) -> int:
	assert(n > 0 and n <= 0x7FFFFFFF)
	var limit := 0x100000000 - (0x100000000 % n)  # largest multiple of n below 2^32
	while true:
		var r := _rng.randi()  # uniform 32-bit
		if r < limit:
			return r % n
	return 0


## Picks an index using integer weights.
func weighted(weights: Array[int]) -> int:
	var total := 0
	for w in weights:
		total += w
	var r := roll(total)
	for i in weights.size():
		if r < weights[i]:
			return i
		r -= weights[i]
	return weights.size() - 1


## Fisher-Yates shuffle in place.
func shuffle(array: Array) -> void:
	for i in range(array.size() - 1, 0, -1):
		var j := roll(i + 1)
		var tmp = array[i]
		array[i] = array[j]
		array[j] = tmp
