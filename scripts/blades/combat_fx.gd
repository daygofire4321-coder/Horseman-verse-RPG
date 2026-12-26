extends RefCounted
## Draw-only, deterministic choreography. The combat model supplies the
## resolved targets; no animation modifies damage, turns, gauge or saves.
const T := preload("res://scripts/blades/techniques.gd")
const STEEL := Color("#c7e8ff")
const GOLD := Color("#ffc35b")
const BLACK := Color("#9b70d0")
const WHITE := Color("#e9f9ff")
const RED := Color("#ff626b")
const AMBER := Color("#f8c080")
# Explicit silhouettes for every named move, including the training paths.
const STYLE := {
	"arthur_clarent_wave":"dark_wave","arthur_king_cut":"gold_cut","arthur_peace_ward":"parry","arthur_round_sweep":"cleave",
	"merlin_crystal_bolt":"volley","merlin_white_envoys":"swarm","merlin_seal":"tempest","merlin_barrier":"fae_ward",
	"morgan_dark_mist":"tempest","morgan_venom":"swarm","morgan_needle":"volley","morgan_royal_ward":"fae_ward",
	"knight_red_wave":"dark_wave","knight_cleave":"cleave","knight_crush":"crush","knight_control":"parry",
	"street_counter":"parry","dragon_breath":"breath","black_flame_wave":"dark_wave","claw_rush":"claws",
	"turning_kick":"kick","calis_guidance":"parry","radiant_break":"gold_cut","phoenix_shelter":"wings",
	"half_dragon_breath":"breath","half_dragon_inferno":"dark_wave","half_dragon_wing_guard":"scale_ward","half_dragon_claw_dash":"claws",
	"jacket_roundhouse":"kick","jacket_golden_slash":"gold_cut","jacket_cali_rally":"parry","jacket_phoenix_aegis":"wings",
	"vyrden_butterfly_volley":"volley","vyrden_white_swarm":"swarm","vyrden_fae_ward":"fae_ward","vyrden_white_tempest":"tempest",
	"champ_pounce":"pounce","champ_fade":"evade","champ_ambush":"ambush","champ_guardian":"intercept",
	"fafnirs_tempest":"inferno","corruption_gram":"dark_wave","corruption_breath":"breath","corruption_wing":"scale_ward","corruption_claw":"claws",
	"excalibur_radiance":"horizon","excalibur_phoenix":"phoenix","excalibur_shelter":"wings","excalibur_parry":"parry",
	"magics_true_nature":"true_nature","staffless_whitefire":"whitefire","staffless_tempest":"tempest","staffless_reflection":"reflect","staffless_barrier":"fae_ward",
	"clarent_crimson_cataclysm":"cataclysm","mordred_crush":"crush","mordred_cleave":"cleave","mordred_ram":"ram"
}
# New training FX atlas: each skill has its own painted effect and motion.
const DRILLS := {
	"street_feint":[0,"sidestep",.48,1.00],
	"gram_embers":[1,"projectile",.58,1.55],
	"resolute_step":[2,"spin",.51,1.08],
	"excalibur_cross":[3,"cross",.51,1.25],
	"dragon_ember_spiral":[4,"spiral",.57,1.40],
	"gram_talon":[5,"dive",.52,1.42],
	"cali_feather_step":[6,"ward",.54,1.18],
	"excalibur_sunward":[7,"ward",.58,1.26],
	"vyrden_dusk_flock":[8,"flock",.57,1.26],
	"vyrden_white_lance":[9,"lance",.61,1.58],
	"champ_rake":[10,"rake",.49,1.14],
	"champ_shadow_step":[11,"vanish",.54,1.24]
}
static var _drill_atlas:Texture2D
static func drill_texture(id:String)->Texture2D:
	if not DRILLS.has(id):return null
	if _drill_atlas==null:
		_drill_atlas=load("res://assets/blades/practice/training_drill_fx.webp")
	return _drill_atlas

