shader_type canvas_item;
#include "res://art/cave_rock.gdshaderinc"
varying vec2 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	Rock r = cave(TEXTURE, UV, world, TIME);
	NORMAL = r.normal;
	COLOR = vec4(r.color, 1.0);
}
