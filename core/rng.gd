class_name NWRng
extends RefCounted
## Seeded, deterministic RNG. All game randomness goes through this so games are
## reproducible from (seed, action sequence) — needed for tests, replays and netplay.

var _rng := RandomNumberGenerator.new()


func _init(seed_value: int = 0) -> void:
	_rng.seed = seed_value


func roll() -> float:
	return _rng.randf()


func chance(p: float) -> bool:
	return _rng.randf() < p


func between(a: int, b: int) -> int:
	if b <= a:
		return a
	return _rng.randi_range(a, b)


func pick(arr: Array):
	if arr.is_empty():
		return null
	return arr[_rng.randi_range(0, arr.size() - 1)]


func spread(min_mult: float, max_mult: float) -> float:
	return _rng.randf_range(min_mult, max_mult)