static func drill_effect(c:CanvasItem,action:String,source:Vector2,target:Vector2,s:float,p:float,damage:int,still:bool,tint:Color)->void:
	var config:Array=DRILLS[action]
	var tex:=drill_texture(action)
	if tex==null:return
	var index:int=config[0]
	var kind:String=config[1]
	var contact:float=config[2]
	var span:float=config[3]*s
	var cell:=tex.get_size()/Vector2(4,3)
	var region:=Rect2(Vector2(index%4,floori(float(index)/4.0))*cell,cell)
	var flight:=smoothstep(.21,contact,p)
	var alpha:=pulse(p,.10,.28,contact+.09,.96)
	var point:=target
	var scale:=lerpf(.60,1.04,smoothstep(.12,contact+.12,p))
	if kind in ["projectile","spiral","flock","lance"]:
		point=source.lerp(target,flight)
		if kind=="spiral":point.y+=sin(flight*TAU)*s*.16
		elif kind=="flock":point.y-=sin(flight*PI)*s*.37
	elif kind in ["ward","vanish"]:
		point=source.lerp(target,smoothstep(contact-.13,contact+.05,p))
		scale=.94+.18*sin(p*PI)
	else:
		alpha=pulse(p,contact-.18,contact-.035,contact+.10,.95)
		if kind=="dive":point.y-=s*.38*(1.0-flight)
		elif kind=="sidestep":point.y+=s*.12*(1.0-flight)
		elif kind=="cross":scale*=.8+.2*sin(p*PI*2)
		elif kind=="rake":point.x-=s*.27*(1.0-flight)
	if still:
		point=target if damage>0 else source
		alpha=.72
		scale=.95
	elif damage<=0 and p>contact:alpha*=.25
	var dims:=Vector2.ONE*span*scale
	c.draw_texture_rect_region(tex,Rect2(point-dims*.5,dims),region,Color(1,1,1,alpha))
	if not still and damage>0 and kind in ["cross","rake","dive","spin"]:
		var second:=pulse(p,contact+.035,contact+.10,contact+.20,.96)
		var extra:=dims*.67
		c.draw_texture_rect_region(tex,Rect2(point+Vector2(s*.16,-s*.12)-extra*.5,extra),region,Color(1,1,1,second*.50))

static func style(who:String,action:String)->String:
	if DRILLS.has(action):return "drill"
	if STYLE.has(action):return STYLE[action]
	if action=="guard":return "fae_ward" if T.is_vyrden(who) else ("evade" if who==T.CHAMP else "parry")
	if action=="activate":return "awaken"
	if action=="strike":return "volley" if T.is_vyrden(who) or who in [T.MERLIN,T.MORGAN] else ("pounce" if who==T.CHAMP else "cut")
	return ""

static func color(who:String)->Color:
	if T.is_calysta(who) or who==T.ARTHUR:return GOLD
	if T.is_vyrden(who):return WHITE
	if who in [T.MORDRED,T.KNIGHT_MORDRED]:return RED
	if who==T.MERLIN:return Color("#addfff")
	if who==T.MORGAN:return Color("#b56af4")
	if who==T.CHAMP:return AMBER
	if who in [T.DRAGON,T.CORRUPTED,"clover"]:return BLACK
	return STEEL

static func pulse(p:float,a:float,b:float,c:float,d:float)->float:
	return smoothstep(a,b,p)*(1.0-smoothstep(c,d,p))

# Ranged techniques retain their stance (even in team battles).
static func is_ranged(action:String)->bool:
	if DRILLS.has(action):return DRILLS[action][1] in ["projectile","spiral","flock","lance"]
	return str(STYLE.get(action,"")) in ["breath","dark_wave","inferno","horizon","phoenix","volley","swarm","tempest","whitefire","true_nature","cataclysm"]

