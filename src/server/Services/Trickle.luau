--!strict
-- Trickle (perf-lag, 8 Dec 2026): parent a large, already built tree into the world over several frames, so no frame sends
-- clients more than about Batch new instances.
--
-- GothicMarch and GothicCitadel build Vesperhold without a yield, and the castle is parented in one assignment. Its body
-- and kit meshes are Persistent models, so every client receives the whole of it in one frame: Studio queue 12 saw about
-- 3,600 instances arrive together and a 168 ms client frame (121 to 164 ms in the other run) as the blockout finished.
--
-- Trickle.into(node, parent) parents `node` whole when it is small. Otherwise it parents `node` empty and then its
-- children, recursing into any child that is still too large. A Model keeps its PrimaryPart. The finished tree is the
-- same as `node.Parent = parent`; only the arrival is spread out.
local Trickle = {}

Trickle.Batch = 200 -- new instances a frame, at most (a frame may carry one subtree of up to Batch on top of a partial batch)
Trickle.Wait = function()
	task.wait()
end

local function count(node: Instance): number
	return #node:GetDescendants() + 1
end

-- Returns the number of frames it yielded.
function Trickle.into(node: Instance, parent: Instance): number
	local carried, frames = 0, 0
	local function put(child: Instance, into: Instance)
		local size = count(child)
		if size <= Trickle.Batch then
			if carried + size > Trickle.Batch and carried > 0 then
				Trickle.Wait()
				frames += 1
				carried = 0
			end
			child.Parent = into
			carried += size
			return
		end
		local primary: BasePart? = if child:IsA("Model") then (child :: Model).PrimaryPart else nil
		local kids = child:GetChildren()
		for _, k in kids do
			k.Parent = nil
		end
		child.Parent = into
		carried += 1
		for _, k in kids do
			put(k, child)
		end
		if primary then
			(child :: Model).PrimaryPart = primary
		end
	end
	put(node, parent)
	return frames
end

return Trickle
