class_name Models
## Every model is assembled from primitives in code. Models face -Z.
static var mats := {}
const SHINY := {"tile": 0.0, "metal": 0.35, "plate": 0.4, "rust": 0.15, "container": 0.2, "server": 0.3}

static func surface(m: String) -> Material:
	if mats.has(m):
		return mats[m]
	if m == "water":
		var s := ShaderMaterial.new()
		s.shader = Shader.new()
		s.shader.code = """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
varying vec3 wp;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; }
float w(vec2 p){ return sin(p.x*1.3+TIME*1.1)*0.5+sin(p.y*1.7-TIME*0.9)*0.5+sin((p.x+p.y)*2.9+TIME*1.7)*0.25+sin((p.x-p.y)*5.1-TIME*2.3)*0.12; }
void fragment(){
	float e=0.08; float h=w(wp.xz);
	vec3 n=normalize(vec3(h-w(wp.xz+vec2(e,0)),e*7.0,h-w(wp.xz+vec2(0,e))));
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.0)).xyz);
	ALBEDO=mix(vec3(0.02,0.10,0.07),vec3(0.06,0.24,0.15),h*0.3+0.4);
	ROUGHNESS=0.06; METALLIC=0.1; SPECULAR=0.8; ALPHA=0.78;
	EMISSION=vec3(0.01,0.06,0.035)*(0.6+0.4*h);
}"""
		mats[m] = s
		return s
	if m == "lava":
		var s := ShaderMaterial.new()
		s.shader = Shader.new()
		s.shader.code = """
shader_type spatial;
varying vec3 wp;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
float h(vec2 p){ return fract(sin(dot(p,vec2(12.98,78.23)))*43758.5); }
float s(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
void fragment(){
	vec2 p=wp.xz*0.8; float t=TIME*0.12;
	float q=s(p+vec2(t,-t))*0.5+s(p*2.3-vec2(t*2.0,t))*0.3+s(p*5.1+t)*0.2;
	float c=smoothstep(0.42,0.7,q);
	ALBEDO=mix(vec3(0.06,0.02,0.015),vec3(0.8,0.25,0.03),c); ROUGHNESS=0.8;
	EMISSION=mix(vec3(0.15,0.015,0.0),vec3(3.2,0.85,0.08),c);
}"""
		mats[m] = s
		return s
	var t := StandardMaterial3D.new()
	t.albedo_texture = load("res://assets/tex/%s_a.res" % m)
	t.normal_enabled = true
	t.normal_texture = load("res://assets/tex/%s_n.res" % m)
	t.roughness_texture = load("res://assets/tex/%s_r.res" % m)
	t.metallic = SHINY.get(m, 0.0)
	if m == "server":
		t.emission_enabled = true
		t.emission_texture = t.albedo_texture
		t.emission_energy_multiplier = 1.6
	mats[m] = t
	return t

const SKIN_CODE := """
shader_type spatial;
uniform sampler2D alb : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D pack : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float metal = 0.0; uniform float shine = 0.0; uniform float relief = 0.014; uniform float fine = 1.0; uniform float wet = 0.0; uniform float depth_on = 1.0;
varying vec3 wp; varying vec3 wn; varying flat vec4 side;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; wn=NORMAL; side=COLOR; }
void fragment(){
	float dist=length(VERTEX); float near=1.0-smoothstep(5.0,16.0,dist);
	vec2 uv=UV;
	if(depth_on>0.5 && near>0.0){   // grooves shift against the surface as you walk past
		vec3 v=normalize(VIEW); vec2 t=vec2(dot(v,TANGENT),-dot(v,BINORMAL))/max(dot(v,NORMAL),0.35);
		uv-=t*(1.0-texture(pack,uv).g)*relief*near;
	}
	vec3 col=texture(alb,uv).rgb; vec3 pk=texture(pack,uv).rgb;
	bool flat_=abs(wn.y)>0.5;
	vec2 at=flat_?wp.xz:vec2(wp.x+wp.z,wp.y);
	// Large blotches hide that the picture repeats; fine grain shows up close
	float big=texture(noise,at*0.031).r*0.6+texture(noise,at*0.083+0.37).g*0.4;
	col*=0.72+big*0.56;
	vec3 g=texture(noise,uv*7.0).rgb;
	col*=1.0+(g.g-0.5)*0.55*near*fine;
	// Soft shadow where surfaces meet
	float ao=1.0; float grime=0.0;
	if(flat_){
		vec4 d=vec4(UV2.x,2.0-UV2.x,UV2.y,2.0-UV2.y);
		vec4 s=side*exp(-d*2.6); ao=(1.0-0.62*s.x)*(1.0-0.62*s.y)*(1.0-0.62*s.z)*(1.0-0.62*s.w);
		vec4 e=side*exp(-d*5.0); grime=max(max(e.x,e.y),max(e.z,e.w))*0.55;
	} else {
		float low=UV2.y; float high=side.a*16.0-UV2.y;
		ao=(1.0-0.6*exp(-low*2.2))*(1.0-0.5*exp(-max(high,0.0)*2.0)*step(0.01,side.a));
		ao*=(1.0-0.5*side.r*exp(-UV2.x*2.6))*(1.0-0.5*side.g*exp(-(2.0-UV2.x)*2.6));
		grime=exp(-low*1.7)*0.75;
		float run=texture(noise,vec2(at.x*0.42,at.y*0.018)).r;
		grime+=smoothstep(0.52,0.75,run)*0.5*exp(-max(high,0.0)*0.35)*side.a/(side.a+0.02);
	}
	grime=clamp(grime*(0.35+big*1.3),0.0,0.8);
	col=mix(col,col*vec3(0.36,0.31,0.26),grime);
	float rough=clamp(pk.r+(g.r-0.5)*0.16*near+grime*0.25,0.05,1.0);
	NORMAL_MAP=texture(nrm,uv).rgb; NORMAL_MAP_DEPTH=1.15;
	if(near>0.0){
		float h1=g.g*0.6+g.r*0.4; vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
		vec3 r1=cross(dy,NORMAL),r2=cross(NORMAL,dx); float det=dot(dx,r1);
		float h=h1*0.006*fine*near; vec3 q=sign(det)*(dFdx(h)*r1+dFdy(h)*r2);
		NORMAL=normalize(abs(det)*NORMAL-clamp(q,-abs(det)*0.35,abs(det)*0.35));
	}
	if(wet>0.0 && flat_ && wn.y>0.0){   // rain collects in the low spots
		float p=smoothstep(0.5,0.32,big*0.7+pk.g*0.35)*wet; col*=1.0-0.35*wet; rough=mix(rough*(1.0-0.35*wet),0.04,p);
		NORMAL_MAP_DEPTH=mix(1.15,0.1,p);
	}
	ALBEDO=col*pk.b*ao; ROUGHNESS=rough; METALLIC=metal*(1.0-grime); SPECULAR=0.5*ao;
	EMISSION=col*shine;
}"""
static var skins := {}

