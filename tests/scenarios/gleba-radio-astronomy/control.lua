-- given: a force with Nutrient Technology, Biogeochemistry and Astronomy; declared goop, hydrogen, blank media
--   and Gleba recordings; gleba-astronomy-closure.args proves the dish, correlator, media and
--   recordings close on Gleba at Gleba Radio Astronomy without electricity.
-- place: an ordinary radio dish and correlator on cleared Gleba ground, each switched to its
--   nutrient mode, and a pipe of hydrogen at the dish's port.
-- act: research Gleba Radio Astronomy; record twenty Gleba recordings in the dish and correlate
--   twenty recordings in the correlator.
-- run: 1500 ticks.
-- expect: the nutrient dish replaces the ordinary one with one field set and no recording
--   before the research; the research selects the Gleba recording and locks it. Twenty
--   recordings take twenty blanks and twenty hydrogen on goop alone; the single-recording
--   correlation makes one astronomy pack and returns twenty blanks.
local CASE = 'gleba-radio-astronomy'
local spec = require('__nullius-star__/shared/astronomy')
local inventory_api = require('__nullius-star__/scenarios/inventory-api')
local RECORDING, BLANK = spec.recording('gleba'), 'nullius-blank-recording-module'
local GOOP = 'nullius-nutrient-goop'
local FIELDS = {spec.field_prefix .. 'horizontal', spec.field_prefix .. 'vertical'}
local function check(ok, msg)
  storage.assertions = storage.assertions + 1
  if not ok then storage.failures[#storage.failures + 1] = msg end
end

-- Builds an ordinary machine and switches it to its nutrient mode.
local function nutrient(surface, name, position, force)
  local base = assert(surface.create_entity{name = name, position = position, force = force, raise_built = true})
  check(remote.call('nullius-test-transitions', 'execute', base), 'no nutrient mode for ' .. name)
  local machine = surface.find_entity(name .. '-nutrient', position)
  check(machine ~= nil, 'missing ' .. name .. '-nutrient')
  check(machine.get_fuel_inventory().insert{name = GOOP, count = 20} == 20, name .. ' refused goop')
  return machine
end

script.on_init(function() storage.assertions, storage.failures = 0, {} end)

script.on_nth_tick(1, function(event)
  if event.tick == 0 then return end
  script.on_nth_tick(1, nil)
  local surface = game.planets['nullius-gleba'].create_surface()
  surface.request_to_generate_chunks({0, 0}, 3)
  surface.force_generate_chunk_requests()
  for _, e in pairs(surface.find_entities{{-60, -40}, {60, 40}}) do
    if e.type ~= 'character' then e.destroy() end
  end
  local tiles = {}
  for x = -60, 60 do for y = -40, 40 do tiles[#tiles + 1] = {name = 'highland-dark-rock', position = {x, y}} end end
  surface.set_tiles(tiles)
  local force = game.forces.player
  force.technologies['nullius-nutrient-technology'].researched = true
  force.technologies['nullius-biogeochemistry'].researched = true
  force.technologies['nullius-astronomy'].researched = true
  local research = force.technologies[spec.research('gleba')]
  check(not research.researched, 'Gleba Radio Astronomy researched with Astronomy')

  local dish = nutrient(surface, spec.dishes[1], {0, 0}, force)
  check(dish.name == spec.dishes[3], 'the nutrient dish is not the registered Gleba dish')
  check(surface.count_entities_filtered{name = spec.dishes[1]} == 0, 'ordinary dish left behind')
  check(surface.count_entities_filtered{name = FIELDS} == 4, 'nutrient dish has ' ..
    surface.count_entities_filtered{name = FIELDS} .. ' fields')
  check(dish.get_recipe() == nil and dish.recipe_locked, 'dish records before Gleba Radio Astronomy')
  research.researched = true
  check(dish.get_recipe() and dish.get_recipe().name == RECORDING and dish.recipe_locked,
    'research did not select the Gleba recording')
  check(dish.insert{name = BLANK, count = 20} == 20, 'dish refused blanks')
  -- The dish's fluid box holds a few crafts; a pipe at its hydrogen port holds the rest.
  local pipe = assert(surface.create_entity{name = 'pipe', position = {-1, -3}, force = force})
  check(pipe.insert_fluid{name = 'nullius-hydrogen', amount = 20} == 20, 'pipe refused hydrogen')

  local correlator = nutrient(surface, 'nullius-correlator', {30, 0}, force)
  correlator.set_recipe('nullius-correlate-gleba')
  check(correlator.insert{name = RECORDING, count = 20} == 20, 'correlator refused recordings')
  storage.dish, storage.correlator, storage.pipe = dish, correlator, pipe
end)

script.on_nth_tick(1500, function(event)
  if event.tick == 0 then return end
  script.on_nth_tick(1500, nil)
  local dish, correlator = storage.dish, storage.correlator
  check(dish.products_finished == 20, 'dish made ' .. dish.products_finished .. ' recordings')
  check(dish.get_output_inventory().get_item_count(RECORDING) == 20, 'recordings missing from the dish')
  check(dish.get_inventory(inventory_api.crafting_input).get_item_count(BLANK) == 0, 'blanks left in the dish')
  local hydrogen = storage.dish.get_fluid_count('nullius-hydrogen') + storage.pipe.get_fluid_count('nullius-hydrogen')
  check(hydrogen < 1e-6, hydrogen .. ' hydrogen left')
  check(correlator.products_finished == 1, 'correlator made ' .. correlator.products_finished .. ' batches')
  local output = correlator.get_output_inventory()
  check(output.get_item_count('nullius-astronomy-pack') == 1, 'correlation made no astronomy pack')
  check(output.get_item_count(BLANK) == 20, 'correlation returned ' .. output.get_item_count(BLANK) .. ' blanks')
  local failed = #storage.failures > 0
  helpers.write_file('factorio-tests/' .. CASE .. '.json', helpers.table_to_json{schema = 1, case = CASE,
    status = failed and 'fail' or 'pass', failure_count = #storage.failures, failures = storage.failures,
    assertions = storage.assertions, tick = event.tick, factorio_version = script.active_mods.base}, false)
  if failed then error(helpers.table_to_json(storage.failures)) end
end)
