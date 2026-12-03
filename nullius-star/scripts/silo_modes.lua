-- Operating-mode switches for the rocket silo, shared by every planet mode.
local silo_modes = {}

-- A ghost has no silo state. A built silo switches only between rockets: the
-- rocket needs one part, so building_rocket means no part and no rocket yet.
function silo_modes.gate(entity)
  if entity.type == "entity-ghost" then return true end
  local allowed =
    entity.rocket_silo_status == defines.rocket_silo_status.building_rocket and
    entity.rocket == nil
  if not allowed then
    rendering.draw_text{surface=entity.surface, target=entity.position,
      text={"nullius-silo.switch-blocked"},
      color={1, 0.6, 0.2}, time_to_live=120, alignment="center"}
  end
  return allowed
end

-- Fast replacement drops automatic orbit sending and the finished count;
-- experiment-pneumatic-silo measures it. replace builds the new mode.
function silo_modes.replace(entity, replace)
  if entity.type == "entity-ghost" then return replace() end
  local automatic = entity.send_to_orbit_automatically
  local finished = entity.products_finished
  local replacement = replace()
  replacement.send_to_orbit_automatically = automatic
  replacement.products_finished = finished
  return replacement
end

return silo_modes
