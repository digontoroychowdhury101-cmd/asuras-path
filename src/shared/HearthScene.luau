--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/HearthScene
-- Expansion M5-02, "A hearth scene: Lin and Gao after the first sovereign" (DESIGN.md EX-23, template T5). Once a player
-- has laid one of the six sovereigns to rest, Lin and Gao talk once in the Sanctuary, by the Primal Bonfire and the
-- forge where they stand, and disagree about the six. Under 45 seconds; any key or tap skips it.
-- Engine-free data and rules. WorldService decides: a session holding any sovereign's defeat flag (its Bosses) that
-- stands within Near studs of Lin or Gao and has not seen the scene saves the discovery Id through ReadFind (once,
-- set-only, pays nothing) and only then sets the read-only player attribute Attribute. Controllers/HearthScene.client
-- plays the lines in speech bubbles on that player's client alone. No dialogue node, choice or quest flag is touched.
-- tools/test_hearth_scene.luau checks the gate, the lines, the length cap and the skip.
local hasScript = pcall(function() return script.Parent end)
local Catalog: any = if hasScript then require(script.Parent.NarrativeCatalog) else require("./NarrativeCatalog")

export type Speaker = { Npc: string, Label: string, X: number, Y: number, Z: number }
export type Line = { Speaker: string, Text: string }

local Kit = {}

Kit.Id = "ByTheFire" -- the saved discovery (world.discoveries), set once through WorldService.ReadFind; its banner reads "BY THE FIRE"
Kit.Name = "LinGao"
Kit.Attribute = "AsuraHearthScene" -- on the player, set by WorldService to Id once the discovery is saved
Kit.PlayingAttribute = "AsuraHearthPlaying" -- client-only, unset until playback starts
Kit.LogTag = "[HearthScene]"
Kit.Sovereigns = Catalog.Sovereigns -- any one of these session Bosses flags opens it
Kit.Near = 24 -- studs (3D) from Lin or Gao; the Sanctuary spawn beside the bonfire is 8 from Lin
Kit.Leave = 150 -- the client ends the scene once the player is this far from both speakers
-- The begin rule. The server hears nothing when the title screen closes, and the Primal Bonfire is the starting altar, so
-- a returning player sits 8 studs from Lin while the title is up. The scene waits until the session has walked Moved
-- studs (flat) from where it was first seen and then stayed near the speakers Settle seconds. A jump past Jump studs
-- between two sweeps is the server placing the character (an altar spawn or a travel), not a walk: the start point
-- follows it until the player has begun.
Kit.Moved = 6
Kit.Jump = 40
Kit.Settle = 2
Kit.Lead = 1.5 -- seconds before the first line
Kit.Gap = 0.5 -- seconds between two lines
Kit.Grace = 0.75 -- seconds after the start when a key press is not yet a skip (a key already held as it began)
Kit.ReadRate = 3 -- words a second, at most
Kit.MaxSeconds = 45

local function speaker(npc: string, label: string): Speaker
	local n = Catalog.NPCs[npc]
	return table.freeze({ Npc = npc, Label = label, X = n.X, Y = n.Y, Z = n.Z })
end
Kit.Speakers = table.freeze({ Lin = speaker("Lin", "Lin"), Gao = speaker("Gao", "Gao") })

-- Lin keeps the censers and pities the six; Gao forged their chains and fears what pulls against them.
Kit.Lines = table.freeze({
	table.freeze({ Speaker = "Lin", Text = "A chain has gone slack. I lit incense for the one who wore it." }),
	table.freeze({ Speaker = "Gao", Text = "Light it for the Emissary. That one would have killed them." }),
	table.freeze({ Speaker = "Lin", Text = "I keep incense for all six. Each had a name before your chains." }),
	table.freeze({ Speaker = "Gao", Text = "And I forged the links that held them. I heard each one pull." }),
	table.freeze({ Speaker = "Lin", Text = "Then you heard them suffer, and you still call the chains a mercy." }),
	table.freeze({ Speaker = "Gao", Text = "They kept the Abyss shut. I never asked the chains to be kind." }),
	table.freeze({ Speaker = "Lin", Text = "Then why do you still listen for them at night?" }),
	table.freeze({ Speaker = "Gao", Text = "Because the others are still pulling, Lin. Your incense will not hold them." }),
}) :: { Line }

function Kit.words(text: string): number
	local count = 0
	for _ in string.gmatch(text, "%S+") do
		count += 1
	end
	return count
end

-- Seconds a line stays up: enough to read at ReadRate, between 3 and 5.4.
function Kit.hold(text: string): number
	return math.clamp(1.2 + 0.27 * Kit.words(text), 3, 5.4)
end

-- The whole scene in seconds: the lead, every line, and a gap between each two.
function Kit.total(): number
	local t = Kit.Lead
	for i, line in Kit.Lines do
		t += Kit.hold(line.Text) + (if i < #Kit.Lines then Kit.Gap else 0)
	end
	return t
end

-- The line up at `elapsed` seconds after the start: its index, 0 in the lead or a gap, -1 once the scene is over.
function Kit.lineAt(elapsed: number): number
	local t = Kit.Lead
	if elapsed < t then
		return 0
	end
	for i, line in Kit.Lines do
		local hold = Kit.hold(line.Text)
		if elapsed < t + hold then
			return i
		end
		t += hold
		if i < #Kit.Lines then
			if elapsed < t + Kit.Gap then
				return 0
			end
			t += Kit.Gap
		end
	end
	return -1
end

-- Whether a session's Bosses hold any sovereign's defeat flag.
function Kit.felled(bosses: { [string]: boolean }): boolean
	for _, id in Kit.Sovereigns do
		if bosses[id] == true then
			return true
		end
	end
	return false
end

-- Whether a point stands within Near studs of Lin or Gao.
function Kit.near(x: number, y: number, z: number): boolean
	for _, who in Kit.Speakers do
		if math.sqrt((x - who.X) ^ 2 + (y - who.Y) ^ 2 + (z - who.Z) ^ 2) <= Kit.Near then
			return true
		end
	end
	return false
end

local function flat(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

-- Whether a session has walked far enough from where it was first seen to have left the title screen.
function Kit.begun(fromX: number, fromZ: number, x: number, z: number): boolean
	return flat(fromX, fromZ, x, z) >= Kit.Moved
end

-- Whether a move between two sweeps is the server placing the character rather than a walk.
function Kit.placed(lastX: number, lastZ: number, x: number, z: number): boolean
	return flat(lastX, lastZ, x, z) > Kit.Jump
end

-- The server's gate: a sovereign felled, the scene not yet seen, the player at the hearth.
function Kit.due(bosses: { [string]: boolean }, discoveries: { [string]: boolean }, x: number, y: number, z: number): boolean
	return discoveries[Kit.Id] ~= true and Kit.felled(bosses) and Kit.near(x, y, z)
end

-- Whether an input (its UserInputType name) skips the scene, `since` seconds after it started: any key, gamepad button,
-- click or tap once the grace has passed. Game-processed input counts too, so a tap on the touch controls skips.
local SKIPS = table.freeze({ Keyboard = true, Touch = true, MouseButton1 = true, MouseButton2 = true, MouseButton3 = true })
function Kit.skips(inputType: string, since: number): boolean
	if since < Kit.Grace then
		return false
	end
	return SKIPS[inputType] == true or string.match(inputType, "^Gamepad%d$") ~= nil
end

return table.freeze(Kit)
