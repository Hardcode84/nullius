-- A silo mode without an electric source has no drain, so its usage includes
-- the electric silo's drain.
return function(silo, base)
  local drain = util.parse_energy(assert(base.energy_source.drain, "Silo has no drain: " .. base.name))
  for _, field in ipairs({"energy_usage", "active_energy_usage"}) do
    silo[field] = tostring((util.parse_energy(base[field]) + drain) * 60) .. "W"
  end
end
