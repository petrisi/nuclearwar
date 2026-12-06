class_name NWDiplomacy
extends RefCounted
## Affinity matrix (true feelings, 0..99) and attitude matrix (displayed happy faces).
## affinity[i][j] = how leader i feels about j. attitude[i][j] = face i shows to j:
## 0=Hostile, 1=Unfriendly, 2=Neutral, 3=Friendly, 4=Benevolent.

const HOSTILE := 0
const UNFRIENDLY := 1
const NEUTRAL := 2
const FRIENDLY := 3
const BENEVOLENT := 4

var affinity: Array = []
var attitude: Array = []


func _init(n: int) -> void:
	for i in n:
		var aff_row: Array = []
		var att_row: Array = []
		for j in n:
			aff_row.append(50)
			att_row.append(NEUTRAL)
		affinity.append(aff_row)
		attitude.append(att_row)


func adjust(i: int, j: int, delta: int) -> int:
	if i == j:
		return 50
	affinity[i][j] = clampi(int(affinity[i][j]) + delta, 0, 99)
	return affinity[i][j]


func set_face(i: int, j: int, face: int) -> void:
	if i != j:
		attitude[i][j] = clampi(face, HOSTILE, BENEVOLENT)


## MANUAL: "As much as they liked you before, they would now hate you the same amount."
func mirror_betrayal(i: int, j: int) -> int:
	affinity[i][j] = 100 - int(affinity[i][j])
	return affinity[i][j]


func reset_row(i: int) -> void:
	for j in affinity[i].size():
		if i != j:
			affinity[i][j] = 50


## Most hated living nation among candidates (lowest affinity; ties -> lower index).
func most_hated(i: int, candidates: Array) -> int:
	var best := -1
	var best_val := 1000
	for j in candidates:
		if int(affinity[i][j]) < best_val:
			best_val = int(affinity[i][j])
			best = j
	return best


func to_dict() -> Dictionary:
	return {"affinity": affinity.duplicate(true), "attitude": attitude.duplicate(true)}


func from_dict(d: Dictionary) -> void:
	affinity = d["affinity"].duplicate(true)
	attitude = d["attitude"].duplicate(true)