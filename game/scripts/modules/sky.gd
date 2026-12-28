class_name Weather extends Module
## Seasons and weather. Everybody else reads these; this module sets them and keeps them the same on every computer.

enum { SPRING, SUMMER, AUTUMN, WINTER }
var season := SPRING
var year_part := 0.0           # 0 to 1 through the year
var rain := 0.0                # 0 to 1
var snow := 0.0
var fog := 0.0
var storm := 0.0
var wind := Vector2(0.3, 0.1)  # length 0 to 1

## Air temperature in degrees Celsius
func temperature(p: Vector2) -> float: return 20.0 - main.island.climate(p) * 28.0 - main.dark() * 7.0
