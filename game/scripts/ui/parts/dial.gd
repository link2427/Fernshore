class_name UIDial extends Control
## The time of day, the season and the weather in one round picture: the sun and the moon pass over a small horizon.

const SEASONS := [Color("8cc26a"), Color("e8c24d"), Color("d9803a"), Color("9cc4dd")]
var clock := 0.3
var day := 1
var season := 0
var year := 0.0
var sky := ""                  # "rain", "snow", "storm", "fog" or nothing
var degrees := 20

func _init() -> void:
	custom_minimum_size = Vector2(76, 76)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func put(time: float, d: int, s: int, part: float, weather: String, temp: float) -> void:
	var before := [int(clock * 288.0), day, season, sky, degrees]
	clock = time
	day = d
	season = s
	year = part
	sky = weather
	degrees = roundi(temp)
	if before == [int(clock * 288.0), day, season, sky, degrees]: return
	var m := int(clock * 1440.0)
	tooltip_text = "Day %d, %s\n%02d:%02d\n%d °C" % [day, ["spring", "summer", "autumn", "winter"][season], m / 60, m % 60, degrees]
	queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	var r := minf(c.x, c.y) - 5.0
	var light := clampf(-cos(clock * TAU) * 1.6 + 0.45, 0.0, 1.0)
	var low := clampf(1.0 - absf(-cos(clock * TAU)) * 3.0, 0.0, 1.0)
	draw_circle(c, r + 5.0, Color(0.045, 0.068, 0.07, 0.85), true, -1.0, true)
	draw_circle(c, r - 3.0, Color("182238").lerp(Color("5f9cc4"), light).lerp(Color("d98a52"), low * 0.55), true, -1.0, true)
	if light < 0.4: for i in 7: draw_circle(c + Vector2.from_angle(i * 2.4 + 0.5) * (8.0 + i * 2.6) * Vector2(1, 0.7) - Vector2(0, 6), 0.9, Color(1, 1, 1, 0.75 - light * 1.8))
	for k: Array in [["sun", clock - 0.25, 20.0, Color("ffd667")], ["moon", clock - 0.75, 15.0, Color("e6e9f2")]]:
		var a: float = PI + k[1] * TAU
		var p := c + Vector2(cos(a) * r * 0.62, sin(a) * r * 0.60 + r * 0.18)
		if sin(a) < 0.25: draw_texture_rect(UI.icon(k[0]), Rect2(p - Vector2(k[2], k[2]) * 0.5, Vector2(k[2], k[2])), false, k[3])
	var hill := PackedVector2Array()
	for i in 25:
		var a := PI * 0.12 + (PI - PI * 0.24) * i / 24.0
		hill.append(c + Vector2(cos(a), sin(a)) * (r - 3.0))
	for i in 9: hill.append(c + Vector2(lerpf(-cos(PI * 0.12), cos(PI * 0.12), i / 8.0) * (r - 3.0), (r - 3.0) * sin(PI * 0.12) - sin(i * 0.9) * 2.5))
	draw_colored_polygon(hill, Color("0f1a18").lerp(Color("35503a"), light))
	if sky != "": draw_texture_rect(UI.icon(sky), Rect2(c + Vector2(-9, -9), Vector2(18, 18)), false, Color(1, 1, 1, 0.92))
	for i in 4: draw_arc(c, r + 1.0, -PI / 2.0 + i * PI / 2.0 + 0.05, -PI / 2.0 + (i + 1) * PI / 2.0 - 0.05, 16, Color(SEASONS[i], 0.95 if i == season else 0.22), 3.0, true)
	var y := -PI / 2.0 + year * TAU
	draw_circle(c + Vector2.from_angle(y) * (r + 1.0), 3.0, UI.INK, true, -1.0, true)
	var f := UILook.font(700)
	var w := f.get_string_size(str(day), HORIZONTAL_ALIGNMENT_CENTER, -1, 12).x
	draw_string(f, c + Vector2(-w * 0.5, r - 7.0), str(day), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UI.INK)
