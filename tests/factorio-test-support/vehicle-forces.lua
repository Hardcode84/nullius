local cases = require("__nullius-star__/scenarios/vehicle-forces/fixture")
for _, case in ipairs(cases) do
  local car = table.deepcopy(data.raw.car[case.name])
  car.name = "factorio-test-reference-" .. case.name
  car.minable = nil
  car.braking_force = nil
  car.friction_force = nil
  car.braking_force = case.force
  car.friction_force = case.friction
  data:extend({car})
end