static func skin(m: String) -> Material:
	## Walls, floors and ceilings of a level. Props use surface(), which needs no level data.
	## A name ending in ~ lies under the open sky and can get wet.
	var open := m.ends_with("~")
	if open and m.trim_suffix("~") in ["water", "lava"]: m = m.trim_suffix("~")
	if m in ["water", "lava"]: return surface(m)
	if skins.has(m): return skins[m]
	var key := m
	m = m.trim_suffix("~")
	var s := ShaderMaterial.new()
	if not mats.has("skin_shader"):
		mats["skin_shader"] = Shader.new()
		mats["skin_shader"].code = SKIN_CODE
	s.shader = mats["skin_shader"]
	s.set_shader_parameter("alb", load("res://assets/tex/%s_a.res" % m))
	s.set_shader_parameter("nrm", load("res://assets/tex/%s_n.res" % m))
	s.set_shader_parameter("pack", load("res://assets/tex/%s_r.res" % m))
	s.set_shader_parameter("noise", grain())
	s.set_shader_parameter("metal", SHINY.get(m, 0.0))
	s.set_shader_parameter("shine", 1.6 if m == "server" else 0.0)
	s.set_shader_parameter("relief", {"brick": 0.02, "rock": 0.03, "files": 0.022, "container": 0.02, "container2": 0.02, "marble": 0.0, "parquet": 0.004, "carpet": 0.004}.get(m, 0.012))
	s.set_shader_parameter("fine", {"marble": 0.12, "parquet": 0.3, "tile": 0.35, "goretile": 0.3, "wallpaper": 0.4}.get(m, 1.0))
	s.set_shader_parameter("depth_on", 1.0 if Cfg.quality > 0 else 0.0)
	skins[key] = s
	return s

static func soak(k: float) -> void:
	for m: String in skins:
		if m.ends_with("~"): skins[m].set_shader_parameter("wet", k)

static func mat(c: Color, metal := 0.0, rough := 0.6, glow := 0.0) -> StandardMaterial3D:
	var k := [c, metal, rough, glow]
	if mats.has(k):
		return mats[k]
	var t := StandardMaterial3D.new()
	t.albedo_color = c
	t.metallic = metal
	t.roughness = rough
	if c.a < 1: t.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0:
		t.emission_enabled = true
		t.emission = c
		t.emission_energy_multiplier = glow
	mats[k] = t
	return t

