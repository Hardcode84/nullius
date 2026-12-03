function update_small_beacon(entity)
  if (string.sub(entity.name, 9, 15) ~= "beacon-") then return end
  local tier = (string.byte(entity.name, 16) - 48)
  if ((tier < 1) or (tier > 3)) then return end

  local pos = entity.position
  local bound = {{(pos.x-1.4), (pos.y-1.4)}, {(pos.x+1.4), (pos.y+1.4)}}
  local fields = entity.surface.find_entities_filtered{area=bound,
      type = "simple-entity-with-force", name={
        "nullius-beacon-interference-horizontal",
	    "nullius-beacon-interference-vertical"}}

  local unique = { }
  local count = 0
  for _,field in pairs(fields) do
    if (field.valid) then
      local unit = storage.nullius_interference_fields[field.unit_number]
	  if ((unit ~= nil) and (unique[unit] == nil)) then
	    unique[unit] = true
		count = count + 1
	  end
	end
  end

  local lvl = 0
  if (string.sub(entity.name, 17, 17) == "-") then
    lvl = (string.byte(entity.name, 18) - 48)
  end
  if (lvl == count) then return end

  local modrequest = nil
  local proxies = entity.surface.find_entities_filtered{area=bound,
      type = "item-request-proxy"}
  for _,proxy in pairs(proxies) do
	  if (proxy.valid and (proxy.proxy_target == entity) and
	       (proxy.item_requests ~= nil)) then
	    local found = false
	    modrequest = {}
	    for _, req in pairs(proxy.insert_plan) do
	      table.insert(modrequest, {id = table.deepcopy(req.id), items = table.deepcopy(req.items)})
        found = true
      end
	    if (not found) then
	      modrequest = nil
	    end
	    proxy.destroy()
	    break
	  end
  end

  local newname = "nullius-beacon-"..tier
  if ((count >= 1) and (count <= 4)) then
    newname = newname.."-"..count
  end
  local was_deconstruct = entity.to_be_deconstructed()
  local oldforce = entity.force

  local was_upgrade = nil
  if (entity.to_be_upgraded() and (oldforce ~= nil)) then
    was_upgrade = entity.get_upgrade_target()
  end

  storage.nullius_in_beacon_replace = true
  local newentity = entity.surface.create_entity{name = newname,
      force = oldforce, position = entity.position, spill = false,
	  fast_replace = true, create_build_effect_smoke = false}
  storage.nullius_in_beacon_replace = nil

  if (newentity == nil) then return end
  if (was_deconstruct and (oldforce ~= nil)) then
    newentity.order_deconstruction(oldforce)
  end
  if (was_upgrade ~= nil) then
    newentity.order_upgrade{force=oldforce, target=was_upgrade}
  end

  if (modrequest ~= nil) then
    newentity.surface.create_entity{name = "item-request-proxy",
        force = newentity.force, position = newentity.position,
	    create_build_effect_smoke = false, target = newentity,
	    modules = modrequest}
  end
end

function update_small_beacons(pos, surface)
  local bound = {{(pos.x - 14), (pos.y - 14)}, {(pos.x + 14), (pos.y + 14)}}
  local beacons = surface.find_entities_filtered{area=bound, type="beacon"}
  for _,beacon in pairs(beacons) do
    if (beacon.valid) then update_small_beacon(beacon) end
  end
end


function create_collision_box(surface, pos, force, box_name, 
    xoffs, yoffs, xsz, ysz, layer)
  local pos = {x = (pos.x + xoffs), y = (pos.y + yoffs)}
  local collision = surface.create_entity{name = box_name, force = force,
      position = pos, create_build_effect_smoke = false}
  collision.destructible = false
  collision.minable_flag = false
  return collision
end

local function create_interference(entity, fields, dir, xoffs, yoffs, xsz, ysz)
  local ret = create_collision_box(entity.surface, entity.position,
      entity.force, "nullius-beacon-interference-"..dir,
	  xoffs, yoffs, xsz, ysz, "layer-42")
  storage.nullius_interference_fields[ret.unit_number] = entity.unit_number
  fields[ret.unit_number] = ret
end


function build_large_beacon(entity)
  if (storage.nullius_beacons == nil) then
    storage.nullius_beacons = { }
	storage.nullius_interference_fields = { }
  end

  local entry = {
    position = entity.position,
	surface = entity.surface,
	interference = { }
  }
  create_interference(entity, entry.interference, "horizontal", 6, -8, 8, 6)
  create_interference(entity, entry.interference, "horizontal", -6, 8, 8, 6)
  create_interference(entity, entry.interference, "vertical", 8, 6, 6, 8)
  create_interference(entity, entry.interference, "vertical", -8, -6, 6, 8)

  storage.nullius_beacons[entity.unit_number] = entry
  script.register_on_object_destroyed(entity)
  update_small_beacons(entity.position, entity.surface)
end

function build_beacon(entity)
  if (storage.nullius_in_beacon_replace ~= nil) then return end
  if (string.sub(entity.name, 9, 21) == "large-beacon-") then
    build_large_beacon(entity)
  elseif (storage.nullius_interference_fields ~= nil) then
    update_small_beacon(entity)
  end
end

function remove_beacon(unit)
  if (storage.nullius_beacons == nil) then return false end
  local entry = storage.nullius_beacons[unit]
  if (entry == nil) then return false end
  storage.nullius_beacons[unit] = nil
  for id, field in pairs(entry.interference) do
    storage.nullius_interference_fields[id] = nil
    if field.valid then field.destroy() end
  end
  if entry.surface.valid then update_small_beacons(entry.position, entry.surface) end
  return true
end
