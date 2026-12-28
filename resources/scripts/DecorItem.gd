class_name DecorItem
extends Resource
## Defines a tank decoration item that boosts reef coziness and passive coin generation.

@export var id: String = "coral_fan"
@export var display_name: String = "Rosy Sea Fan"
@export_multiline var description: String = "A gently swaying coral fan that makes fish feel right at home."

@export_group("Cost & Bonuses")
@export var cost_coins: int = 75
@export var cost_pearls: int = 0
@export var income_multiplier_bonus: float = 0.12
@export var happiness_bonus: float = 0.10
@export var food_xp_bonus: int = 0

@export_group("Visuals")
@export_enum("coral", "kelp", "anemone", "driftwood", "shell", "volcano", "chest", "lighthouse", "crystal", "temple") var decor_style: String = "coral"
@export var primary_color: Color = Color(0.95, 0.47, 0.52, 1.0)
@export var secondary_color: Color = Color(1.0, 0.77, 0.62, 1.0)
@export_range(0.1, 0.9, 0.05) var anchor_normalized_x: float = 0.5
@export var scale_factor: float = 1.0
@export var custom_texture: Texture2D
