extends Node2D

# 引力场：持续吸附范围内的敌人并造成周期伤害。
# 由技能 GRAVITY WELL 提供。

const GameScript := preload("res://scripts/game.gd")
const TICK := 0.25

var game: GameScript
var dmg := 10
var radius := 260.0
var dur := 1.4
var t := 0.0
var tick := 0.0
var color := Color(0.9, 0.9, 2.8)


func setup(g: GameScript, pos: Vector2, damage: int, r: float, d: float) -> void:
	game = g
	position = pos
	dmg = damage
	radius = r
	dur = d
	z_index = 1


func _ready() -> void:
	add_to_group("skill_well")
	var Fx := preload("res://scripts/fx.gd")
	Fx.vortex(self, Vector2.ZERO, radius, color, dur)


func _process(delta: float) -> void:
	t += delta
	tick -= delta
	if tick <= 0.0:
		# game.well_tick 单趟遍历同时做吸附与伤害：0.25s 节奏下总遍历次数
		# 与原来 0.5s 调两个接口相同，但引力场 DPS 回到原值。
		tick = TICK
		game.well_tick(position, radius, dmg, 240.0)
	if t >= dur:
		queue_free()
