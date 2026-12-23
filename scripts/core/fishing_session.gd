extends RefCounted
## Frame-rate independent hold/release reeling. A catch is earned, not a click.
const Fishing:=preload("res://scripts/core/fishing.gd")
var phase:="wait"
var elapsed:=0.0
var age:=0.0
var tension:=42.0
var progress:=0.0
var danger:=0.0
var wait_time:=2.4
var difficulty:=1.0
var rod:=0
func setup(job:Dictionary)->void:
	difficulty=float(Fishing.FISH[job.fish].difficulty);rod=int(job.rod)
	wait_time=1.8+float(int(job.token)%5)*.34
func hook()->void:
	if phase=="bite":phase="reel";elapsed=0;age=0
	elif phase=="wait":phase="lost"
func tick(dt:float,held:bool)->void:
	if phase in ["caught","lost"]:return
	dt=clampf(dt,0.0,.1);elapsed+=dt;age+=dt
	if phase=="wait":
		if elapsed>=wait_time:phase="bite";elapsed=0
	elif phase=="bite":
		if elapsed>=2.8:phase="lost"
	elif phase=="reel":
		var pull:=sin(age*(2.0+difficulty))*9.0*difficulty
		tension=clampf(tension+dt*((22.0+9.0*difficulty-4.0*rod if held else -29.0-3.0*rod)+pull),0,100)
		if held and tension>=22 and tension<=82:progress=minf(100,progress+dt*(24.0/difficulty+rod*3.0))
		if tension<=4 or tension>=96:danger+=dt
		else:danger=maxf(0,danger-dt*2.0)
		if danger>=.9 or age>=38:phase="lost"
		elif progress>=100:phase="caught"
