--!strict
-- Rules for the customisation screen's LookIntent remote, shared by LookService and the
-- CharacterCustomise screen. A look is the four appearance slots only. It never touches stats,
-- weapons, styles or progression, and a preview is never saved: only Apply writes the profile.
-- Pure: the caller passes the cosmetics catalog and the owned set, so tests need no Roblox.
local Rules = {}

Rules.Remote = "LookIntent"
Rules.Slots = table.freeze({ "Skin", "Hair", "Wrap", "Accessory" })
-- Preview rebuilds the attire on the live rig, so it is held to a small bucket. Apply writes the
-- profile, so it waits ApplyGap seconds between writes. Open has its own bucket. Cancel is never
-- limited: it only puts the saved look back.
Rules.Limits = table.freeze({ PreviewPerSecond = 4, PreviewBurst = 6, ApplyGap = 1, OpenPerSecond = 1, OpenBurst = 3 })

export type Look = { Skin: string, Hair: string, Wrap: string, Accessory: string }
export type Bucket = { tokens: number, time: number }

local ACTIONS = { Open = false, Cancel = false, Preview = true, Apply = true } -- true: carries a look
local SLOT = { Skin = true, Hair = true, Wrap = true, Accessory = true }

local function identifier(value: any): boolean
	return type(value) == "string" and #value > 0 and #value <= 64 and string.match(value, "^[%w_]+$") ~= nil
end

-- Checks the shape of one LookIntent packet. Returns the action and, for Preview and Apply, a fresh
-- look table; anything else (extra keys, wrong types, a missing slot) returns nil.
function Rules.packet(raw: any): (string?, Look?)
	if type(raw) ~= "table" then return nil, nil end
	local action = raw.action
	if type(action) ~= "string" or ACTIONS[action] == nil then return nil, nil end
	local wantsLook = ACTIONS[action]
	local count = 0
	for key in raw do
		count += 1
		if key ~= "action" and not (wantsLook and key == "look") then return nil, nil end
	end
	if not wantsLook then return action, nil end
	if count ~= 2 or type(raw.look) ~= "table" then return nil, nil end
	local look = {}
	local slots = 0
	for key, value in raw.look do
		slots += 1
		if type(key) ~= "string" or not SLOT[key] or not identifier(value) then return nil, nil end
		look[key] = value
	end
	if slots ~= #Rules.Slots then return nil, nil end
	return action, (look :: any) :: Look
end

-- True when every slot names a cosmetic of that slot that the profile owns.
function Rules.allowed(look: Look, cosmetics: { [string]: any }, owned: { [string]: boolean }?): (boolean, string?)
	for _, slot in Rules.Slots do
		local id = (look :: any)[slot]
		local item = cosmetics[id]
		if type(item) ~= "table" or item.slot ~= slot then return false, "Unknown look: " .. slot end
		if type(owned) ~= "table" or owned[id] ~= true then return false, "Not yet earned: " .. slot end
	end
	return true, nil
end

-- The saved look as a fresh table, filling any missing slot from `defaults`.
function Rules.saved(equipped: any, defaults: Look): Look
	local look = {}
	for _, slot in Rules.Slots do
		local id = if type(equipped) == "table" then equipped[slot] else nil
		look[slot] = if identifier(id) then id else (defaults :: any)[slot]
	end
	return (look :: any) :: Look
end

-- The equipped cosmetics with the look's slots laid over them (trunks, gloves and taunt kept).
function Rules.merge(equipped: any, look: Look): { [string]: string }
	local merged = if type(equipped) == "table" then table.clone(equipped) else {}
	for _, slot in Rules.Slots do merged[slot] = (look :: any)[slot] end
	return merged
end

function Rules.same(a: Look?, b: Look?): boolean
	if a == nil or b == nil then return a == b end
	for _, slot in Rules.Slots do
		if (a :: any)[slot] ~= (b :: any)[slot] then return false end
	end
	return true
end

-- The owned options for one slot, sorted by id, for the screen's rows.
function Rules.options(slot: string, cosmetics: { [string]: any }, owned: { [string]: boolean }?): { string }
	local list = {}
	if type(owned) ~= "table" then return list end
	for id, item in cosmetics do
		if type(item) == "table" and item.slot == slot and owned[id] == true then table.insert(list, id) end
	end
	table.sort(list)
	return list
end

-- A row's options: the screen's curated order first, then any other owned look of that slot.
function Rules.order(curated: { string }, slot: string, cosmetics: { [string]: any }, owned: { [string]: boolean }?): { string }
	local list = {}
	local extra = Rules.options(slot, cosmetics, owned)
	for _, id in curated do
		if table.find(extra, id) then table.insert(list, id) end
	end
	for _, id in extra do
		if not table.find(list, id) then table.insert(list, id) end
	end
	return list
end

-- Focus routing for the screen. 1..rows are the rows, rows+1 is Apply and rows+2 is Cancel, drawn
-- left of Apply. Returns the new focus and an action: "Prev"/"Next" change the focused row,
-- "Apply" and "Cancel" close. Confirm on a row moves to Apply rather than applying at once.
function Rules.route(focus: number, step: string, rows: number): (number, string?)
	local apply, cancel = rows + 1, rows + 2
	local onRow = focus <= rows
	if step == "Up" then
		return if onRow then math.max(1, focus - 1) else rows, nil
	elseif step == "Down" then
		return if focus < rows then focus + 1 elseif focus == rows then apply else focus, nil
	elseif step == "Left" then
		return if onRow then focus else cancel, if onRow then "Prev" else nil
	elseif step == "Right" then
		return if onRow then focus else apply, if onRow then "Next" else nil
	elseif step == "Confirm" then
		if onRow then return apply, nil end
		return focus, if focus == apply then "Apply" else "Cancel"
	elseif step == "Back" then
		return focus, "Cancel"
	end
	return focus, nil
end

-- Token bucket: refills `rate` per second up to `burst`; true when a token was taken.
function Rules.take(bucket: Bucket, now: number, rate: number, burst: number): boolean
	bucket.tokens = math.min(burst, bucket.tokens + math.max(0, now - bucket.time) * rate)
	bucket.time = now
	if bucket.tokens < 1 then return false end
	bucket.tokens -= 1
	return true
end

return table.freeze(Rules)
