-- given: five batches of each declared fluid and 42 void-powered executors; two batches
--   for a shipped chimney, outfall and turbine vent
-- place: one executor per recipe, eight tiles apart on an empty surface; the shipped
--   disposal machines beside them
-- connect: one finite fluid buffer and a void-powered pump to each executor input; the
--   shipped machines receive their batches in their own input fluidbox
-- act: select each executor recipe and insert its five input batches; the shipped machines
--   select their recipe from the fluid
-- run: 2000 ticks
-- expect: recipes without results; five crafts per executor, two per shipped machine, all
--   fluid consumed, no output items, and no output slot on the shipped machines
local cases = require("__nullius-star__/scenarios/void-products/fixture")
local fluid_api = require("__nullius-star__/scenarios/fluid-api")
local modern = require("__nullius-star__/factorio-version").is_2_1
local SHIPPED = {
  {entity="nullius-chimney-1", recipe="nullius-void-air"},
  {entity="nullius-outfall-1", recipe="nullius-void-water"},
  {entity="nullius-turbine-vent-1", recipe="nullius-void-energy"},
}
local assertions = 0
local function check(ok, message)
  assertions = assertions + 1
  assert(ok, message)
end
script.on_nth_tick(1, function()
  script.on_nth_tick(1, nil)
  local surface = game.create_surface("void-products-test", {width=128,height=96,autoplace_controls={}})
  surface.request_to_generate_chunks({0,0},3)
  surface.force_generate_chunk_requests()
  for _, entity in pairs(surface.find_entities()) do entity.destroy() end
  storage.rows = {}
  for i, case in ipairs(cases) do
    local recipe = prototypes.recipe[case.name]
    local categories=modern and recipe.categories or {recipe.category}
    check(#categories==1 and categories[1]==case.category,case.name .. " exact category")
    check(recipe.energy == case.seconds, case.name .. " craft time")
    check(#recipe.ingredients == 1 and recipe.ingredients[1].name == case.fluid
      and recipe.ingredients[1].amount == case.amount, case.name .. " input")
    check(#recipe.products == 0, case.name .. " has no result")
    local machine = surface.create_entity{name="factorio-test-void-products",
      position={((i-1)%8)*8-32, math.floor((i-1)/8)*8-24}, force="player"}
    check(machine ~= nil, case.name .. " placed")
    game.forces.player.recipes[case.name].enabled = true
    machine.set_recipe(case.name)
    check(machine.get_recipe().name == case.name, case.name .. " selected")
    local pump = surface.create_entity{name="factorio-test-void-pump",
      position={machine.position.x,machine.position.y-2.5}, direction=defines.direction.south, force="player"}
    check(pump ~= nil, case.name .. " pump placed")
    local buffer = surface.create_entity{name="factorio-test-void-buffer",
      position={machine.position.x, machine.position.y-4}, force="player"}
    check(buffer ~= nil, case.name .. " buffer placed")
    fluid_api.set(buffer, 1, {name=case.fluid, amount=5*case.amount,
      temperature=prototypes.fluid[case.fluid].default_temperature})
    check(fluid_api.get(buffer,1).amount == 5*case.amount, case.name .. " input stock")
    storage.rows[i] = {machine=machine,buffer=buffer,pump=pump}
  end
  storage.shipped = {}
  for i, row in ipairs(SHIPPED) do
    local fluid = prototypes.recipe[row.recipe].ingredients[1]
    local machine = surface.create_entity{name=row.entity, position={(i-1)*8-32, 24}, force="player"}
    check(machine ~= nil, row.entity .. " placed")
    check(#machine.get_output_inventory() == 0, row.entity .. " has no output slot")
    fluid_api.set(machine, 1, {name=fluid.name, amount=2*fluid.amount,
      temperature=prototypes.fluid[fluid.name].default_temperature})
    check(fluid_api.get(machine,1).amount == 2*fluid.amount, row.entity .. " input stock")
    storage.shipped[i] = machine
  end
  storage.assertions = assertions
end)
script.on_nth_tick(2000, function(event)
  if event.tick == 0 then return end
  script.on_nth_tick(2000, nil)
  assertions = storage.assertions
  for i, case in ipairs(cases) do
    local machine = storage.rows[i].machine
    check(machine.products_finished == 5, case.name .. " five crafts: " .. machine.products_finished .. " " .. helpers.table_to_json({
      input=fluid_api.get(machine,1),buffer=fluid_api.get(storage.rows[i].buffer,1),
      pump=fluid_api.get(storage.rows[i].pump,1),progress=machine.crafting_progress,status=machine.status}))
    check(fluid_api.get(machine,1) == nil, case.name .. " all input consumed")
    check(fluid_api.get(storage.rows[i].buffer,1) == nil, case.name .. " buffer empty")
    for index=1,fluid_api.count(storage.rows[i].pump) do
      check(fluid_api.get(storage.rows[i].pump,index) == nil, case.name .. " pump empty")
    end
    check(machine.get_output_inventory().is_empty(), case.name .. " no output items")
  end
  for i, row in ipairs(SHIPPED) do
    local machine = storage.shipped[i]
    check(machine.products_finished == 2, row.entity .. " two crafts: " .. machine.products_finished)
    check(fluid_api.get(machine,1) == nil, row.entity .. " all input consumed")
  end
  helpers.write_file("factorio-tests/void-products.json", helpers.table_to_json({
    schema=1,case="void-products",status="pass",factorio_version=script.active_mods.base,
    tick=game.tick,assertions=assertions,recipes=#cases,crafts=5*#cases+2*#SHIPPED,failure_count=0,failures={}
  }),false)
end)
