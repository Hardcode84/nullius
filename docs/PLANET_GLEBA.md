# Gleba design

## Design references

| Fact | Authority |
|---|---|
| Planet mechanics and constraints | This document |
| Shared progression, cargo, nuclear, and endgame | [Space Age brainstorm](SPACE_AGE_BRAINSTORM.md) |
| Probe access research | [Nauvis design](PLANET_NAUVIS.md) |
| Machine-mode precedents | [Vulcanus machine modes](PLANET_VULCANUS.md#machine-modes) and [Fulgora mode switching](PLANET_FULGORA.md#mode-switching) |
| Base biology chain | `nullius-star/prototypes/item/biology.lua` and its technologies |

## Role

```yaml
planet_role: geomicrobiology and the origin of all biology
setting: primordial world with native microbial mats; no plants, animals, or ruins
atmosphere: nitrogen and hydrogen sulfide; no oxygen or carbon dioxide
primary_resource: oxidized crust consumed by native bacteria
initial_access: wild microbial mats on weathered rock
power: none electric; machines burn nutrient goop
energy_source: chemosynthesis of hydrogen sulfide with ferric rock
surface_water: none usable for industry
local_water: released by sulfiding oxide rock
carbon: carbonate rock only; the scarce resource
metals: bioleached from rock; iron cheap, aluminum dear, no copper
local_progression: local science through Orbital Construction and a return cargo flight
planet_pack: biochemistry pack; no new science pack
research_branch: the whole biology tree, parallel to the main tree
pre_cargo_global_reward: bioreactor chemical plants, hydro plants and flotation cells
exports: wild culture, genomes and progenitors, uranium, sulfur compounds, iron
imports: carbon-rich materials, copper, aluminum
```

## Decisions

| Question | Decision |
|---|---|
| Biology before nanotechnology | Native wild strains exist on Gleba; culturing them needs no genome, nanofabricator, or Biochemistry 1 |
| Science packs | No new pack. The 7 existing biology packs are Gleba's research; the biochemistry pack is its planet pack from probe access |
| Biology tree | A separate branch rooted at Gleba access, parallel to the main tree; see [Biology branch](#biology-branch) |
| Where biology runs | Biology recipes have no surface condition. Life starts only from Gleba wild culture, so other planets run biology once cargo delivers it; see [Seeds](#seeds) |
| Electricity | None on Gleba. Machines burn nutrient goop, as Vulcanus machines burn volcanic gas |
| Global machine reward | Bioreactor chemical plants, hydro plants and flotation cells, families [Fulgora](PLANET_FULGORA.md#overcharged-assemblers) reserves for other planets |
| Metals | Bioleaching of local rock; no ore deposits |
| Production decline | Comes from carbon and rock mass balance, not a loss factor; see [Carbon](#carbon) |
| Random breeding | Probabilistic recipes never carry a closure; see [Randomness rule](#randomness-rule) |
| Radio array | Gleba joins; see [Radio astronomy](#radio-astronomy) |
| First research | Probe research only opens the destination. Nutrient Technology, researched on Nauvis after the probe, Geology 2 and Alkali Processing, unlocks the landing recipes, nutrient mode and bioreactor tier 1, as Pneumatic Technology and Primitive Filtration do. Biogeochemistry, researched on Gleba from the first biochemistry packs, unlocks the local water, acid, gas and polymer chemistry |
| Boxed recipes | None at landing. Bulk Biogeochemistry, after Biogeochemistry and Mass Production 7, unlocks boxed geology and climatology assays from boxed local materials; the other packs use their ordinary boxed recipes |
| Contaminants | Useless living strains that must be destroyed; see [Contaminants](#contaminants) |
| Bioreactors | Tier 1 arrives with Nutrient Technology, as the other planets' first improved tier arrives with their access research. For chemical plants, hydro plants and flotation cells the bioreactor is also the Gleba mode, so every machine has two modes on Gleba. Tier 1 burns no more goop than a nutrient machine, so the bootstrap runs in bioreactors; higher tiers trade steep goop use for productivity |

## Environmental constraints

| Constraint | Consequence |
|---|---|
| Hydrogen sulfide atmosphere | New surface property `nullius-hydrogen-sulfide`, default 0, positive on Gleba only. Mat culture and Gleba air separation require it above 0. Separation yields hydrogen sulfide as a fluid without a barrel, so the sulfide recipes that take it run only on Gleba |
| No electricity | Generators, solar panels, wind turbines, and accumulators cannot be placed on Gleba; electric-only machines have no power source. [Pneumatic machines](PLANET_VULCANUS.md#machine-modes) are Vulcanus-only |
| No oxygen | Nothing combusts; oxygen is a chemistry input only |
| Oxidants poison the mats | Gleba cannot vent oxygen or sulfur dioxide; void recipes for both require `nullius-hydrogen-sulfide` at 0. Gleba itself is never terraformed: removing the hydrogen sulfide or adding oxygen would kill the mats its economy runs on |
| No carbon dioxide | Carbon comes from carbonate rock through acid neutralization |
| No usable surface water | No offshore pumps or water wells; water comes from rock sulfidation and biomass dewatering |
| No seawater or breathable air | Nutrient air filters draw Gleba air, a separate fluid, instead of ordinary air. Distillery separation of Gleba air yields its components, as each planet separates its own air. A second separation, unlocked by Gleba Argon after Air Separation 2, also draws off residual gas, which the ordinary residual and trace separations turn into argon and helium. Cars and trucks take nitrogen, not air, so they are built locally. Biology recipes that take seawater, air, or bulk wastewater need contained variants on Gleba; see [Contained culture](#contained-culture) |
| Thick haze | Low `solar-power`; light limits phototrophs |
| No ore deposits | Metals come from leach liquors |
| No copper | Gleba rock carries no copper; Fulgora stays the sole primary copper source |
| No circuit network | Combinators need electricity, as on Vulcanus |

## Core loop

```
reduced atmosphere (H2S)  +  oxidized crust (ferric oxide, sulfate, carbonate, silicate)
          |                              |
          +---- native bacteria ---------+
                     |
                     +-- energy:  chemosynthesis stores sulfide-ferric energy in goop biomass
                     +-- acid:    sulfur oxidation makes sulfuric acid liquor
                     +-- metals:  acid liquor dissolves iron, aluminum, uranium
                     +-- carbon:  acid neutralized on carbonate releases CO2 for fixation
                     +-- water:   ferric oxide + H2S -> iron sulfide + water
                     +-- hydrogen: H2S -> hydrogen + sulfur; sulfur oxidizes to acid
                     +-- waste:   gypsum, iron sulfide, silica residue, digestate

rock + culture -> fixation -> goop -> machines -> digestate -> recycling -> goop
dead culture -> culture sludge -> digestion -> digestate
```

Rock is the energy source, ore, carbon source, and water source at once. Goop
carries the energy; its carbon circulates through digestate. Scale is bounded by
rock throughput.

## Resource model

The wreck lies between a small ferric rock outcrop and a microbial mat. Farther from the landing, both resources occur in scattered clumps with bare ground between them. Each resource has its own map control: frequency and size shape the outer clumps, richness sets the yield of every patch, and the landing patches always generate.

### Rock

| Rule | Value |
|---|---|
| Form | Rock resource patches mined by nutrient-mode miners; infinite, as Vulcanus lava and Fulgora vents |
| Crushing | Crushed Gleba rock feeds leaching; crushing reuses the crusher |
| Composition | Ferric oxide, sulfate, carbonate, silicate, soluble mineral salts and trace uranium. The rock contains no copper |
| Residue | Silica sand and mineral dust from leached rock |

### Microbial mats

| Rule | Value |
|---|---|
| Role | The only source of wild culture, and so of all life in the game |
| Form | Infinite solid resource. One extraction yields one mat sample. Both resource patches keep their initial yield. |
| Manual recipe | Harvest renewable mat samples by hand. Nutrient Technology unlocks a slow handcraft that takes only mat samples and produces wild culture and nutrient goop. |
| Spoilage | Wild culture spoils into culture sludge, which digests into digestate |

### Strains

Strain Isolation enriches five native strains from wild culture on selective inputs.
Wild culture keeps its bootstrap recipes; each strain runs its specialty better.

| Strain | Real basis | Metabolism on Gleba | Industrial use | Lineage role |
|---|---|---|---|---|
| Sulfur oxidizer | *Acidithiobacillus* | Oxidizes sulfur and sulfide with ferric iron or oxygen; fixes CO2 | Chemosynthetic goop with more goop per rock than wild culture; acid liquor and rock leaching; aerobic sulfur oxidation, the unbounded oxygen sink; uranium leaching | Screened into the selected chemosynthetic strain |
| Iron reducer | *Geobacter* | Reduces ferric iron and dissolved metals on goop | Iron oxide by magnetite biomineralization; iron liquor conditioning; the uranium-reducing culture for mission goal 11 | None |
| Sulfate reducer | *Desulfovibrio* | Reduces sulfate to sulfide on goop | Turns gypsum into hydrogen sulfide, limestone, carbon dioxide and water; precipitates metals from liquor as sulfides | None |
| Purple phototroph | Purple bacteria | Fixes CO2 with light and H2S; makes sulfur, not oxygen | Light-limited goop from carbon dioxide without ferric rock | Mitochondrial symbiont; parent of cyanobacteria |
| Methanogen | Methanogenic archaea | Makes methane from hydrogen and CO2 | Methane, Gleba's hydrocarbon feedstock | Eukaryotic host |

| Grade | Source | Rule |
|---|---|---|
| Wild | Mat culture | Deterministic, slow, short spoil time |
| Domesticated | Serial passage of wild culture | Deterministic floor recipe |
| Enriched | A native strain grown from wild culture on its selective inputs | Probabilistic; fresh stock; see [Breeding](#breeding) |
| Selected | Screening of a strain or a living line | Probabilistic improved grade; see [Breeding](#breeding) |
| Engineered | Genomes and progenitors from sequenced wild culture in nutrient nanofabricators | Deterministic floor of every transition; see [Living lines](#living-lines) |

### Carbon

| Rule | Value |
|---|---|
| Source | Carbonate rock neutralizing acid liquor releases CO2; chemosynthesis and phototrophs fix it |
| Circulation | Goop burned in machines leaves digestate. Recycling returns digestate to goop with a fixed carbon loss; fixation adds new carbon from rock |
| Sinks | The digestate loss, methane, exported organics, plastics, spoilage to sludge, biology packs |
| Decline | Every loop exports carbon, so it needs fresh rock. No loop returns more carbon than it receives |
| Pressure | Energy, materials, and biology research share one carbon pool. Acid neutralization is mandatory waste handling and the carbon supply |

### Water and oxygen

| Fluid | Source | Constraint |
|---|---|---|
| Water | Sulfiding ferric oxide; sulfate reduction of gypsum; biomass dewatering | Low and tied to rock and gypsum throughput |
| Hydrogen sulfide | Gleba air separation in a nutrient distillery | No barrel; never leaves Gleba. Vents like Gleba air |
| Residual gas | The second Gleba air separation, from Gleba Argon | The only local argon and helium; vents like Gleba air |
| Hydrogen | H2S splitting in chemical plant bioreactors | Abundant and the only hydrogen without electricity; it feeds the ordinary hydrogen chemistry. Sulfur coproduct |
| Ammonia | Nitrogen fixation on goop in flotation cell bioreactors | No hydrogen or compressor; feeds the chemical pack and the ordinary nitrogen chemistry |
| Oxygen | Gypsum decomposition; phototroph lines | Chemistry and contained-culture input only; cannot be vented. Aerobic sulfur oxidation is the unbounded sink |

### Metals

| Metal | Route | Cost driver |
|---|---|---|
| Iron | Ferric concentrate and spent iron sulfide reduced with goop in nutrient furnaces | Cheap: rock and goop are abundant |
| Aluminum | Bacteria leach aluminum hydroxide out of leach residue with organic acids made from goop; the ordinary alumina, smelting and casting recipes follow | Dear: the leaching and the smelting graphite both cost fixed carbon; post-cargo import replaces it |
| Silicon | Silica residue | Cheap byproduct |
| Calcium | Gypsum from neutralization | Byproduct |
| Uranium | Uranyl sulfate liquor to yellowcake, as [Fission branch](SPACE_AGE_BRAINSTORM.md#fission-branch) | Trace; bulk needs scale |
| Copper, titanium | None | Import |

No electrowinning or electrolysis: electrolyzers stay electric only.

### Salt, chlorine and alkali

Gleba makes chlorine, sodium hydroxide and metallic sodium from rock salts without electrolysis.
Only culture steps are Gleba-only. The chemistry is common and ordinary research
unlocks it on every planet.

| Product | Route | Research |
|---|---|---|
| Salt and soda ash | Washing salt and natron out of leach residue leaves sand | Sodium Processing; on Gleba, Biogeochemistry |
| Hydrogen chloride | Salt and acid liquor give hydrochloric acid; stripping drives off the gas. The sodium sulfate is a byproduct for glass, textiles and pulping | Sulfur Processing 2; on Gleba, Biogeochemistry |
| Chlorine | Deacon process with gypsum oxygen | Sulfur Processing 2 |
| Sodium hydroxide | Causticization of soda ash with gypsum lime; the limestone burns back to lime in a nutrient medium furnace | Alkali Processing and Limestone Processing 1, both before Nutrient Technology |
| Boxed sodium hydroxide | Causticization from boxed soda ash and lime, the only boxed route without electrolysis | Bulk Alkali Processing, after Alkali Processing and Mass Production 5 |
| Metallic sodium | Carbothermic reduction of soda ash with digestate graphite and refractory brick in a nutrient medium furnace; the route is global, and Vulcanus runs it in its radiators | Sodium Processing |
| Boxed metallic sodium | Carbothermic reduction from boxed soda ash, graphite and refractory brick in a nutrient large furnace | Bulk Alkali Processing |

The wash yields chlorine and sodium hydroxide feedstock in a fixed proportion.

## Byproducts

| Byproduct | Handling |
|---|---|
| Acid liquor | No void on Gleba; neutralize on carbonate, which yields gypsum and CO2 |
| Oxygen | No void on Gleba; animal lines, chemistry and aerobic sulfur oxidation consume it |
| Sulfur dioxide | No void on Gleba; H2S reduces it onto iron as iron sulfide |
| Sulfur | Carried as iron sulfide: sulfidation, acid liquor and sulfur dioxide reduction leave it, and the furnace smelts it back to iron. H2S splitting deposits elemental sulfur; sulfur oxidizers turn it into acid on ferric iron. Phototrophs add elemental sulfur later |
| Gypsum, iron sulfide | Solid waste; decomposition or disposal recipes |
| Digestate | Recycled into goop on Gleba. Each recycling batch consumes more digestate than its goop later leaves, so enough recyclers always clear it. Dissolved into sludge only off Gleba, so sludge filtration cannot turn Gleba fuel waste into minerals |
| Contaminants | Probabilistic product of enrichment and breeding, and spoiled strains; sterilized without a product; see [Contaminants](#contaminants) |
| Dead culture | Spoils into culture sludge; a flotation cell digests the sludge into digestate |

## Nutrient goop

| Rule | Value |
|---|---|
| Fuel category | Custom `nullius-nutrient`. Only nutrient and bioreactor modes burn it; ordinary burners reject it |
| Burnt result | Digestate |
| Spoilage | Goop spoils into digestate, so stockpiles go stale and supply must be steady |
| Gleba routes | Fixation from crushed rock and wild culture. Recycling of digestate with crushed rock and wild culture |
| Energy return | Fixation returns several times the fuel that its mining, crushing, culture and plant burn; recycling returns more. Rock, culture and machine count bound the output |
| Fuel slots | Goop that spoils in a fuel slot moves to free burnt-result space as digestate. With a full burnt-result slot the digestate stays in the fuel slot and blocks it until a player or inserter removes it |
| Nauvis route | Single-cell protein from ordinary organic chemistry, as the ICI Pruteen process made from methanol and ammonia. A protein feedstock, not a living culture, so it needs no wild culture. It closes on Nauvis at the research that unlocks it |
| Fulgora route | Hydrocarbons and ammonia |
| Vulcanus | No route; Vulcanus has thermal machines |
| Energy bound | On Nauvis and Fulgora, goop fuel value per craft is below the fuel value of its organic inputs, so goop never generates net energy |

The recycling carbon loss is a design value in the recipe.

## Machine modes

| Family | Mode | Surface | Bonus | Fuel |
|---|---|---|---|---|
| The Vulcanus pneumatic list except the bioreactor families: assemblers, boxers, barrel pumps, filters, distilleries, compressors, labs, extractors, pumps, inserters, miners | Nutrient | Gleba | None | Goop |
| Nanofabricators | Nutrient | Gleba | None | Goop; needed by genome and progenitor recipes |
| Crushers, furnaces and foundries | Nutrient | Gleba | None | Goop |
| Radio dishes and correlators | Nutrient | Gleba | None | Goop |
| Biology labs | Nutrient | Gleba | None | Goop |
| Chemical plants, hydro plants and flotation cells, each tier | Bioreactor, tiers 1-3; also their Gleba mode | Any surface | Built-in productivity from the shared constants | Goop: tier 1 at ordinary power, then increasing steeply per tier like overcharged power |
| Rocket silo | Nutrient | Gleba | None | Goop, matching total electric draw as the pneumatic silo |
| Electrolyzers and electrical infrastructure | Electric only | Not usable on Gleba | | |

| Rule | Value |
|---|---|
| Items | Mode-neutral, as Vulcanus and Fulgora |
| Switching | Ctrl+R toggles ordinary and the machine's alternate mode: nutrient or bioreactor on Gleba, bioreactor elsewhere, pneumatic and then bioreactor on Vulcanus. On Gleba a machine with a thermal mode passes from nutrient to thermal once thermal mode is researched, since solar collectors heat it there. Bioreactor mode needs its research and the ordinary recipe. A recipe the new mode cannot run is cancelled |
| Transitions | The common transition system: compatible recipes, contents, modules, and connections survive; stored energy and health never increase; leaving a nutrient mode releases remaining fuel |
| Upgrades | Upgrade planners keep the mode and use ordinary machine items |
| Logistics | [Gleba robots](#robots) in Gleba hangars. Other robots get no charge in a Gleba network |
| Flotation cells | Bioreactor mode, including on Gleba |
| Exclusive pairs | No machine belongs to two improved families: assemblers stay Fulgora, crushers, furnaces, and foundries stay Vulcanus |

## Robots

Status: implemented; see [validation](validation/gleba.md#robots). Gleba robots float on grown gas bladders. They never need a charge, but
a working robot fails by chance and drops its cargo, as in Space Exploration's robot
attrition. Robots are an upkeep, so they cost less than Nauvis robots.

| Part | Design |
|---|---|
| Research | Gleba Robotics, after Robotics 1 and Biogeochemistry: the pack tier of the first Nauvis robots |
| Gas bladder | Grown in a bioreactor from culture plastic, culture rubber, wild culture and hydrogen |
| Gleba robot frame | A gas bladder, a capacitor and a constant combinator: no open turbine, turbo inserters, speakers, sensors or aluminum plate |
| Gleba logistic and construction robots | The Gleba frame and a decider combinator; the construction robot adds a fabrication tool 1. No energy draw; payload of tier 1 Nauvis robots, slower. About a fifth of the cost of tier 1 Nauvis robots: [cost and rate](validation/gleba.md#cost-and-attrition-rate) |
| Surface lock | The bladder, frame and robot recipes need Gleba air. Each item weighs more than a rocket lifts, as the vanilla rocket silo item. Players cannot carry them to space: rocket travel needs empty main, trash and ammo slots |
| Gleba hangar | A hangar built on Gleba becomes the Gleba hangar, a mode variant that uses no energy and has no charging power; built anywhere else it becomes the ordinary hangar again. The ordinary item places it and returns from mining. The construction-mode switch keeps the Gleba mode. Chargers and relays cannot stand on Gleba |
| Other robots | Nauvis robots in a Gleba network are never charged and fail as Gleba robots do. Personal roboports keep their own power and are exempt from attrition |
| Attrition | Each busy robot in a Gleba hangar network fails with a fixed chance per tile a Gleba robot flies, set so robot upkeep stays a small share of a robot-heavy factory's intake: [cost and rate](validation/gleba.md#cost-and-attrition-rate). Speed research raises throughput without raising losses per delivery. Docked and idle robots are safe. A failed robot drops its cargo where it fails, even over water, marked for deconstruction, so construction robots return it |
| Script cost | A short fixed period reads each Gleba network's robot counts. The robot list is read only when a robot fails |

| Engine constraint | Consequence |
|---|---|
| A roboport takes only electric or void energy and needs charging points | The Gleba hangar uses void energy and a negligible charging power |
| Roboports and personal roboports ignore robot surface conditions | The surface lock acts on recipes and rocket cargo, not on robot placement |
| A robot killed by script loses its cargo | Attrition spills the cargo before the robot dies |
| A spill searches far for open ground and can carry cargo from a lake to a distant shore | Attrition limits the spill radius; the cargo falls at the failure point when no ground is near |
| No event fires when a robot docks or launches | Attrition samples robot counts on a schedule |

## Biology branch

The player can transfer to Gleba as soon as the force recovers the probe.
From that point, one factory can supply both ordinary research and biology.
The force chooses one active technology. Each working lab must hold all the
packs for one research unit. Pack lines can run while the other branch studies.

The branch is designed on its own. The existing Nauvis biology research is
replaced when the branch is integrated; see [Integration points](#integration-points).

### From the probe to a biology lab

Each research unit consumes one of each listed pack.

| Research | Requires | Research units | What the player can do |
|---|---|---|---|
| Biological Probe Signal Recovery | [Nauvis probe access](PLANET_NAUVIS.md#23-per-planet-reactivation) | On Nauvis | Activate the probe and unlock the Gleba destination. No recipes. |
| Nutrient Technology | Biological Probe Signal Recovery, Geology 2 and Alkali Processing | On Nauvis, 20 × 15 s with the four early packs | Harvest mats and handcraft the first wild culture and goop. Run nutrient machines, produce more goop, and make the first biochemistry packs, iron, silica, stone and glass. Make silica motors and the starter machines that need no plastic, water or gas. Run chemical plants, hydro plants and flotation cells in bioreactor mode, on any planet. |
| Biogeochemistry | Nutrient Technology | In the wreck Lab 1 with biochemistry | Build an air filter and distillery from silica filters and digestate carbon, and separate hydrogen sulfide from Gleba air. Sulfide ferric concentrate with it for water, split it for hydrogen and sulfur, oxidize the sulfur to acid, culture acid liquor, neutralize it on carbonate for carbon dioxide and gypsum, decompose gypsum for oxygen and lime, reduce sulfur dioxide and spent iron sulfide, pyrolyse digestate for graphite, fix nitrogen into ammonia, and cast steel with local oxygen. Wash salt and natron from leach residue, strip hydrogen chloride from salt cake, and bioleach aluminum hydroxide from the residue. Make geology, climatology and electrical packs from these products. Rebuild every starter machine locally: silica filters, culture plastic and rubber, sand screened from leach residue, and every other machine by its ordinary recipe with local aluminum and polysilicon. |
| Wild Strain Cultivation | Nutrient Technology | In the wreck Lab 1 with biochemistry | Grow a deterministic domesticated culture. Build the biology lab. Make the first microbiology packs from wild and domesticated cultures in the flotation cell bioreactor. |
| Gleba Argon | Biogeochemistry and Air Separation 2 | Air Separation 2 packs with biochemistry | Draw residual gas from Gleba air for argon and helium. Gleba has no ordinary air, so Zoology 3 and Gleba Radio Astronomy, whose Gleba products take argon, require it. |
| Biochemistry 1 | Wild Strain Cultivation and Biogeochemistry | In the new biology lab with biochemistry and microbiology | Recover sugar, amino acids, fatty acids and nucleotides from domesticated culture with local water and acid. Make biochemistry packs from them for less culture and machine time than the assay. This pack recipe runs only on Gleba; elsewhere biomolecules go through the industrial pack. |

Nutrient Technology unlocks a slow recipe in the flotation cell that consumes wild
culture, leach residue and ferric concentrate for biochemistry packs. Both
assays cost bootstrap-grade time and materials, as the first metallurgic and
electromagnetic packs do. Every later route for the same pack must use less
machine time per pack than its assay. Both inputs precede the
first research. The two early pack recipes use physical culture. Their first
batches cost zero chemical packs, physics packs, genomes or nanofabricators.

Handcraft the biology lab from
8 iron plates, 4 glass, 2 iron gears and 2 pipes in 10 s. The player keeps
the wreck Lab 1 for ordinary research. The biology lab uses Lab 1's
research speed and active power draw. Its ordinary mode uses electricity and
its Gleba mode uses goop. Both accept all seven biology packs. Ordinary labs
accept the normal packs plus biochemistry for mixed industrial research.
Microbiology is the first pack that needs the dedicated lab. After Nutrient
Technology, the research through Biochemistry 1 costs only biochemistry and
microbiology packs.

After Biochemistry 1 the player can stay with wild strains while industry
works toward Nanotechnology 1: Strain Isolation and Strain Selection need no
nanofabricator. Both ordinary science and the first genomes keep the
deterministic domesticated route.

### Lineage

Gleba holds only microbial mats. The android drives the rest of evolution in
contained culture, from the native strains to the six organisms of the biology packs.

```
mat sample -> wild culture -> domesticated culture -> extracts, packs, worm feed
wild culture -> enrichment -> sulfur oxidizer, iron reducer, sulfate reducer,
                              purple phototroph, methanogen
purple phototroph              --oxygen tolerance-->  cyanobacteria
methanogen + purple phototroph --endosymbiosis-->     protist
protist + cyanobacteria        --plastid capture-->   algae --land--> grass --wood--> tree
protist                        --multicellularity-->  worm  --spine--> fish
                                                      worm  --moult--> arthropod
```

| Transition | Real basis |
|---|---|
| Oxygen tolerance | Cyanobacteria joined two photosystems and split water. Their oxygen caused Earth's Great Oxidation Event; on Gleba it would poison the mats |
| Endosymbiosis | The hydrogen hypothesis: a methanogenic archaeal host engulfed a hydrogen-producing alphaproteobacterium, the ancestor of mitochondria |
| Plastid capture | Primary endosymbiosis of a cyanobacterium gave algae their chloroplasts |
| Land | Land plants descend from freshwater green algae that tolerated drying |
| Wood | Lignin let plants grow tall |
| Multicellularity | The first bilaterian animals grazed microbial mats |
| Spine | Vertebrates |
| Moult | Nematodes and arthropods are both moulting animals |

### Living lines

Every line has the same recipe roles. A strain line has enrichment from wild
culture and propagation; Strain Selection adds screening of the sulfur oxidizer.
Cyanobacteria and protists have origins, propagation and screening, but no dormant
form or pack.

| Role | Inputs | Outputs | Rule |
|---|---|---|---|
| Bred origin | Parent stock, feed and the transition's selection input | The line's stock by chance; part of the parent stock back; dead culture | Probabilistic; needs no nanofabricator, genome or protocell |
| Genome | Parent genome, or sequenced wild culture for the bacteria genome; nucleotides | Genome | Deterministic, in a nutrient nanofabricator |
| Progenitor | Genome, protocells, culture extracts and a living chassis | Progenitor | Deterministic, in a nutrient nanofabricator |
| Founding | Progenitor and feed | Stock | Deterministic; the engineered origin is genome, progenitor and founding |
| Propagation | Stock and feed | More stock by chance; waste; a contaminant by chance | Probabilistic; passes on the parent's age; the line's loop |
| Dormancy | Stock | Dormant form | Deterministic; storage and export |
| Germination | Dormant form and feed | Stock | Deterministic |
| Screening | Stock and the transition's selection input | Selected stock by chance; dead culture; a contaminant by chance | Probabilistic |
| Selected propagation | Selected stock and feed | More stock per feed than propagation; reverted base stock and a contaminant by chance | Probabilistic |
| Harvest | Stock | Non-living products | Deterministic |
| Pack | Stock and harvest products | The line's biology pack | Deterministic |

| Line | Research | Parents | Selection input | Bioreactor | Feed | Gas | Harvest | Dormant form | Pack |
|---|---|---|---|---|---|---|---|---|---|
| Cyanobacteria | Biology 2 | Purple phototroph | Oxygen | Flotation cell | Carbon dioxide, water | Makes oxygen | None | None | None |
| Protist | Biology 2 | Methanogen and purple phototroph | Goop to breed; digestate to screen | Flotation cell | Goop and water to found; digestate and water to propagate | None | None | None | None |
| Algae | Biology 2 | Protist and cyanobacteria | Carbon dioxide | Hydro plant | Carbon dioxide, aqueous ammonia, leach residue | Makes oxygen | Oil, sugar | Algae spore | None |
| Grass | Botany 1 | Algae | Sand | Hydro plant | Carbon dioxide, aqueous ammonia, sand | Makes oxygen | Cellulose | Grass seed | Botany |
| Worm | Zoology 1 | Protist | Domesticated culture to breed; digestate to screen | Flotation cell | Digestate, sand, oxygen | Burns oxygen | Amino acids | Worm egg | Nematology |
| Tree | Botany 2 | Grass | Stone | Hydro plant | Carbon dioxide, aqueous ammonia, digestate | Makes oxygen | Wood, wood chips | Tree seed | Dendrology |
| Fish | Zoology 2 | Worm | Limestone | Flotation cell | Water, oxygen, algae, worm | Burns oxygen; returns tank water | Oil, amino acids | Fish egg | Ichthyology |
| Arthropod | Zoology 3 | Worm | Wood chips | Hydro plant | Oxygen, grass, wood chips | Burns oxygen | Amino acids | Arthropod egg | Zoology |

The protist origin supplies goop but no hydrogen, so the methanogen host lives on
its symbiont's hydrogen. Goop spoils, so it would freshen any role that passes on age;
protists propagate and are screened on digestate. Engineered bacteria are the living
chassis of every progenitor, so founding needs no wild culture. Worms are bred on domesticated culture as the first animals
grazed microbial mats; it spoils, so they propagate and are screened on digestate. Open worm cultivation grazes algae.
Trees grow on digestate, the soil worms leave, so Botany 2 does not need Zoology 1. Biochemistry 5 adds tree propagation on soil live worms work: it yields more, and the trees take the worms' age, so the tree line stays young only while the worm line is bred.
Fish take their calcium from limestone, which sulfate reduction leaves; metallic calcium needs electrolysis. Fish eat algae and worms, so the fish line stays only as young as the lines that feed it.
Arthropods graze grass with wood chips, so the arthropod line stays only as young as the grass line.
Purple phototroph propagation runs on the same light as algae without making oxygen.

### Breeding

| Rule | Value |
|---|---|
| Floor | Wild culture isolation, domestication, the engineered origin, dormancy, germination, harvest and packs are deterministic. Every line's stock comes by chance |
| Bred origin | Each transition has a bred origin. Its expected cost per new stock is below the engineered origin's in machine time and fixed carbon; the engineered origin bounds an unlucky streak |
| Screening | Every line can be screened for a selected grade. Selected propagation returns more stock per feed than base propagation. Each selected grade has a use base stock lacks: the selected sulfur oxidizer fixes more goop, selected cyanobacteria and protists breed algae more often together, selected algae harvest more oil and sugar, selected grass harvests more cellulose, selected worms harvest more amino acids, selected trees harvest more wood, selected fish harvest more oil, and selected arthropods harvest more amino acids |
| Drift | Selected propagation returns some reverted base stock by chance, so a selected line needs screening again to keep its share. Reverted stock is ordinary stock |
| Evolved grade | Evolution 2-7 screen the selected grade of algae, grass, worms, fish, trees and arthropods again for an evolved grade. Evolved propagation keeps more stock per feed than selected propagation and drifts back to selected stock; the evolved harvest yields more than the selected harvest |
| Contamination | Enrichment, propagation, bred origins, screening and selected propagation give a contaminant by chance; see [Contaminants](#contaminants) |
| Lineage age | An origin gives fresh stock: wild culture grown from mat samples, enrichment, a bred origin or founding. Every other role passes on the count-weighted age of its living inputs. Propagation feed and screening inputs spoil only when they are another line's stock, so freshness enters a line only from an origin or from a line that is itself bred; stock merged into a stack averages its age |
| Line failure | A line spoils within one stock lifetime of its last fresh stock, so its origin keeps running beside propagation. A strain spoils into overgrowth strain, so a strain line left without enrichment becomes a contaminant |
| Selected chemosynthetic strain | Strain Selection screens the sulfur oxidizer. Its fixation returns more goop than a tier 2 or 3 bioreactor burns, even with the screening and propagation that supply its strain, so Gleba fixation scales past tier 1. Enriched fixation does not |
| Rolls | The engine rolls each result independently; a craft can give several results or none. No scripted pity counter |

| Roll for lines not yet implemented | Draft chance per craft |
|---|---|
| Bred origin succeeds | 5% |
| Screening succeeds | 10% |
| Selected propagation drifts | 10% |
| Bred origin, screening or selected propagation is contaminated | 2% |

### Contaminants

A contaminant is a living strain with no use. It spoils into itself, so it never
disappears on its own, and only sterilization accepts it. Each contaminant has one
spoil effect.

| Contaminant | Status | Real basis | Spoil effect | Sources |
|---|---|---|---|---|
| Overgrowth strain | Implemented at Strain Isolation | Spore-forming opportunists such as *Bacillus*, which outgrow production strains in fermentation and survive until heat-killed | In a chest or on a belt, adds one overgrowth strain and turns one living item in the same holder into overgrowth strain | Enrichment and propagation by chance; every spoiled strain; screening and selected propagation of strains by chance |
| Corrosive biofilm | Design only; [Gleba construction robots](#robots) repair its holders | Microbially influenced corrosion and biofouling | Damages only its holding chest or belt. A destroyed holder spills it | Bred origins, screening and selected propagation of cyanobacteria, protists and the plant lines by chance |
| Feral brood | Design only; waits for [weapons and a hostile force](#unresolved-design-decisions) | Escaped organisms | Hatches a hostile creature near its holder, wherever it is held, as a vanilla egg; the brood is used up | Bred origins, screening and selected propagation of the animal lines by chance |

| Rule | Value |
|---|---|
| Trigger source | The spoil trigger's source is the holding entity. On the ground it is the item entity only when the item has a spoil result, which every contaminant has |
| Infection target | Active stock: wild and domesticated culture, the native strains, the stock of every line and every selected and evolved grade. Dormant forms, progenitors and contaminants are not targets |
| Growth bound | A full chest, or a belt with no room at the back of any lane, stops growth. A character, vehicle, inserter hand, machine or the ground holds a contaminant unchanged |
| Spread | Infection stays in its holder. A contaminant never moves between holders by itself |
| Sterilization | A furnace sterilizes any contaminant for its fuel and returns nothing; on Gleba that is a nutrient furnace burning goop. A dead-culture product would digest into goop and make growth a carbon source |
| Consumers | No recipe except sterilization accepts a contaminant |
| Clean routes | Dormancy, germination, harvest and packs never give a contaminant |
| Sources before implementation | Until a design-only contaminant is implemented, its sources give overgrowth strain |
| Script cost | One trigger event per spoiled contaminant; no per-tick script |

### Loops

| Loop | Cycle | Bound |
|---|---|---|
| Energy and carbon | Rock and culture fix goop; machines burn it to digestate; recycling returns it to goop | Rock throughput; recycling loses carbon |
| Line upkeep | Each line propagates its own stock from fresh origin stock; old strains spoil into overgrowth strain, other old stock into culture sludge, which digests into digestate | A line's origin runs continuously, the line feeds on a line whose origin does, or the line is kept dormant |
| Oxygen | Phototroph lines make oxygen; animal lines and aerobic sulfur oxidation burn it; the acid neutralizes on carbonate rock into the carbon dioxide the phototrophs fix | No oxygen void; every recipe that makes oxygen has a sink on the Gleba boundary at its research |
| Sulfur | Hydrogen sulfide splits into sulfur; sulfur oxidizes to acid; acid on carbonate leaves gypsum; sulfate reducers return gypsum to hydrogen sulfide | Each reduction spends goop |
| Food web | Domesticated culture feeds worms; worms and algae feed fish; grass and wood chips feed arthropods; carcasses and waste spoil into culture sludge | Each step returns less carbon than it eats |
| Water | Sulfidation and sulfate reduction make water; lines and chemistry use it | Rock and gypsum throughput |

### Research

Each row gives the biology prerequisites, the main-tree gate and the complete pack
bill per research unit. A newly listed pack becomes available when its research completes.

| Research | Biology prerequisites | Main-tree gate | Draft units and packs | Unlocks |
|---|---|---|---|---|
| Strain Isolation | Biochemistry 1 | None | Biochemistry + microbiology | Enrichment and propagation of the five strains; sterilization of contaminants; enriched chemosynthesis; aerobic sulfur oxidation; iron oxide biomineralization; sulfate reduction; purple phototroph goop; methanogenesis; a microbiology pack from one of each strain, which uses less machine time per pack than the assay |
| Strain Selection | Strain Isolation | None | Microbiology | Screening of the sulfur oxidizer; selected chemosynthesis and propagation |
| Biology 1 | Biochemistry 1 | Nanotechnology 1 for the nanofabricator | Biochemistry + microbiology | Sequencing wild culture into the bacteria genome with chemical packs and no physics packs; protocells; engineered bacteria from the genome, protocells and wild culture |
| Biology 2 | Biology 1, Strain Isolation and Strain Selection | None | Biochemistry + microbiology | Cyanobacteria and protist lines; the algae line with oil and sugar harvest; their selected grades and open cultivation |
| Botany 1 | Biology 2 | None | Biochemistry + microbiology | Grass line with cellulose harvest; its selected grade and open cultivation; the botany pack from grass and cellulose |
| Zoology 1 | Biology 2 | None | Biochemistry + microbiology | Worm line bred on domesticated culture, with amino acid harvest; its selected grade and open cultivation; the nematology pack from worms and amino acids |
| Botany 2 | Botany 1 | Physics | Microbiology + botany | Tree line with wood and wood chip harvest; its selected grade and open cultivation; the dendrology pack from trees and wood |
| Zoology 2 | Zoology 1 | Physics | Microbiology + nematology | Fish line on algae and worms with oil and amino acid harvest, returning its tank water; its selected grade and open cultivation; the ichthyology pack from fish and oil |
| Zoology 3 | Botany 2, Zoology 2 and Gleba Argon | None | Botany + dendrology + nematology + ichthyology | Arthropod line on grass and wood chips with amino acid harvest; its selected grade and open cultivation; the zoology pack from arthropods and amino acids |

Each line research unlocks every role of its line, including screening. The plant
and animal routes can be taken in either order. Gleba can make all seven packs
before cargo if the player stays to do so.

### Integration points

The second part replaces the existing Nauvis biology research with this branch.

| Point | Rule |
|---|---|
| Open cultivation | Each line research also unlocks its organism's open cultivation for other planets: seawater, air and fresh water at Nauvis scale, founded from dormant forms or progenitors. Its oxygen is a terraforming product, not a hazard |
| Shared organism items | Organism stock, dormant forms and progenitors are the same items on every planet, so they spoil everywhere; a box of a spoiling item spoils on the same clock. Engineered bacteria are a fluid and do not spoil; see [Seeds](#seeds). Nauvis consumers of organism items need fresh supply |
| Industrial chemistry | Experimental Chemistry opens local chemical science. Nanotechnology 1 supplies the machine for Biology 1. Organic Chemistry 6, the first research with both that machine and glycerol, unlocks the industrial molecule syntheses and the industrial biochemistry pack. Biochemistry 1 supplies the early culture routes. A Nauvis factory can synthesize nonliving feedstocks; living lines require a Gleba seed |
| Physics | Gates Botany 2 and Zoology 2 |
| Methane | Methanogenesis feeds ordinary organic chemistry on Gleba |
| Bio-composites | Botany 1 and Composites 2 open an alternative carbon-composite recipe from local plant fibre and resin, with a boxed bulk recipe. Use biochemistry and physics packs in one ordinary lab. A cultivated crop can supply rocket-stage and cargo-bay materials; the standard Composites 2 recipe remains on the ordinary route |
| Fission | Keep Biochemistry 4 after Biochemistry 3 and Zoology 1; it unlocks protein processing. Keep Seawater Uranium Adsorption after Biochemistry 4, with its biochemistry, microbiology and nematology cost. Uranium Processing also needs Fluorine Chemistry. Gleba research opens the Nauvis adsorbent route; Nauvis makes the material locally from industrial feedstocks. Gleba uranium comes from sulfur-oxidizer leaching and iron-reducer precipitation. This is a required biology link for fission and an optional detour on the way to cargo |
| Mission goal 11 | The iron reducer is the parent of the uranium-reducing culture |
| Genetic archives | Genetic Archive 1 requires Gleba Radio Astronomy and Zoology 3. Genetic Archive 2 follows Archive 1 and Evolution 2. Use normal and astronomy packs in an ordinary lab. Astronomy unlocks the fast archive genome recipes. Single-planet astronomy on Gleba enables improved genome recipes; multiple recordings improve output after ships connect the array |
| Ecology and evolution | Ecology 1 requires Biology 2 and Orbital Construction and costs biochemistry and microbiology. The first cargo delivery supplies algae for the Nauvis drone. Later deployment needs its contained organism and the preceding Nauvis deployment. Keep 25%, 50% and 75% Nauvis oxygen at Ecology 3, 5 and 6; at 100%, keep Air Separation 5 for industrial oxygen separation. Evolution 1 follows Ecology 3 and Archive 1. Contained production can advance a culture-production checkpoint; only deployment and oxygen progress on Nauvis advance its terraforming mission |
| Process research | Process research keeps the biology prerequisites and the pack bill its inputs require. Biochemistry 2 processes algae after Biology 2; it also opens cellulose synthesis, engineered bacteria propagation on cellulose, the algae microbiology pack that propagated bacteria feed, and spore harvesting and disposal, which need Organic Chemistry 4 solvent and the third crusher of Mineral Processing 3. Biochemistry 3 adds plant processing after Biochemistry 2 and Botany 1, including grass seed harvesting in the third crusher and seeded grass cultivation on fertilizer. Biochemistry 4 adds worm and egg disposal in the third crusher and seeded worm cultivation on grass. Biochemistry 5 adds wood milling and tree seed harvesting in the third crusher, composting with worms, seeded tree cultivation and tree propagation on worked soil. Biochemistry 6 adds fish and egg disposal in the third crusher. Biochemistry 8 adds arthropod and egg disposal in the third crusher. Biochemistry 5–9 add processing for the established lines. Evolution 2–7 add a second selected grade to established lines after Evolution 1. Deployment, archive research and oxygen milestones stay outside the prerequisites of the first seven packs. Operations that need a later machine or another surface move to their application research, including deployment drones |
| Main-tree edges | Keep the industrial prerequisites that supply a recipe ingredient. Replace Locomotion 5 at Artificial Intelligence 2 with Cybernetics 6 for the Android 2 chassis and legs, and retain Parallel Computing 4. Keep the Android 2 checkpoint at Rocket Science 3. Remove the Wildlife Management 2 edges to Battery Storage 5 and Rocket Science 3, and the Evolution edges to Solar Power 4 and Cybernetics 7. Preserve the industrial prerequisites reached through each removed edge that the remaining products need. Rocket Science 1 and 2, Composites 2 and Orbital Construction keep their normal prerequisite trees |
| Existing saves | Releases up to 0.0.7 make biology packs on Nauvis. Moving them behind Gleba wild culture removes that production from those saves, so the release that moves them needs a changelog compatibility note |

## Seeds

| Rule | Value |
|---|---|
| Life root | Living items are active stock, contaminants, progenitors, dormant forms, engineered bacteria and their packaged forms. Every recipe with a living product has a living ingredient, except wild culture isolation from mat samples, and no non-living item spoils into a living one. A release check over resolved prototypes enforces it. Contaminant growth is a spoil effect of a living item |
| Living items | Wild and domesticated culture, strains, selected and evolved grades, cyanobacteria, protists, engineered bacteria, progenitors, organism stock, dormant forms and contaminants. Genomes, protocells, extracts and harvest products are not living |
| Gate | Sequencing reads wild culture; engineered bacteria and every progenitor take a living chassis, so every line traces back to Gleba mats |
| Self-replication | Propagation alone ages out. Founding, the engineered origin, needs no wild culture and keeps a line running anywhere; on Gleba, enrichment and bred origins are cheaper. Engineered bacteria are the exception: a fluid carries no age and no contaminant, so bacteria propagation keeps the chassis of every progenitor running indefinitely from one seed |
| Surface | No biology recipe has a surface condition. The life root is the only gate |
| Before cargo | Biology runs only on Gleba |
| After cargo | Imported dormant forms, progenitors, wild culture or engineered bacteria start biology anywhere. Spoilage makes stock, progenitor and genome imports recurring. Engineered bacteria never spoil and propagate from Biochemistry 2, so one import keeps the chassis; genomes still need fresh wild culture until Genetic Archive 1 sequences the bacteria genome from engineered bacteria. From then on a nutrient nanofabricator founds every line locally, and a planet needs Gleba only for its first bacteria |
| Nauvis | Seeding and industrial biology: open cultivation, harvesting, fermentation, drones |

### Contained culture

Gleba has no seawater, breathable air, or bulk wastewater, so it cannot run open
cultivation. Contained lines grow the same organisms in Gleba modes with Gleba inputs.

| Rule | Value |
|---|---|
| Category | Contained recipes are separate; open cultivation stays for other planets |
| Machines | Flotation cell bioreactors for microbes and aquatic animals, hydro plant bioreactors for plants and arthropods, chemical plant bioreactors for chemosynthesis, nutrient nanofabricators for genomes and progenitors |
| Inputs | Gypsum and phototroph oxygen, sulfidation and sulfate-reduction water, neutralization carbon dioxide, fixed ammonia and leach residue salts instead of seawater, air, and bulk wastewater |
| Scale | Research scale: cell lines and tissue culture rather than open-air growth. Phototroph lines are light-limited under the haze and slower than open cultivation |
| Products | The same organism, harvest and pack items as open cultivation |
| Carbon | Local fixed carbon and contained tissue supply every pack. Imported Fulgora organics increase throughput after cargo |
| Coverage | Every biology pack has a contained route that closes on the Gleba boundary at the research that unlocks the pack |

## Randomness rule

| Rule | Value |
|---|---|
| Floor | Wild culture isolation, domestication, the engineered origin, dormancy, germination, harvest and packs are deterministic. Every line's stock comes by chance |
| Probabilistic recipes | Enrichment, propagation, bred origins, screening and selected propagation; see [Breeding](#breeding). Engine rolls each result independently; a craft can give several results or none |
| Streaks | Wild culture isolation is deterministic and every enrichment rolls anew; the engineered origin bounds a bred line's unlucky streak. No scripted pity counter |

## Spoilage

| Item | Spoils into | Pattern |
|---|---|---|
| Goop | Digestate | Fuel that must keep moving |
| Wild culture | Culture sludge | Imports must keep moving |
| Strains and their selected grades | Overgrowth strain | A line without fresh enrichment degenerates; see [Breeding](#breeding) |
| Domesticated culture, cyanobacteria and protists | Culture sludge | Vulcanus bloom cooling; digests into digestate |
| Organism stock | Culture sludge | Each line keeps its origin running |
| Dormant forms | Culture sludge | Slow; storage and export |
| Contaminants | Themselves, with a spoil effect | Disposal is mandatory; see [Contaminants](#contaminants) |
| Re-cultured strain | Fresh | `always_fresh` with `percent_spoiled = 0`, as antimatter recharge |
| Exported genomes, progenitors, and uranium-reducing culture | Dead culture | Recurring shipments |
| Biology packs | Never | Labs off Gleba do not depend on transit time |
| Stockpiles | Averaged timers | Stack merging, as recordings and antimatter |

Every spoiling export, dormant forms included, outlasts the recording spoil time in
`shared/reference-transit.lua`, as antimatter does.

## Probe and bootstrap

The wreck contains [equipment](../nullius-star/shared/gleba-starter.lua). The landing has native terrain and music. Calcite marks some dry banks. Slabs, loose stones and mineral mounds allow movement and construction. The surface has no vegetation, enemies or airborne spores.

The Gleba tips and tricks open with Nutrient Technology, as the Vulcanus and Fulgora tips open with their transfer research: the briefing, then nutrient machinery, wild culture, digestate, byproducts and carbon, and Gleba robots, each after the one before.

| First use | Operation |
|---|---|
| Start or recover | Mine three mat samples. Isolate them by hand for 12 s to get two wild cultures and four goop. |
| Sustain production | Set the wreck machines to nutrient mode with Ctrl+R. Crush ferric rock. Keep one wild culture for propagation. Fix goop from crushed rock and wild culture in the chemical plant. Recycle spent digestate there once a batch has collected, digest culture sludge in a flotation cell, and keep burnt-result slots empty. |
| Supply research | Leach crushed rock in a flotation cell. Use the silica residue for biochemistry packs and glass. Reduce the ferric concentrate in the furnace. Cast plates and rods in the foundry. |

The [starting recipes](../nullius-star/prototypes/planet/gleba-cultivation.lua) specify the yields. The full industrial route adds hydro plants, pumps, tanks and inserters for liquor handling and automatic transport.

## Science and research

### Ordinary science on Gleba

Each route produces the existing pack item. Later packs open with their normal
research. All run on Gleba with local rock, mats and atmosphere and without
electricity. Gleba-specific recipes exist only for geology and climatology, whose
ordinary recipes need ores, seawater or volcanic gas; each takes hydrogen sulfide or runs in a
Gleba-only category. Electrical and chemical packs use their ordinary recipes from local
aluminum, polysilicon, salt chemistry and ammonia. Keep the ordinary research costs.

| Pack | Research boundary | Local production |
|---|---|---|
| Geology | Biogeochemistry | Sort stone, sand screened from leach residue, and gypsum in a nutrient crusher. |
| Climatology | Biogeochemistry | Sample the nitrogen and hydrogen sulfide from Gleba air separation in a hydro plant bioreactor. |
| Mechanical | Nutrient Technology | The ordinary recipe in a nutrient assembler, from silica motors and iron gears. |
| Electrical | Biogeochemistry | The ordinary recipe in a nutrient assembler, from decider combinators, lamps, insulated wire and capacitors made of bioleached aluminum, culture plastic and rubber, and polysilicon from stripped hydrogen chloride. |
| Chemical | Experimental Chemistry | The ordinary recipe in a chemical plant bioreactor, from local acid, glass, concrete, barrelled fixed ammonia, sodium hydroxide from causticization, and lubricant. The normal four-pack research cost can be paid in the wreck lab. |
| Physics | Physics | The ordinary machine experiment in a nutrient large assembler, from locally built Lab 2s, Nanofabricator 1s, combustion chambers, boxed belts and boxed missiles. Stirling engines, substations and drone launchers are made for it but not placed. Batteries take carbothermic sodium. Unbox the packs in a nutrient assembler or boxer. |
| Astronomy | Astronomy and Gleba Radio Astronomy | Record on Gleba and run the single-recording recipe in a nutrient correlator. Both use locally made recording media. This supplies astronomy packs even before the first shipment of other planets' recordings. |

Make glass from silica and graphite from fixed carbon at the probe. The
hydro plant bioreactor collects atmospheric gas. The chemical plant bioreactor
handles gas reactions and iron reduction. The starter furnace takes the dry
solid for final smelting. Small Assembler 1 is hand-crafted by its ordinary recipe from local
iron parts and a wreck inserter and belt. Make replacement inserters from local materials.
Gleba recipes substitute local materials for unavailable ones, as Vulcanus does, and share the
substitutions both planets need: silica for plastic in the first motors and filters. Bacteria
make ordinary plastic from fixed carbon, and ordinary rubber at a much higher carbon cost. An
intermediate that later recipes need again gets its
own Gleba recipe, so the machines that use it keep their ordinary recipes: sand comes from leach
residue and aluminum hydroxide from bioleaching it. Decider combinators and Lab 1 use their
ordinary recipes. The wreck carries no walls.

Keep the normal Lab 2 building for its placement checkpoint. Nanofabricator 1
keeps its ordinary construction recipe: its electrolyzer and the other precursor
machines are made locally as parts and never run. Include the precursor machines
and their construction recipes in the check at Physics.

### From local labs to space logistics

Start the campaign with only the probe and its prerequisite research. After
transfer, all new research units and checkpoint actions for this route take
place on Gleba. Use the normal technology graph. Local production may use
biology for fuel and materials while Nauvis keeps its ordinary industrial route.

| Research or action | Player result |
|---|---|
| Experimental Chemistry → Physics | Supply the first four packs, then add chemical science. Meet the ordinary industrial checkpoints. For the Lab 2 checkpoint place ten locally built Lab 2s. Count nutrient variants as the same building. |
| Physics → Rocket Science 1 and Composites 2 | Supply all six ordinary packs in one lab. Rocket fuel is vehicle fuel: burn locally made rocket fuel in locally built cars for the fuel checkpoint, as on other planets. Supply carbon composite from the standard process or from Bio-composites. |
| Fuel checkpoint and Composites 2 → Rocket Science 2 | Make the default stage, silo, rocket and cargo landing pad on Gleba. The silo builds and launches rockets in its nutrient mode and, like the pneumatic silo, switches mode only between rockets. |
| Rocket Science 2 → Orbital Construction | Build the starter pack, foundation, cargo bay, thruster and flight equipment on Gleba. Have Gleba robots fill a platform request through the nutrient silo. Load local propellant for both legs. Fly to Nauvis, deliver a Gleba product, then return to Gleba. |

At the launch-fuel boundary use the ordinary fuel recipe with local metals,
recovered mineral salts and fixed-carbon feedstocks. Salt and sodium come from
leach residue; see [Salt, chlorine and alkali](#salt-chlorine-and-alkali). Check
the loose and boxed products. On
the platform use the normal solar-powered equipment and the existing canister
conditioning recipe. The zero-electricity requirement applies on the surface.

The industrial checkpoints keep their action and threshold on every planet. A building counts in each operating mode: nutrient, bioreactor, pneumatic, thermal and overcharged. Stirling engines cannot stand on Gleba, so the Stirling engine checkpoint counts made engines on every planet. Hydrogen sulfide from Gleba air counts for subsurface fluid extraction. Robot checkpoints count made robots and placed roboports, as on Nauvis. Gleba robots count as tier 1 robots and Gleba robot frames as robot frames; Gleba Hangar 2s count for the chargers, and construction-mode Gleba Hangar 2s for the construction relays, that cannot stand on Gleba. Processed minerals count by their material yield.

Rocket Science 1, Composites 2, Rocket Science 2
and Orbital Construction each cost 800 units with two physics packs per unit.
Together these four technologies consume **6,400 physics packs**. Size the
Gleba physics line against that demand. As a first balance target, sustain
25 loose physics packs per minute together with the five lower pack lines.
At that rate the physics packs alone take 256 minutes.

### Global research

Research is global but cultures are physical, so pre-cargo rewards are recipes
and modes that other planets can use with their own inputs.

| Reward | Effect |
|---|---|
| Nutrient Technology | Bioreactor tier 1, digestate disposal and the Nauvis goop route |
| Hydrocarbon Protein | The Fulgora goop route, after Primitive Filtration |
| Bioreactor Engineering 2 and 3 | Bioreactor tiers 2 and 3; biochemistry and local generic packs, priced and gated as Overcharged Assembly 2 and 3; each tier also requires its ordinary construction recipe |
| Tailings Bioleaching | Once cargo delivers wild culture, flotation cell bioreactors on any planet recover metals from sludge, gravel and mineral dust; see [Tailings bioleaching](#tailings-bioleaching) |

Bioreactor research is optional and never gates the ordinary Nauvis path.

### Tailings bioleaching

Wild culture leaches tailings with organic acids made from goop, as it leaches aluminum
from leach residue on Gleba. Each recipe consumes wild culture, which grows only from Gleba
mats and outlasts the reference transit, so other planets need a recurring import.

| Rule | Value |
|---|---|
| Research | Tailings Bioleaching, after Biochemistry 1 and Waste Reclamation; biochemistry and microbiology packs |
| Machine | Flotation cell bioreactor, burning goop |
| Sludge | Sludge, goop and wild culture give crushed iron ore, crushed bauxite and wastewater, without the caustic or acid of the chemical recovery recipes |
| Gravel | Gravel, goop, wild culture and water give crushed iron ore and mineral dust |
| Mineral dust | Mineral dust, goop, wild culture and water give aluminum hydroxide and sand; per hydroxide it burns more goop than leach-residue leaching, so it never cheapens Gleba aluminum |
| Gleba | Gleba sludge comes only from industrial wastewater, flotation and casting. Digestate dissolves into sludge only off Gleba, so burned fuel never becomes ore |
| Boxed recipes | None. Every planet with tailings also has the acids and caustic of the chemical recovery recipes, so the bio route removes no unavailable ingredient |
| Loops | Smelting leaves less gravel than the iron ore it takes, and gravel bioleaching returns a fraction of that gravel as ore, so each pass shrinks |
| Productivity | The tailings recipes take bioreactor tier productivity, productivity modules and [Bioleaching Productivity](#infinite-research); other Gleba culture recipes refuse all three. Productivity repeats only the recovered metal, never the wastewater, dust or sand, and each recipe caps it below the multiplier at which the gravel, dust, sludge and smelting loop would return more tailings than it takes at the best machine productivity |

### Infinite research

Vulcanus and Fulgora each sink their planet pack in infinite productivity research for a
recipe family on every planet. Gleba's existing infinite research, Artificial Intuition and
Locomotion, takes all seven biology packs at a cost that doubles per level, so it stops
absorbing packs after a few levels.

| Research | Packs | Effect | Rule |
|---|---|---|---|
| Bioleaching Productivity | Biochemistry | Productivity of the three tailings bioleaching recipes, on every planet | Priced as the Vulcanus and Fulgora productivity research. Rock leaching stays out because its residue carries the carbonate of Gleba's carbon budget, and leach-residue aluminum stays out because allowing it productivity would also give it the bioreactor tier bonus |
| Grass, Tree, Worm, Fish and Arthropod Harvest Productivity | The line's pack: botany, dendrology, nematology, ichthyology, zoology | Productivity of the line's base, selected and evolved harvest, on every planet | Harvests only: propagation, breeding, founding, genomes, screening and disposal never take productivity, so lineage and the [randomness rule](#randomness-rule) hold. Algae has no pack, so its harvests take none. No other research targets the harvests, so no recipe takes two planet bonuses. Every line's feed traces back to Gleba rock, so even at the engine's productivity ceiling no harvest loop runs without rock |

Nullius gives a recipe that refuses productivity a zero productivity cap, which blocks
research productivity as well. The targeted recipes therefore allow productivity and also take
the bioreactor tier bonus and productivity modules.

### Late recipes

Later biology recipes may take physics or astronomy packs as ingredients, as
genome 2 recipes take astronomy packs today. Gleba makes physics packs locally
and correlates astronomy packs once it joins the array.

## Radio astronomy

| Rule | Value |
|---|---|
| Membership | Gleba joins the interferometry array with a nutrient-mode radio dish and correlator. Gleba Radio Astronomy follows Astronomy and Gleba Argon: Biogeochemistry makes the hydrogen the dish records with, and Gleba Argon the argon for its processors. It costs biochemistry and physics packs in one ordinary lab |
| Effect | Adds parallel correlation routes; existing routes keep their cost |
| Reference transit | The longest one-way trip between array planets via Nauvis. It stays unchanged only if the measured Gleba-Nauvis leg is no longer than the shorter of the Vulcanus-Nauvis and Fulgora-Nauvis legs. The Gleba space connection length is chosen to meet this, and `astronomy-transit` measures it |
| Recordings and antimatter | Unchanged spoil times follow from the unchanged reference transit |
| Recording identity | The Gleba recording requires Gleba's magnetic field and pressure. Gleba shares Vulcanus's magnetic field, so every recording matches both properties |

## Cross-planet effects

| Flow | Content | Driver |
|---|---|---|
| Gleba to Nauvis | Wild culture, genomes, and progenitors | Starts Nauvis seeding and industrial biology; spoilage makes it recurring |
| Gleba to Nauvis | Uranium-reducing culture | Mission goal 11, as [biomineralization](SPACE_AGE_BRAINSTORM.md#mission-goal-11-biomineralization) |
| Gleba to Nauvis | Yellowcake | Bulk fission supply, as bacterial leaching |
| Gleba to Vulcanus | Demolisher feed | [Post-cargo demolisher concept](PLANET_VULCANUS.md#post-cargo-demolisher-concept) |
| Fulgora to Gleba | Organics | Carbon for late biology packs: Fulgora is carbon-rich and metal-poor, Gleba the reverse |
| Fulgora to Gleba | Copper | Sole primary source |
| Nauvis or Vulcanus to Gleba | Aluminum | Replaces carbon-expensive local reduction |
| Nauvis and Fulgora, local | Goop | Fuel for bioreactors |

## Unresolved design decisions

| Decision | Options |
|---|---|
| Vanilla overlap | Spoiling machine fuel is a vanilla Gleba mechanic; goop keeps its own chemistry, carbon loop, names, and values |
| Weapons and a hostile force | Nullius hides weapons until late scouts. Feral brood needs a hostile force with frozen evolution and weapons available on Gleba when the animal lines open |
| Living producers | Whether successful complex organisms become fed buildings that passively produce chemicals, and later the templates for Nauvis seeding |