static func contact_at(action:String)->float:
	if DRILLS.has(action):return float(DRILLS[action][2])
	match str(STYLE.get(action,"")):
		"horizon","cataclysm","true_nature":return .59
		"breath","swarm","whitefire","volley","tempest","phoenix":return .54
		"reflect":return .65
		"evade","intercept","parry","scale_ward","wings","fae_ward":return .53
		_:return .49

static func ring(c:CanvasItem,at:Vector2,r:Vector2,tint:Color,width:float,phase:=0.0)->void:
	var pts:=PackedVector2Array()
	for i in 49:
		var a:=TAU*float(i)/48.0+phase
		pts.append(at+Vector2(cos(a)*r.x,sin(a)*r.y))
	c.draw_polyline(pts,tint,width,true)

static func sparks(c:CanvasItem,at:Vector2,s:float,t:float,alpha:float,tint:Color,count:=12,dir:=Vector2.ZERO)->void:
	if alpha<=.005:return
	for i in count:
		var r:=float(i)*2.399963
		var v:=Vector2.from_angle(r)+dir
		var speed:=.5+.5*sin(float(i)*7.31)
		var q:=at+v*s*(.07+.64*t)*speed+Vector2(0,s*.18*t*t)
		var tail:=q-v*s*(.045+.10*speed)*(1.0-t*.64)
		c.draw_line(tail,q,Color(tint,alpha*(1.0-t*.7)),maxf(1.0,s*.015*(1.0-t*.4)),true)

static func shard(c:CanvasItem,at:Vector2,axis:Vector2,r:float,tint:Color,alpha:float)->void:
	var n:=axis.orthogonal()
	c.draw_colored_polygon(PackedVector2Array([at+axis*r,at+n*r*.22,at-axis*r*.50,at-n*r*.22]),Color(tint,alpha))

static func shield(c:CanvasItem,at:Vector2,s:float,p:float,tint:Color,kind:String)->void:
	var a:=pulse(p,.07,.24,.48,.81)
	if a<=.01:return
	var r:=s*(.29+.035*sin(p*14))
	if kind=="scale_ward":
		for row in 3:
			for col in 3:
				var q:=at+Vector2((col-1)*r*.58+(row%2)*r*.18,(row-1)*r*.54)
				var pts:=PackedVector2Array()
				for i in 7:pts.append(q+Vector2.from_angle(float(i)*TAU/6.0+PI/6)*r*.32)
				c.draw_colored_polygon(pts.slice(0,6),Color(.13,.06,.20,a*.50))
				c.draw_polyline(pts,Color(tint,a*.75),maxf(1,s*.012),true)
	elif kind=="reflect":
		ring(c,at,Vector2(r*.45,r*1.15),Color(WHITE,a*.78),maxf(1,s*.025),p*TAU)
		for i in 4:shard(c,at+Vector2(0,(i-1.5)*r*.56),Vector2.RIGHT,r*.24,WHITE,a*.72)
	elif kind=="fae_ward":
		ring(c,at,Vector2(r,r*1.15),Color(tint,a*.55),maxf(1,s*.012))
		for i in 8:
			var q:=at+Vector2.from_angle(i*TAU/8+p*TAU)*r
			shard(c,q,Vector2.from_angle(i*TAU/8),s*.065,tint,a)
	else:
		# An angled protective plane, not a generic circle on the floor.
		c.draw_arc(at,r*1.10,-PI*.64,PI*.64,26,Color(tint,a*.85),maxf(1,s*.035),true)
		c.draw_arc(at,r*1.25,-PI*.58,PI*.58,26,Color(WHITE,a*.44),maxf(1,s*.009),true)
		sparks(c,at+Vector2(r*.70,0),s*.50,p,a*.75,tint,8,Vector2.RIGHT)

