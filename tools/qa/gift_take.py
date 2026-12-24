#!/usr/bin/env python3
"""Films what a player reads on being given something: today's one line, then the gift card, at the same real chest (24 Dec 2026).
    python tools/qa/gift_take.py [chest id]      # through tools/job_queue.py only, kind film; needs GiftCard in the saved place
Scenes: line (the chest opened by the game's own rule, card off), card (the same gift told again, card on), beads (the Abbot's
scroll). take.json holds each title that was up and for how long. Nothing is saved."""
import json, sys
from pathlib import Path
from film_preflight import Refused, Take

STAGE = """local s = Instance.new("Script"); s.Name = "GiftStage"
s.Source = [==[local all = game:GetService("ServerScriptService")
local C, Loot = require(all:FindFirstChild("CharacterService", true)), require(all:FindFirstChild("LootService", true))
local Catalog = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.ArsenalCatalog)
local player = game:GetService("Players"):GetPlayers()[1]
workspace:GetAttributeChangedSignal("GiftGo"):Connect(function()
	local what, id = string.match(workspace:GetAttribute("GiftGo"), "^(%a+):(%w*)")
	local me = C.GetEntityByModel(player.Character)
	local c = Catalog.Caches[id]
	if what == "stand" then
		C.GetEntity(me).Fighter.KOProtected = true
		local at = Vector3.new(c.X, c.Y, c.Z)
		player:RequestStreamAroundAsync(at, 20)
		local from = at + Vector3.new(4.5, 3, 4.5)
		local hit = workspace:Raycast(from + Vector3.yAxis * 6, -Vector3.yAxis * 30)
		if hit then from = hit.Position + Vector3.yAxis * 3 end
		C.Teleport(me, CFrame.lookAt(from, Vector3.new(at.X, from.Y, at.Z)))
		task.wait(1)
		local chest = workspace.WorldDiscoveryCaches:FindFirstChild(id)
		local under = chest and workspace:Raycast(chest.Position, -Vector3.yAxis * 20, (function() local p = RaycastParams.new(); p.FilterDescendantsInstances = { chest, player.Character }; return p end)())
		workspace:SetAttribute("GiftState", string.format("stand %s, chest %.1f studs over the ground, player %.1f away", tostring(chest ~= nil), if under then chest.Position.Y - chest.Size.Y / 2 - under.Position.Y else -99,
			(player.Character.PrimaryPart.Position - at).Magnitude))
	else
		task.wait(3)
		if what == "claim" then Loot.Claim(player, id)
		elseif what == "tell" then C.Cue("MaterialFound", player.UserId, { message = Catalog.FoundLines[id], cache = id })
		elseif what == "beads" then player:SetAttribute("AsuraResult", ""); task.wait(); player:SetAttribute("AsuraResult", "BeadsTaken") end
	end
end)]==]
s.Parent = game:GetService("ServerScriptService"); return "staged" """
WATCH = """local gui = game:GetService("Players").LocalPlayer.PlayerGui
local seen, last, since = {}, "", os.clock()
workspace:GetAttributeChangedSignal("GiftGo"):Connect(function() seen, last, since = {}, "", os.clock() end)
game:GetService("RunService").Heartbeat:Connect(function()
	local card, toast = gui:FindFirstChild("GiftCard", true), gui:FindFirstChild("Toast", true)
	local now = if card and card.Visible then "card " .. card.Title.Text .. " " .. card.Page.Text elseif toast and toast.TextTransparency < 0.5 then "line " .. toast.Text else ""
	if now == last then return end
	if last ~= "" then table.insert(seen, string.format("%s: %.1f s", last, os.clock() - since)) end
	last, since = now, os.clock()
	workspace:SetAttribute("GiftSeen", table.concat(seen, " | ") .. " | now " .. now)
end) return "watching" """


def main() -> int:
    chest = sys.argv[1] if len(sys.argv) > 1 else "WaterfallAlcove"
    with Take() as take:
        log, missed = {}, []
        if "true" not in take.luau('return tostring(game:GetService("Players").LocalPlayer.PlayerScripts:FindFirstChild("GiftCard", true) ~= nil)'):
            raise Refused("the saved place has no GiftCard yet")
        take.note("stage", take.luau(STAGE, "Server")); take.note("watch", take.luau(WATCH))

        def go(what, card):
            take.luau(f'workspace:SetAttribute("AsuraGiftCard", {"true" if card else "nil"}) return "ok"')
            take.luau(f'workspace:SetAttribute("GiftGo", "none:") task.wait() workspace:SetAttribute("GiftGo", "{what}") return "ok"', "Server")

        go(f"stand:{chest}", False)
        take.wait_open('return tostring(workspace:GetAttribute("GiftState") ~= nil)', 60)
        log["stand"] = take.luau('return workspace:GetAttribute("GiftState")', "Server")
        take.obeys()

        def scene(name, what, card, seconds, want):
            go(what, card)
            video = take.film(name, seconds)
            seen = take.luau('return tostring(workspace:GetAttribute("GiftSeen"))')
            log[name] = {"video": str(video), "seen": seen}
            take.note(name, seen)
            (take.out / "take.json").write_text(json.dumps(log, indent=1), encoding="utf-8")
            if want not in seen:
                missed.append(f"{name}: {seen}")

        scene("line", f"claim:{chest}", False, 11, "line ")
        scene("card", f"tell:{chest}", True, 20, "card ")
        scene("beads", "beads:", True, 12, "card Sutra of Mending")
        print("OUT", take.out)
        if missed:
            raise Refused("; ".join(missed))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
