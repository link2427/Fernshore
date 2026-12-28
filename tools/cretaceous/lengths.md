# Scaling the animals

The [length table](../../game/scripts/lengths.gd) gives a representative body
length in metres. The game checks for a species entry first, then its genus.
An estimate for a genus can therefore apply to several species. Body length
runs from the snout or beak to the tail. A bird's wingspan is a separate
dimension. Feather tips, pose and changes in posture can affect the silhouette.

Of the 1,242 species in the December 2026 roster, 830 have a body length from
a published source for the species or genus. For 89 more we estimated the scale
from skeletal proportions. The remaining 323 use the sizes of related animals.
The field guide marks both kinds of game estimates as **Inferred length**.

The evidence varies considerably. The [Field Museum's SUE](https://www.fieldmuseum.org/blog/how-well-do-you-know-sue)
measures 40.5 feet, represented here as 12.34 m. The *Spinosaurus mirabilis*
[holotype](https://d3qi0qp55mx5f5.cloudfront.net/paulsereno/i/docs/0-Science-Spino_mirabilis_2-19-26.pdf?mtime=1771864576#page=7)
was an immature individual reconstructed at roughly 8 m. Its full adult size
remains uncertain. A number of taxa are known from only a few bones, and some
estimates use immature material. Decimal places preserve conversions and the
source data. They do not express the precision of a fossil reconstruction.

## Sources in order of preference

1. [Individual references](lengths.csv) include study and museum measurements,
   estimates from [Mickey Mortimer's Theropod Database](https://theropoddatabase.github.io/),
   and secondary sources. Reviewed English Wikipedia figures link to the
   specific revisions. For a published range we generally use its upper end.
   These records also correct some misleading sizes. For example, the
   [1.8 m measurement for *Sinoceratops*](https://www.researchgate.net/publication/227007661_First_ceratopsid_dinosaur_from_China_and_its_biogeographical_implications)
   describes its skull.
2. **WDD** uses the numeric length column of the [World Dinosaur Dataset v2](https://doi.org/10.5281/zenodo.11473313),
   Miguel Rodriguez and Èric Casanovas, 2024. The generator joins split genus
   names. Zenodo lists [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
3. **Fossil Atlas** provides [upper estimates by genus](https://fossilatlas.app/download/)
   compiled from Wikipedia and Wikidata. Only matching names and numerical
   lengths from the downloadable table enter this calculation.
4. **Holtz** uses Thomas R. Holtz Jr.'s [winter 2011 genus list](https://www.geol.umd.edu/~tholtz/dinoappendix/HoltzappendixWinter2011.pdf)
   for *Dinosaurs*, updated January 2012. We require the metric and imperial
   numbers in the same row to agree within rounding tolerance.

## Skeletal measurements and uncertainty

The generator takes limb lengths in millimetres from the [Paleobiology Database](https://paleobiodb.org/data1.2/specs/measurements.csv?base_name=Dinosauria&interval=Cretaceous&show=spec&vocab=pbdb),
retaining the largest recorded length for each matching bone and species.
Bird measurements include [supplementary data 1](https://doi.org/10.6084/m9.figshare.c.5288869)
from Min Wang, Graeme T. Lloyd, Chi Zhang and Zhonghe Zhou, 2021,
[*The patterns and modes of the evolution of disparity in Mesozoic birds*](https://doi.org/10.1098/rspb.2020.3105),
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The calculation
uses their humerus, femur and tibiotarsus columns. We skip ambiguous matches
where a genus-level measurement could apply to multiple species.

[Additional bones](lengths-limbs.csv) have per-row references. These include
Mortimer's specimen summaries, Zanno and colleagues' estimates for *Moros*,
Buffetaut and colleagues' *Gargantuavis* femur, and Daniel J. Field and
colleagues' reconstructed minimum limb lengths for [*Asteriornis*](https://doi.org/10.1017/njg.2024.11)
under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

For each bone we calculate the median ratio of body length to bone length
among animals with sourced sizes and similar body plans. The median of the
available predictions determines the scale. The calculation needs at least four
comparisons, with a separate sample of three diving birds for the unusually
short femora of [hesperornithiforms](https://www.mdpi.com/1424-2818/14/4/267).
These ratios are a game approximation. They can be misleading when proportions
vary or the available bones are incomplete.

Where no usable measurements remain, [Species.register](../../game/scripts/species.gd)
tries the median size of known genera in the same family, then the broader
body plan, requiring at least three genera. A default for the body plan covers
groups with too few examples.

## Rebuilding

The game works offline with the included table. To update it after rebuilding
the [roster](README.md), run these commands from the repository root in a
Python 3.10+ environment.

```powershell
python -m pip install requests pymupdf openpyxl
python tools/cretaceous/lengths.py --cache "$env:TEMP\fern-lengths"
python tools/cretaceous/lengths.py --cache "$env:TEMP\fern-lengths" --check
```

Omit the cache option for fresh downloads. The two local CSVs are reviewed
inputs. If a taxon changes, check its identity and update the matching rows.
