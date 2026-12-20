--!strict
-- Engine-free contracts shared by authored encounters, the server and verification.
export type AttackKind = "PerilousSweep" | "PerilousThrust" | "PerilousCut" | "PerilousGrab" | "Shockwave" | "Barrage" | "Gravity" | "Ritual" | "Leap" | "Breath" | "Tail" | "ShieldCharge" | "Hurl" | "Pattern"
export type Motion = "Pillar" | "Aerial" | "Lunge" | "Teleport"
export type Attack = {
	Id: string, Kind: AttackKind, Windup: number, Radius: number, Damage: number, Posture: number,
	Height: number?, Speed: number?, Repeats: number?, Interval: number?, Duration: number?,
	Count: number?, Motion: Motion?, Element: string?, Unblockable: boolean?,
	Depart: number?, -- BossAttackCatalog: seconds into the windup a Lunge's root leaves
	Parts: { [number]: any }?, -- Pattern: its Spot and Lane parts (BossHazards)
	Cooldown: number?, -- seconds after it starts before BossTactics may pick it again (nil: no limit)
}
export type GapCloser = { Range: number, Delay: number, Cooldown: number, Motion: Motion, Depart: number? }
return table.freeze({})
