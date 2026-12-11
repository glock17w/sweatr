extends StaticBody3D


enum ItemType {
	MEDKIT,
	AMMO
}

@export var item_type: ItemType = ItemType.MEDKIT
@export var amount: int = 1


func _ready() -> void:
	# Принудительно выставляем слой 2 (на случай если .tscn не применился)
	collision_layer = 2
	collision_mask = 0


func pickup(inventory) -> void:
	inventory.add_item(item_type, amount)
	queue_free()
