class_name AugmentData
extends RefCounted

## Defines available pit-stop augments and their stat modifiers.

static func get_all_augments() -> Array[Dictionary]:
	return [
		{
			"id": "soft_compound",
			"name": "소프트 타이어",
			"desc": "최고 속도 +15%, 코너 그립 +25%",
			"color": Color(0.95, 0.25, 0.25),
			"mods": {"top_speed_mult": 1.15, "grip_mult": 1.25}
		},
		{
			"id": "turbo_charger",
			"name": "터보 차저",
			"desc": "가속력 +25%, 부스트 출력 +20%",
			"color": Color(1.0, 0.6, 0.15),
			"mods": {"accel_mult": 1.25, "boost_mult": 1.20}
		},
		{
			"id": "ers_overdrive",
			"name": "ERS 오버드라이브",
			"desc": "최대 니트로 +50%, 드리프트 충전 +40%",
			"color": Color(0.2, 0.85, 1.0),
			"mods": {"max_nitro_mult": 1.50, "nitro_gain_mult": 1.40}
		},
		{
			"id": "aero_wing",
			"name": "DRS 에어로 윙",
			"desc": "최고 속도 +22%, 조향 응답성 +15%",
			"color": Color(0.65, 0.4, 1.0),
			"mods": {"top_speed_mult": 1.22, "turn_mult": 1.15}
		},
		{
			"id": "pit_express",
			"name": "광속 피트 크루",
			"desc": "니트로 즉시 100% 충전, 가속력 +15%",
			"color": Color(0.25, 0.9, 0.45),
			"mods": {"accel_mult": 1.15, "refill_nitro": true}
		},
		{
			"id": "super_grip",
			"name": "다운포스 서스펜션",
			"desc": "코너 그립 +35%, 오프로드 감속 저항",
			"color": Color(0.95, 0.85, 0.2),
			"mods": {"grip_mult": 1.35, "turn_mult": 1.20}
		}
	]

static func pick_random_choices(count: int = 3, owned_ids: Array[String] = []) -> Array[Dictionary]:
	var pool: Array[Dictionary] = get_all_augments()
	pool.shuffle()
	var result: Array[Dictionary] = []
	for item in pool:
		if result.size() >= count:
			break
		result.append(item)
	return result