static func add(parent: Node3D, mesh: Mesh, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = m
	i.position = pos
	i.rotation_degrees = rot
	parent.add_child(i)
	return i

static func box(p: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return add(p, b, pos, m, rot)

static func cyl(p: Node3D, r: float, h: float, pos: Vector3, m: Material, rot := Vector3.ZERO, top := -1.0) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if top < 0 else top
	c.height = h
	c.radial_segments = 18
	c.rings = 1
	return add(p, c, pos, m, rot)

static func ball(p: Node3D, r: float, pos: Vector3, m: Material, squash := Vector3.ONE) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	s.radial_segments = 20
	s.rings = 10
	var i := add(p, s, pos, m)
	i.scale = squash
	return i

static func pill(p: Node3D, r: float, h: float, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h, r * 2)
	c.radial_segments = 16
	c.rings = 4
	return add(p, c, pos, m, rot)

static func pivot(p: Node3D, n: String, pos: Vector3) -> Node3D:
	var v := Node3D.new()
	v.name = n
	v.position = pos
	p.add_child(v)
	return v

# --- Sculpted models (see tools/bake_models.gd) ---------------------------
static var noise_tex: ImageTexture = null
const DETAIL := {   # roughness, metallic, noise scale, bump, grime
	skin=[0.52, 0.0, 9.0, 0.5, 0.35], cloth=[0.92, 0.0, 14.0, 0.7, 0.45], leather=[0.55, 0.0, 11.0, 0.55, 0.45], rubber=[0.6, 0.0, 8.0, 0.2, 0.3],
	metal=[0.36, 0.72, 7.0, 0.18, 0.5], paint=[0.4, 0.15, 6.0, 0.12, 0.4], paint2=[0.42, 0.15, 6.0, 0.12, 0.45], wood=[0.42, 0.0, 6.0, 0.35, 0.5],
	bone=[0.5, 0.0, 9.0, 0.35, 0.5], visor=[0.08, 0.6, 1.0, 0.0, 0.0], gloss=[0.06, 0.2, 1.0, 0.0, 0.0], glow=[0.4, 0.0, 1.0, 0.0, 0.0]}
const DETAIL_CODE := """
shader_type spatial;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float rough; uniform float metal; uniform float scale; uniform float bump; uniform float grime; uniform float glow; uniform float grain; uniform float painted;
instance uniform vec4 tint : source_color = vec4(1.0);
varying vec3 bp;
void vertex(){ bp = vec3(UV, UV2.x); }
vec3 tri(vec3 p, vec3 w){ return texture(noise,p.zy).rgb*w.x + texture(noise,p.xz).rgb*w.y + texture(noise,p.xy).rgb*w.z; }
void fragment(){
	vec3 col = COLOR.rgb;
	if(painted > 0.5) col *= tint.rgb;
	vec3 w = pow(abs(normalize(cross(dFdx(bp), dFdy(bp)))+1e-5), vec3(3.0)); w /= w.x+w.y+w.z;
	vec3 q = bp*scale; if(grain > 0.5) q *= vec3(3.0,3.0,0.35);
	vec3 n = tri(q, w); vec3 big = tri(bp*scale*0.21, w);
	float dirt = clamp((big.r*1.3 + n.b*0.5 - 0.62)*2.0, 0.0, 1.0) * grime;
	col = mix(col*(0.82+n.g*0.36), col*vec3(0.42,0.36,0.3), dirt);
	if(bump > 0.0){
		float h = (n.g*0.6+n.r*0.4)*bump*0.006;
		vec3 dx=dFdx(VERTEX), dy=dFdy(VERTEX); vec3 r1=cross(dy,NORMAL), r2=cross(NORMAL,dx); float det=dot(dx,r1);
		vec3 g=sign(det)*(dFdx(h)*r1+dFdy(h)*r2);
		NORMAL=normalize(abs(det)*NORMAL-clamp(g, -abs(det)*0.8, abs(det)*0.8));
	}
	ALBEDO = col;
	ROUGHNESS = clamp(rough + (n.r-0.5)*0.25 + dirt*0.4, 0.05, 1.0);
	METALLIC = metal*(1.0-dirt*0.8);
	AO = COLOR.a; AO_LIGHT_AFFECT = 0.55;
	RIM = 0.25*(1.0-metal); RIM_TINT = 0.6;
	EMISSION = col*glow;
	if(painted > 1.5){ EMISSION = tint.rgb*0.35*pow(1.0-abs(dot(NORMAL,VIEW)),2.0)+tint.rgb*0.12; ALBEDO = tint.rgb*0.12; }
}"""
static var detail_shader: Shader = null

static func detail(m: String, fine := false) -> ShaderMaterial:
	## fine: weapons and hands are seen from arm's length, so their texture is tighter.
	var id := "d_%s_%s" % [m, fine]
	if mats.has(id):
		return mats[id]
	grain()
	if detail_shader == null:
		detail_shader = Shader.new()
		detail_shader.code = DETAIL_CODE
	var d: Array = DETAIL[m]
	var s := ShaderMaterial.new()
	s.shader = detail_shader
	s.set_shader_parameter("noise", noise_tex)
	for i in 5: s.set_shader_parameter(["rough", "metal", "scale", "bump", "grime"][i], d[i])
	s.set_shader_parameter("glow", 4.5 if m == "glow" else 0.0)
	s.set_shader_parameter("grain", 1.0 if m == "wood" else 0.0)
	s.set_shader_parameter("painted", {"paint": 1.0, "visor": 2.0}.get(m, 0.0))
	if fine:
		s.set_shader_parameter("scale", d[2] * 2.6)
		s.set_shader_parameter("bump", d[3] * 0.18)
		s.set_shader_parameter("grime", d[4] * 0.7)
	mats[id] = s
	return s

static func grain() -> ImageTexture:
	if noise_tex == null:
		var im: Array = []
		for k in [[0.02, 4], [0.09, 3], [0.035, 2]]:
			var f := FastNoiseLite.new()
			f.seed = im.size() + 3
			f.frequency = k[0]
			f.fractal_octaves = k[1]
			if im.size() == 2: f.noise_type = FastNoiseLite.TYPE_CELLULAR
			im.append(f.get_seamless_image(256, 256).get_data())
		var px := PackedByteArray()
		px.resize(256 * 256 * 3)
		for i in 65536:
			px[i * 3] = im[0][i]
			px[i * 3 + 1] = im[1][i]
			px[i * 3 + 2] = im[2][i]
		var img := Image.create_from_data(256, 256, false, Image.FORMAT_RGB8, px)
		img.generate_mipmaps()
		noise_tex = ImageTexture.create_from_image(img)
	return noise_tex

static func humanoid(c: Color, _scav: bool) -> Node3D:
	return CharRig.make("player", c.lightened(0.05))

static func fighter(i: int, c: Color) -> Node3D:
	var f: Dictionary = Defs.FIGHTERS[i]
	var n := CharRig.make(f.id, c.lightened(0.05), f.size)
	n.scale = Vector3.ONE * f.size
	return n

static func torch(parent: Node3D, shadow := true) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.light_color = Color(1, 0.95, 0.82)
	l.light_energy = 15.0
	l.spot_range = 36
	l.spot_angle = 15.0
	l.spot_angle_attenuation = 0.55
	l.spot_attenuation = 0.9
	l.shadow_enabled = shadow and Cfg.quality > 0
	parent.add_child(l)
	return l

static func monster(kind: String) -> Node3D:
	var n := CharRig.make(kind, Color.WHITE, Defs.MONSTERS[kind].scale)
	n.scale = Vector3.ONE * Defs.MONSTERS[kind].scale
	return n

static func pose(b: Node3D, yaw: float, pitch: float, vel: Vector3, crouch: bool, ground: bool, jet: bool, wpn: int, dt: float, wind := 0.0) -> void:
	var s := b.scale
	(b as CharRig).animate(yaw, pitch, vel, crouch, ground, jet, wpn, dt, wind)
	b.scale = s

# --- Weapons ---------------------------------------------------------------
const MUZZLE := [Vector3.ZERO, Vector3(0, 0.076, -0.24), Vector3(0, 0.07, -0.68), Vector3(0, 0.08, -0.78), Vector3(0, 0.115, -0.52), Vector3(0, 0, -0.1), Vector3(0, 0, -0.1), Vector3(0, 0.05, -0.68), Vector3(0, 0.07, -0.56), Vector3(0, 0.075, -0.86), Vector3(0, 0.05, -0.5), Vector3(0, 0.075, -1.1)]

static func weapon(i: int) -> Node3D:
	## Barrel along -Z, grip at the origin. Moving parts are named so callers can animate them.
	var n := Node3D.new()
	n.add_child(CharRig.mesh("w%d" % i))
	for p in [[1, "slide", Vector3.ZERO], [2, "pump", Vector3.ZERO], [3, "spin", Vector3(0, 0.08, -0.25)]]:
		if p[0] == i:
			var v := pivot(n, (p[1] as String).capitalize(), p[2])
			v.add_child(CharRig.mesh("w%d_%s" % [i, p[1]]))
	pivot(n, "Muzzle", MUZZLE[i])
	return n

static func projectile(kind: String, normal: Vector3) -> Node3D:
	var n := Node3D.new()
	match kind:
		"rocket", "mrocket":
			var c := Color(0.8, 0.12, 0.05) if kind == "rocket" else Color(1, 0.55, 0.05)
			cyl(n, 0.06, 0.34, Vector3.ZERO, mat(Color(0.75, 0.75, 0.75), 0.6, 0.3), Vector3(90, 0, 0))
			cyl(n, 0.06, 0.14, Vector3(0, 0, -0.24), mat(c, 0.2, 0.4), Vector3(-90, 0, 0), 0.0)
			ball(n, 0.09, Vector3(0, 0, 0.22), mat(Color(1, 0.6, 0.2), 0, 0.4, 9.0))
			light(n, Color(1, 0.55, 0.2), 2.0, 6)
		"plasma":
			ball(n, 0.16, Vector3.ZERO, mat(Color(0.35, 0.8, 1), 0, 0.3, 7.0))
			light(n, Color(0.3, 0.7, 1), 1.6, 5)
		"nade":
			cyl(n, 0.055, 0.12, Vector3.ZERO, mat(Color(0.25, 0.45, 0.15), 0.4, 0.4))
			cyl(n, 0.058, 0.03, Vector3(0, 0.02, 0), mat(Color(0.5, 1, 0.3), 0, 0.4, 4.0))
			ball(n, 0.055, Vector3(0, 0.06, 0), mat(Color(0.75, 0.6, 0.25), 0.8, 0.3))
			light(n, Color(0.5, 1, 0.3), 0.7, 3)
		"pipe":
			var can := CharRig.mesh("w5")
			can.rotation_degrees = Vector3(0, 40, 70)
			can.scale = Vector3.ONE * 1.4
			n.add_child(can)
		"mine":
			var h := pivot(n, "H", Vector3.ZERO)
			if absf(normal.y) < 0.99:
				h.basis = Basis.looking_at(-normal, Vector3.UP)
			else:
				h.rotation.x = PI / 2 * signf(normal.y) * -1
			h.add_child(CharRig.mesh("w6"))
	return n

static func beam(a: Vector3, b: Vector3, c: Color, r: float) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = a.distance_to(b)
	m.radial_segments = 6
	m.rings = 1
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = mat(c, 0, 0.5, 5.0)
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.position = (a + b) / 2
	var d := (b - a).normalized()
	if absf(d.y) < 0.999:
		i.basis = Basis(Quaternion(Vector3.UP, d))
	return i

static func merge(n: Node3D) -> Node3D:
	## Fuse the loose primitives under each joint into one mesh. Same look, far fewer draw calls.
	for c in n.get_children():
		if c is Node3D and not c is MeshInstance3D and not c is Light3D and not c is Label3D:
			merge(c)
	var by := {}
	for c in n.get_children():
		if c is MeshInstance3D and c.get_child_count() == 0 and c.material_override:
			if not by.has(c.material_override):
				by[c.material_override] = SurfaceTool.new()
			by[c.material_override].append_from(c.mesh, 0, c.transform)
			n.remove_child(c)
			c.free()
	if by.is_empty():
		return n
	var mesh := ArrayMesh.new()
	for m in by:
		by[m].set_material(m)
		by[m].commit(mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	n.add_child(mi)
	return n

static func light(p: Node3D, c: Color, e: float, r: float, shadow := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = e
	l.omni_range = r
	l.omni_attenuation = 1.2
	l.shadow_enabled = shadow and Cfg.quality > 0
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45
	l.distance_fade_length = 12
	l.distance_fade_shadow = 24 if Cfg.quality > 1 else 17
	if Cfg.quality < 2: l.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID   # two pictures per lamp instead of six
	p.add_child(l)
	return l

# --- Level furniture -------------------------------------------------------
static func thing(o: Dictionary) -> Node3D:
	var n := Node3D.new()
	var steel := mat(Color(0.4, 0.42, 0.46), 0.85, 0.35)
	var dark := mat(Color(0.05, 0.05, 0.06), 0.3, 0.5)
	match o.type:
		"light", "lamp":
			var y: float = o.get("y", 0.0)
			var l: OmniLight3D
			if o.type == "lamp":
				cyl(n, 0.07, 5, Vector3(0, 2.5, 0), dark)
				box(n, Vector3(0.3, 0.1, 0.9), Vector3(0, 5.0, 0), dark)
				box(n, Vector3(0.22, 0.04, 0.8), Vector3(0, 4.93, 0), mat(o.col, 0, 0.4, 6.0))
				l = light(n, o.col, 5.0, 14, true)
				l.position.y = 4.6
			else:
				l = light(n, o.col, o.e, o.r, o.r > 12)
				if y > 0 and not o.get("bare", false):
					box(n, Vector3(1.1, 0.06, 0.22), Vector3(0, 0.3, 0), mat(o.col, 0, 0.4, 4.0))
					box(n, Vector3(1.2, 0.05, 0.32), Vector3(0, 0.35, 0), dark)
			if o.get("flicker", false):
				var tw := n.create_tween() if n.is_inside_tree() else null
				if tw == null:
					n.ready.connect(func(): flicker(l))
		"sign":
			var t := Label3D.new()
			t.text = o.text
			t.font_size = 96
			t.outline_size = 18
			t.outline_modulate = Color(o.col.r, o.col.g, o.col.b, 0.25)
			t.pixel_size = 0.005 * o.size
			t.modulate = Color(o.col.r * 2.6, o.col.g * 2.6, o.col.b * 2.6)
			t.shaded = false
			n.add_child(t)
			if o.size >= 1:
				light(n, o.col, 1.8, 7).position.z = 1.0
		"door":
			var along := Vector3(0.3, 2.96, 1.98) if o.axis == "x" else Vector3(1.98, 2.96, 0.3)
			var c: Color = {"red": Color(0.8, 0.08, 0.05), "blue": Color(0.08, 0.25, 0.9), "yellow": Color(0.95, 0.7, 0.05)}.get(o.get("key", ""), Color(0.5, 0.38, 0.12))
			box(n, along, Vector3(0, 1.48, 0), steel)
			for y in [0.5, 1.5, 2.5]:
				box(n, along * Vector3(1.12, 0, 1.12) * (Vector3(1, 0, 0.8) if o.axis == "x" else Vector3(0.8, 0, 1)) + Vector3(0, 0.3, 0), Vector3(0, y, 0), mat(c, 0.4, 0.4, 0.5 if o.has("key") else 0.0))
		"crack":
			box(n, Vector3(1.98, 2.58, 0.3) if o.axis == "z" else Vector3(0.3, 2.58, 1.98), Vector3(0, 1.3, 0), surface("rock"))
			for i in 7:
				var v := Vector3(sin(i * 2.4) * 0.6, 1.3 + cos(i * 1.7) * 0.8, 0)
				if o.axis != "z": v = Vector3(0, v.y, v.x)
				box(n, Vector3(0.05, 0.7, 0.34) if o.axis == "z" else Vector3(0.34, 0.7, 0.05), v, dark, Vector3(0, 0, i * 53) if o.axis == "z" else Vector3(i * 53, 0, 0))
		"barrel":
			cyl(n, 0.34, 1.0, Vector3(0, 0.5, 0), mat(Color(0.6, 0.1, 0.05), 0.5, 0.4))
			for y in [0.05, 0.5, 0.96]: cyl(n, 0.36, 0.05, Vector3(0, y, 0), steel)
			cyl(n, 0.345, 0.2, Vector3(0, 0.72, 0), mat(Color(1, 0.7, 0.05), 0.2, 0.4, 0.5))
		"crate":
			box(n, Vector3(1.1, 1.1, 1.1), Vector3(0, 0.55, 0), mat(Color(0.33, 0.2, 0.09), 0, 0.8))
			for y in [0.06, 1.04]: box(n, Vector3(1.16, 0.12, 1.16), Vector3(0, y, 0), mat(Color(0.22, 0.13, 0.06), 0, 0.8))
		"car":
			var paint := mat(o.col, 0.7, 0.25)
			box(n, Vector3(1.85, 0.5, 4.3), Vector3(0, 0.6, 0), paint)
			box(n, Vector3(1.6, 0.5, 2.1), Vector3(0, 1.05, 0.2), mat(Color(0.03, 0.04, 0.05), 0.5, 0.08))
			box(n, Vector3(1.55, 0.06, 1.9), Vector3(0, 1.32, 0.2), paint)
			for x in [-0.85, 0.85]:
				for z in [-1.35, 1.35]: cyl(n, 0.34, 0.24, Vector3(x, 0.34, z), dark, Vector3(0, 0, 90))
				box(n, Vector3(0.35, 0.14, 0.04), Vector3(x * 0.72, 0.68, -2.16), mat(Color(1, 0.95, 0.7), 0, 0.3, 4.0))
				box(n, Vector3(0.35, 0.12, 0.04), Vector3(x * 0.72, 0.68, 2.16), mat(Color(1, 0.05, 0.03), 0, 0.3, 3.0))
		"fountain":
			box(n, Vector3(0.5, 0.9, 0.4), Vector3(0, 0.45, -0.7), steel)
			cyl(n, 0.16, 0.04, Vector3(0, 0.92, -0.68), mat(Color(0.3, 0.7, 1), 0, 0.1, 1.0))
		"exit":
			box(n, Vector3(1.0, 1.2, 0.25), Vector3(0, 1.3, -0.35), surface("caution"))
			cyl(n, 0.25, 0.2, Vector3(0, 1.3, -0.15), mat(Color(1, 0.05, 0.03), 0.1, 0.3, 3.0), Vector3(90, 0, 0))
		"windows":   # facade dressing: some lit, most dark
			var rng := RandomNumberGenerator.new()
			rng.seed = o.seed
			var frame := mat(Color(0.12, 0.11, 0.12), 0.1, 0.7)
			for r in 2:
				for i in o.cols:
					var c := Vector3((i - (o.cols - 1) / 2.0) * o.gap, 8.2 + r * 4.2, 0)
					var lit := rng.randf()
					var glass: Material = mat(Color(0.02, 0.025, 0.04), 0.6, 0.08)
					if lit < 0.22: glass = mat(Color(1, 0.72, 0.35), 0, 0.5, 1.3)
					elif lit < 0.32: glass = mat(Color(0.35, 0.6, 1), 0, 0.5, 1.0)
					box(n, Vector3(1.7, 2.3, 0.1), c, frame)
					box(n, Vector3(1.4, 2.0, 0.14), c, glass)
					box(n, Vector3(0.07, 2.0, 0.18), c, frame)
					box(n, Vector3(1.4, 0.07, 0.18), c + Vector3(0, 0.2, 0), frame)
					box(n, Vector3(2.0, 0.14, 0.4), c + Vector3(0, -1.2, 0.1), frame)
		"switch" when o.get("book", false):   # the ledger on its lectern
			cyl(n, 0.09, 1.05, Vector3(0, 0.52, 0), mat(Color(0.25, 0.13, 0.05), 0, 0.4))
			box(n, Vector3(0.8, 0.05, 0.55), Vector3(0, 1.08, 0), mat(Color(0.3, 0.16, 0.06), 0, 0.35), Vector3(18, 0, 0))
			for x in [-1, 1]: box(n, Vector3(0.33, 0.06, 0.44), Vector3(0.17 * x, 1.15, 0), mat(Color(0.95, 0.88, 0.7), 0, 0.8, 0.35), Vector3(18, 0, 5 * x))
			box(n, Vector3(0.72, 0.03, 0.48), Vector3(0, 1.115, 0), mat(Color(0.45, 0.03, 0.03), 0, 0.5), Vector3(18, 0, 0))
			box(n, Vector3(0.04, 0.012, 0.5), Vector3(0.05, 1.19, 0.03), mat(Color(1, 0.7, 0.2), 0.8, 0.3, 0.8), Vector3(18, 0, 0))
			light(n, Color(1, 0.85, 0.5), 1.2, 4).position = Vector3(0, 1.8, 0.3)
		"switch":
			box(n, Vector3(0.6, 0.8, 0.16), Vector3(0, 1.3, -0.4), steel)
			if o.get("power", false): text3(n, "POWER", Vector3(0, 1.95, -0.3), Color(1, 0.8, 0.2))
			box(n, Vector3(0.62, 0.1, 0.18), Vector3(0, 1.74, -0.4), surface("caution"))
			cyl(n, 0.13, 0.12, Vector3(0, 1.3, -0.3), mat(Color(0.2, 1, 0.3), 0.1, 0.3, 2.5), Vector3(90, 0, 0))
			light(n, Color(0.3, 1, 0.4), 0.8, 3).position = Vector3(0, 1.4, 0.2)
		"lift":
			box(n, Vector3(0.24, 0.6, 0.06), Vector3(0.95, 1.4, 0), steel)
			for y in 3: cyl(n, 0.045, 0.05, Vector3(0.95, 1.22 + y * 0.17, 0.04), mat(Color(1, 0.8, 0.4), 0, 0.3, 2.0 if y == 2 else 0.4), Vector3(90, 0, 0))
			light(n, Color(1, 0.93, 0.8), 1.6, 6).position.y = 2.6
		"carcass":
			cyl(n, 0.012, 1.6, Vector3(0, 4.1, 0), steel)
			var meat := mat(Color(0.42, 0.13, 0.1), 0, 0.62).duplicate() as StandardMaterial3D
			meat.albedo_texture = load("res://assets/tex/rock_a.res")
			meat.albedo_color = Color(1.5, 0.3, 0.25)
			meat.normal_enabled = true
			meat.normal_texture = load("res://assets/tex/rock_n.res")
			meat.normal_scale = 1.6
			meat.uv1_triplanar = true
			meat.uv1_scale = Vector3(1.6, 0.5, 1.6)
			var fat := mat(Color(0.75, 0.6, 0.5), 0, 0.5)
			ball(n, 0.34, Vector3(0, 2.6, 0), meat, Vector3(1, 1.9, 0.72))
			ball(n, 0.25, Vector3(0, 1.85, 0.02), meat, Vector3(1, 1.5, 0.8))
			for i in 5: box(n, Vector3(0.5 - i * 0.03, 0.035, 0.44), Vector3(0, 2.95 - i * 0.17, 0), fat, Vector3(6, 0, 0))
			for x in [-1, 1]: cyl(n, 0.09, 0.75, Vector3(0.17 * x, 3.3, 0), meat, Vector3(0, 0, 9 * x), 0.05)
		"pc":
			box(n, Vector3(1.5, 0.05, 0.8), Vector3(0, 0.02, 0), mat(Color(0.35, 0.22, 0.12), 0, 0.4))
			box(n, Vector3(0.62, 0.4, 0.04), Vector3(0, 0.4, 0), dark)
			box(n, Vector3(0.57, 0.34, 0.02), Vector3(0, 0.4, 0.025), mat([Color(0.2, 0.5, 1), Color(0.3, 1, 0.5), Color(1, 0.5, 0.2)][int(o.id) % 3], 0, 0.3, 1.6))
			box(n, Vector3(0.08, 0.2, 0.05), Vector3(0, 0.12, -0.02), dark)
			box(n, Vector3(0.5, 0.025, 0.16), Vector3(0, 0.06, 0.28), dark)
			cyl(n, 0.045, 0.1, Vector3(0.55, 0.09, 0.15), mat(Color(0.85, 0.85, 0.8)))
		"slot":
			var body := mat([Color(0.6, 0.05, 0.06), Color(0.35, 0.05, 0.5), Color(0.05, 0.25, 0.5)][int(o.id) % 3], 0.5, 0.3)
			box(n, Vector3(0.95, 1.5, 0.6), Vector3(0, 0.75, -0.65), body)
			box(n, Vector3(0.95, 0.5, 0.45), Vector3(0, 1.72, -0.72), dark)
			box(n, Vector3(0.85, 0.36, 0.02), Vector3(0, 1.73, -0.48), mat(Color(1, 0.65, 0.12), 0, 0.4, 2.2))
			box(n, Vector3(0.74, 0.34, 0.03), Vector3(0, 1.18, -0.34), mat(Color(0.9, 0.9, 0.85), 0, 0.3, 0.9))
			for i in 3: box(n, Vector3(0.17, 0.2, 0.04), Vector3((i - 1) * 0.23, 1.18, -0.335), mat([Color(0.9, 0.1, 0.1), Color(0.95, 0.75, 0.1), Color(0.1, 0.6, 0.2)][(i + int(o.id)) % 3], 0, 0.3, 0.6))
			box(n, Vector3(0.8, 0.06, 0.24), Vector3(0, 0.92, -0.3), steel, Vector3(14, 0, 0))
			cyl(n, 0.02, 0.5, Vector3(0.53, 1.2, -0.6), steel)
			ball(n, 0.055, Vector3(0.53, 1.47, -0.6), mat(Color(0.9, 0.05, 0.05), 0, 0.2))
		"roulette":
			cyl(n, 0.42, 0.1, Vector3(-0.9, 0.05, 0), mat(Color(0.3, 0.14, 0.05), 0.1, 0.25))
			cyl(n, 0.34, 0.04, Vector3(-0.9, 0.11, 0), mat(Color(0.5, 0.03, 0.03), 0.1, 0.3))
			cyl(n, 0.05, 0.16, Vector3(-0.9, 0.16, 0), mat(Color(0.85, 0.6, 0.2), 0.9, 0.2), Vector3.ZERO, 0.02)
			for i in 9: cyl(n, 0.045, 0.03 + (i % 3) * 0.03, Vector3(0.1 + (i % 3) * 0.3, 0.03, (i / 3 - 1) * 0.35), mat([Color(0.8, 0.1, 0.1), Color(0.1, 0.2, 0.8), Color(0.9, 0.9, 0.85)][i % 3], 0, 0.4))
		"gold":
			for i in 14: box(n, Vector3(0.42, 0.12, 0.18), Vector3(((i % 4) - 1.5 + (i / 4) * 0.5) * 0.46, 0.07 + (i / 4) * 0.13, 0), mat(Color(1, 0.7, 0.2), 0.95, 0.22, 0.12))
		"girder":
			var red := mat(Color(0.55, 0.13, 0.05), 0.4, 0.6)
			var len_: float = o.get("len", 6.0)
			box(n, Vector3(0.36, 0.05, len_), Vector3(0, 0.2, 0), red)
			box(n, Vector3(0.36, 0.05, len_), Vector3(0, -0.2, 0), red)
			box(n, Vector3(0.05, 0.4, len_), Vector3.ZERO, red)
		"crane":
			var yel := mat(Color(0.85, 0.55, 0.05), 0.4, 0.5)
			for x in [-0.7, 0.7]:
				for z in [-0.7, 0.7]: box(n, Vector3(0.14, 24, 0.14), Vector3(x, 12, z), yel)
			for i in 12:
				for q in 4: box(n, Vector3(0.09, 2.3, 0.09), Vector3(0.7 * [0, 1, 0, -1][q], 1 + i * 2, 0.7 * [1, 0, -1, 0][q]), yel, Vector3(38 if q % 2 else 0, 0, 0 if q % 2 else 38))
			for y in [22.2, 23.4]: box(n, Vector3(0.14, 0.14, 34), Vector3(0, y, 9), yel)
			for i in 17: box(n, Vector3(0.09, 1.6, 0.09), Vector3(0, 22.8, -7 + i * 2), yel, Vector3(42 if i % 2 else -42, 0, 0))
			box(n, Vector3(1.8, 1.5, 2.4), Vector3(0, 22.6, -7), dark)
			cyl(n, 0.02, 12, Vector3(0, 16, 22), dark)
			ball(n, 0.12, Vector3(0, 24.3, 0), mat(Color(1, 0.05, 0.03), 0, 0.4, 7.0))
		"plant":
			cyl(n, 0.26, 0.5, Vector3(0, 0.25, 0), mat(Color(0.5, 0.42, 0.3), 0.6, 0.3), Vector3.ZERO, 0.34)
			for i in 14:
				var a := i * 2.4
				box(n, Vector3(0.1, 0.95 + (i % 3) * 0.2, 0.012), Vector3(cos(a) * 0.25, 0.95 + (i % 3) * 0.1, sin(a) * 0.25), mat(Color(0.06, 0.24 + (i % 4) * 0.03, 0.08), 0, 0.5), Vector3(25 * sin(a), rad_to_deg(-a), -25 * cos(a)))
		"painting":
			box(n, Vector3(1.7, 1.2, 0.06), Vector3(0, 0, 0), mat(Color(0.75, 0.52, 0.16), 0.8, 0.3))
			box(n, Vector3(1.5, 1.0, 0.07), Vector3(0, 0, 0), mat(Color(0.12, 0.05, 0.05), 0, 0.4))
			ball(n, 0.22, Vector3(0, 0.02, 0.01), mat(Color(0.7, 0.48, 0.4)), Vector3(1, 1.15, 0.2))
			box(n, Vector3(0.7, 0.3, 0.075), Vector3(0, -0.34, 0), mat(Color(0.35, 0.05, 0.1)))
			box(n, Vector3(0.44, 0.05, 0.08), Vector3(0, 0.2, 0), dark)
			box(n, Vector3(0.28, 0.2, 0.08), Vector3(0, 0.32, 0), dark)
		"pickup":
			pickup(n, o.kind)
		"prop":
			Decor.build(n, o)
		"zip":
			Decor.zip(n)
		"sun":
			var s := DirectionalLight3D.new()
			s.rotation_degrees = o.aim
			s.light_color = o.col
			s.light_energy = o.e
			s.shadow_enabled = true
			s.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			s.directional_shadow_max_distance = 130
			n.add_child(s)
		_:
			n.free()
			return null
	merge(n)
	if o.type in ["pickup", "light", "exit", "fountain"] or o.get("kind", "") == "kitchen":
		for g in n.find_children("*", "GeometryInstance3D", true, false):
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

static func text3(n: Node3D, s: String, pos: Vector3, c: Color) -> void:
	var t := Label3D.new()
	t.text = s
	t.font_size = 64
	t.pixel_size = 0.004
	t.position = pos
	t.modulate = c * 2.0
	t.shaded = false
	n.add_child(t)

static func flicker(l: OmniLight3D) -> void:
	var e := l.light_energy
	var tw := l.create_tween().set_loops()
	for k in [0.2, 1.0, 0.6, 1.0]:
		tw.tween_property(l, "light_energy", e * k, 0.05)
		tw.tween_interval(0.07 if k < 1 else 0.9)

static func pickup(n: Node3D, kind: String) -> void:
	var d: Dictionary = Defs.PICKUPS[kind]
	var glow := mat(d.col, 0.1, 0.35, 1.6)
	var white := mat(Color(0.85, 0.85, 0.85), 0, 0.5)
	var dark := mat(Color(0.08, 0.09, 0.1), 0.4, 0.45)
	if kind.begins_with("w_"):
		var w := weapon(d.weapon)
		w.scale = Vector3.ONE * 1.35
		w.position = Vector3(0, 0.1, 0.25)
		n.add_child(w)
	elif d.has("key"):
		box(n, Vector3(0.42, 0.27, 0.03), Vector3(0, 0.25, 0), glow)
		box(n, Vector3(0.1, 0.1, 0.035), Vector3(-0.1, 0.28, 0), white)
	elif kind == "atomic":
		ball(n, 0.24, Vector3(0, 0.25, 0), glow)
		for a in [0, 60, 120]:
			var t := TorusMesh.new()
			t.inner_radius = 0.32
			t.outer_radius = 0.35
			add(n, t, Vector3(0, 0.25, 0), white, Vector3(70, a, 0))
	elif kind == "jetpack":
		for s in [-1, 1]:
			cyl(n, 0.11, 0.45, Vector3(0.13 * s, 0.25, 0), glow)
			cyl(n, 0.06, 0.12, Vector3(0.13 * s, -0.04, 0), dark, Vector3.ZERO, 0.03)
		box(n, Vector3(0.2, 0.2, 0.1), Vector3(0, 0.28, 0.05), dark)
	elif kind == "armor":
		box(n, Vector3(0.46, 0.5, 0.2), Vector3(0, 0.25, 0), glow)
		box(n, Vector3(0.18, 0.12, 0.24), Vector3(0, 0.5, 0), dark)
	elif d.has("hp") or d.has("medkit"):
		var s := 0.24 if kind == "stim" else 0.4
		box(n, Vector3(s, s * 0.75, s * 0.5), Vector3(0, 0.2, 0), white)
		for z in [-1, 1]:
			box(n, Vector3(s * 0.55, s * 0.17, 0.02), Vector3(0, 0.2, s * 0.255 * z), glow)
			box(n, Vector3(s * 0.17, s * 0.55, 0.02), Vector3(0, 0.2, s * 0.255 * z), glow)
	elif kind == "a_pipes" or kind == "a_mines":
		for i in 3:
			var p := projectile("pipe" if kind == "a_pipes" else "mine", Vector3.BACK)
			p.position = Vector3((i - 1) * 0.2, 0.15 + (0.1 if i == 1 else 0.0), 0)
			n.add_child(p)
	else:
		box(n, Vector3(0.36, 0.22, 0.24), Vector3(0, 0.12, 0), dark)
		box(n, Vector3(0.37, 0.07, 0.25), Vector3(0, 0.15, 0), glow)
		for i in 5: cyl(n, 0.025, 0.12, Vector3(-0.12 + i * 0.06, 0.27, 0), mat(Color(0.8, 0.55, 0.18), 0.9, 0.3), Vector3.ZERO, 0.012)

static func environment(l: LevelData) -> WorldEnvironment:
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = """
shader_type sky;
uniform vec3 haze : source_color;
float h(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
void sky(){
	float y=EYEDIR.y;
	vec3 c=mix(haze*1.9,vec3(0.012,0.012,0.035),smoothstep(-0.05,0.55,y));
	vec2 p=floor(EYEDIR.xz/max(abs(y)+0.25,0.05)*140.0);
	c+=vec3(step(0.9965,h(p)))*smoothstep(0.15,0.5,y)*(0.4+0.6*h(p+3.0));
	float a=atan(EYEDIR.x,EYEDIR.z)*24.0; float b=floor(a);
	float top=0.05+0.20*h(vec2(b,7.0));
	if(y<top){ c=haze*0.35; vec2 w=vec2(floor(fract(a)*7.0),floor(y*110.0)); if(h(w+b*17.0)>0.80) c+=mix(vec3(1.0,0.7,0.3),vec3(0.3,0.7,1.0),h(w+b))*0.45; }
	float m=distance(EYEDIR,normalize(vec3(0.4,0.55,-0.7))); c+=vec3(0.95,0.85,0.75)*smoothstep(0.062,0.055,m)+haze*0.6*smoothstep(0.5,0.0,m);
	COLOR=c;
}"""
	sm.set_shader_parameter("haze", l.fog)
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = l.shade
	e.ambient_light_energy = l.ambient
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.7
	e.tonemap_white = 5.0
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_bloom = 0.0
	e.fog_enabled = true
	e.fog_light_color = l.fog
	e.fog_density = l.haze
	if l.clouds > -INF:
		e.fog_height = l.clouds
		e.fog_height_density = 0.09
	e.fog_sky_affect = 0.0
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.0
	e.adjustment_saturation = 1.0
	e.ssao_enabled = Cfg.quality > 0
	e.ssao_intensity = 2.5
	e.ssr_enabled = Cfg.quality > 1
	e.ssr_max_steps = 32
	e.volumetric_fog_enabled = Cfg.quality > 1
	e.volumetric_fog_density = 0.018
	e.volumetric_fog_albedo = Color(0.8, 0.8, 0.9)
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW if Cfg.quality < 2 else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50, 300)
	var w := WorldEnvironment.new()
	w.environment = e
	return w

static func flare(parent: Node3D) -> MeshInstance3D:
	## Muzzle flash: a ragged additive star that always faces the camera.
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.46
	m.mesh = q
	if not mats.has("flare"):
		var s := ShaderMaterial.new()
		s.shader = Shader.new()
		s.shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
instance uniform float turn = 0.0;
void vertex(){
	float k=length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0]*k,INV_VIEW_MATRIX[1]*k,INV_VIEW_MATRIX[2]*k,MODEL_MATRIX[3]);
}
void fragment(){
	vec2 p=UV*2.0-1.0; float r=length(p); float a=atan(p.y,p.x)+turn;
	float edge=0.3+0.42*pow(abs(cos(a*2.5)),5.0)+0.12*sin(a*11.0+turn*7.0)*abs(cos(a*2.5));
	float f=smoothstep(edge,edge*0.15,r);
	float core=smoothstep(0.24,0.0,r);
	ALBEDO=(vec3(1.0,0.42,0.08)*f*2.2+vec3(1.0,0.85,0.55)*core*4.0)*smoothstep(1.0,0.8,r);
}"""
		mats["flare"] = s
	m.material_override = mats["flare"]
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

static func glint(parent: Node3D) -> MeshInstance3D:
	## The glare of a scope: a white star with a long streak, always facing the camera. Whoever shows it checks the line of sight.
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	m.mesh = q
	if not mats.has("glint"):
		var s := ShaderMaterial.new()
		s.shader = Shader.new()
		s.shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
instance uniform float power = 0.0;
void vertex(){
	float k=length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0]*k,INV_VIEW_MATRIX[1]*k,INV_VIEW_MATRIX[2]*k,MODEL_MATRIX[3]);
}
void fragment(){
	vec2 p=UV*2.0-1.0; float r=length(p); float edge=smoothstep(1.0,0.55,r);
	float core=exp(-r*r*90.0)*3.0+exp(-r*9.0)*0.7;
	float streak=exp(-abs(p.y)*70.0)*exp(-abs(p.x)*3.2)*1.6+exp(-abs(p.x)*90.0)*exp(-abs(p.y)*6.0)*0.9;
	vec2 d=vec2(p.x+p.y,p.x-p.y)*0.7071; float rays=exp(-abs(d.x)*110.0)*exp(-abs(d.y)*9.0)+exp(-abs(d.y)*110.0)*exp(-abs(d.x)*9.0);
	float blink=0.8+0.2*sin(TIME*23.0)*sin(TIME*7.0);
	ALBEDO=(vec3(1.0,0.98,0.92)*core+vec3(0.6,0.8,1.0)*(streak+rays*0.7))*edge*power*blink*3.0;
}"""
		mats["glint"] = s
	m.material_override = mats["glint"]
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m
