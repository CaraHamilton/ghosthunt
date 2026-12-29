class_name Evidence
extends RefCounted
## The kinds of evidence a ghost can show. Each ghost type has a set of these
## (see GhostBehavior.get_evidence); the player records what they've found in
## the journal to narrow down which ghost it is.

enum Type { FREEZING, EMF_5, DOLL_POSSESSION, UV_RESIDUE, SMOKE_FIGURE, HOLY_WATER }

const NAMES := {
	Type.FREEZING: "Freezing temperatures",
	Type.EMF_5: "EMF 5",
	Type.DOLL_POSSESSION: "Doll possession",
	Type.UV_RESIDUE: "UV residue",
	Type.SMOKE_FIGURE: "Smoke figure",
	Type.HOLY_WATER: "Holy water",
}


static func name_of(type: Type) -> String:
	return NAMES[type]
