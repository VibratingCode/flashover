#include "world.gdshaderinc"
uniform sampler2DArray surf_a : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray surf_n : filter_linear_mipmap, repeat_enable;
uniform bool local_pattern = false;
uniform bool skinned = false;    // a person: the pattern stays with the cloth, and four colours are chosen per person
uniform vec3 tint1 = vec3(1.0);
uniform vec3 tint2 = vec3(1.0);
uniform vec3 tint3 = vec3(1.0);
uniform vec3 tint4 = vec3(1.0);
uniform float body_temp = 0.0;
uniform float ground_wet = 0.0;
uniform float power = 1.0;
uniform float ext_k = -1.0;      // -1: per-vertex, otherwise how much of the outside light reaches this object
uniform float hot_mul = 1.0;
uniform sampler3D mat_tex : filter_linear, repeat_disable;  // a: what fills a cell, 1 = furniture
varying vec3 wp; varying vec3 wn; varying vec3 pp; varying vec3 pn;
varying flat int pat;
varying flat vec2 mre;           // metal, glow
varying float rgh;
const float TILE[22] = {1.0, 1.4, 1.28, 1.29, 1.2, 1.2, 0.4, 0.9, 0.5, 0.8, 2.2, 1.5, 3.2, 0.36, 0.95, 1.0, 1.0, 0.9, 0.72, 1.0, 1.0, 1.0};

// Light from one body of fire, blocked softly by furniture standing in between.
void seat_light(vec4 f, vec3 p, vec3 n, vec3 v, float r, float jit, inout vec3 dif, inout vec3 spc) {
	if (f.w < 0.02) return;
	vec3 d = f.xyz - p; float r2 = dot(d, d); float len = sqrt(r2); vec3 l = d / len;
	float nl = max(dot(n, l) * 0.85 + 0.15, 0.0) * f.w / (r2 + 0.9);
	if (nl < 0.004) return;
	float sh = 1.0;
	float far = max(len - 0.75, 0.0);
	for (float i = 0.0; i < 7.0; i += 1.0) {
		float t = 0.42 + (i + jit) / 7.0 * (far - 0.42);
		if (t > far) break;
		sh *= 1.0 - 0.62 * smoothstep(0.55, 0.95, textureLod(mat_tex, (p + n * 0.12 + l * t - sim_o) / SIM_S, 0.0).a);
	}
	vec3 c = vec3(1.0, 0.43, 0.13) * nl * sh * 5.5;
	dif += c; spc += c * ggx(n, v, l, max(r, 0.14)) * 1.6;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	pp = local_pattern ? VERTEX : wp;
	pn = local_pattern ? NORMAL : wn;
	if (skinned) {
		pp = CUSTOM0.xyz;
		int slot = int(CUSTOM0.w + 0.5);
		COLOR.rgb *= slot == 1 ? tint1 : (slot == 2 ? tint2 : (slot == 3 ? tint3 : (slot == 4 ? tint4 : vec3(1.0))));
	}
	pat = int(UV2.x + 0.5); rgh = UV2.y; mre = UV;
}

