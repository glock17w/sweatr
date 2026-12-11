extends CanvasLayer

@onready var bar: ProgressBar = $Control/StaminaBar
@onready var bar_fill: StyleBoxFlat = StyleBoxFlat.new()
@onready var interact_hint: Label = $Control/InteractHint

const COLOR_FULL := Color(0.2, 0.85, 0.3)
const COLOR_MID := Color(0.9, 0.8, 0.1)
const COLOR_LOW := Color(0.9, 0.2, 0.15)


func _ready() -> void:
	bar.add_theme_stylebox_override("fill", bar_fill)
	bar_fill.bg_color = COLOR_FULL
	_set_bar_color(100.0)


func connect_player(player: CharacterBody3D) -> void:
	player.stamina_changed.connect(_on_stamina_changed)


func _on_stamina_changed(value: float) -> void:
	bar.value = value
	_set_bar_color(value)


func _set_bar_color(value: float) -> void:
	if value > 50.0:
		bar_fill.bg_color = COLOR_FULL.lerp(COLOR_MID, (100.0 - value) / 50.0)
	else:
		bar_fill.bg_color = COLOR_MID.lerp(COLOR_LOW, (50.0 - value) / 50.0)


func show_interact_hint(visible: bool) -> void:
	interact_hint.visible = visible