static func travel(c:CanvasItem,from:Vector2,to:Vector2,s:float,p:float,tint:Color,kind:String)->void:
	var a:=pulse(p,.14,.32,.64,.93)
	if a<=.01:return
	var axis:=(to-from).normalized()
	var n:=axis.orthogonal()
	var flight:=smoothstep(.27,.66,p)
	var charge:=pulse(p,.06,.24,.30,.47)
	if charge>0:
		ring(c,from,Vector2(s*.12,s*.12)*(1+charge*.35),Color(tint,charge*.64),maxf(1,s*.012))
		for i in 8:
			var q:=from+Vector2.from_angle(i*TAU/8+p*4)*s*(.31-.18*charge)
			shard(c,q,(from-q).normalized(),s*.075,tint,charge*.68)
	if kind in ["volley","swarm","tempest","whitefire"]:
		var count:=6 if kind=="volley" else (10 if kind=="whitefire" else 16)
		for i in count:
			var t:=clampf(flight-float(i%5)*.075,0,1)
			var q:=from.lerp(to,t)+n*sin(t*PI*2+float(i)*2.4)*s*(.08+.12*sin(t*PI))
			var spread:=s*(.032 if kind=="volley" else .045)
			shard(c,q,axis.rotated(-.52),spread,tint,a*.85)
			shard(c,q,axis.rotated(.52),spread,tint,a*.85)
		if kind in ["tempest","whitefire"]:
			var q:=from.lerp(to,flight)
			ring(c,q,Vector2(s*.20,s*.28),Color(tint,a*.52),maxf(1,s*.015),p*TAU)
			sparks(c,q,s*.55,flight,a*.60,tint,12,-axis)
	else:
		# Streaming cinders or golden edge streaks reinforce existing
		# transparent wave/breath art, without obscuring the characters.
		for i in 9:
			var t:=clampf(flight-float(i)*.045,0,1)
			var q:=from.lerp(to,t)+n*sin(i*2.7+p*14)*s*.10
			var length:=s*(.08+.04*sin(i*3.4))
			c.draw_line(q-axis*length,q,Color(tint,a*(.25+.45*t)),maxf(1,s*.012),true)

static var _vyrden_textures:Dictionary={}
static func art(c:CanvasItem,key:String,center:Vector2,span:float,opacity:float)->void:
	if opacity<=.015:return
	var path:="res://assets/blades/practice/vyrden_fx_"+key+".webp"
	if not _vyrden_textures.has(key):
		if not ResourceLoader.exists(path):return
		_vyrden_textures[key]=load(path)
	var tex:Texture2D=_vyrden_textures[key]
	if tex==null:return
	var dims:=tex.get_size()
	dims*=span/maxf(dims.x,dims.y)
	c.draw_texture_rect(tex,Rect2(center-dims*.5,dims),false,Color(1,1,1,opacity))

static func white_magic(c:CanvasItem,source:Vector2,target:Vector2,s:float,p:float,kind:String,damage:int)->void:
	if kind in ["fae_ward","reflect"]:
		art(c,"ward",source,s*.88,pulse(p,.08,.24,.49,.83)*.86)
	elif kind in ["swarm","tempest","whitefire","volley"]:
		var loc:=source.lerp(target,smoothstep(.25,.66,p))
		var alpha:=pulse(p,.18,.32,.62,.78)
		art(c,"whitefire" if kind=="whitefire" else "swarm",loc,s*(1.17 if kind=="tempest" else .92),alpha*.88)
	if damage>0 and kind!="true_nature":
		art(c,"burst",target,s*(.85 if kind in ["swarm","tempest","whitefire"] else .58),pulse(p,.52,.61,.72,.95)*.69)

