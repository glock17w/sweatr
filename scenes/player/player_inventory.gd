extends Node


var medkits_count: int = 0
var ammo_count: int = 0


func add_item(item_type: int, amount: int) -> void:
	match item_type:
		0:  # MEDKIT
			medkits_count += amount
			print("[Инвентарь] Подобрано: Medkit (%d). Всего аптечек: %d" % [amount, medkits_count])
		1:  # AMMO
			ammo_count += amount
			print("[Инвентарь] Подобрано: Ammo (%d). Всего патронов: %d" % [amount, ammo_count])
