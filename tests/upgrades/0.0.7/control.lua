-- given: released Volcanic Alkali Processing research, a hydro plant set to volcanic
-- causticization, a chemical plant set to volcanic saline and a medium furnace set to
-- gypsum decomposition, a large beacon, two probe landings, a force without alkali research,
-- ordinary research for planet-only recipes with and without the planet research before the
-- new planet research, and Biology 2, Botany 1, Zoology 1, Botany 2, Biochemistry 5,
-- Zoology 2 and Zoology 3 research.
-- act: save, then load and reload with the candidate mod; reset technology effects.
-- expect: the research and recipes carry over under their common names, every machine
-- keeps its recipe, beacon fields keep their owners, both probe bodies survive the upgrade,
-- and the unresearched force gains nothing. Planet research follows the planet's own research:
-- the force with it keeps every moved recipe, the force without it loses them. The force with
-- Biology 2, Botany 1, Zoology 1, Botany 2, Biochemistry 5, Zoology 2 and Zoology 3 gains
-- their Gleba line recipes; the unresearched force does not.
script.on_init(function() remote.call("release-upgrade", "seed") end)
script.on_nth_tick(1, function()
  remote.call("release-upgrade", "verify")
  if game.tick == 1 then game.auto_save("release-upgraded") end
end)
