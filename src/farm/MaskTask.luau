-- @module MaskTask: Ensures the configured default mask is equipped during farming
local tasks = Modules.TaskQueue()
local equipItem = Modules.GearEquipper().Equip

local botState = Modules.SessionState()
local config = Modules.ConfigManager()
local state = config.State

tasks.Add("mask", function(_context)
	local targetMask = botState.RbcMaskOverride or state.convert_default_mask
	local character = botState.Character

	local failedEquip = not character:FindFirstChild(targetMask) and not equipItem(targetMask)
	return not failedEquip
end, { "ComboField", "SkipMask" })

local function updateMaskTaskState()
	local usesHoneyMask = state.convert_honey_mask or state.convert_honey_mask_wreath
	tasks.Cancel("mask", usesHoneyMask, botState.Task2, "Cancelled2", true)
end

updateMaskTaskState()
config.OnChange("convert_honey_mask", updateMaskTaskState)
config.OnChange("convert_honey_mask_wreath", updateMaskTaskState)
return nil
