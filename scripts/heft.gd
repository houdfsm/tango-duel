class_name Heft extends RefCounted
## The weight of what you carry. A weapon stays behind when you turn, sinks when you land and swings past the
## middle before it settles: a pistol quickly, a rocket launcher slowly. Two springs, one for its place and one
## for its direction, solved exactly, so it feels the same at 30 and at 240 pictures a second.

## How fast the arms bring it back (radians a second), how much of the swing they swallow (1 = no swing at all).
const ARMS := {m1911 = [19.0, 0.52], deagle = [16.0, 0.50], mac10 = [17.0, 0.52], mp5 = [15.5, 0.54], m4a1 = [14.5, 0.55], ak47 = [13.5, 0.54], shotgun = [13.0, 0.54],
	m14 = [12.5, 0.54], m700 = [12.0, 0.55], rpg7 = [9.5, 0.55], knife = [20.0, 0.55], katana = [14.0, 0.50]}

var at := Vector3.ZERO         # metres away from where it is held
var turn := Vector3.ZERO       # radians: up, left, roll
var _v := Vector3.ZERO
var _w := Vector3.ZERO
var _fast := 14.0
var _soft := 0.55

func take(id: String) -> void:
	_fast = ARMS[id][0]
	_soft = ARMS[id][1]

func calm() -> void:
	at = Vector3.ZERO
	turn = Vector3.ZERO
	_v = Vector3.ZERO
	_w = Vector3.ZERO

## A knock, in metres a second.
func push(v: Vector3) -> void:
	_v += v

## A knock that turns it, in radians a second.
func spin(w: Vector3) -> void:
	_w += w

## You turned by this much (up, left): the heavier it is, the longer it looks where you looked before.
func turned(up: float, left: float) -> void:
	_w -= Vector3(up, left, left * 0.25) * _fast * 0.25

## You sped up or stopped by this much, in the space of the weapon. It wants to go on as before.
func hurried(v: Vector3) -> void:
	_v -= v * 0.05
	_w += Vector3(v.y * -0.05 - v.z * 0.07, v.x * 0.09, v.x * -0.13)

func step(delta: float) -> void:
	var a := spring(at, _v, _fast, _soft, delta)
	var b := spring(turn, _w, _fast, _soft, delta)
	at = a[0].limit_length(0.07)
	turn = b[0].limit_length(0.22)
	_v = a[1]
	_w = b[1]

## Where something on a spring is after some time, and how fast it moves then.
static func spring(x: Vector3, v: Vector3, fast: float, soft: float, t: float) -> Array[Vector3]:
	var w := fast * sqrt(1.0 - soft * soft)
	var e := exp(-soft * fast * t)
	var c := cos(w * t)
	var s := sin(w * t)
	return [(x * c + (v + x * soft * fast) / w * s) * e, (v * c - (v * soft * fast + x * fast * fast) / w * s) * e]
