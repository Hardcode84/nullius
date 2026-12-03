-- Runs once per spoiled overgrowth strain, from its spoil trigger; no per-tick work.
-- In a chest or on a belt the strain adds one copy of itself and turns one infectable
-- living item in the same holder into overgrowth strain. Anywhere else it spoils into
-- itself unchanged. A holder without room for the new strain stops both.
local gleba_strains = require("shared.gleba-strains")

local OVERGROWTH = gleba_strains.overgrowth
local NEW_STRAIN = {name = OVERGROWTH, count = 1}
local CHESTS = {container = true, ["logistic-container"] = true}
local BELTS = {["transport-belt"] = true, ["underground-belt"] = true, splitter = true}
local INFECTABLE = {}
for _, name in ipairs(gleba_strains.infectable) do INFECTABLE[name] = true end

local function chest(holder)
  local inventory = holder.get_inventory(defines.inventory.chest)
  inventory.insert(NEW_STRAIN)
  for _, name in ipairs(gleba_strains.infectable) do
    local stack = inventory.find_item_stack(name)
    if stack then
      if stack.count == 1 then
        stack.set_stack(NEW_STRAIN)
      elseif inventory.insert(NEW_STRAIN) == 1 then
        stack.count = stack.count - 1
      end
      return
    end
  end
end

local function insert_on_belt(holder)
  for index = 1, holder.get_max_transport_line_index() do
    if holder.get_transport_line(index).insert_at_back(NEW_STRAIN) then return true end
  end
  return false
end

local function belt(holder)
  insert_on_belt(holder)
  for index = 1, holder.get_max_transport_line_index() do
    local line = holder.get_transport_line(index)
    for position = 1, #line do
      local stack = line[position]
      if INFECTABLE[stack.name] then
        if stack.count == 1 then
          stack.set_stack(NEW_STRAIN)
        elseif insert_on_belt(holder) then
          stack.count = stack.count - 1
        end
        return
      end
    end
  end
end

local contaminants = {effect = gleba_strains.overgrowth_effect}

-- The trigger source is the entity that held the spoiled strain.
function contaminants.spoiled(event)
  local holder = event.source_entity
  if not (holder and holder.valid) then return end
  if CHESTS[holder.type] then
    chest(holder)
  elseif BELTS[holder.type] then
    belt(holder)
  end
end

return contaminants