static func effect(c:CanvasItem,who:String,action:String,origin:Vector2,target:Vector2,s:float,p:float,damage:int,still:bool,powered:=false)->void:
	if p>=1 or p<0 or s<10:return
	if DRILLS.has(action):
		drill_effect(c,action,origin-Vector2(0,s*.48),target,s,p,damage,still,color(who))
		return
	if still:return
	var kind:=style(who,action)
	if kind.is_empty():return
	var tint:=color(who)
	if action=="morgan_venom":tint=Color("#66c982")
	var source:=origin-Vector2(0,s*.48)
	# The bright generated butterflies are reserved for Vyrden's white
	# manifestation, not his ordinary black butterflies.
	if who==T.MERLIN or (T.is_vyrden(who) and (powered or who==T.STAFFLESS or action in ["vyrden_white_swarm","vyrden_white_tempest"])):
		white_magic(c,source,target,s,p,kind,damage)
	elif T.is_vyrden(who):tint=Color("#766493")
	if kind=="awaken":
		var gather:=pulse(p,.05,.29,.55,.94)
		ring(c,origin,Vector2(s*.43,s*.09),Color(tint,gather*.72),maxf(1,s*.018))
		for i in 12:
			var q:=source+Vector2.from_angle(i*TAU/12+p*TAU)*Vector2(s*.40,s*.51)
			shard(c,q,Vector2.UP,s*.08,tint,gather*.85)
		return
	if kind in ["parry","wings","scale_ward","fae_ward","reflect","intercept","evade"]:
		shield(c,source,s,p,tint,kind)
		if kind=="reflect":travel(c,source,target,s,p,WHITE,"swarm")
	elif is_ranged(action) or kind=="volley":
		travel(c,source,target,s,p,tint,kind)
	else:
		var wind:=pulse(p,.03,.20,.28,.44)
		var foot:=origin+Vector2(-s*.04,-s*.04)
		sparks(c,foot,s*.46,smoothstep(.07,.44,p),wind*.64,tint,9,Vector2.LEFT*1.35)
		if kind in ["pounce","ambush","claws","kick","ram"]:
			var rush:=pulse(p,.23,.39,.52,.69)
			var loc:=source.lerp(target,smoothstep(.25,.57,p))
			sparks(c,loc,s*.58,p,rush*.80,tint,10,Vector2.LEFT)
	# Never depict a real hit when an attack was nullified or blocked.
	if damage<=0:return
	var at:=contact_at(action)
	var impact:=pulse(p,at-.035,at+.035,at+.12,minf(.99,at+.31))
	var tail:=clampf((p-at)/maxf(.01,1-at),0,1)
	if impact<=.01:return
	var big:=kind in ["inferno","horizon","true_nature","cataclysm","crush","cleave","dark_wave","gold_cut","phoenix"]
	var radius:=s*(.36 if big else .22)*(1.0+tail*.9)
	ring(c,target,Vector2(radius,radius*.66),Color(tint,impact*.68),maxf(1,s*.015))
	sparks(c,target,s*(1.12 if big else .75),tail,impact,tint,18 if big else 10)
	if kind in ["crush","ram","cleave"]:
		for i in 5:
			var q:=target+Vector2((i-2)*s*.13,s*.36)
			c.draw_line(q,q+Vector2((i-2)*s*.07,-s*.13-tail*s*.14),Color(RED,impact*.8),maxf(1,s*.016),true)
	if kind in ["ambush","claws","pounce"]:
		var count:=6 if kind=="ambush" else 3
		for i in count:
			var q:=target+Vector2((i%3-1)*s*.095,(i/3.0-.5)*s*.10)
			shard(c,q,Vector2(.68,.74).normalized(),s*.26,tint,impact*.8)

static func recoil(p:float,hit:bool,s:float)->Vector2:
	if not hit:return Vector2.ZERO
	var a:=pulse(p,.47,.55,.65,.9)
	return Vector2(s*.09*a,-s*.033*a)

static func bond_duration(id:String)->float:
	return 4.3 if id=="trio" else (3.75 if id=="clover_champ" else (4.1 if id in ["arthur_mordred","morgan_mordred","morgan_berserker","arthur_merlin","merlin_vyrden"] else 3.65))

static func bond_progress(p:float,who:String,id:String)->float:
	var start:=.40
	if id=="trio":start={T.DRAGON:.36,T.JACKET:.44,T.VYRDEN:.28}.get(who,.40)
	elif id=="clover_champ":start=.48 if who==T.CHAMP else .30
	return pulse(p,start,start+.19,.75,.97)