void fragment() {
	vec3 n0 = normalize(wn), an = abs(pn), N = n0;
	float dist = length(CAMERA_POSITION_WORLD - wp);
	vec3 V = (CAMERA_POSITION_WORLD - wp) / dist;
	bool ax_y = an.y > max(an.x, an.z) , ax_x = an.x > an.z;
	if (pat == 4) ax_y = true;
	vec2 q = ax_y ? pp.xz : (ax_x ? vec2(pp.z, -pp.y) : vec2(pp.x, -pp.y));
	int layer = pat > 18 ? 0 : pat;
	vec2 uv = q / TILE[pat];
	vec4 A = texture(surf_a, vec3(uv, float(layer)));
	vec3 Nt = texture(surf_n, vec3(uv, float(layer))).xyz;
	vec3 col = COLOR.rgb * (pat == 18 ? A.rgb * 1.6 / max(COLOR.rgb, vec3(0.2)) * 0.6 : A.rgb * 2.0);
	if (pat == 14) col = mix(vec3(0.42, 0.012, 0.01), vec3(0.75, 0.5, 0.02), step(0.5, A.r));
	float rough = clamp(rgh + (A.a - 0.5) * 0.35, 0.05, 1.0);
	vec2 nn = (Nt.xy - 0.5) * 2.0 * clamp(1.0 - dist / 30.0, 0.0, 1.0);
	N = normalize(n0 + (ax_y ? vec3(nn.x, 0.0, nn.y) : (ax_x ? vec3(0.0, -nn.y, nn.x) : vec3(nn.x, -nn.y, 0.0))));
	float metal = mre.x, glow = mre.y;
	if (pat == 19) { glow *= flash.x; col *= 0.35 + flash.x; }
	if (pat == 20) { glow *= flash.y; col *= 0.35 + flash.y; }
	if (pat == 21) glow *= power;
	vec3 em = COLOR.rgb * glow;

	float temp = 18.0, L = 0.0; vec3 amb = sky_light * 1.3;
	float ext = ext_k < 0.0 ? COLOR.a : ext_k;
	vec3 u = (wp + n0 * 0.10 - sim_o) / SIM_S;
	float wet = 0.0;
	if (in_box(u)) {
		vec4 s = texture(surf_tex, u);
		if (local_pattern) s = vec4(0.0, s.g, s.b * 0.4, s.a * 0.15); // things that move do not take the scorching of the spot they pass
		vec4 nz = texture(noise_tex, q * 0.55);
		float nb = nz.r * 0.6 + nz.g * 0.4;
#ifdef HOLES
		if (s.r + (nb - 0.5) * 0.9 > 0.95) discard;
#endif
		float ch = smoothstep(0.14, 0.58, s.r + (nb - 0.5) * 0.7 * smoothstep(0.02, 0.2, s.r));
		float soot = clamp(s.a * (0.6 + 0.8 * nb), 0.0, 0.94);
		col = mix(col, vec3(0.018, 0.016, 0.015), soot * 0.88);
		float crack = abs(nz.g * 2.0 - 1.0);
		col = mix(col, vec3(0.012, 0.011, 0.010) + 0.05 * nz.b * crack, ch);
		rough = mix(rough, 0.95, max(ch, soot * 0.7)); metal *= 1.0 - max(ch, soot);
		em *= (1.0 - ch) * (1.0 - soot * 0.8);
		wet = smoothstep(0.02, 0.35, s.b);
		col *= 1.0 - 0.35 * wet; rough = mix(rough, 0.10 + 0.25 * nz.b, wet * 0.85); N = normalize(mix(N, n0, wet * 0.6));
		float blanket = smoothstep(1.62, 2.3, s.b) * smoothstep(0.30, 0.62, nz.r + nz.g * 0.5 + (s.b - 1.6) * 0.45);
		col = mix(col, vec3(0.86, 0.88, 0.86), blanket * 0.92); rough = mix(rough, 0.85, blanket);
		float k = clamp((s.g - 400.0) / 480.0, 0.0, 1.0);
		float pulse = 0.55 + 0.45 * texture(noise_tex, q * 0.2 + vec2(TIME * 0.03, TIME * 0.05)).a * 1.6;
		// a bed of embers: a broad glow that breathes, with brighter cracks in the char
		float bed = smoothstep(0.25, 0.75, nb) * 0.55 + 0.12, seam = smoothstep(0.16, 0.0, crack);
		em += vec3(1.0, 0.15 + 0.17 * k, 0.015 + 0.03 * k) * k * k * (1.7 * bed + 2.2 * seam) * smoothstep(0.1, 0.5, s.r) * pulse * (1.0 - wet);
		temp = mix(s.g, min(s.g, 24.0), wet * 0.75);
		vec4 lf = texture(light_tex, (wp + n0 * 0.36 - sim_o) / SIM_S);
		vec4 lb = texture(light_tex, (wp + (n0 + N) * 0.45 - sim_o) / SIM_S);
		amb = mix(lf.rgb, lb.rgb, 0.6); L = mix(lf.a, lb.a, 0.6);
		float fl = (fx_level > 0.5 ? 0.50 : 0.72) + 0.56 * texture(noise_tex, vec2(wp.x * 0.05 + TIME * 0.35, wp.z * 0.05 - TIME * 0.27)).r;
		L *= fl;
	}
	if ((CAMERA_VISIBLE_LAYERS & uint(1 << 19)) != uint(0)) { // thermal camera
		if (body_temp > 0.0) temp = max(temp * 0.8, body_temp);
		float v = pow(clamp((temp - 8.0) / 592.0, 0.0, 1.0), 0.36);
		ALBEDO = vec3(clamp(v * (0.8 + 0.2 * abs(dot(N, V))) + (A.r - 0.5) * 0.05, 0.0, 1.0));
	} else {
		if (ground_wet > 0.0 && n0.y > 0.7) {
			float pud = smoothstep(0.50, 0.62, texture(noise_tex, wp.xz * 0.09).a + ground_wet * 0.1);
			wet = max(wet, ground_wet * (0.4 + 0.6 * pud));
			col *= 1.0 - 0.4 * ground_wet; rough = mix(rough, mix(0.4, 0.05, pud), ground_wet); N = normalize(mix(N, n0, pud * ground_wet));
		}
		vec3 fire = vec3(1.0, 0.40, 0.115) * L;
		vec3 dif = amb + fire * 1.5, spc = vec3(0.0);
		float fres = pow(1.0 - max(dot(N, V), 0.0), 5.0);
		if (ext > 0.02) {
			vec3 d2 = vec3(0.0), s2 = vec3(0.0);
			outside(wp, N, V, max(rough, 0.12), d2, s2);
			dif = mix(dif, d2 + fire * 1.5, ext); spc += s2 * ext;
		}
		if (fx_level > 0.5 && L > 0.015) { // only where the fire is known to reach, so walls still stop it
			float reach = smoothstep(0.015, 0.16, L), jit = ign(FRAGCOORD.xy);
			vec3 d3 = vec3(0.0), s3 = vec3(0.0);
			seat_light(seat_a, wp, N, V, rough, jit, d3, s3); seat_light(seat_b, wp, N, V, rough, jit, d3, s3);
			dif += d3 * reach; spc += s3 * reach;
		}
		vec3 ld = lamp_pos - wp; float ll = length(ld); ld /= ll;
		float hl = cone(wp) * max(dot(N, ld), 0.0);
		dif += hl * vec3(1.0, 0.97, 0.9);
		spc += hl * ggx(N, V, ld, max(rough, 0.1)) * vec3(1.0, 0.97, 0.9);
		if (pat == 15) em += COLOR.rgb * (cone(wp) * 0.7 * pow(max(dot(ld, V), 0.0), 8.0) + 0.03 + 0.10 * (flash.x + flash.y) * ext);
		vec3 F0 = mix(vec3(0.04), col, metal);
		if (rough < 0.55) { // soft reflection from the light field, or a night sky outdoors
			vec3 R = reflect(-V, N); vec3 ru = (wp + R * 0.9 - sim_o) / SIM_S;
			vec4 rl = in_box(ru) ? texture(light_tex, ru) : vec4(sky_light * (1.4 + 1.6 * smoothstep(-0.1, 0.35, R.y)), 0.0);
			spc += (rl.rgb + vec3(1.0, 0.42, 0.12) * rl.a * 2.0 * (0.6 + 0.8 * step(0.0, R.y))) * (1.0 - rough * 1.6);
		}
		vec3 c = col * (1.0 - metal) * dif + spc * (F0 + (1.0 - F0) * fres * (1.0 - rough)) + em;
		if (metal > 0.5) c += col * dif * 0.25;
		vec4 sm = smoke(CAMERA_POSITION_WORLD, wp, mix(ign(FRAGCOORD.xy), 0.5, fx_level > 1.5 ? 0.78 : (fx_level > 0.5 ? 0.55 : 0.0)), smoke_steps);
		ALBEDO = tonemap(c * sm.a + sm.rgb);
	}
}
