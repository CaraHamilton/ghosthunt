class_name Journal
extends RefCounted
## The player's notes on the ghost: each piece of evidence marked as found
## (tick) or ruled out (X), and which ghost types still fit. It isn't an
## item: the journal window (JournalPanel) holds it, a tab of the window that opens with I (B on a
## controller). Every job starts a clean one.

## How a piece of evidence is marked in the journal.
enum Mark { NONE, FOUND, RULED_OUT }

## Evidence.Type -> Mark. Evidence that isn't in here is unmarked.
var marks := {}


func get_mark(evidence: Evidence.Type) -> Mark:
	return marks.get(evidence, Mark.NONE)


func set_mark(evidence: Evidence.Type, mark: Mark) -> void:
	if mark == Mark.NONE:
		marks.erase(evidence)
	else:
		marks[evidence] = mark


## Ghost types that have every piece of evidence marked found, and none of
## the evidence marked ruled out.
func possible_ghosts() -> Array[GhostBehavior.Type]:
	var result: Array[GhostBehavior.Type] = []
	for type: GhostBehavior.Type in GhostBehavior.Type.values():
		var evidence := GhostBehavior.evidence_for(type)
		var fits := marks.keys().all(func(e):
			return (e in evidence) == (marks[e] == Mark.FOUND))
		if fits:
			result.append(type)
	return result
