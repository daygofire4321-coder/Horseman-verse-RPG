extends RefCounted
## The three optional team presets live apart from both story save files.
## Reads never repair or write a file; invalid data is never overwritten.
const Slots:=preload("res://scripts/core/save_slots.gd")
const Roster:=preload("res://scripts/core/shared_roster.gd")
const PATH:="user://paleverse_cross_teams_v1.json"
const VERSION:=1
const COUNT:=3

static func initial()->Dictionary:
	return {"version":VERSION,"presets":[{"name":"","members":[]},{"name":"","members":[]},{"name":"","members":[]}]}

static func _valid(data:Variant)->bool:
	if not data is Dictionary or data.get("version")!=VERSION:return false
	var presets:Variant=data.get("presets")
	if not presets is Array or presets.size()!=COUNT:return false
	for p in presets:
		if not p is Dictionary or not p.get("name") is String or p.name.length()>32 or not p.get("members") is Array or p.members.size()>3:return false
		var seen:Dictionary={}
		for id in p.members:
			if not id is String or id.is_empty() or id.length()>80 or seen.has(id):return false
			seen[id]=true
	return true

static func _existing(slot:=0)->String:
	var path:=Slots.file_path(PATH,slot)
	if FileAccess.file_exists(path):return path
	return path+".bak" if FileAccess.file_exists(path+".bak") else ""

static func blocked(slot:=0)->bool:
	var path:=Slots.file_path(PATH,slot)
	if DirAccess.dir_exists_absolute(path):return true
	var existing:=_existing(slot)
	return not existing.is_empty() and not _valid(JSON.parse_string(FileAccess.get_file_as_string(existing)))

static func read(slot:=0)->Dictionary:
	var path:=_existing(slot)
	if path.is_empty():return initial()
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if _valid(data) else initial()

static func save_preset(index:int,name:String,members:Array,roster:Array)->bool:
	if index<0 or index>=COUNT or blocked() or not Roster.validate_team(roster,members):return false
	var data:=read()
	data.presets[index]={"name":name.strip_edges().left(32),"members":members.duplicate()}
	var path:=Slots.file_path(PATH)
	var pending:=path+".%d.%d.tmp" % [OS.get_process_id(),Time.get_ticks_usec()]
	var f:=FileAccess.open(pending,FileAccess.WRITE)
	if f==null:return false
	var stored:=f.store_string(JSON.stringify(data,"\t")+"\n")
	f.flush()
	var success:=stored and f.get_error()==OK
	f.close()
	if not success:
		DirAccess.remove_absolute(pending)
		return false
	if FileAccess.file_exists(path) and DirAccess.copy_absolute(path,path+".bak")!=OK:
		DirAccess.remove_absolute(pending)
		return false
	if DirAccess.rename_absolute(pending,path)!=OK:
		DirAccess.remove_absolute(pending)
		return false
	return true