static func bond(c:CanvasItem,id:String,homes:Dictionary,members:Array,target:Vector2,s:float,p:float,still:bool)->void:
	if still or p>=1 or p<0:return
	var buildup:=pulse(p,.01,.12,.30,.50)
	var convergence:=pulse(p,.41,.58,.73,.94)
	var finish:=pulse(p,.66,.74,.80,.99)
	for who in members:
		if not homes.has(who):continue
		var origin:Vector2=homes[who]
		var tint:=color(who)
		ring(c,origin,Vector2(s*.36,s*.075),Color(tint,buildup*.84),maxf(1,s*.016))
		sparks(c,origin-Vector2(0,s*.43),s*.64,1-buildup,buildup,tint,12)
		var flight:=bond_progress(p,who,id)
		var q:Vector2=origin.lerp(target+Vector2(0,s*.45),flight)
		var source:=q-Vector2(0,s*.45)
		var travel_t:=smoothstep(.38,.71,p)
		if who in [T.VYRDEN,T.MERLIN]:
			art(c,"swarm",(origin-Vector2(0,s*.43)).lerp(target,travel_t),s*1.08,convergence*.70)
			art(c,"burst",target,s*1.18,finish*.65)
		var from:=origin-Vector2(0,s*.43)
		var axis:=(target-from).normalized()
		var n:=axis.orthogonal()
		for i in 7:
			var t:=clampf(travel_t-i*.05,0,1)
			var pt:=from.lerp(target,t)+n*sin(t*PI)*s*.18*sin(i*2.4)
			c.draw_line(pt-axis*s*.09,pt,Color(tint,convergence*.77),maxf(1,s*.027),true)
		if flight>.10 and who!=T.VYRDEN:sparks(c,source,s*.55,travel_t,convergence*.7,tint,10,Vector2.LEFT)
	# Threefold Dawn has a three-strand helix; other pairs converge in a
	# narrower two-tone burst. Six Paws gets distinct crossed claw paths.
	var count:=members.size()
	for i in count:
		var who:String=members[i]
		var tint:=color(who)
		var r:=s*(.38+.62*smoothstep(.66,.96,p))
		var a:=float(i)*TAU/maxf(1,count)+p*TAU
		c.draw_arc(target,r,a,a+PI*.90,28,Color(tint,finish*.82),maxf(1,s*.04),true)
		sparks(c,target,s*(1.6 if id=="trio" else 1.12),smoothstep(.68,.99,p),finish,tint,16)
	if id=="arthur_mordred":
		for i in 2:
			var direction:=Vector2(.82,.57 if i==0 else -.57)
			shard(c,target-direction*s*.25,direction,s*.88,GOLD if i==0 else RED,finish*.92)
	elif id=="morgan_mordred" or id=="morgan_berserker":
		var dark:=Color("#9a56ce")
		var size:=1.45 if id=="morgan_berserker" else 1.08
		ring(c,target,Vector2(s*size,s*size*.64),Color(dark,finish*.9),maxf(2,s*.045),p*TAU)
		for i in 8:
			var v:=Vector2.from_angle(float(i)*TAU/8+p)
			shard(c,target+v*s*.40,-v,s*.64*size,RED if i%2==0 else dark,finish*.85)
	elif id=="arthur_merlin":
		ring(c,target,Vector2(s*1.2,s*.72),Color(GOLD,finish*.9),maxf(2,s*.04),p*TAU)
		art(c,"whitefire",target,s*1.48,finish*.72)
	elif id=="merlin_vyrden":
		art(c,"swarm",target,s*1.92,finish*.90)
		art(c,"burst",target,s*1.68,finish*.84)
	if id=="clover_champ":
		for i in 6:
			var pt:=target+Vector2((i%3-1)*s*.15,(i/3.0-.6)*s*.12)
			shard(c,pt,Vector2(.75,.65).normalized(),s*.45,AMBER,finish*.87)
