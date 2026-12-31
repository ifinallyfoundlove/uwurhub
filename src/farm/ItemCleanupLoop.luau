-- @module ItemCleanupLoop: Periodically expires timed field items and runs anti-AFK click
local items = Modules.TrackedItemsStore().Items
local connections = Modules.ConnectionManager()
local tasks = Modules.ThreadManager()

local services = Modules.Services()
local localPlayer = services.LocalPlayer

local timedBuckets = {
	items.Shower,
	items.Bubble,
	items.CrabCoconut,
	items.ComboCoconut,
	items.Coconut,
	items.Lob,
	items.PuffshroomSpore,
}

connections.Add("antiafk", localPlayer.Idled:Connect(function()
	services.VirtualUser:ClickButton2(Vector2.new())
end))

tasks.Add("items", function()
	local clock = os.clock
	local wait = task.wait
	local min = math.min
	local clamp = math.clamp

	local dupedIdMap = items.DupedIdMap
	local tokensIdMap = items.TokensIdMap
	local fields = items.Field

	local preciseMap = items.Precise
	local preciseGroupMap = items.PreciseGroup
	local preciseCollectedMap = items.PreciseCollected

	local flameMap = items.Flame
	local cogSawMap = items.CogSaw

	while true do
		local now = clock()
		local nextWake = 1

		for key, entry in flameMap do
			local remaining = entry.End - now

			if remaining <= 0 then
				flameMap[key] = nil
			elseif remaining <= 1 then
				entry.Active = false
				nextWake = min(nextWake, remaining)
			else
				nextWake = min(nextWake, remaining - 1)
			end
		end

		for id, entry in tokensIdMap do
			local remaining = entry.End - now

			if remaining <= 0 then
				tokensIdMap[id] = nil
				entry.Bucket1[id] = nil

				local bucket2 = entry.Bucket2
				if bucket2 then
					bucket2[id] = nil
				end
			else
				nextWake = min(nextWake, remaining)
			end
		end

		for id, entry in preciseMap do
			local remaining = entry.End - now

			if remaining <= 0 then
				preciseMap[id] = nil
				preciseGroupMap[id] = nil
				preciseCollectedMap[id] = nil
			else
				nextWake = min(nextWake, remaining)
			end
		end

		for id, entry in dupedIdMap do
			local remaining = entry.End - now

			if remaining <= 0 then
				dupedIdMap[id] = nil
				entry.Bucket[id] = nil
			else
				nextWake = min(nextWake, remaining)
			end
		end

		for _, bucket in timedBuckets do
			for key, entry in bucket do
				local remaining = entry.End - now

				if remaining <= 0 then
					bucket[key] = nil
				else
					nextWake = min(nextWake, remaining)
				end
			end
		end

		for entry in cogSawMap do
			local remaining = entry.End - now

			if remaining <= 0 then
				cogSawMap[entry] = nil
			else
				nextWake = min(nextWake, remaining)
			end
		end

		for _, fieldData in fields do
			local petals = fieldData.Petal
			for key, entry in petals do
				local remaining = entry.End - now

				if remaining <= 0 then
					petals[key] = nil
				else
					nextWake = min(nextWake, remaining)
				end
			end
		end

		wait(clamp(nextWake, 0.05, 1))
	end
end)

return nil
