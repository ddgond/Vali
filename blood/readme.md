# Vali in Blood

The whole `vali` command-line tool, rewritten in [Blood](https://blood-lang.org/). It has the same commands, reads the same definitions, settings and downloaded data as the .NET version and writes the same files, only faster. It matches the .NET code as of `392b1e3` (3.2.1 with value grids).

## Build and run

With Nix:

```bash
nix run 'github:ddgond/Vali/globetrotter?dir=blood' -- generate --file map.json
```

Without it, you need Blood 0.0.20 and clang 16 or newer. The result runs on Intel Haswell, AMD Zen and newer CPUs.

```bash
blood build -o vali    # the first time, this downloads Blood's http and zip packages
blood test
./vali generate --file map.json
```

It looks for the data where the .NET version does: in `VALI_DOWNLOAD_FOLDER`, then in the folder from `vali set-download-folder`, then in the default one.

With `VALI_SEED=1`, or any other whole number, the same definition and data always give the same map. Its locations are still picked at random, and every seed gives a different map.

`VALI_DETERMINISTIC=1` is only for comparing the two versions: both then make the same map, byte for byte. It isn't for maps to play, because it leaves nothing to chance. It ignores location probabilities and takes the oldest OpenStreetMap nodes first, which gives far more main roads. There's one exception: with location probabilities, the .NET version still picks at random for `EvenlyByDistanceWithinCountry` and for countries in `treatCountriesAsSingleSubdivision`.

## Speed

Seconds on an Intel N150 with 4 cores. The world map's data (45 GB) came from the disk, the rest from memory.

| Map | .NET 10 | Blood | |
| --- | ---: | ---: | ---: |
| 100,000 locations in Argentina | 5.7 | 0.34 | 17x |
| 100,000 in six countries | 26 | 2.7 | 10x |
| The same with a neighbor filter | 73 | 3.7 | 20x |
| 100,000 in the world, with a value grid | 698 | 162 | 4x |

Most of this comes from doing the work differently, not from the language. The same loops for reading, sorting and spacing locations take 1.2 to 1.4 times as long in C# as in Blood.

- It reads only the properties that a map uses, straight into columns, instead of making objects for every location.
- It finds nearby locations with a hash grid as fine as the distance that's asked for.
- It runs a filter on a thousand locations at a time, one condition after another.
- It has the disk start on the next files while it works on the current ones.

`vali set-parallelism 1` makes it work on one region at a time. That's slower, but takes about half the memory.

## Differences from the .NET version

Everywhere:

- There's no telemetry and no banner.
- The exit code is 1 if a command didn't work. The .NET version's is always 0.
- Connections use Blood's own TLS library, which its authors call pre-alpha and unaudited. Vali doesn't send any secrets, but someone who breaks it could change what's downloaded.

`download`:

- With `--updates`, locations that are there already aren't added a second time.
- Ctrl+C stops it. The next time, it goes on from there.

`generate`:

- It only downloads the regions that a map needs, not whole countries.
- It shows how many regions are done instead of a live view. To stop early, type `s` and press Enter.
- A `gte`, `lte` or percentage neighbor filter without a `limit` is refused, since it gives an empty map in the .NET version.
- In expressions, properties that can be missing, such as `Elevation`, can be compared with decimals, which the .NET version refuses. `HighwayType` can't be joined with a text.
- `panoVerificationStrategy` never puts an unofficial panorama in the place of one of Google's own. If a lookup fails, the second try follows the same strategy and expression as the first. `panoVerificationParallelism` counts, up to 600.
- The `Heading` tag is rounded. Tags such as `Elevation-500` have the right range, and like `IsScout` they're about the panorama that was looked up.

`live-generate`:

- To stop early, type `s` and press Enter. It saves what it has after every round, and goes on from there the next time without changing what's in the file.
- It looks up fewer places at a time, so there are fewer locations beyond the goal.
- `Season` tags work, and `zoom` can have decimals.
- With `geoJsonFiles` it only looks inside those areas, and doesn't need the points along roads.
- Mistakes in a definition are explained instead of ignored, such as tags for what Google doesn't know.

## Where things are

| File | |
| --- | --- |
| `main`, `settings`, `ask`, `print`, `stop` | The commands, their settings, and talking with whoever runs them |
| `generate`, `live` | The steps from a definition to a map, from the data or from Google |
| `definition`, `defaults`, `validate`, `json` | Reading and checking a definition |
| `download`, `bzip2`, `store`, `roads` | Getting the data, and where it is |
| `files`, `grid`, `area`, `places`, `external` | The other files that a map uses |
| `table` | Reading location data into columns |
| `expr/` | Filter and heading expressions |
| `rules`, `near` | Deciding which locations a map can use |
| `regions`, `distribute`, `distances`, `geo` | Choosing locations that lie apart |
| `google`, `panos`, `verify` | Looking up panoramas |
| `output`, `tags`, `report`, `text`, `decimal` | Writing the results the way .NET does |
| `listing`, `tally`, `starter`, `spacing` | The smaller commands |
| `data/` | Weights, countries, subdivisions and continent borders |

`vali subdivisions --country US --code` works out from the data what `data/subdivisions.blood` should say about a country.
