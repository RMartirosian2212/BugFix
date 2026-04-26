extends Node

var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()

const IDEAL := {
	"RPG": {
		"stage1": {"engine":25, "gameplay":35, "story":40},
		"stage2": {"dialogs":45, "level_design":35, "ai":20},
		"stage3": {"world":45, "graphics":25, "sound":30},
	},
	"Shooter": {
		"stage1": {"engine":35, "gameplay":50, "story":15},
		"stage2": {"dialogs":15, "level_design":55, "ai":30},
		"stage3": {"world":25, "graphics":50, "sound":25},
	},
	"Visual Novel": {
		"stage1": {"engine":15, "gameplay":20, "story":65},
		"stage2": {"dialogs":60, "level_design":25, "ai":15},
		"stage3": {"world":30, "graphics":25, "sound":45},
	},
	"Simulator": {
		"stage1": {"engine":40, "gameplay":45, "story":15},
		"stage2": {"dialogs":20, "level_design":55, "ai":25},
		"stage3": {"world":35, "graphics":35, "sound":30},
	},
}

func _effective_skill(team: Array, genre: String) -> float:
	var arr: Array[int] = []
	for emp in team:
		if emp is Dictionary and emp.has("skills") and emp["skills"].has(genre):
			arr.append(int(emp["skills"][genre]))
	arr.sort()
	arr.reverse()
	var weights: Array[float] = [1.0, 0.85, 0.7, 0.5, 0.35]
	var eff: float = 0.0
	for i in range(arr.size()):
		var w: float = weights[i] if i < weights.size() else 0.2
		eff += float(arr[i]) * w
	return eff

func _comment(score: int) -> String:
	var options: Array[String]

	if score >= 9:
		options = [
			"Masterpiece!",
			"An instant classic.",
			"Near-perfect execution."
		]
	elif score >= 8:
		options = [
			"Excellent.",
			"Polished and impressive.",
			"Highly recommended."
		]
	elif score >= 7:
		options = [
			"Very good.",
			"Strong entry in its genre.",
			"Solid experience overall."
		]
	elif score >= 6:
		options = [
			"Not bad.",
			"Decent, with a few rough edges.",
			"Good ideas, uneven finish."
		]
	elif score >= 5:
		options = [
			"There are some good solutions.",
			"Has potential, but needs work.",
			"Mixed feelings, some highlights."
		]
	elif score >= 4:
		options = [
			"Sometimes hilarious.",
			"Unintentionally funny in places.",
			"A bit of a mess, honestly."
		]
	elif score >= 3:
		options = [
			"Questionable.",
			"Hard to recommend.",
			"Confusing design choices."
		]
	elif score >= 2:
		options = [
			"Phew!",
			"That was painful.",
			"Rough from start to finish."
		]
	else:
		options = [
			"Terrible.",
			"A complete disaster.",
			"One to forget."
		]

	return options[rng.randi_range(0, options.size() - 1)]

func _norm_stage_score(p: Dictionary, t: Dictionary, a: String, b: String, c: String) -> float:
	var l1: int = abs(int(p.get(a, 33)) - int(t.get(a, 33)))
	l1 += abs(int(p.get(b, 33)) - int(t.get(b, 33)))
	l1 += abs(int(p.get(c, 34)) - int(t.get(c, 34)))
	var score: float = 1.0 - float(l1) / 200.0
	return clamp(score, 0.0, 1.0)

func _alignment_score(genre: String, picks: Dictionary) -> Dictionary:
	var ideal: Dictionary = IDEAL.get(genre, {}) as Dictionary

	var s1_p := picks.get("stage1", {}) as Dictionary
	var s2_p := picks.get("stage2", {}) as Dictionary
	var s3_p := picks.get("stage3", {}) as Dictionary

	var s1_t := ideal.get("stage1", {}) as Dictionary
	var s2_t := ideal.get("stage2", {}) as Dictionary
	var s3_t := ideal.get("stage3", {}) as Dictionary

	var sc1 := _norm_stage_score(s1_p, s1_t, "engine", "gameplay", "story")
	var sc2 := _norm_stage_score(s2_p, s2_t, "dialogs", "level_design", "ai")
	var sc3 := _norm_stage_score(s3_p, s3_t, "world", "graphics", "sound")

	var align: float = (sc1 + sc2 + sc3) / 3.0
	return {
		"align": align,
		"by_stage": {"stage1": sc1, "stage2": sc2, "stage3": sc3}
	}

func generate(
	genre: String,
	team: Array,
	days_spent: int,
	planned_days: int,
	title: String = "",
	picks: Dictionary = {},
	graphics_choice: int = -1
) -> Dictionary:
	var eff: float = _effective_skill(team, genre)

	var late: int  = max(0, days_spent - planned_days)
	var early: int = max(0, planned_days - days_spent)

	var align_info := _alignment_score(genre, picks)
	var align: float = float(align_info["align"])

	var gfx_score_bonus: float = 0.0
	var gfx_rev_mult: float = 1.0
	if graphics_choice == 1:
		gfx_score_bonus = 0.25
		gfx_rev_mult = 1.15

	var base: float = clamp(
		3.0 + eff * 0.9 + early * 0.1 - late * 0.5 + (align - 0.5) * 4.0 + gfx_score_bonus,
		0.0, 10.0
	)
	var avg: float = clamp(base + rng.randf_range(-1.0, 1.0), 0.0, 10.0)

	var critics: Array = [
		{"name":"Star Games",     "bias": 0.4},
		{"name":"Informed Gamer", "bias":-0.2},
		{"name":"Game Hero",      "bias": 0.0},
		{"name":"All Games",      "bias":-0.1},
	]

	var reviews: Array = []
	var sum: float = 0.0
	for c in critics:
		var s: float = clamp(avg + float(c["bias"]) + rng.randf_range(-0.6, 0.6), 0.0, 10.0)
		var si: int = int(round(s))
		sum += s
		reviews.append({
			"name": String(c["name"]),
			"score": si,
			"comment": _comment(si)
		})
	var avg_int: int = int(round(sum / float(critics.size())))

	var base_revenue: int = 1200 + int(eff) * 250 + team.size() * 120
	var score_mult: float = lerp(0.7, 2.2, avg_int / 10.0)
	var sched_mult: float = clamp(1.0 - late * 0.04 + early * 0.02, 0.6, 1.3)
	var align_mult: float = lerp(0.8, 1.25, align)
	var revenue: int = int(round(
		base_revenue * score_mult * sched_mult * align_mult * gfx_rev_mult * rng.randf_range(0.9, 1.1)
	))

	return {
		"title": title,
		"genre": genre,
		"avg": avg_int,
		"reviews": reviews,
		"revenue": max(500, revenue),
		"meta": {
			"align": align,
			"align_by_stage": align_info["by_stage"],
			"eff_skill": eff,
			"late_days": late,
			"early_days": early,
			"graphics_choice": graphics_choice,
			"gfx_score_bonus": gfx_score_bonus,
			"gfx_rev_mult": gfx_rev_mult
		}
	}
