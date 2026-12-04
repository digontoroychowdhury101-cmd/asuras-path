--!nonstrict
-- Lune regression for the M2-03 victory banner and the R-02 finish shot (InterfaceController):
-- BossDefeated no longer carries the essence line; a per-player BossPaid cue writes the payout
-- under the victory banner (or as a toast once it has gone); BossFinish passes the partner id.
-- Pure function paidLine runs; the rest is source wiring.
-- Run from the project root: lune run tools/test_boss_paid_banner.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function src(path: string): string return fs.readFile(path) end
local C = "src/client/Controllers/"
local controller = src(C .. "InterfaceController.luau")

-- The text of one cue branch: from its `elseif cue.Kind == "<kind>"` to the next branch.
local function branch(kind: string): string?
	local start = string.find(controller, 'elseif cue.Kind == "' .. kind .. '"', 1, true)
	if not start then return nil end
	local stop = string.find(controller, "\n\telseif cue.Kind ==", start + 1, true) or #controller
	return string.sub(controller, start, stop)
end

-- 1. R-02: the finish shot passes the partner id (data.with) to BossShot.
check("BossFinish passes tonumber(data.with) to BossShot",
	string.find(controller, "self.Camera:BossShot(cue.Source, 1.3, true, tonumber(data.with))", 1, true) ~= nil)

-- 2. BossDefeated keeps its banner but no longer shows the essence line.
local defeated = branch("BossDefeated")
check("BossDefeated branch exists", defeated ~= nil)
if defeated then
	check("BossDefeated no longer formats '+%d essence'", string.find(defeated, '"+%d essence"', 1, true) == nil)
	check("BossDefeated keeps the banner title", string.find(defeated, "self:ShowBanner(", 1, true) ~= nil)
	check("BossDefeated keeps the veil", string.find(defeated, "VictoryVeil", 1, true) ~= nil)
end

-- 3. BossPaid branch: writes the banner subline while it is up, else a toast.
local paid = branch("BossPaid")
check("BossPaid branch exists", paid ~= nil)
if paid then
	check("BossPaid writes BannerSub or a toast", string.find(paid, "BannerSub.Text", 1, true) ~= nil and string.find(paid, "ShowToast(", 1, true) ~= nil)
	check("BossPaid checks the victory banner window", string.find(paid, "os.clock() - victoryAt < 4", 1, true) ~= nil)
end
check("owed line is present", string.find(controller, "owed from your first defeat", 1, true) ~= nil)

-- 4. paidLine (pure): pulled out of the source and run, so its text is checked directly.
local startAt = string.find(controller, "local function paidLine", 1, true)
local paidLineFn = nil
if startAt then
	local stop = string.find(controller, "\nend\n", startAt, true)
	if stop then
		local body = string.sub(controller, startAt, stop + 4)
		local ok, fn = pcall(function()
			return luau.load(body .. "\nreturn paidLine", { debugName = "paidLine", environment = {
				string = string, table = table, math = math, tonumber = tonumber, type = type, tostring = tostring,
			} })()
		end)
		if ok then paidLineFn = fn end
	end
end
check("paidLine is defined and loads", paidLineFn ~= nil)
if paidLineFn then
	check("paidLine: essence only", paidLineFn({ essence = 1250, materials = "", owed = false }) == "+1250 essence")
	check("paidLine: essence + materials", paidLineFn({ essence = 1250, materials = "Iron ore x2", owed = false }) == "+1250 essence · Iron ore x2")
	check("paidLine: owed", paidLineFn({ essence = 300, materials = "", owed = true }) == "+300 essence · owed from your first defeat")
	check("paidLine: nothing when no essence and no materials", paidLineFn({ essence = 0, materials = "", owed = false }) == "")
end

print(string.format("test_boss_paid_banner: %d passed, %d failed", passed, failed))
if failed > 0 then error(string.format("%d check(s) failed", failed)) end
