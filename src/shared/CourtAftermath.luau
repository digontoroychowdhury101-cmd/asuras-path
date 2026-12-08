--!strict
-- Canon map, slice 1 (docs/canon/CANON_MAP.md section 5): what a sovereign's court shows the player who laid that
-- sovereign to rest. WorldService mirrors the bosses this player has felled into the player attribute Kit.Attribute;
-- Controllers/CourtAftermath.client reads it and changes that player's view of the court, and nobody else's. The
-- server builds each court for everyone (BossArenas, from Overworld.courtDressing). This kit adds no server state, no
-- remote and nothing solid.
--
-- One row per court:
--   Boss     the boss id, as it appears in the attribute
--   Model    the model BossArenas builds for the court (bossId .. "Court"), under Kit.Folders in Workspace
--   Tablet   the dressing piece that carries the carving, and Carving its NarrativeCatalog.Carvings id. The carving's
--            After line appears under the old text, cut paler (EX-29: the second reading pays nothing)
--   Cold     dressing pieces whose fires are out: their lights go off and a thin smoke rises
--   Fills    true when the arena's overhead fill lanterns (ArenaLighting, tag Kit.FillTag) over this court's floor go dark
--            too. They stand outside the court model, so the client finds them by tag and by the boss's Arena footprint
--            (WorldDefinitions), and marks each with Kit.DousedAttribute so LandscapeBudget keeps it off
local Kit = {}

Kit.Attribute = "AsuraBosses" -- on the player, set by WorldService: comma-joined ids of the bosses this player has felled
Kit.Folders = table.freeze({ "World", "BossArenas" }) -- under Workspace[Config.Names.Root]
Kit.LogTag = "[CourtAftermath]"
Kit.ReadingName = "CourtAftermathReading" -- the client's own SurfaceGui on the tablet; the server's is hidden under it
Kit.SmokeName = "CourtAftermathSmoke"
Kit.FillTag = "AsuraArenaFill" -- ArenaLighting tags each fill lantern's PointLight
Kit.DousedAttribute = "AsuraDoused" -- set on a light by this client; LandscapeBudget leaves a light with it switched off
Kit.CheckEvery = 1 -- seconds between looks for a court model that is new or was rebuilt
Kit.OldCut = table.freeze({ 214, 198, 160 }) -- the carving's colour in BossArenas, used when its label is not there yet
Kit.FreshCut = table.freeze({ 238, 230, 212 }) -- a new cut shows paler stone than the weathered line above it
-- The old carving keeps the upper part of the face and the second reading takes a band below it (fractions of the face).
Kit.Layout = table.freeze({
	Width = 0.86,
	Carving = table.freeze({ Y = 0.38, H = 0.56 }),
	Reading = table.freeze({ Y = 0.82, H = 0.22 }),
})
-- A doused fire: thin and slow, darker than the censer smoke at the cleared grave field.
Kit.Smoke = table.freeze({ Size = 1.2, RiseVelocity = 2.5, Opacity = 0.08, Color = table.freeze({ 120, 116, 110 }) })

export type Court = {
	Boss: string,
	Model: string,
	Tablet: string?,
	Carving: string?,
	Cold: { string },
	Fills: boolean?,
}

Kit.Courts = table.freeze({
	table.freeze({
		Boss = "TwinSentinels",
		Model = "TwinSentinelsCourt",
		Tablet = "OathTablet",
		Carving = "TwinOath",
		Cold = table.freeze({ "PierBrazier" }), -- the far stair's braziers were cold before the pair (ROUTE_STUDY 7.2)
		Fills = true,
	}) :: Court,
}) :: { Court }

-- The set of boss ids in a Kit.Attribute value (nil or "" before the session publishes it).
function Kit.parseFelled(raw: any): { [string]: boolean }
	local set: { [string]: boolean } = {}
	if type(raw) == "string" then
		for id in string.gmatch(raw, "[^,%s]+") do
			set[id] = true
		end
	end
	return set
end

function Kit.shown(court: Court, felled: { [string]: boolean }): boolean
	return felled[court.Boss] == true
end

-- The tablet's two readings: the carving as cut, then the line it gains. Both nil when the court has no carving; the
-- second nil when the carving has no After line.
function Kit.reading(court: Court, carvings: { [string]: any }): (string?, string?)
	local id = court.Carving
	local carving = if id then carvings[id] else nil
	if type(carving) ~= "table" or type(carving.Text) ~= "string" then
		return nil, nil
	end
	local after = carving.After
	return carving.Text, if type(after) == "string" and after ~= "" then after else nil
end

function Kit.isCold(court: Court, pieceName: string): boolean
	return table.find(court.Cold, pieceName) ~= nil
end

-- Whether a point lies over an arena's floor on the ground plane (Arena.Center and Size, as WorldDefinitions has them:
-- Vector3s or plain { X, Y, Z } tables). The edge counts as over.
function Kit.overFloor(arena: any, x: number, z: number): boolean
	local c = if type(arena) == "table" then arena.Center else nil
	local s = if type(arena) == "table" then arena.Size else nil
	if not c or not s then
		return false
	end
	return math.abs(x - c.X) <= s.X / 2 and math.abs(z - c.Z) <= s.Z / 2
end

function Kit.byBoss(boss: string): Court?
	for _, court in Kit.Courts do
		if court.Boss == boss then
			return court
		end
	end
	return nil
end

return Kit
