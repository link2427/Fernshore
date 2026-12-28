# Landscape art

The island combines habitats from across the Cretaceous. The art uses fossil
assemblages for plant communities and living relatives for details such as
leaf angle, branching and fruit. The variation within each group represents
individual plants. Existing harvest names and save IDs stay the same.

## Visual references

- Dense fern beds and patches of low cover follow the
  [Big Cedar Ridge reconstruction](https://www.geowyo.com/big-cedar-ridge.html)
  and [fossil vegetation survey](https://repository.si.edu/server/api/core/bitstreams/7aef8fda-32fc-4051-a624-8040e6df8a64/content).
- The [Denali fossil flora](https://www.nps.gov/articles/aps-v8-i2-c2.htm)
  informed the mix of horsetails and ferns beneath conifers and broadleaf trees.
- The [Australian Museum's Cretaceous specimens](https://australian.museum/learn/australia-over-time/evolving-landscape/the-cretaceous-period/)
  and [Kew's Wollemi pines](https://www.kew.org/read-and-watch/living-fossils-wakehurst-wollemi-pines)
  informed the fan leaves and conifer sprays.
- [Giant horsetail](https://commons.wikimedia.org/wiki/File:Equisetum_giganteum_1.jpg)
  provided a model for the segmented stems of the reed and bamboo resources.
  See `gather.py` and `understory.py` for further references.

## Rebuilding the art

Run these from `game/art/blender`. The first two use Python with NumPy,
Pillow, SciPy and Numba. The others use Blender and the shared `kit.py`.
If you also run `plants.py`, run it first because it writes some of the
same harvestable plants.

```sh
python strata.py
python understory.py
blender -b --factory-startup -t 6 -P canopy.py
blender -b --factory-startup -t 3 -P gather.py -- bush tuft reed bamboo herbs finds
```

From the repository root, run `godot --headless --path game --import` with
Godot 4.8. The game loads the baked art directly.

- The eight ground tiles have 512 texels per side and eight more on each
  edge for wrapping. `strata.png` stores colour and height. `strata_n.png`
  stores the two normal components, roughness and ambient occlusion. Keep
  alpha border correction off on both. Match tile order to `surface.gdshaderinc`
  and its callers.
- The plant atlas has 16 rows of 20 models. Keep the row order in step with
  `Understory` and the shader. Each seed draws one central plant plus 19
  smaller neighbours. The renderer shares a mesh and a single instance
  transform per stand. World generation still owns the harvestable objects.

## Checking the result

`python test.py vegetation undergrowth` checks repeatability and compares
six chunks of seed 4242 against 0.7 at `45e6949`. The baseline counts
decorative plants after colony placement and excludes pebbles and coral.
For the graphical checks, run these without the headless flag.

```sh
godot --path game -- --bot=undergrowth:meadow
godot --path game -- --bot=vegetation:edges
godot --path game -- --bot=world3:shots --only=plains,swamp,cliff2,cliff_red --slow
```
