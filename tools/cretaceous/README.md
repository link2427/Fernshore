# Fernshore’s Cretaceous roster

[The game table](../../game/scripts/fossils.gd) contains 1,242 species in 1,128 genera.
It includes early birds. Fossil sampling is incomplete, species boundaries change, and
the database can lag behind publications. The count refers to this particular selection
of named animals. It cannot represent every dinosaur that lived.

## Source and selection

The 28 December 2026 snapshot uses the Paleobiology Database (PBDB) 1.2
[classification](https://paleobiodb.org/data1.2/taxa/list.csv?base_name=Dinosauria&interval=Cretaceous&show=class,ecospace,locality,type&limit=all)
and [occurrences](https://paleobiodb.org/data1.2/occs/list.csv?base_name=Dinosauria&interval=Cretaceous&show=loc&limit=all)
for Dinosauria worldwide during the Cretaceous. The [PBDB user guide](https://escholarship.org/content/qt9gg7n69f/qt9gg7n69f.pdf)
describes its CC0 data and taxonomic opinions. Each record carries a PBDB taxon number
for checking the source, such as [54833 for Tyrannosaurus rex](https://paleobiodb.org/data1.2/taxa/single.json?id=54833&show=full).

The [accepted regular species query](https://paleobiodb.org/data1.2/taxa/list.csv?base_name=Dinosauria&interval=Cretaceous&rank=species&status=accepted&pres=regular&limit=all)
returned 1,260 names. The generator walks the full parent tree so it can also detect
trace genera and reconstruct missing family assignments. It removed 19 names and
reinstated one skeleton.

| Change | Reason |
| --- | --- |
| −7 | *Fuscinapedis*, *Ignotornis*, *Salfitichnus*, *Saurexallopus* and *Yacoraitichnus* have trace genera. *Himeoolithus* and *Subtiliolithus* have egg types. |
| −5 | *Minimocursor*, *Uragasaurus*, *Chaoyangsaurus*, *Xuanhuaceratops* and *Tytthostonyx* lack a matching occurrence wholly within the period in these downloads. The filter uses PBDB collection limits of 143.1 to 66 Ma. [Shenqiornis](https://doi.org/10.1111/j.1755-6724.2010.00156.x) is retained based on its published Early Cretaceous description. |
| −3 | We excluded Jurassic [Megalosaurus](https://www.nhm.ac.uk/discover/dino-directory/megalosaurus.html), *Duriatitan* (Barrett, Benson and Upchurch, 2010, *Dinosaurs of Dorset, Part II*) and the poorly provenanced *Scansoriopteryx*. [Mamenchisaurus anyuensis](https://doi.org/10.1016/j.cretres.2019.07.006) has an Aptian age estimate. |
| −3 | The provisional names *Ovoraptor*, *Ornithoides* and *Fenestrosaurus* would duplicate the 1924 Mongolian finds represented by *Velociraptor*, *Saurornithoides* and [Oviraptor](https://research.amnh.org/paleontology/search.php?action=detail&specimen_id=49384). |
| −1 | The specimen attributed to *Yezosaurus* is [a mosasaur skull, MCM.M0009](https://www.morphomuseum.com/specimens/view/427). |
| +1 | PBDB flags *Shri rapax* as a form taxon, but [the description](https://doi.org/10.1080/08912963.2025.2530148) identifies the articulated skeleton MPC-D 102/117. |

## Using the records

- **Age** gives the interval of a representative fossil collection, preferring the type locality.
  A range can indicate uncertainty in the age of one find. Some collections have broad age limits.
- **Countries** are present-day locations of reported finds, with two-letter codes.
  Where available, the generator prefers records without question marks or *cf.* or *aff.* qualifiers.
- **Group** is the family or the nearest named higher group available in the tree.
  The separate body plan field matches anatomy and animation across 25 groups.
  Several groups include relatives whose exact placement is disputed.
- **Diet** starts with the PBDB ecological classification. A mixed diet becomes omnivory.
  Preferences model feeding choices, with uncertainty especially high for fragmentary finds.
  The code applies some findings to relatives when direct evidence is missing.
- **Length** comes from [the separate measurement pass](lengths.md). The roster carries no measurements.

Sources for diet choices include [fish remains in spinosaurs](https://doi.org/10.1038/s41598-020-66261-w),
[early birds’ digestive remains](https://doi.org/10.1111/pala.12453),
[Vegavis skull anatomy](https://doi.org/10.1038/s41586-024-08390-0),
[leaves in Jeholornis](https://doi.org/10.1038/s41467-023-40311-z),
[Eogranivora seeds](https://pmc.ncbi.nlm.nih.gov/articles/PMC5805944/),
[possible insect feeding in alvarezsaurids](https://doi.org/10.1016/j.cub.2021.06.013),
[therizinosaur teeth](https://doi.org/10.1371/journal.pone.0063423),
[Falcarius claws](https://doi.org/10.1038/s42003-023-04552-4),
[Fukuivenator dentition](https://doi.org/10.1038/srep20478),
[Berthasaura jaws](https://doi.org/10.1038/s41598-021-01312-4) and
[Oviraptor’s uncertain diet](https://www.amnh.org/explore/ology/ology-cards/019-oviraptor-philoceratops).

## Models, reference photographs and behaviour

The guide and the island use the same articulated meshes. Each animal starts with
one of 25 anatomical groups. Related species share geometry and motion, with
individual adjustments to such features as the snout, crest, frill, horns, armour
and plumage where evidence permits. These are procedural reconstructions. Many
species lack enough material for an independent full-body model. The guide scales
the nose-to-tail span in a neutral pose and can show the player's survivor beside it.
Young animals are smaller on the island.

The modelling notes link the photographs, skeletal diagrams and studies used for
each group. The game creates its own surfaces and requires no external images.

- [Large and small predatory dinosaurs](theropods.md)
- [Early birds, feathered theropods and flight](plumage.md)
- [Ornithopods and dome-headed dinosaurs](ornithopods.md)
- [Long-necked, horned and armoured dinosaurs](quadrupeds.md)
- [Length sources, conversions and inference](lengths.md)
- [Feeding, reproduction, defence, movement and simulation limits](behavior.md)

Most colouring is speculative. Four palettes draw on published evidence for
[tail bands in *Sinosauropteryx*](https://www.bristol.ac.uk/news/2017/october/feathered-dinosaur-camouflage.html),
[reddish pigment in *Borealopelta*](https://www.bristol.ac.uk/news/2017/august/dinosaur-skin-.html),
[iridescent feathers in *Microraptor*](https://www.amnh.org/explore/news-blogs/microraptor-black-iridescent-feathers)
and [countershading in *Psittacosaurus*](https://www.bristol.ac.uk/news/2016/september/dinosaur-colour-patterns.html).
Exact hues and the extension of a specimen's pattern to other members of the genus
are artistic choices.

## Updating

Run with Python 3.10 or later from the repository root. The game uses the included script
offline and requires neither Python nor access to PBDB.

```powershell
python tools/cretaceous/roster.py --cache "$env:TEMP\fern-pbdb"
python tools/cretaceous/roster.py --cache "$env:TEMP\fern-pbdb" --check
```

Omit `--cache` to query PBDB again. Use `--check` alone to compare a live download
without replacing the table. Review additions, removals and changed taxon numbers
before shipping a new catalogue because the game uses these identifiers in saves.
Regenerate lengths after changing the roster.
