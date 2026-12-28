class_name FishSpecies
extends Resource
## Defines stats, AI behavior parameters, and procedural appearance for a fish species.

@export var id: String = "guppy"
@export var display_name: String = "Sunset Guppy"
@export_multiline var description: String = "A cheerful starter fish that loves warm sunlit water."
@export_enum("Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic") var rarity: String = "Common"

@export_group("Economy")
@export var cost_coins: int = 30
@export var coins_per_minute: float = 8.0
@export var bubble_value: int = 5
@export_range(0.0, 1.0, 0.01) var pearl_chance: float = 0.06
@export var bubble_interval: float = 8.5

@export_group("Movement & AI")
@export var swim_speed: float = 115.0
@export var turn_rate: float = 4.2
@export_range(0.0, 1.0, 0.05) var schooling_weight: float = 0.25
@export_range(0.05, 0.95, 0.05) var preferred_depth_min: float = 0.18
@export_range(0.05, 0.95, 0.05) var preferred_depth_max: float = 0.72

@export_group("Growth")
@export var base_scale: float = 1.0
@export var xp_to_juvenile: int = 3
@export var xp_to_adult: int = 8

@export_group("Combat")
@export var base_hp: int = 35
@export var base_atk: int = 7
@export var base_def: int = 2
@export var attack_cooldown: float = 1.25

@export_group("Visuals")
@export var body_color: Color = Color(1.0, 0.56, 0.34, 1.0)
@export var fin_color: Color = Color(1.0, 0.84, 0.44, 0.92)
@export var accent_color: Color = Color(1.0, 0.96, 0.88, 1.0)
@export_enum("fan_tail", "neon_stripe", "koi_calico", "clown_stripe", "tang_oval", "angel_tall", "puffer_spiky", "seahorse_curl", "lionfish_spines", "moorish_idol", "mandarin_swirl", "manta_wings", "electric_eel", "sunfish_disc", "angler_lure", "sea_dragon_leaf") var pattern_type: String = "fan_tail"
@export var custom_texture: Texture2D
