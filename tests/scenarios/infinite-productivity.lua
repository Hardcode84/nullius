-- Infinite recipe-productivity research stepped one level at a time, and tier 1 flotation
-- cell bioreactors on Nauvis that run one craft each.
local productivity = {}
local GOOP = "nullius-nutrient-goop"
local CHECKED_LEVELS = 3

-- Checks that a planet-pack sink takes only its pack.
function productivity.check_pack(check, technology, pack)
  local ingredients = technology.prototype.research_unit_ingredients
  check(#ingredients == 1 and ingredients[1].name == pack, technology.name .. " takes other packs than " .. pack)
end

-- Checks the level a technology has just reached: for the first levels, the pack count of
-- the next level and the bonus on each target. Returns true once it has the given number of
-- levels; otherwise queues the next level and returns false.
function productivity.step(check, technology, targets, levels)
  local force = technology.force
  local done = technology.level - 1
  if done <= CHECKED_LEVELS then
    -- Planet-pack sinks cost 100*L^2 packs.
    check(technology.research_unit_count == 100 * technology.level ^ 2,
      technology.name .. " level " .. technology.level .. " costs " .. technology.research_unit_count)
    for _, name in ipairs(targets) do
      local bonus = force.recipes[name].productivity_bonus
      check(math.abs(bonus - 0.01 * done) < 1e-9, name .. " has productivity " .. bonus .. " after " .. done .. " levels")
    end
  end
  if done == levels then return true end
  check(force.add_research(technology), "refused " .. technology.name .. " level " .. technology.level)
  force.research_progress = 1
  return false
end

-- Places one tier 1 flotation cell bioreactor per recipe on cleared Nauvis ground, each
-- loaded with one craft and its fuel. Returns the bioreactors by recipe.
function productivity.bioreactors(check, recipes)
  local surface = game.surfaces.nauvis
  surface.request_to_generate_chunks({0, 0}, 2)
  surface.force_generate_chunk_requests()
  for _, e in pairs(surface.find_entities_filtered{area = {{-20, -20}, {20, 20}}}) do
    if e.type ~= "character" then e.destroy() end
  end
  local tiles = {}
  for x = -20, 20 do for y = -20, 20 do tiles[#tiles + 1] = {name = "landfill", position = {x, y}} end end
  surface.set_tiles(tiles)
  local reactors = {}
  for index, name in ipairs(recipes) do
    local position = {10 * index - 15, 0}
    local cell = assert(surface.create_entity{name = "nullius-flotation-cell-1", position = position, force = "player"})
    check(remote.call("nullius-test-transitions", "execute", cell), "no bioreactor mode on Nauvis")
    local reactor = assert(surface.find_entity("nullius-flotation-cell-1-bioreactor", position), "bioreactor missing")
    reactor.set_recipe(name)
    reactor.get_fuel_inventory().insert{name = GOOP, count = 5}
    for _, ingredient in pairs(prototypes.recipe[name].ingredients) do
      local loaded = ingredient.type == "fluid"
        and reactor.insert_fluid{name = ingredient.name, amount = ingredient.amount}
        or reactor.insert{name = ingredient.name, count = ingredient.amount}
      check(loaded == ingredient.amount, name .. " bioreactor refused " .. ingredient.name)
    end
    reactors[name] = reactor
  end
  return reactors
end

-- True while a bioreactor has not finished its craft and one bonus craft.
function productivity.pending(reactors)
  for _, reactor in pairs(reactors) do
    if reactor.products_finished < 2 then return true end
  end
  return false
end

-- Checks that each bioreactor finished exactly one craft and one bonus craft, and that the
-- bonus craft repeated a product only when repeated(product name) is true.
function productivity.verify_bonus_craft(check, reactors, repeated)
  for name, reactor in pairs(reactors) do
    check(reactor.products_finished == 2, name .. " finished " .. reactor.products_finished .. " crafts")
    for _, product in pairs(prototypes.recipe[name].products) do
      local made = reactor.get_output_inventory().get_item_count(product.name)
      local expected = (repeated(product.name) and 2 or 1) * product.amount
      check(made == expected, name .. " made " .. made .. " " .. product.name .. ", expected " .. expected)
    end
  end
end

return productivity
