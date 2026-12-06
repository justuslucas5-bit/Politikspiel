shader_type canvas_item;
// Färbt die Provinz-ID-Karte ein. Jedes Pixel von provinces.png trägt eine Provinznummer
// (Rot + 256 * Grün). Die Farbe je Provinz kommt aus color_tex, die bei jedem Kartenmodus
// neu befüllt wird. So bleibt die Karte auch mit tausenden Provinzen schnell.

uniform sampler2D id_tex : filter_nearest, repeat_disable;
uniform sampler2D color_tex : filter_nearest, repeat_disable;  // 256 x N, Alpha = Besitzer
uniform vec2 id_size = vec2(2400.0, 2142.0);
uniform int selected_id = -1;
uniform int hovered_id = -1;
uniform int selected_owner = -1;
uniform vec4 sea_color : source_color = vec4(0.09, 0.125, 0.19, 1.0);
uniform vec4 border_color : source_color = vec4(0.05, 0.06, 0.08, 1.0);

float decode_id(vec4 c) {
	return floor(c.r * 255.0 + 0.5) + floor(c.g * 255.0 + 0.5) * 256.0;
}

vec4 lookup(float id) {
	return texelFetch(color_tex, ivec2(int(mod(id, 256.0)), int(id / 256.0)), 0);
}

float id_at(vec2 uv) {
	return decode_id(texture(id_tex, uv));
}

void fragment() {
	vec2 texel = 1.0 / id_size;
	// Linienbreite: mindestens ein Kartenpixel, beim Herauszoomen etwa ein Bildschirmpixel
	vec2 d = max(texel * 0.75, fwidth(UV) * 0.9);
	float id = id_at(UV);
	vec4 col;
	if (id < 0.5) {
		col = sea_color;
	} else {
		col = lookup(id);
		float owner = col.a;
		col.a = 1.0;
		float n1 = id_at(UV + vec2(d.x, 0.0));
		float n2 = id_at(UV - vec2(d.x, 0.0));
		float n3 = id_at(UV + vec2(0.0, d.y));
		float n4 = id_at(UV - vec2(0.0, d.y));
		bool province_edge = n1 != id || n2 != id || n3 != id || n4 != id;
		bool country_edge = false;
		bool coast = n1 < 0.5 || n2 < 0.5 || n3 < 0.5 || n4 < 0.5;
		if (province_edge) {
			country_edge = (n1 > 0.5 && abs(lookup(n1).a - owner) > 0.001)
				|| (n2 > 0.5 && abs(lookup(n2).a - owner) > 0.001)
				|| (n3 > 0.5 && abs(lookup(n3).a - owner) > 0.001)
				|| (n4 > 0.5 && abs(lookup(n4).a - owner) > 0.001);
		}
		int iid = int(id + 0.5);
		if (iid == hovered_id) {
			col.rgb = mix(col.rgb, vec3(1.0), 0.18);
		}
		if (selected_owner >= 0 && int(owner * 255.0 + 0.5) == selected_owner) {
			col.rgb = mix(col.rgb, vec3(1.0), 0.10);
		}
		if (iid == selected_id) {
			float stripe = step(0.5, fract((FRAGCOORD.x + FRAGCOORD.y) / 10.0));
			col.rgb = mix(col.rgb, vec3(1.0, 0.93, 0.6), 0.25 + 0.12 * stripe);
		}
		if (country_edge || coast) {
			col.rgb = mix(col.rgb, border_color.rgb, 0.85);
		} else if (province_edge) {
			col.rgb = mix(col.rgb, border_color.rgb, 0.35);
		}
	}
	COLOR = col;
}
