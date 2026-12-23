extends RefCounted
const KEYS:=["head","body","tail","wing","crest"]
const LABELS:=["Head","Body","Tail","Wings","Horns / Crest"]
const CORNERS:=[Vector3i(0,0,0),Vector3i(0,0,1),Vector3i(0,1,0),Vector3i(0,1,1),Vector3i(1,0,0),Vector3i(1,0,1),Vector3i(1,1,0),Vector3i(1,1,1)]
const EDGES:=[[0,1],[0,2],[0,4],[1,3],[1,5],[2,3],[2,6],[3,7],[4,5],[4,6],[5,7],[6,7]]
const AXES:=[Vector3i(1,0,0),Vector3i(0,1,0),Vector3i(0,0,1)]
var names:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://sculpt_lab/parts/catalog.json"))
var cache:Dictionary={}
func part(category:int,index:int,n:int)->PackedByteArray:
	var key:String="%s_%02d_%d" % [KEYS[category],index,n]
	if not cache.has(key):
		cache[key]=FileAccess.get_file_as_bytes("res://sculpt_lab/parts/"+key+".field")
	return cache[key]

func field(picks:Array[int],n:int)->PackedByteArray:
	var f:=part(1,picks[1],n).duplicate()
	assert(f.size()==n*n*n)
	for cat in [0,2,3,4]:
		if picks[cat]<0:continue
		var p:=part(cat,picks[cat],n)
		assert(p.size()==f.size())
		for i in f.size():f[i]=mini(f[i],p[i])
	return f

func mask(picks:Array[int])->PackedByteArray:
	var f:=field(picks,28)
	for i in f.size():f[i]=1 if f[i]<134 else 0
	return f

func _value(v:Vector3i,f:PackedByteArray,n:int)->float:
	if v.x<0 or v.y<0 or v.z<0 or v.x>=n or v.y>=n or v.z>=n:return 127.0
	return float(f[(v.x*n+v.y)*n+v.z])-128.0

func _vert(c:Vector3i,f:PackedByteArray,n:int,verts:Dictionary)->Array:
	if verts.has(c):return verts[c]
	var values:Array[float]=[]
	for d:Vector3i in CORNERS:values.append(_value(c+d,f,n))
	var p:=Vector3.ZERO;var normal:=Vector3.ZERO;var count:=0
	for edge in EDGES:
		var a:int=edge[0];var b:int=edge[1]
		if (values[a]<0)==(values[b]<0):continue
		var pa:=Vector3(CORNERS[a]);var pb:=Vector3(CORNERS[b])
		p+=pa.lerp(pb,values[a]/(values[a]-values[b]))
		normal+=(pb-pa)*absf(values[a]-values[b]) if values[a]<0 else (pa-pb)*absf(values[a]-values[b])
		count+=1
	assert(count>0)
	var local:=p/count
	# Trilinearly interpolate the true scalar-field gradient, rather than
	# using faceted triangle normals. The polished composite is continuous.
	var gx:=lerpf(lerpf(values[4]-values[0],values[6]-values[2],local.y),lerpf(values[5]-values[1],values[7]-values[3],local.y),local.z)
	var gy:=lerpf(lerpf(values[2]-values[0],values[6]-values[4],local.x),lerpf(values[3]-values[1],values[7]-values[5],local.x),local.z)
	var gz:=lerpf(lerpf(values[1]-values[0],values[5]-values[4],local.x),lerpf(values[3]-values[2],values[7]-values[6],local.x),local.y)
	var gradient:=Vector3(gx,gy,gz)
	var data:Array=[(Vector3(c)+Vector3.ONE*.5+local)*(2.8/n)-Vector3.ONE*1.4,gradient.normalized() if gradient.length_squared()>.001 else normal.normalized()]
	verts[c]=data
	return data

func mesh_for(picks:Array[int])->ArrayMesh:
	const N:=48
	var f:=field(picks,N)
	var points:=PackedVector3Array();var normals:=PackedVector3Array();var colors:=PackedColorArray()
	var verts:Dictionary={}
	# The compatible catalogue has generous space around all geometry.
	for x in N:
		for y in N:
			for z in N:
				var c:=Vector3i(x,y,z)
				var i:int=(x*N+y)*N+z
				var inside:=f[i]<128
				for axis in 3:
					var d:Vector3i=AXES[axis]
					var adjacent:=c+d
					if adjacent[axis]>=N:continue
					var other:=f[i+[N*N,N,1][axis]]<128
					if inside==other:continue
					var u:Vector3i=AXES[(axis+1)%3];var v:Vector3i=AXES[(axis+2)%3]
					var quad:Array=[_vert(c,f,N,verts),_vert(c-u,f,N,verts),_vert(c-u-v,f,N,verts),_vert(c-v,f,N,verts)]
					for k in ([0,2,1,0,3,2] if inside else [0,1,2,0,2,3]):
						points.append(quad[k][0]);normals.append(quad[k][1]);colors.append(Color(0,0,0,1))
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_COLOR]=colors
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
