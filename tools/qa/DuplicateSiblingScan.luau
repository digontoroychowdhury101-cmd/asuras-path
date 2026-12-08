--!strict
-- Read-only Studio check (execute_luau in Edit, or the Command Bar): lists every pair of siblings with the same name AND
-- the same class under the Rojo-mapped services. It changes nothing.
--
-- Why: on 8 Dec 2026 the Development place held two identical ReplicatedStorage.AsurasPath.Net.LookIntent RemoteEvents,
-- left by the stray Rojo syncs. The client and the server can each bind a different copy, so every packet went unheard
-- (Studio queue item 10: two-player run 4/9, then 9/9 once the extra copy was deleted). Earlier scans checked scripts only.
--
-- Output: one "DUPLICATE <path> (<class>) x<n> children=<c> attrs=<a>" line per group, then a summary:
-- "DuplicateSiblingScan PASS 0 groups" or "DuplicateSiblingScan FAIL <n> groups". A saving session deletes an extra copy
-- only when every copy has no children and no attributes (identical leftovers); anything else goes to its owner first.
local SERVICES = { "ReplicatedStorage", "ServerScriptService", "StarterPlayer", "ReplicatedFirst", "StarterGui" }

local counts: { [Instance]: { [string]: { Instance } } } = {}
local visited = 0
for _, name in SERVICES do
	for _, item in game:GetService(name):GetDescendants() do
		local parent = item.Parent :: Instance
		local byKey = counts[parent]
		if not byKey then
			byKey = {}
			counts[parent] = byKey
		end
		local key = item.Name .. "\0" .. item.ClassName
		local list = byKey[key]
		if not list then
			list = {}
			byKey[key] = list
		end
		table.insert(list, item)
		visited += 1
		if visited % 3000 == 0 then task.wait() end
	end
end

local lines = {}
for _, byKey in counts do
	for _, list in byKey do
		if #list > 1 then
			local children, attrs = 0, 0
			for _, item in list do
				children += #item:GetChildren()
				for _ in item:GetAttributes() do attrs += 1 end
			end
			table.insert(lines, string.format("DUPLICATE %s (%s) x%d children=%d attrs=%d", list[1]:GetFullName(), list[1].ClassName, #list, children, attrs))
		end
	end
end
table.sort(lines)
for _, line in lines do print(line) end
local summary = if #lines == 0 then string.format("DuplicateSiblingScan PASS 0 groups (%d instances)", visited)
	else string.format("DuplicateSiblingScan FAIL %d groups (%d instances)", #lines, visited)
print(summary)
return summary .. (if #lines > 0 then "\n" .. table.concat(lines, "\n") else "")
