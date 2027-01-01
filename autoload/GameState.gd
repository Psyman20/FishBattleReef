extends Node
## Global game state, economy, fish inventory, JSON persistence, and offline earnings.

signal currency_changed(coins: int, pearls: int)
signal fish_added(fish_data: Dictionary)
signal fish_updated(fish_data: Dictionary)
signal fish_removed(fish_uid: String)
signal decor_added(decor_id: String)
signal decor_layout_changed()
signal clam_upgraded(new_level: int)
signal chest_claimed(result: Dictionary)
signal breeding_updated()
signal relic_unlocked(relic_id: String)
signal charm_dropped(charm_data: Dictionary)
signal collection_updated()
signal species_collection_completed(species_id: String)
signal quests_updated()
signal theme_changed(theme_id: String)
signal toast_requested(message: String)
signal game_reset()

const SAVE_PATH: String = "user://pocket_reef_save.json"
const SAVE_VERSION: int = 1
const MAX_OFFLINE_SECONDS: int = 28800 # 8 hours max offline accumulation
const MIN_OFFLINE_SECONDS: int = 60    # 1 minute minimum to trigger welcome-back bottle
const OFFLINE_EFFICIENCY: float = 0.45
const AUTOSAVE_INTERVAL: float = 20.0
const MAX_FISH_CAPACITY: int = 10
const MAX_CLAM_LEVEL: int = 5
const CLAM_DECOR_ID: String = "pearl_clam"
const CHEST_DECOR_ID: String = "sunken_chest"
const BREEDING_NEST_DECOR_ID: String = "breeding_nest"
const BREEDING_DURATION_SECONDS: int = 43200 # 12 hours
const VOLCANO_DECOR_ID: String = "bubble_volcano"
const LIGHTHOUSE_DECOR_ID: String = "coral_lighthouse"
const CRYSTAL_ARCH_DECOR_ID: String = "crystal_arch"
const TEMPLE_DECOR_ID: String = "atlantis_temple"
const SHINY_CHANCE: float = 0.005 # 0.5% base Mythic Rainbow chance available from the start
const SHINY_RELIC_STEP: float = 0.0025 # +0.25% from Rainbow Blessing (0.75%), +0.25% from Prismatic Luck (1.0%)
const ALL_NATURAL_COLORS_RAINBOW_BONUS: float = 0.10 # +10% Mythic Rainbow chance once all 8 other colors are collected for that species
const SHINY_STAT_MULT: float = 1.25
const SHINY_REFUND_MULT: float = 3.0
const MAX_SHINY_TRAIN_LEVEL: int = 3
const DAILY_CLAM_PEARL_SOFT_CAP: int = 20
const MAX_DAILY_BOSS_REFIGHTS: int = 2
const RHYTHM_RANK_ORDER: Dictionary = {"C": 1, "B": 2, "A": 3, "S": 4}
const MAX_DAILY_AD_BONUSES: int = 3
const JELLYFISH_DRIFT_MIN_SECONDS: float = 300.0 # 5 minutes
const JELLYFISH_DRIFT_MAX_SECONDS: float = 600.0 # 10 minutes
const MERCHANT_TURTLE_MIN_SECONDS: float = 900.0  # 15 minutes
const MERCHANT_TURTLE_MAX_SECONDS: float = 1800.0 # 30 minutes
const MAX_CHARM_COPIES: int = 5

const CHARM_CATALOG: Array[Dictionary] = [
	{
		"id": "charm_crab", "boss_id": "boss_crab", "boss_name": "Giant Reef Crab", "style": "crab",
		"name": "Crab Carapace Charm", "rarity": "Rare",
		"summary": "+20% DEF & +12% Max HP",
		"primary_color": Color(0.86, 0.28, 0.22, 1.0), "secondary_color": Color(1.0, 0.78, 0.42, 1.0),
		"hp_mult": 1.12, "atk_mult": 1.0, "def_mult": 1.20, "cd_mult": 1.0,
	},
	{
		"id": "charm_shark", "boss_id": "boss_shark", "boss_name": "Dusk Reef Shark", "style": "shark",
		"name": "Shark Fin Talisman", "rarity": "Rare",
		"summary": "+18% ATK & +10% Attack Speed",
		"primary_color": Color(0.32, 0.56, 0.74, 1.0), "secondary_color": Color(0.88, 0.96, 1.0, 1.0),
		"hp_mult": 1.0, "atk_mult": 1.18, "def_mult": 1.0, "cd_mult": 0.90,
	},
	{
		"id": "charm_squid", "boss_id": "boss_squid", "boss_name": "Giant Abyssal Squid", "style": "squid",
		"name": "Abyssal Ink Vial", "rarity": "Rare",
		"summary": "16% Dodge vs Boss Attacks & +8% Speed",
		"primary_color": Color(0.56, 0.24, 0.76, 1.0), "secondary_color": Color(0.38, 0.94, 0.96, 1.0),
		"hp_mult": 1.0, "atk_mult": 1.0, "def_mult": 1.0, "cd_mult": 0.92, "dodge": 0.16,
	},
	{
		"id": "charm_spearfish", "boss_id": "boss_spearfish", "boss_name": "King Spearfish", "style": "spearfish",
		"name": "Lightning Spear Tip", "rarity": "Rare",
		"summary": "+20% Attack Speed & +12% Crit Chance",
		"primary_color": Color(0.18, 0.62, 0.92, 1.0), "secondary_color": Color(1.0, 0.90, 0.34, 1.0),
		"hp_mult": 1.0, "atk_mult": 1.0, "def_mult": 1.0, "cd_mult": 0.80, "crit": 0.12,
	},
	{
		"id": "charm_kraken", "boss_id": "boss_kraken", "boss_name": "Deep Sea Kraken", "style": "kraken",
		"name": "Kraken Tentacle Ring", "rarity": "Epic",
		"summary": "+22% ATK & +14% Max HP",
		"primary_color": Color(0.68, 0.18, 0.44, 1.0), "secondary_color": Color(1.0, 0.80, 0.30, 1.0),
		"hp_mult": 1.14, "atk_mult": 1.22, "def_mult": 1.0, "cd_mult": 1.0,
	},
	{
		"id": "charm_moray", "boss_id": "boss_moray", "boss_name": "Giant Moray Eel", "style": "moray",
		"name": "Venom Fang Pendant", "rarity": "Epic",
		"summary": "Strikes inflict +15% ATK Venom DoT (ignores DEF)",
		"primary_color": Color(0.28, 0.74, 0.36, 1.0), "secondary_color": Color(0.84, 0.42, 1.0, 1.0),
		"hp_mult": 1.0, "atk_mult": 1.10, "def_mult": 1.0, "cd_mult": 1.0, "venom": 0.15,
	},
	{
		"id": "charm_hammerhead", "boss_id": "boss_hammerhead", "boss_name": "Armored Hammerhead", "style": "hammerhead",
		"name": "Hammerhead Crest", "rarity": "Epic",
		"summary": "14% Chance on hit to Stun Boss (0.9s) & +15% DEF",
		"primary_color": Color(0.46, 0.56, 0.66, 1.0), "secondary_color": Color(0.42, 0.94, 1.0, 1.0),
		"hp_mult": 1.0, "atk_mult": 1.08, "def_mult": 1.15, "cd_mult": 1.0, "stun": 0.14,
	},
	{
		"id": "charm_jellyfish", "boss_id": "boss_jellyfish", "boss_name": "Electric Jellyfish Queen", "style": "jellyfish",
		"name": "Voltaic Bell Charm", "rarity": "Epic",
		"summary": "+18% Attack Speed & 12% Dodge Chance",
		"primary_color": Color(0.76, 0.42, 1.0, 1.0), "secondary_color": Color(0.34, 0.96, 1.0, 1.0),
		"hp_mult": 1.0, "atk_mult": 1.0, "def_mult": 1.0, "cd_mult": 0.82, "dodge": 0.12,
	},
	{
		"id": "charm_magma_lobster", "boss_id": "boss_magma_lobster", "boss_name": "Volcanic Magma Lobster", "style": "magma_lobster",
		"name": "Magma Core Amulet", "rarity": "Epic",
		"summary": "Reflects 25% Boss Damage & +16% Max HP",
		"primary_color": Color(0.96, 0.36, 0.14, 1.0), "secondary_color": Color(1.0, 0.84, 0.28, 1.0),
		"hp_mult": 1.16, "atk_mult": 1.0, "def_mult": 1.08, "cd_mult": 1.0, "thorns": 0.25,
	},
	{
		"id": "charm_orca", "boss_id": "boss_orca", "boss_name": "Dread Orca", "style": "orca",
		"name": "Apex Orca Tooth", "rarity": "Legendary",
		"summary": "+28% ATK & +15% Crit Chance",
		"primary_color": Color(0.16, 0.20, 0.28, 1.0), "secondary_color": Color(0.96, 0.98, 1.0, 1.0),
		"hp_mult": 1.0, "atk_mult": 1.28, "def_mult": 1.0, "cd_mult": 1.0, "crit": 0.15,
	},
	{
		"id": "charm_nautilus", "boss_id": "boss_nautilus", "boss_name": "Crystalline Nautilus", "style": "nautilus",
		"name": "Prism Shell Spiral", "rarity": "Legendary",
		"summary": "+30% DEF & +20% Max HP",
		"primary_color": Color(0.32, 0.86, 0.96, 1.0), "secondary_color": Color(0.98, 0.72, 1.0, 1.0),
		"hp_mult": 1.20, "atk_mult": 1.0, "def_mult": 1.30, "cd_mult": 1.0,
	},
	{
		"id": "charm_sawshark", "boss_id": "boss_sawshark", "boss_name": "Phantom Sawshark", "style": "sawshark",
		"name": "Riptide Sawblade", "rarity": "Legendary",
		"summary": "Strikes shred Boss DEF (-25%) & +18% ATK",
		"primary_color": Color(0.24, 0.76, 0.78, 1.0), "secondary_color": Color(1.0, 0.86, 0.42, 1.0),
		"hp_mult": 1.0, "atk_mult": 1.18, "def_mult": 1.0, "cd_mult": 0.92, "armor_break": true,
	},
	{
		"id": "charm_sea_turtle", "boss_id": "boss_sea_turtle", "boss_name": "Colossal Sea Turtle", "style": "sea_turtle",
		"name": "Tectonic Shell Ward", "rarity": "Legendary",
		"summary": "Heals 4% Max HP every 2s in battle & +22% HP",
		"primary_color": Color(0.22, 0.64, 0.48, 1.0), "secondary_color": Color(0.96, 0.80, 0.34, 1.0),
		"hp_mult": 1.22, "atk_mult": 1.0, "def_mult": 1.12, "cd_mult": 1.0, "regen": 0.04,
	},
	{
		"id": "charm_phoenix_ray", "boss_id": "boss_phoenix_ray", "boss_name": "Solar Phoenix Ray", "style": "phoenix_ray",
		"name": "Solar Feather Crest", "rarity": "Mythic",
		"summary": "+25% ATK, +18% Attack Speed & +18% Crit",
		"primary_color": Color(1.0, 0.46, 0.14, 1.0), "secondary_color": Color(1.0, 0.94, 0.42, 1.0),
		"hp_mult": 1.0, "atk_mult": 1.25, "def_mult": 1.0, "cd_mult": 0.82, "crit": 0.18,
	},
	{
		"id": "charm_leviathan", "boss_id": "boss_leviathan", "boss_name": "Abyssal Leviathan", "style": "leviathan",
		"name": "Leviathan Crown Sigil", "rarity": "Mythic",
		"summary": "+30% HP, +30% ATK, +25% DEF & 15% Dodge",
		"primary_color": Color(0.22, 0.36, 0.88, 1.0), "secondary_color": Color(0.42, 0.98, 1.0, 1.0),
		"hp_mult": 1.30, "atk_mult": 1.30, "def_mult": 1.25, "cd_mult": 0.90, "dodge": 0.15,
	},
	{
		"id": "charm_frost_narwhal", "boss_id": "boss_frost_narwhal", "boss_name": "Glacial Narwhal Sovereign", "style": "frost_narwhal",
		"name": "Aurora Ivory Horn", "rarity": "Mythic",
		"summary": "+28% ATK, +20% Attack Speed & 16% Stun on hit",
		"primary_color": Color(0.30, 0.78, 0.98, 1.0), "secondary_color": Color(0.92, 0.98, 1.0, 1.0),
		"hp_mult": 1.12, "atk_mult": 1.28, "def_mult": 1.10, "cd_mult": 0.80, "stun": 0.16,
	},
	{
		"id": "charm_celestial_whale", "boss_id": "boss_celestial_whale", "boss_name": "Astral Reef Titan", "style": "celestial_whale",
		"name": "Astral Starlight Core", "rarity": "Mythic",
		"summary": "+35% HP, +35% ATK, +30% DEF & heals 5% HP/2s",
		"primary_color": Color(0.20, 0.28, 0.76, 1.0), "secondary_color": Color(1.0, 0.88, 0.44, 1.0),
		"hp_mult": 1.35, "atk_mult": 1.35, "def_mult": 1.30, "cd_mult": 0.88, "regen": 0.05,
	},
	{
		"id": "charm_abyssal_hydra", "boss_id": "boss_abyssal_hydra", "boss_name": "Abyssal Reef Hydra", "style": "abyssal_hydra",
		"name": "Hydra Tri-Fang Crest", "rarity": "Mythic",
		"summary": "+32% ATK, +20% HP & +22% ATK Venom DoT",
		"primary_color": Color(0.16, 0.74, 0.46, 1.0), "secondary_color": Color(0.42, 0.98, 0.72, 1.0),
		"hp_mult": 1.20, "atk_mult": 1.32, "def_mult": 1.12, "cd_mult": 0.90, "venom": 0.22,
	},
	{
		"id": "charm_chronos_octopus", "boss_id": "boss_chronos_octopus", "boss_name": "Chronos Star Octopus", "style": "chronos_octopus",
		"name": "Chronos Astrolabe Ring", "rarity": "Mythic",
		"summary": "+28% Attack Speed, +22% Crit & 20% Dodge",
		"primary_color": Color(0.46, 0.28, 0.88, 1.0), "secondary_color": Color(1.0, 0.86, 0.36, 1.0),
		"hp_mult": 1.18, "atk_mult": 1.24, "def_mult": 1.15, "cd_mult": 0.72, "crit": 0.22, "dodge": 0.20,
	},
	{
		"id": "charm_primordial_sovereign", "boss_id": "boss_primordial_sovereign", "boss_name": "Primordial Ocean Sovereign", "style": "primordial_sovereign",
		"name": "Sovereign Ocean Halo", "rarity": "Mythic",
		"summary": "+45% HP, +45% ATK, +40% DEF, +22% Crit & 18% Dodge",
		"primary_color": Color(0.96, 0.78, 0.24, 1.0), "secondary_color": Color(0.36, 0.96, 0.84, 1.0),
		"hp_mult": 1.45, "atk_mult": 1.45, "def_mult": 1.40, "cd_mult": 0.85, "crit": 0.22, "dodge": 0.18,
	},
]

const DAILY_QUEST_POOL: Array[Dictionary] = [
	{"id": "pop_bubbles", "title": "Bubble Popper", "desc": "Pop %d Clam Bubbles", "target": 15, "coin_mult": 0.22, "pearls": 4},
	{"id": "feed_flakes", "title": "Feeding Frenzy", "desc": "Feed your fish %d food flakes", "target": 15, "coin_mult": 0.22, "pearls": 4},
	{"id": "land_parries", "title": "Parry Master", "desc": "Land %d Perfect Boss Parries", "target": 2, "coin_mult": 0.28, "pearls": 6},
	{"id": "shiny_train", "title": "Dojo Trainer", "desc": "Win %d Rainbow Training minigame", "target": 1, "coin_mult": 0.28, "pearls": 6},
	{"id": "cast_spells", "title": "Tidal Tactician", "desc": "Cast %d Boss Battle Spells", "target": 3, "coin_mult": 0.25, "pearls": 5},
	{"id": "win_boss", "title": "Reef Champion", "desc": "Defeat %d Reef Boss", "target": 1, "coin_mult": 0.32, "pearls": 6},
]

const MILESTONE_CATALOG: Array[Dictionary] = [
	{"id": "ms_bubbles_50", "title": "Bubble Enthusiast", "desc": "Pop 40 Clam Bubbles", "metric": "bubbles", "target": 40, "coins": 220, "pearls": 6},
	{"id": "ms_flakes_100", "title": "Generous Keeper", "desc": "Feed 80 Food Flakes", "metric": "flakes", "target": 80, "coins": 450, "pearls": 6},
	{"id": "ms_boss_3", "title": "Reef Defender", "desc": "Defeat 3 Unique Bosses", "metric": "unique_bosses", "target": 3, "coins": 1600, "pearls": 8},
	{"id": "ms_shiny_1", "title": "First Rainbow", "desc": "Discover 1 Rainbow Fish", "metric": "shinies", "target": 1, "coins": 1500, "pearls": 10},
	{"id": "ms_parries_10", "title": "Blade Dancer", "desc": "Land 10 Perfect Boss Parries", "metric": "parries", "target": 10, "coins": 4500, "pearls": 10},
	{"id": "ms_mastered_1", "title": "Dojo Master", "desc": "Fully Master 1 Rainbow Fish (3/3/3)", "metric": "mastered", "target": 1, "coins": 20000, "pearls": 16},
	{"id": "ms_boss_8", "title": "Ocean Vanquisher", "desc": "Defeat 8 Unique Bosses", "metric": "unique_bosses", "target": 8, "coins": 85000, "pearls": 16},
	{"id": "ms_boss_15", "title": "Abyssal Legend", "desc": "Defeat 15 Unique Bosses", "metric": "unique_bosses", "target": 15, "coins": 1200000, "pearls": 30},
	{"id": "ms_boss_17", "title": "Astral Sovereign", "desc": "Defeat 17 Unique Bosses", "metric": "unique_bosses", "target": 17, "coins": 4500000, "pearls": 45},
	{"id": "ms_boss_20", "title": "Primordial Champion", "desc": "Defeat all 20 Unique Bosses", "metric": "unique_bosses", "target": 20, "coins": 25000000, "pearls": 65},
]

const CLAM_LEVEL_DATA: Array[Dictionary] = [
	{"level": 1, "bubbles": 1, "interval": 8.0, "coin_value": 5, "pearl_chance": 0.008, "upgrade_cost": 220},
	{"level": 2, "bubbles": 2, "interval": 7.5, "coin_value": 9, "pearl_chance": 0.011, "upgrade_cost": 1800},
	{"level": 3, "bubbles": 3, "interval": 7.0, "coin_value": 16, "pearl_chance": 0.015, "upgrade_cost": 18000},
	{"level": 4, "bubbles": 4, "interval": 6.5, "coin_value": 30, "pearl_chance": 0.019, "upgrade_cost": 140000},
	{"level": 5, "bubbles": 5, "interval": 6.0, "coin_value": 55, "pearl_chance": 0.024, "upgrade_cost": 0},
]

# Permanent coin generation boost per unique boss defeated:
# Generous Day-1 jump (1.0x -> 1.6x -> 2.5x -> 3.6x), tapering smoothly so mid/late tiers reward daily return & grinding!
const BOSS_INCOME_MULTIPLIERS: Array[float] = [
	1.0, 1.6, 2.5, 3.6, 4.9, 6.4, 8.2, 10.3, 12.8, 15.8, 19.2, 23.2, 27.8, 33.0, 39.0, 46.0, 54.0, 63.0, 73.0, 85.0, 100.0
]

const STAGE_MULTIPLIERS: Array[float] = [1.0, 1.35, 1.85]
const STAGE_HP_MULTIPLIERS: Array[float] = [1.0, 1.25, 2.0]
const STAGE_ATK_MULTIPLIERS: Array[float] = [1.0, 1.2, 1.85]
const STAGE_DEF_MULTIPLIERS: Array[float] = [1.0, 1.2, 2.0]
const STAGE_NAMES: Array[String] = ["Fry", "Juvenile", "Adult"]

const COZY_NAMES: Array[String] = [
	"Pebble", "Sunny", "Mochi", "Bubbles", "Coral", "Nori",
	"Pip", "Clover", "Marigold", "Lumi", "Miso", "Breeze",
	"Dewdrop", "Tangerine", "Shimmer", "Yuzu", "Finley", "Sora"
]

const TANK_THEMES: Array[Dictionary] = [
	{
		"id": "tropical_lagoon",
		"name": "Tropical Lagoon",
		"req_bosses": 0,
		"swatch": Color(0.20, 0.72, 0.78, 1.0),
		"day_water": [Color(0.33, 0.83, 0.86, 1.0), Color(0.14, 0.56, 0.71, 1.0), Color(0.08, 0.33, 0.49, 1.0), Color(0.05, 0.20, 0.34, 1.0)],
		"sunset_water": [Color(0.95, 0.60, 0.42, 1.0), Color(0.68, 0.34, 0.50, 1.0), Color(0.27, 0.20, 0.44, 1.0), Color(0.11, 0.11, 0.26, 1.0)],
		"night_water": [Color(0.07, 0.17, 0.36, 1.0), Color(0.04, 0.11, 0.26, 1.0), Color(0.025, 0.065, 0.18, 1.0), Color(0.015, 0.035, 0.11, 1.0)],
		"back_sand": Color(0.76, 0.67, 0.51, 1.0),
		"front_sand": Color(0.88, 0.79, 0.61, 1.0),
		"pebble_tint": Color(1.0, 1.0, 1.0, 1.0),
	},
	{
		"id": "volcanic_caldera",
		"name": "Volcanic Caldera",
		"req_bosses": 5,
		"swatch": Color(0.82, 0.36, 0.20, 1.0),
		"day_water": [Color(0.36, 0.56, 0.60, 1.0), Color(0.20, 0.34, 0.44, 1.0), Color(0.16, 0.19, 0.29, 1.0), Color(0.14, 0.10, 0.16, 1.0)],
		"sunset_water": [Color(0.98, 0.46, 0.24, 1.0), Color(0.68, 0.24, 0.28, 1.0), Color(0.32, 0.14, 0.22, 1.0), Color(0.18, 0.07, 0.12, 1.0)],
		"night_water": [Color(0.14, 0.12, 0.24, 1.0), Color(0.11, 0.08, 0.18, 1.0), Color(0.10, 0.05, 0.12, 1.0), Color(0.14, 0.05, 0.06, 1.0)],
		"back_sand": Color(0.28, 0.24, 0.30, 1.0),
		"front_sand": Color(0.38, 0.32, 0.36, 1.0),
		"pebble_tint": Color(0.68, 0.56, 0.54, 1.0),
	},
	{
		"id": "deep_abyss",
		"name": "Midnight Abyss",
		"req_bosses": 10,
		"swatch": Color(0.24, 0.34, 0.78, 1.0),
		"day_water": [Color(0.14, 0.44, 0.72, 1.0), Color(0.08, 0.25, 0.54, 1.0), Color(0.05, 0.13, 0.36, 1.0), Color(0.03, 0.07, 0.22, 1.0)],
		"sunset_water": [Color(0.54, 0.32, 0.72, 1.0), Color(0.28, 0.18, 0.52, 1.0), Color(0.12, 0.10, 0.34, 1.0), Color(0.05, 0.05, 0.18, 1.0)],
		"night_water": [Color(0.04, 0.10, 0.28, 1.0), Color(0.025, 0.06, 0.19, 1.0), Color(0.015, 0.035, 0.13, 1.0), Color(0.008, 0.018, 0.08, 1.0)],
		"back_sand": Color(0.34, 0.40, 0.56, 1.0),
		"front_sand": Color(0.46, 0.54, 0.70, 1.0),
		"pebble_tint": Color(0.76, 0.84, 1.0, 1.0),
	},
	{
		"id": "golden_atlantis",
		"name": "Golden Atlantis",
		"req_bosses": 15,
		"swatch": Color(0.92, 0.72, 0.22, 1.0),
		"day_water": [Color(0.38, 0.88, 0.82, 1.0), Color(0.18, 0.66, 0.70, 1.0), Color(0.10, 0.44, 0.54, 1.0), Color(0.07, 0.28, 0.38, 1.0)],
		"sunset_water": [Color(1.0, 0.78, 0.38, 1.0), Color(0.84, 0.50, 0.34, 1.0), Color(0.42, 0.32, 0.42, 1.0), Color(0.18, 0.16, 0.28, 1.0)],
		"night_water": [Color(0.08, 0.24, 0.38, 1.0), Color(0.05, 0.16, 0.30, 1.0), Color(0.04, 0.11, 0.22, 1.0), Color(0.04, 0.08, 0.16, 1.0)],
		"back_sand": Color(0.84, 0.78, 0.56, 1.0),
		"front_sand": Color(0.96, 0.90, 0.68, 1.0),
		"pebble_tint": Color(1.0, 0.96, 0.84, 1.0),
	},
]

var coins: int = 90
var pearls: int = 2
var owned_fish: Array[Dictionary] = []
var owned_decor_ids: Array[String] = []
var discovered_fish_ids: Array[String] = []
var discovered_shiny_fish_ids: Array[String] = []
var discovered_fish_variants: Dictionary = {} # species_id -> Array[String] of discovered color_variant ids
var defeated_boss_ids: Array[String] = []
var boss_best_ranks: Dictionary = {} # boss_id -> "S" | "A" | "B" | "C"
var unlocked_relic_ids: Array[String] = []
var owned_charms: Dictionary = {} # charm_id -> int count
var decor_custom_positions: Dictionary = {} # decor_id -> {"nx": float, "y_off": float}
var breeding_state: Dictionary = {} # {} when idle, else {"species_id", "parent_a_name", "parent_b_name", "start_unix", "duration_sec"}
var last_boss_charm_drop: Dictionary = {}
var clam_level: int = 1
var sound_enabled: bool = true
var music_enabled: bool = true
var haptics_enabled: bool = true
var active_theme_id: String = "tropical_lagoon"
var total_bubbles_popped: int = 0
var total_flakes_fed: int = 0
var bosses_defeated: int = 0
var leviathan_defeats: int = 0
var endless_boss_defeats: int = 0
var chest_last_claimed_date: String = ""
var total_chests_opened: int = 0
var clam_pearls_today: int = 0
var clam_pearls_date: String = ""
var boss_refights_by_boss: Dictionary = {} # boss_id -> int refights completed today
var boss_refights_date: String = ""
var daily_quests_date: String = ""
var daily_quests: Array[Dictionary] = []
var claimed_milestone_ids: Array[String] = []
var total_parries: int = 0
var total_shiny_trains: int = 0
var ad_bonuses_today: int = 0
var ad_bonuses_date: String = ""
var jellyfish_next_cooldown: float = 420.0
var merchant_next_cooldown: float = 1200.0
var total_jellies_tapped: int = 0
var total_merchant_trades: int = 0
var last_saved_unix: int = 0

var species_catalog: Dictionary = {} # String -> FishSpecies
var species_order: Array[String] = [
	"guppy", "neon_tetra", "clownfish", "blue_tang", "koi", "angelfish",
	"pufferfish", "seahorse", "lionfish", "moorish_idol", "mandarin_dragonet",
	"manta_ray", "electric_eel", "sunfish", "anglerfish", "sea_dragon",
	"betta", "oarfish", "axolotl", "arowana"
]
var decor_catalog: Dictionary = {}   # String -> DecorItem
var decor_order: Array[String] = []
var boss_catalog: Array[Dictionary] = [
	{
		"id": "boss_crab",
		"display_name": "Giant Reef Crab",
		"short_name": "Reef Crab",
		"subtitle": "Armored Seafloor Boss",
		"style": "crab",
		"movement": "floor",
		"base_hp": 310,
		"base_atk": 15,
		"base_def": 3,
		"attack_interval": 1.06,
		"reward_coins": 120,
		"reward_pearls": 4,
	},
	{
		"id": "boss_shark",
		"display_name": "Reef Shark",
		"short_name": "Reef Shark",
		"subtitle": "Apex Mid-Water Predator",
		"style": "shark",
		"movement": "swim",
		"base_hp": 660,
		"base_atk": 24,
		"base_def": 6,
		"attack_interval": 0.94,
		"reward_coins": 260,
		"reward_pearls": 5,
	},
	{
		"id": "boss_squid",
		"display_name": "Abyssal Squid",
		"short_name": "Abyssal Squid",
		"subtitle": "Jet-Propelling Cephalopod",
		"style": "squid",
		"movement": "float",
		"base_hp": 1350,
		"base_atk": 35,
		"base_def": 10,
		"attack_interval": 0.86,
		"reward_coins": 560,
		"reward_pearls": 6,
	},
	{
		"id": "boss_spearfish",
		"display_name": "Razor Spearfish",
		"short_name": "Spearfish",
		"subtitle": "Lightning Sword-Bill Lancer",
		"style": "spearfish",
		"movement": "dart",
		"base_hp": 2450,
		"base_atk": 48,
		"base_def": 14,
		"attack_interval": 0.76,
		"reward_coins": 1200,
		"reward_pearls": 8,
	},
	{
		"id": "boss_kraken",
		"display_name": "Deep Kraken",
		"short_name": "Kraken",
		"subtitle": "Tidal Abyssal Terror",
		"style": "kraken",
		"movement": "loom",
		"base_hp": 4100,
		"base_atk": 62,
		"base_def": 19,
		"attack_interval": 0.78,
		"reward_coins": 2500,
		"reward_pearls": 10,
	},
	{
		"id": "boss_moray",
		"display_name": "Giant Moray Eel",
		"short_name": "Moray Eel",
		"subtitle": "Cavern Ambush Serpent",
		"style": "moray",
		"movement": "ambush",
		"base_hp": 6400,
		"base_atk": 78,
		"base_def": 25,
		"attack_interval": 0.79,
		"reward_coins": 5200,
		"reward_pearls": 12,
	},
	{
		"id": "boss_hammerhead",
		"display_name": "Armored Hammerhead",
		"short_name": "Hammerhead",
		"subtitle": "Steel-Plated Ramming Shark",
		"style": "hammerhead",
		"movement": "charge",
		"base_hp": 9600,
		"base_atk": 96,
		"base_def": 31,
		"attack_interval": 0.76,
		"reward_coins": 11000,
		"reward_pearls": 14,
	},
	{
		"id": "boss_jellyfish",
		"display_name": "Electric Jellyfish Queen",
		"short_name": "Jelly Queen",
		"subtitle": "Voltaic Bioluminescent Sovereign",
		"style": "jellyfish",
		"movement": "pulse",
		"base_hp": 13800,
		"base_atk": 116,
		"base_def": 38,
		"attack_interval": 0.79,
		"reward_coins": 22000,
		"reward_pearls": 16,
	},
	{
		"id": "boss_magma_lobster",
		"display_name": "Volcanic Magma Lobster",
		"short_name": "Magma Lobster",
		"subtitle": "Obsidian Seafloor Juggernaut",
		"style": "magma_lobster",
		"movement": "floor",
		"base_hp": 19200,
		"base_atk": 138,
		"base_def": 46,
		"attack_interval": 0.84,
		"reward_coins": 45000,
		"reward_pearls": 18,
	},
	{
		"id": "boss_orca",
		"display_name": "Dread Orca",
		"short_name": "Dread Orca",
		"subtitle": "Apex Ocean Marauder",
		"style": "orca",
		"movement": "swim",
		"base_hp": 26500,
		"base_atk": 162,
		"base_def": 55,
		"attack_interval": 0.75,
		"reward_coins": 90000,
		"reward_pearls": 20,
	},
	{
		"id": "boss_nautilus",
		"display_name": "Crystalline Nautilus",
		"short_name": "Nautilus",
		"subtitle": "Prism-Shelled Ancient Relic",
		"style": "nautilus",
		"movement": "float",
		"base_hp": 36000,
		"base_atk": 188,
		"base_def": 65,
		"attack_interval": 0.80,
		"reward_coins": 180000,
		"reward_pearls": 22,
	},
	{
		"id": "boss_sawshark",
		"display_name": "Phantom Sawshark",
		"short_name": "Sawshark",
		"subtitle": "Spectral Riptide Blade",
		"style": "sawshark",
		"movement": "dart",
		"base_hp": 48000,
		"base_atk": 216,
		"base_def": 76,
		"attack_interval": 0.68,
		"reward_coins": 360000,
		"reward_pearls": 25,
	},
	{
		"id": "boss_sea_turtle",
		"display_name": "Colossal Sea Turtle",
		"short_name": "Colossal Turtle",
		"subtitle": "Living Reef Fortress",
		"style": "sea_turtle",
		"movement": "loom",
		"base_hp": 64000,
		"base_atk": 248,
		"base_def": 88,
		"attack_interval": 0.85,
		"reward_coins": 720000,
		"reward_pearls": 28,
	},
	{
		"id": "boss_phoenix_ray",
		"display_name": "Solar Phoenix Ray",
		"short_name": "Phoenix Ray",
		"subtitle": "Blazing Sunflare Wing",
		"style": "phoenix_ray",
		"movement": "swim",
		"base_hp": 84000,
		"base_atk": 282,
		"base_def": 102,
		"attack_interval": 0.72,
		"reward_coins": 1450000,
		"reward_pearls": 32,
	},
	{
		"id": "boss_leviathan",
		"display_name": "Abyssal Leviathan",
		"short_name": "Leviathan",
		"subtitle": "Abyssal Storm Sovereign",
		"style": "leviathan",
		"movement": "loom",
		"base_hp": 112000,
		"base_atk": 320,
		"base_def": 118,
		"attack_interval": 0.70,
		"reward_coins": 2900000,
		"reward_pearls": 40,
	},
	{
		"id": "boss_frost_narwhal",
		"display_name": "Glacial Narwhal Sovereign",
		"short_name": "Frost Narwhal",
		"subtitle": "Arctic Crystal Lancer",
		"style": "frost_narwhal",
		"movement": "dart",
		"base_hp": 152000,
		"base_atk": 365,
		"base_def": 136,
		"attack_interval": 0.67,
		"reward_coins": 5800000,
		"reward_pearls": 46,
	},
	{
		"id": "boss_celestial_whale",
		"display_name": "Astral Reef Titan",
		"short_name": "Astral Titan",
		"subtitle": "Astral Starlight Sovereign",
		"style": "celestial_whale",
		"movement": "loom",
		"base_hp": 210000,
		"base_atk": 415,
		"base_def": 156,
		"attack_interval": 0.65,
		"reward_coins": 11500000,
		"reward_pearls": 55,
	},
	{
		"id": "boss_abyssal_hydra",
		"display_name": "Abyssal Reef Hydra",
		"short_name": "Reef Hydra",
		"subtitle": "Tri-Headed Venom Terror",
		"style": "abyssal_hydra",
		"movement": "loom",
		"base_hp": 290000,
		"base_atk": 475,
		"base_def": 180,
		"attack_interval": 0.64,
		"reward_coins": 22000000,
		"reward_pearls": 62,
	},
	{
		"id": "boss_chronos_octopus",
		"display_name": "Chronos Star Octopus",
		"short_name": "Chronos Octo",
		"subtitle": "Astrolabe Rift Keeper",
		"style": "chronos_octopus",
		"movement": "float",
		"base_hp": 395000,
		"base_atk": 540,
		"base_def": 208,
		"attack_interval": 0.62,
		"reward_coins": 42000000,
		"reward_pearls": 70,
	},
	{
		"id": "boss_primordial_sovereign",
		"display_name": "Primordial Ocean Sovereign",
		"short_name": "Ocean Sovereign",
		"subtitle": "Endless Primordial Deity",
		"style": "primordial_sovereign",
		"movement": "loom",
		"base_hp": 540000,
		"base_atk": 620,
		"base_def": 240,
		"attack_interval": 0.60,
		"reward_coins": 80000000,
		"reward_pearls": 85,
	},
]

var relic_catalog: Array[Dictionary] = [
	{
		"id": "shiny_blessing",
		"display_name": "Rainbow Blessing",
		"short_name": "Rainbow Luck",
		"cost_pearls": 10,
		"requires_any": [],
		"icon": "shiny",
		"nx": 0.50,
		"ny": 0.09,
		"description": "Boosts Mythic Rainbow hatch chance from 0.5% -> 0.75% (+25% stats & 3x sell gold on Rainbow fish)!",
	},
	{
		"id": "reef_heart",
		"display_name": "Reef Heart",
		"short_name": "Reef Heart",
		"cost_pearls": 28,
		"requires_any": ["shiny_blessing"],
		"icon": "heart",
		"nx": 0.17,
		"ny": 0.29,
		"description": "+15% Max HP for all fish in your tank.",
	},
	{
		"id": "swift_growth",
		"display_name": "Kelp Vitality",
		"short_name": "Kelp Vitality",
		"cost_pearls": 32,
		"requires_any": ["shiny_blessing"],
		"icon": "leaf",
		"nx": 0.50,
		"ny": 0.29,
		"description": "+1 bonus Food XP per flake (stacks with Volcano!) and +15% Coins when releasing fish.",
	},
	{
		"id": "pearl_tide",
		"display_name": "Pearl Tide",
		"short_name": "Pearl Tide",
		"cost_pearls": 30,
		"requires_any": ["shiny_blessing"],
		"icon": "tide",
		"nx": 0.83,
		"ny": 0.29,
		"description": "+25% Clam bubble coins & +1.5% Pearl bubble chance.",
	},
	{
		"id": "shark_fang",
		"display_name": "Shark Fang",
		"short_name": "Shark Fang",
		"cost_pearls": 75,
		"requires_any": ["reef_heart"],
		"icon": "fang",
		"nx": 0.17,
		"ny": 0.50,
		"description": "+15% ATK for all fish in boss battles.",
	},
	{
		"id": "golden_parry",
		"display_name": "Parry Mastery",
		"short_name": "Parry Master",
		"cost_pearls": 90,
		"requires_any": ["reef_heart", "swift_growth"],
		"icon": "parry",
		"nx": 0.50,
		"ny": 0.50,
		"description": "Widens Boss Rhythm timing windows and boosts Rhythm Break counter-damage to 14% Boss Max HP!",
	},
	{
		"id": "prismatic_luck",
		"display_name": "Prismatic Luck",
		"short_name": "Prismatic",
		"cost_pearls": 105,
		"requires_any": ["pearl_tide", "swift_growth"],
		"icon": "prism",
		"nx": 0.83,
		"ny": 0.50,
		"description": "Boosts Mythic Rainbow hatch chance up to 1.0% (0.75% -> 1.0%) and grants Rainbow fish an extra +15% ATK!",
	},
	{
		"id": "coral_plate",
		"display_name": "Coral Plate",
		"short_name": "Coral Plate",
		"cost_pearls": 150,
		"requires_any": ["shark_fang"],
		"icon": "shield",
		"nx": 0.17,
		"ny": 0.71,
		"description": "+5 flat DEF & +15% DEF for every fish, greatly reducing mid & late boss damage.",
	},
	{
		"id": "tank_expansion",
		"display_name": "Grand Reef Tank",
		"short_name": "Grand Tank",
		"cost_pearls": 190,
		"requires_any": ["shark_fang", "golden_parry", "prismatic_luck"],
		"icon": "tank",
		"nx": 0.50,
		"ny": 0.71,
		"description": "Expands your maximum fish tank capacity from 10 up to 14 fish!",
	},
	{
		"id": "boss_bounty",
		"display_name": "Abyssal Bounty",
		"short_name": "Boss Bounty",
		"cost_pearls": 165,
		"requires_any": ["prismatic_luck"],
		"icon": "crown",
		"nx": 0.83,
		"ny": 0.71,
		"description": "+40% Coins and +5 bonus Pearls from every Boss victory!",
	},
	{
		"id": "phoenix_pearl",
		"display_name": "Phoenix Pearl",
		"short_name": "Phoenix",
		"cost_pearls": 270,
		"requires_any": ["coral_plate", "tank_expansion"],
		"icon": "phoenix",
		"nx": 0.30,
		"ny": 0.91,
		"description": "Once per boss fight, revives the first fish that falls with 60% HP instead of losing it!",
	},
	{
		"id": "leviathan_wrath",
		"display_name": "Ocean's Wrath",
		"short_name": "Ocean Wrath",
		"cost_pearls": 340,
		"requires_any": ["tank_expansion", "boss_bounty"],
		"icon": "trident",
		"nx": 0.70,
		"ny": 0.91,
		"description": "Ultimate Reef Capstone: +20% ATK, +15% Max HP, and +12% attack speed for every fish!",
	},
]

var pending_offline_report: Dictionary = {}
var day_cycle_phase: float = 0.0 # 0.0..1.0 continuous Day (5m) -> Sunset (5m) -> Bioluminescent Night (5m)
var night_glow: float = 0.0      # 0.0 (day) .. 1.0 (peak bioluminescent night)

var _next_fish_uid: int = 1
var _autosave_accum: float = 0.0
var _dirty: bool = false


var _color_variant_by_id: Dictionary = {}
var _quirk_by_id: Dictionary = {}
var _charm_by_id: Dictionary = {}
var _charm_by_boss_id: Dictionary = {}
var _relic_by_id: Dictionary = {}


func _build_lookup_indexes() -> void:
	_color_variant_by_id.clear()
	_color_variant_by_id["rainbow"] = RAINBOW_COLOR_VARIANT
	for v: Dictionary in FISH_COLOR_VARIANTS:
		_color_variant_by_id[str(v.get("id", ""))] = v
	_quirk_by_id.clear()
	for q: Dictionary in FISH_QUIRKS:
		_quirk_by_id[str(q.get("id", ""))] = q
	_charm_by_id.clear()
	_charm_by_boss_id.clear()
	for c: Dictionary in CHARM_CATALOG:
		_charm_by_id[str(c.get("id", ""))] = c
		_charm_by_boss_id[str(c.get("boss_id", ""))] = c
	_relic_by_id.clear()
	for r: Dictionary in relic_catalog:
		_relic_by_id[str(r.get("id", ""))] = r


func _ready() -> void:
	_build_lookup_indexes()
	_load_species_catalog()
	_build_default_decor_catalog()
	if not load_game():
		_init_new_reef()
		save_game()
	else:
		_evaluate_offline_earnings()
	ensure_daily_quests()
	AudioManager.set_enabled(sound_enabled)
	AudioManager.set_music_enabled(music_enabled)
	AudioManager.set_haptics_enabled(haptics_enabled)


func _process(delta: float) -> void:
	_autosave_accum += delta
	if _autosave_accum >= AUTOSAVE_INTERVAL:
		_autosave_accum = 0.0
		if _dirty:
			save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST \
			or what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_game()


func _load_species_catalog() -> void:
	species_catalog.clear()
	var paths: Dictionary = {
		"guppy": "res://resources/data/guppy.tres",
		"neon_tetra": "res://resources/data/neon_tetra.tres",
		"clownfish": "res://resources/data/clownfish.tres",
		"blue_tang": "res://resources/data/blue_tang.tres",
		"koi": "res://resources/data/koi.tres",
		"angelfish": "res://resources/data/angelfish.tres",
		"pufferfish": "res://resources/data/pufferfish.tres",
		"seahorse": "res://resources/data/seahorse.tres",
		"lionfish": "res://resources/data/lionfish.tres",
		"moorish_idol": "res://resources/data/moorish_idol.tres",
		"mandarin_dragonet": "res://resources/data/mandarin_dragonet.tres",
		"manta_ray": "res://resources/data/manta_ray.tres",
		"electric_eel": "res://resources/data/electric_eel.tres",
		"sunfish": "res://resources/data/sunfish.tres",
		"anglerfish": "res://resources/data/anglerfish.tres",
		"sea_dragon": "res://resources/data/sea_dragon.tres",
		"betta": "res://resources/data/betta.tres",
		"oarfish": "res://resources/data/oarfish.tres",
		"axolotl": "res://resources/data/axolotl.tres",
		"arowana": "res://resources/data/arowana.tres",
	}
	for species_id: String in paths.keys():
		var res: Resource = load(paths[species_id])
		if res is FishSpecies:
			species_catalog[species_id] = res
		else:
			push_warning("GameState: Failed to load FishSpecies at %s" % paths[species_id])


func _try_load_decor_texture(file_name: String) -> Texture2D:
	var path: String = "res://assets/sprites/decor/" + file_name
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _build_default_decor_catalog() -> void:
	decor_catalog.clear()
	decor_order.clear()

	var clam := DecorItem.new()
	clam.id = CLAM_DECOR_ID
	clam.display_name = "Giant Pearl Clam"
	clam.description = "Opens periodically to release coin & pearl bubbles. Upgrade up to Lv.5!"
	clam.cost_coins = 0
	clam.income_multiplier_bonus = 0.0
	clam.happiness_bonus = 0.0
	clam.decor_style = "shell"
	clam.primary_color = Color(0.86, 0.72, 0.78, 1.0)
	clam.secondary_color = Color(0.99, 0.94, 0.96, 1.0)
	clam.anchor_normalized_x = 0.299
	clam.scale_factor = 1.0
	clam.custom_texture = _try_load_decor_texture("decor_clam_open.png")

	var chest := DecorItem.new()
	chest.id = CHEST_DECOR_ID
	chest.display_name = "Sunken Treasure Chest"
	chest.description = "Opens once daily with glowing Coins & Pearls (2x Ad)! +8% coins."
	chest.cost_coins = 60
	chest.income_multiplier_bonus = 0.08
	chest.happiness_bonus = 0.06
	chest.decor_style = "chest"
	chest.primary_color = Color(0.56, 0.34, 0.16, 1.0)
	chest.secondary_color = Color(1.0, 0.84, 0.28, 1.0)
	chest.anchor_normalized_x = 0.466
	chest.scale_factor = 1.0
	chest.custom_texture = _try_load_decor_texture("decor_chest_open.png")

	var coral := DecorItem.new()
	coral.id = "rosy_coral"
	coral.display_name = "Rosy Coral Fan"
	coral.description = "+12% reef coin income and cozy shelter."
	coral.cost_coins = 180
	coral.income_multiplier_bonus = 0.12
	coral.happiness_bonus = 0.08
	coral.decor_style = "coral"
	coral.primary_color = Color(0.95, 0.45, 0.52, 1.0)
	coral.secondary_color = Color(1.0, 0.78, 0.65, 1.0)
	coral.anchor_normalized_x = 0.111
	coral.scale_factor = 1.0
	coral.custom_texture = _try_load_decor_texture("decor_coral.png")

	var volcano := DecorItem.new()
	volcano.id = VOLCANO_DECOR_ID
	volcano.display_name = "Bubble Volcano"
	volcano.description = "2x Food XP • +18% coins • Fish & food ride bubble updraft!"
	volcano.cost_coins = 750
	volcano.income_multiplier_bonus = 0.18
	volcano.happiness_bonus = 0.14
	volcano.food_xp_bonus = 1
	volcano.decor_style = "volcano"
	volcano.primary_color = Color(0.34, 0.28, 0.38, 1.0)
	volcano.secondary_color = Color(1.0, 0.48, 0.22, 1.0)
	volcano.anchor_normalized_x = 0.792
	volcano.scale_factor = 1.05
	volcano.custom_texture = _try_load_decor_texture("decor_volcano.png")

	var kelp := DecorItem.new()
	kelp.id = "jade_kelp"
	kelp.display_name = "Jade Kelp Grove"
	kelp.description = "+15% reef coin income and faster clam bubbles."
	kelp.cost_coins = 1800
	kelp.income_multiplier_bonus = 0.15
	kelp.happiness_bonus = 0.12
	kelp.decor_style = "kelp"
	kelp.primary_color = Color(0.22, 0.68, 0.52, 1.0)
	kelp.secondary_color = Color(0.45, 0.85, 0.66, 1.0)
	kelp.anchor_normalized_x = 0.930
	kelp.scale_factor = 1.1
	kelp.custom_texture = _try_load_decor_texture("decor_kelp.png")

	var nest := DecorItem.new()
	nest.id = BREEDING_NEST_DECOR_ID
	nest.display_name = "Coral Breeding Nest"
	nest.description = "Pair 2 same-species fish for 12h -> 1 missing-color baby (Watch Ad for 2 missing-color babies!) • +10% coins."
	nest.cost_coins = 2500
	nest.income_multiplier_bonus = 0.10
	nest.happiness_bonus = 0.08
	nest.decor_style = "breeding_nest"
	nest.primary_color = Color(0.98, 0.52, 0.72, 1.0)
	nest.secondary_color = Color(1.0, 0.90, 0.66, 1.0)
	nest.anchor_normalized_x = 0.554
	nest.scale_factor = 1.0
	nest.custom_texture = _try_load_decor_texture("decor_breeding_nest.png")

	var anemone := DecorItem.new()
	anemone.id = "star_anemone"
	anemone.display_name = "Starlight Anemone"
	anemone.description = "+22% reef coin income & glowing night petals."
	anemone.cost_coins = 5500
	anemone.income_multiplier_bonus = 0.22
	anemone.happiness_bonus = 0.15
	anemone.decor_style = "anemone"
	anemone.primary_color = Color(0.66, 0.48, 0.92, 1.0)
	anemone.secondary_color = Color(0.95, 0.82, 1.0, 1.0)
	anemone.anchor_normalized_x = 0.640
	anemone.scale_factor = 1.05
	anemone.custom_texture = _try_load_decor_texture("decor_anemone.png")

	var lighthouse := DecorItem.new()
	lighthouse.id = LIGHTHOUSE_DECOR_ID
	lighthouse.display_name = "Sea-Lantern Lighthouse"
	lighthouse.description = "+25% coins • Sweeping ocean beacon • Wider Boss Rhythm window!"
	lighthouse.cost_coins = 18000
	lighthouse.income_multiplier_bonus = 0.25
	lighthouse.happiness_bonus = 0.12
	lighthouse.decor_style = "lighthouse"
	lighthouse.primary_color = Color(0.88, 0.30, 0.26, 1.0)
	lighthouse.secondary_color = Color(1.0, 0.92, 0.54, 1.0)
	lighthouse.anchor_normalized_x = 0.837
	lighthouse.scale_factor = 1.0
	lighthouse.custom_texture = _try_load_decor_texture("decor_lighthouse.png")

	var crystal := DecorItem.new()
	crystal.id = CRYSTAL_ARCH_DECOR_ID
	crystal.display_name = "Bioluminescent Crystal Arch"
	crystal.description = "+30% coins • Crystal Resonance: +8% Fish HP & ATK!"
	crystal.cost_coins = 75000
	crystal.income_multiplier_bonus = 0.30
	crystal.happiness_bonus = 0.10
	crystal.decor_style = "crystal"
	crystal.primary_color = Color(0.28, 0.88, 0.98, 1.0)
	crystal.secondary_color = Color(0.76, 0.50, 1.0, 1.0)
	crystal.anchor_normalized_x = 0.56
	crystal.scale_factor = 1.0
	crystal.custom_texture = _try_load_decor_texture("decor_crystal.png")

	var temple := DecorItem.new()
	temple.id = TEMPLE_DECOR_ID
	temple.display_name = "Ancient Atlantis Temple"
	temple.description = "+40% coins • +1 Food XP • +2% Clam Pearl chance!"
	temple.cost_coins = 320000
	temple.income_multiplier_bonus = 0.40
	temple.happiness_bonus = 0.14
	temple.food_xp_bonus = 1
	temple.decor_style = "temple"
	temple.primary_color = Color(0.86, 0.88, 0.84, 1.0)
	temple.secondary_color = Color(1.0, 0.84, 0.32, 1.0)
	temple.anchor_normalized_x = 0.24
	temple.scale_factor = 1.0
	temple.custom_texture = _try_load_decor_texture("decor_temple.png")

	for item: DecorItem in [clam, chest, coral, volcano, kelp, nest, anemone, lighthouse, crystal, temple]:
		decor_catalog[item.id] = item
		decor_order.append(item.id)


func _init_new_reef() -> void:
	coins = 90
	pearls = 2
	owned_fish.clear()
	owned_decor_ids.clear()
	owned_decor_ids.append(CLAM_DECOR_ID)
	discovered_fish_ids.clear()
	discovered_fish_ids.append("guppy")
	discovered_shiny_fish_ids.clear()
	discovered_fish_variants.clear()
	discovered_fish_variants["guppy"] = ["classic"]
	defeated_boss_ids.clear()
	boss_best_ranks.clear()
	unlocked_relic_ids.clear()
	owned_charms.clear()
	decor_custom_positions.clear()
	breeding_state.clear()
	last_boss_charm_drop.clear()
	clam_level = 1
	total_bubbles_popped = 0
	total_flakes_fed = 0
	bosses_defeated = 0
	leviathan_defeats = 0
	endless_boss_defeats = 0
	chest_last_claimed_date = ""
	total_chests_opened = 0
	clam_pearls_today = 0
	clam_pearls_date = ""
	boss_refights_by_boss.clear()
	boss_refights_date = ""
	daily_quests_date = ""
	daily_quests.clear()
	claimed_milestone_ids.clear()
	total_parries = 0
	total_shiny_trains = 0
	ad_bonuses_today = 0
	ad_bonuses_date = ""
	jellyfish_next_cooldown = randf_range(JELLYFISH_DRIFT_MIN_SECONDS, JELLYFISH_DRIFT_MAX_SECONDS)
	merchant_next_cooldown = randf_range(MERCHANT_TURTLE_MIN_SECONDS, MERCHANT_TURTLE_MAX_SECONDS)
	total_jellies_tapped = 0
	total_merchant_trades = 0
	active_theme_id = "tropical_lagoon"
	ensure_daily_quests()
	_next_fish_uid = 1
	last_saved_unix = int(Time.get_unix_time_from_system())

	# Start the player with one welcoming Sunset Guppy (Classic coloration)
	var starter: Dictionary = _create_fish_record("guppy", 0, 0, false, "classic")
	owned_fish.append(starter)
	_dirty = true


# Weighted natural color morphs (weights sum to 1000 -> exact % drop rates):
# Common: Classic (40%), Coral Rose (20%)
# Uncommon: Sunburst (14%), Emerald (11%)
# Rare: Azure Tide (7%), Amethyst (4.5%)
# Epic: Pearl Frost (2.0%), Midnight (1.5%)
const FISH_COLOR_VARIANTS: Array[Dictionary] = [
	{"id": "classic", "name": "Classic", "rarity": "Common", "weight": 400, "hue_shift": 0.00, "sat_mult": 1.00, "val_mult": 1.00, "accent": Vector3(1.00, 1.00, 1.00), "badge_color": Color(0.28, 0.52, 0.62, 1.0)},
	{"id": "coral_rose", "name": "Coral Rose", "rarity": "Common", "weight": 200, "hue_shift": -0.10, "sat_mult": 1.15, "val_mult": 1.04, "accent": Vector3(1.06, 0.96, 1.02), "badge_color": Color(0.88, 0.34, 0.48, 1.0)},
	{"id": "sunburst", "name": "Sunburst", "rarity": "Uncommon", "weight": 140, "hue_shift": 0.08, "sat_mult": 1.20, "val_mult": 1.06, "accent": Vector3(1.06, 1.02, 0.90), "badge_color": Color(0.84, 0.56, 0.08, 1.0)},
	{"id": "emerald", "name": "Emerald", "rarity": "Uncommon", "weight": 110, "hue_shift": 0.28, "sat_mult": 1.12, "val_mult": 1.02, "accent": Vector3(0.94, 1.06, 0.98), "badge_color": Color(0.14, 0.64, 0.42, 1.0)},
	{"id": "azure_tide", "name": "Azure Tide", "rarity": "Rare", "weight": 70, "hue_shift": 0.48, "sat_mult": 1.12, "val_mult": 1.02, "accent": Vector3(0.92, 1.02, 1.08), "badge_color": Color(0.14, 0.52, 0.84, 1.0)},
	{"id": "amethyst", "name": "Amethyst", "rarity": "Rare", "weight": 45, "hue_shift": -0.28, "sat_mult": 1.15, "val_mult": 1.02, "accent": Vector3(1.02, 0.94, 1.08), "badge_color": Color(0.58, 0.30, 0.82, 1.0)},
	{"id": "pearl_frost", "name": "Pearl Frost", "rarity": "Epic", "weight": 20, "hue_shift": 0.50, "sat_mult": 0.36, "val_mult": 1.20, "accent": Vector3(0.95, 0.99, 1.08), "badge_color": Color(0.42, 0.64, 0.78, 1.0)},
	{"id": "midnight", "name": "Midnight", "rarity": "Epic", "weight": 15, "hue_shift": -0.36, "sat_mult": 1.16, "val_mult": 0.76, "accent": Vector3(0.84, 0.88, 1.12), "badge_color": Color(0.28, 0.26, 0.58, 1.0)},
]


const RAINBOW_COLOR_VARIANT: Dictionary = {
	"id": "rainbow",
	"name": "Rainbow",
	"rarity": "Mythic",
	"weight": 0,
	"hue_shift": 0.00,
	"sat_mult": 1.22,
	"val_mult": 1.10,
	"accent": Vector3(1.0, 1.0, 1.0),
	"is_rainbow": true,
	"badge_color": Color(0.92, 0.42, 0.78, 1.0),
}


func get_all_collectible_color_variants() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for v: Dictionary in FISH_COLOR_VARIANTS:
		all.append(v)
	all.append(RAINBOW_COLOR_VARIANT)
	return all


func get_fish_color_variant(variant_id: String) -> Dictionary:
	if _color_variant_by_id.has(variant_id):
		return _color_variant_by_id[variant_id] as Dictionary
	return FISH_COLOR_VARIANTS[0]


func is_valid_color_variant(variant_id: String) -> bool:
	return _color_variant_by_id.has(variant_id)


func roll_fish_color_variant() -> String:
	var total_w: int = 0
	for v: Dictionary in FISH_COLOR_VARIANTS:
		total_w += int(v.get("weight", 10))
	var r: int = randi() % maxi(1, total_w)
	var acc: int = 0
	for v: Dictionary in FISH_COLOR_VARIANTS:
		acc += int(v.get("weight", 10))
		if r < acc:
			return str(v.get("id", "classic"))
	return "classic"


func get_species_discovered_variants(species_id: String) -> Array:
	var arr: Variant = discovered_fish_variants.get(species_id, [])
	return arr as Array if arr is Array else []


func is_species_variant_discovered(species_id: String, variant_id: String) -> bool:
	return get_species_discovered_variants(species_id).has(variant_id)


func get_species_variant_progress(species_id: String) -> Dictionary:
	var total: int = FISH_COLOR_VARIANTS.size() + 1 # 8 natural morphs + Rainbow
	var found: int = get_species_discovered_variants(species_id).size()
	return {"found": mini(found, total), "total": total, "complete": found >= total}


func is_species_all_variants_complete(species_id: String) -> bool:
	return bool(get_species_variant_progress(species_id).get("complete", false))


func record_fish_variant_discovered(species_id: String, variant_id: String) -> bool:
	if not species_catalog.has(species_id) or not is_valid_color_variant(variant_id):
		return false
	var arr: Array = []
	if discovered_fish_variants.has(species_id) and discovered_fish_variants[species_id] is Array:
		arr = discovered_fish_variants[species_id] as Array
	else:
		discovered_fish_variants[species_id] = arr
	if arr.has(variant_id):
		return false
	arr.append(variant_id)
	return true


const BOND_LEVEL_THRESHOLDS: Array[int] = [0, 15, 35, 60, 90]
const BOND_STAT_MULTIPLIERS: Array[float] = [1.0, 1.04, 1.08, 1.12, 1.18]
const BOND_LEVEL_TITLES: Array[String] = ["New Friend", "Warm Pal", "Trusted Buddy", "Reef Companion", "Soulmate"]
const MAX_BOND_XP: int = 100

const FISH_QUIRKS: Array[Dictionary] = [
	{
		"id": "daredevil",
		"name": "Daredevil",
		"short": "+15% Crit • +10% ATK",
		"desc": "Fearless show-off! +15% Crit & +10% ATK in boss fights, and loves chasing your finger ripples.",
		"hp_mult": 1.0,
		"atk_mult": 1.10,
		"def_mult": 1.0,
		"crit_bonus": 0.15,
		"dodge_bonus": 0.0,
		"food_xp_mult": 1.0,
		"speed_mult": 1.06,
		"sell_mult": 1.0,
	},
	{
		"id": "night_owl",
		"name": "Night Owl",
		"short": "+20% Night ATK • Faster Night Strikes",
		"desc": "Comes alive under moonlight! +20% ATK & 15% faster strikes at Sunset/Night.",
		"hp_mult": 1.0,
		"atk_mult": 1.0,
		"def_mult": 1.0,
		"crit_bonus": 0.05,
		"dodge_bonus": 0.0,
		"food_xp_mult": 1.0,
		"speed_mult": 1.0,
		"sell_mult": 1.0,
	},
	{
		"id": "volcano_surfer",
		"name": "Volcano Surfer",
		"short": "+15% Speed • +8% Dodge • +25% Food XP",
		"desc": "Thrill-seeking bubble rider! +15% swim speed, +8% combat Dodge, +25% food XP, and loves the Volcano.",
		"hp_mult": 1.0,
		"atk_mult": 1.0,
		"def_mult": 1.0,
		"crit_bonus": 0.0,
		"dodge_bonus": 0.08,
		"food_xp_mult": 1.25,
		"speed_mult": 1.15,
		"sell_mult": 1.0,
	},
	{
		"id": "glutton",
		"name": "Glutton",
		"short": "+35% Food XP • +10% Max HP",
		"desc": "Always first to dinner! Races faster to food flakes, gains +35% growth XP, and +10% Max HP.",
		"hp_mult": 1.10,
		"atk_mult": 1.0,
		"def_mult": 1.0,
		"crit_bonus": 0.0,
		"dodge_bonus": 0.0,
		"food_xp_mult": 1.35,
		"speed_mult": 1.0,
		"sell_mult": 1.0,
	},
	{
		"id": "lucky",
		"name": "Lucky",
		"short": "+12% Dodge • +25% Sell Gold • Pet Coins",
		"desc": "Blessed by the reef! +12% combat Dodge, +25% release gold, and sometimes drops bonus coins when petted.",
		"hp_mult": 1.0,
		"atk_mult": 1.0,
		"def_mult": 1.0,
		"crit_bonus": 0.04,
		"dodge_bonus": 0.12,
		"food_xp_mult": 1.0,
		"speed_mult": 1.04,
		"sell_mult": 1.25,
	},
	{
		"id": "guardian",
		"name": "Guardian",
		"short": "+15% DEF • +12% Max HP",
		"desc": "Warm-hearted protector! +15% DEF & +12% Max HP in battle, and loves greeting friends with hearts.",
		"hp_mult": 1.12,
		"atk_mult": 1.0,
		"def_mult": 1.15,
		"crit_bonus": 0.0,
		"dodge_bonus": 0.0,
		"food_xp_mult": 1.0,
		"speed_mult": 1.0,
		"sell_mult": 1.0,
	},
]


func get_fish_quirk(quirk_id: String) -> Dictionary:
	if _quirk_by_id.has(quirk_id):
		return _quirk_by_id[quirk_id] as Dictionary
	return FISH_QUIRKS[0]


func is_valid_quirk(quirk_id: String) -> bool:
	return _quirk_by_id.has(quirk_id)


func roll_fish_quirk() -> String:
	return str(FISH_QUIRKS[randi() % FISH_QUIRKS.size()]["id"])


func get_bond_level(bond_xp: int) -> int:
	var xp: int = clampi(bond_xp, 0, MAX_BOND_XP)
	var lvl: int = 1
	for i: int in range(BOND_LEVEL_THRESHOLDS.size()):
		if xp >= BOND_LEVEL_THRESHOLDS[i]:
			lvl = i + 1
	return lvl


func get_bond_stat_multiplier(bond_xp: int) -> float:
	var idx: int = clampi(get_bond_level(bond_xp) - 1, 0, BOND_STAT_MULTIPLIERS.size() - 1)
	return BOND_STAT_MULTIPLIERS[idx]


func get_bond_title(bond_xp: int) -> String:
	var idx: int = clampi(get_bond_level(bond_xp) - 1, 0, BOND_LEVEL_TITLES.size() - 1)
	return BOND_LEVEL_TITLES[idx]


func get_bond_hearts_text(bond_xp: int) -> String:
	var lvl: int = get_bond_level(bond_xp)
	var out: String = ""
	for i: int in range(5):
		out += "♥" if i < lvl else "♡"
	return out


func add_fish_bond_xp(fish_uid: String, amount: int) -> Dictionary:
	if amount <= 0:
		return {}
	for rec: Dictionary in owned_fish:
		if str(rec.get("uid", "")) == fish_uid:
			var old_xp: int = clampi(int(rec.get("bond_xp", 0)), 0, MAX_BOND_XP)
			var old_lvl: int = get_bond_level(old_xp)
			var new_xp: int = clampi(old_xp + amount, 0, MAX_BOND_XP)
			var new_lvl: int = get_bond_level(new_xp)
			rec["bond_xp"] = new_xp
			if new_xp != old_xp:
				_dirty = true
			return {
				"bond_xp": new_xp,
				"old_level": old_lvl,
				"new_level": new_lvl,
				"leveled_up": new_lvl > old_lvl,
			}
	return {}


func add_squad_bond_xp(amount: int) -> void:
	if amount <= 0:
		return
	var changed: bool = false
	for rec: Dictionary in owned_fish:
		var old_xp: int = clampi(int(rec.get("bond_xp", 0)), 0, MAX_BOND_XP)
		var new_xp: int = clampi(old_xp + amount, 0, MAX_BOND_XP)
		if new_xp != old_xp:
			rec["bond_xp"] = new_xp
			changed = true
	if changed:
		_dirty = true


func _create_fish_record(species_id: String, stage: int = 0, xp: int = 0, is_shiny: bool = false, color_variant: String = "") -> Dictionary:
	var uid: String = "fish_%d" % _next_fish_uid
	_next_fish_uid += 1
	var nickname: String = COZY_NAMES[randi() % COZY_NAMES.size()]
	var variant_id: String = "rainbow" if is_shiny else (color_variant if (is_valid_color_variant(color_variant) and color_variant != "rainbow") else roll_fish_color_variant())
	return {
		"uid": uid,
		"species_id": species_id,
		"stage": clampi(stage, 0, 2),
		"xp": maxi(0, xp),
		"hunger": 0.72,
		"name": nickname,
		"is_shiny": is_shiny,
		"color_variant": variant_id,
		"locked": false,
		"train_hp": 0,
		"train_atk": 0,
		"train_def": 0,
		"charm_id": "",
		"quirk": roll_fish_quirk(),
		"bond_xp": 0,
	}


func get_theme(theme_id: String) -> Dictionary:
	for th: Dictionary in TANK_THEMES:
		if str(th.get("id", "")) == theme_id:
			return th
	return TANK_THEMES[0]


func get_active_theme() -> Dictionary:
	return get_theme(active_theme_id)


func is_theme_unlocked(theme_id: String) -> bool:
	var th: Dictionary = get_theme(theme_id)
	return defeated_boss_ids.size() >= int(th.get("req_bosses", 0))


func set_active_theme(theme_id: String) -> bool:
	if not is_theme_unlocked(theme_id):
		var th: Dictionary = get_theme(theme_id)
		toast_requested.emit("Defeat %d unique bosses to unlock %s!" % [int(th.get("req_bosses", 5)), str(th.get("name", "Theme"))])
		return false
	active_theme_id = theme_id
	_dirty = true
	save_game()
	theme_changed.emit(active_theme_id)
	toast_requested.emit("Tank Theme set to %s!" % str(get_active_theme().get("name", "Tropical Lagoon")))
	return true


func rename_fish(fish_uid: String, new_name: String) -> Dictionary:
	var clean: String = new_name.strip_edges()
	if clean.is_empty():
		toast_requested.emit("Enter a name first!")
		return {}
	if clean.length() > 16:
		clean = clean.substr(0, 16)
	for i: int in range(owned_fish.size()):
		if str(owned_fish[i].get("uid", "")) == fish_uid:
			owned_fish[i]["name"] = clean
			_dirty = true
			save_game()
			fish_updated.emit(owned_fish[i])
			toast_requested.emit("Renamed fish to %s!" % clean)
			return owned_fish[i]
	return {}


func toggle_fish_lock(fish_uid: String) -> Dictionary:
	for i: int in range(owned_fish.size()):
		if str(owned_fish[i].get("uid", "")) == fish_uid:
			var now_locked: bool = not bool(owned_fish[i].get("locked", false))
			owned_fish[i]["locked"] = now_locked
			_dirty = true
			save_game()
			fish_updated.emit(owned_fish[i])
			var fname: String = str(owned_fish[i].get("name", "Fish"))
			if now_locked:
				toast_requested.emit("♥ Locked %s — protected from release!" % fname)
			else:
				toast_requested.emit("Unlocked %s." % fname)
			return owned_fish[i]
	return {}


func get_fish_record(fish_uid: String) -> Dictionary:
	for record: Dictionary in owned_fish:
		if str(record.get("uid", "")) == fish_uid:
			return record
	return {}


func get_shiny_train_bonus_percent(level: int) -> int:
	return int(round(float(clampi(level, 0, MAX_SHINY_TRAIN_LEVEL)) / float(maxi(1, MAX_SHINY_TRAIN_LEVEL)) * 100.0))


func get_shiny_train_multiplier(level: int) -> float:
	## Each training level (1..3) scales smoothly to 2.0x (double stats) at Lv.3 (+33%, +67%, +100%).
	return 1.0 + float(get_shiny_train_bonus_percent(level)) / 100.0


func is_shiny_mastered(record: Dictionary) -> bool:
	if not bool(record.get("is_shiny", false)):
		return false
	return int(record.get("train_hp", 0)) >= MAX_SHINY_TRAIN_LEVEL \
		and int(record.get("train_atk", 0)) >= MAX_SHINY_TRAIN_LEVEL \
		and int(record.get("train_def", 0)) >= MAX_SHINY_TRAIN_LEVEL


func get_species(species_id: String) -> FishSpecies:
	return species_catalog.get(species_id, null) as FishSpecies


func get_decor(decor_id: String) -> DecorItem:
	return decor_catalog.get(decor_id, null) as DecorItem


func get_decor_anchor_x(decor_id: String) -> float:
	if decor_custom_positions.has(decor_id):
		var entry: Variant = decor_custom_positions[decor_id]
		if entry is Dictionary:
			return clampf(float((entry as Dictionary).get("nx", 0.5)), 0.07, 0.93)
	var item: DecorItem = get_decor(decor_id)
	return item.anchor_normalized_x if item != null else 0.5


func get_decor_y_offset(decor_id: String) -> float:
	if decor_custom_positions.has(decor_id):
		var entry: Variant = decor_custom_positions[decor_id]
		if entry is Dictionary:
			return clampf(float((entry as Dictionary).get("y_off", 0.0)), -120.0, 145.0)
	return 0.0


func set_decor_position(decor_id: String, nx: float, y_off: float = 0.0) -> void:
	if not decor_catalog.has(decor_id):
		return
	decor_custom_positions[decor_id] = {
		"nx": clampf(nx, 0.07, 0.93),
		"y_off": clampf(y_off, -120.0, 145.0),
	}
	_dirty = true
	decor_layout_changed.emit()


func reset_decor_positions() -> void:
	decor_custom_positions.clear()
	_dirty = true
	save_game()
	decor_layout_changed.emit()
	toast_requested.emit("Decor layout restored to default!")


func get_decor_income_multiplier() -> float:
	var mult: float = 1.0
	for decor_id: String in owned_decor_ids:
		var item: DecorItem = get_decor(decor_id)
		if item:
			mult += item.income_multiplier_bonus
	return mult


func get_decor_happiness_bonus() -> float:
	var bonus: float = 0.0
	for decor_id: String in owned_decor_ids:
		var item: DecorItem = get_decor(decor_id)
		if item:
			bonus += item.happiness_bonus
	return clampf(bonus, 0.0, 0.55)


func has_bubble_volcano() -> bool:
	return owned_decor_ids.has(VOLCANO_DECOR_ID)


func has_lighthouse() -> bool:
	return owned_decor_ids.has(LIGHTHOUSE_DECOR_ID)


func has_crystal_arch() -> bool:
	return owned_decor_ids.has(CRYSTAL_ARCH_DECOR_ID)


func has_atlantis_temple() -> bool:
	return owned_decor_ids.has(TEMPLE_DECOR_ID)


func has_treasure_chest() -> bool:
	return owned_decor_ids.has(CHEST_DECOR_ID)


func has_breeding_nest() -> bool:
	return owned_decor_ids.has(BREEDING_NEST_DECOR_ID)


func is_breeding_active() -> bool:
	return has_breeding_nest() and not breeding_state.is_empty() and str(breeding_state.get("species_id", "")) != ""


func get_breeding_remaining_seconds() -> int:
	if not is_breeding_active():
		return 0
	var start_u: int = int(breeding_state.get("start_unix", 0))
	var dur: int = maxi(1, int(breeding_state.get("duration_sec", BREEDING_DURATION_SECONDS)))
	var now_u: int = int(Time.get_unix_time_from_system())
	return maxi(0, (start_u + dur) - now_u)


func is_breeding_ready() -> bool:
	return is_breeding_active() and get_breeding_remaining_seconds() <= 0


func format_breeding_remaining() -> String:
	var rem: int = get_breeding_remaining_seconds()
	if rem <= 0:
		return "Ready!"
	var hrs: int = int(floor(float(rem) / 3600.0))
	var mins: int = int(floor(float(rem % 3600) / 60.0))
	var secs: int = rem % 60
	if hrs > 0:
		return "%dh %02dm" % [hrs, mins]
	if mins > 0:
		return "%dm %02ds" % [mins, secs]
	return "%ds" % secs


func get_missing_color_variants_for_species(species_id: String) -> Array[String]:
	var missing: Array[String] = []
	for v: Dictionary in get_all_collectible_color_variants():
		var vid: String = str(v.get("id", ""))
		if vid != "" and not is_species_variant_discovered(species_id, vid):
			missing.append(vid)
	return missing


func get_missing_natural_color_variants_for_species(species_id: String) -> Array[String]:
	## Returns undiscovered non-rainbow color morphs for the given species.
	var missing: Array[String] = []
	for v: Dictionary in FISH_COLOR_VARIANTS:
		var vid: String = str(v.get("id", ""))
		if vid != "" and not is_species_variant_discovered(species_id, vid):
			missing.append(vid)
	return missing


func get_breedable_species_pairs() -> Array[Dictionary]:
	## Returns every species where the player currently owns at least 2 fish.
	var grouped: Dictionary = {} # species_id -> Array[Dictionary]
	for rec: Dictionary in owned_fish:
		var sid: String = str(rec.get("species_id", ""))
		if not species_catalog.has(sid):
			continue
		if not grouped.has(sid):
			grouped[sid] = []
		(grouped[sid] as Array).append(rec)

	var pairs: Array[Dictionary] = []
	var total_v: int = FISH_COLOR_VARIANTS.size() + 1
	for sid: String in species_order:
		if not grouped.has(sid):
			continue
		var list: Array = grouped[sid] as Array
		if list.size() < 2:
			continue
		var missing: Array[String] = get_missing_color_variants_for_species(sid)
		pairs.append({
			"species_id": sid,
			"count": list.size(),
			"parent_a_name": str((list[0] as Dictionary).get("name", "Fish")),
			"parent_b_name": str((list[1] as Dictionary).get("name", "Fish")),
			"missing_count": missing.size(),
			"total_variants": total_v,
		})
	return pairs


func start_breeding(species_id: String) -> Dictionary:
	if not has_breeding_nest():
		return {"ok": false, "error": "Buy the Coral Breeding Nest in the Decor Shop first!"}
	if is_breeding_active():
		return {"ok": false, "error": "An egg is already incubating in the Coral Breeding Nest!"}
	if not species_catalog.has(species_id):
		return {"ok": false, "error": "Unknown fish species."}

	var matching: Array[Dictionary] = []
	for rec: Dictionary in owned_fish:
		if str(rec.get("species_id", "")) == species_id:
			matching.append(rec)
	if matching.size() < 2:
		return {"ok": false, "error": "You need at least 2 fish of the same species to breed!"}

	var sp: FishSpecies = get_species(species_id)
	var pa: String = str(matching[0].get("name", "Fish"))
	var pb: String = str(matching[1].get("name", "Fish"))
	breeding_state = {
		"species_id": species_id,
		"parent_a_name": pa,
		"parent_b_name": pb,
		"start_unix": int(Time.get_unix_time_from_system()),
		"duration_sec": BREEDING_DURATION_SECONDS,
	}
	_dirty = true
	save_game()
	breeding_updated.emit()
	toast_requested.emit("Placed %s & %s's %s egg in the Nest! Ready in 12h!" % [pa, pb, sp.display_name if sp else species_id])
	return {"ok": true, "state": breeding_state.duplicate(true)}


func cancel_breeding() -> void:
	if breeding_state.is_empty():
		return
	breeding_state.clear()
	_dirty = true
	save_game()
	breeding_updated.emit()
	toast_requested.emit("Cleared the Coral Breeding Nest. Ready for a new pair!")


func claim_breeding_babies(baby_count: int = 1) -> Dictionary:
	if not is_breeding_ready():
		return {"ok": false, "error": "Egg isn't ready to hatch yet!"}
	var count: int = clampi(baby_count, 1, 2)
	var free_slots: int = get_max_fish_capacity() - owned_fish.size()
	if free_slots < count:
		return {
			"ok": false,
			"error": "Need %d free tank slot%s (you have %d free). Release a fish first — your ready egg stays safe!" % [
				count, "s" if count > 1 else "", maxi(0, free_slots)
			]
		}

	var sid: String = str(breeding_state.get("species_id", "guppy"))
	var sp: FishSpecies = get_species(sid)
	if sp == null:
		sid = "guppy"
		sp = get_species(sid)

	var was_complete: bool = is_species_all_variants_complete(sid)
	var had_all_nat: bool = has_all_natural_colors_for_species(sid)
	var babies: Array[Dictionary] = []
	var color_names: Array[String] = []
	var disc_changed: bool = false

	for _i: int in range(count):
		var missing: Array[String] = get_missing_color_variants_for_species(sid)
		var chosen_var: String = ""
		var is_rb: bool = false
		if not missing.is_empty():
			chosen_var = missing[randi() % missing.size()]
			is_rb = chosen_var == "rainbow"
		else:
			# Already 9/9 Prismatic Master — hatch a bonus morph with current Rainbow odds
			is_rb = randf() < get_shiny_chance(sid)
			chosen_var = "rainbow" if is_rb else roll_fish_color_variant()

		var baby: Dictionary = _create_fish_record(sid, 0, 0, is_rb, chosen_var)
		owned_fish.append(baby)
		babies.append(baby)
		color_names.append(str(get_fish_color_variant(chosen_var).get("name", "Classic")))

		if not discovered_fish_ids.has(sid):
			discovered_fish_ids.append(sid)
			disc_changed = true
		if is_rb and not discovered_shiny_fish_ids.has(sid):
			discovered_shiny_fish_ids.append(sid)
			disc_changed = true
		if record_fish_variant_discovered(sid, chosen_var):
			disc_changed = true

	breeding_state.clear()
	_dirty = true
	save_game()

	for b: Dictionary in babies:
		fish_added.emit(b)
	if disc_changed:
		collection_updated.emit()
	breeding_updated.emit()

	var sp_name: String = sp.display_name if sp else sid
	var now_complete: bool = is_species_all_variants_complete(sid)
	var now_all_nat: bool = has_all_natural_colors_for_species(sid)
	if (not was_complete) and now_complete:
		species_collection_completed.emit(sid)
		toast_requested.emit("★ PRISMATIC MASTER! Hatched %s & completed ALL 9 colors of %s!" % [" & ".join(color_names), sp_name])
	elif (not had_all_nat) and now_all_nat:
		toast_requested.emit("★ Hatched %s %s! All 8 natural colors found (+10%% Rainbow chance!)" % [" & ".join(color_names), sp_name])
	elif count == 2:
		toast_requested.emit("★ Twin Hatch! Welcomed %s & %s %s babies!" % [color_names[0], color_names[1], sp_name])
	else:
		toast_requested.emit("★ Hatched a %s %s baby from the Coral Breeding Nest!" % [color_names[0], sp_name])

	return {"ok": true, "babies": babies, "color_names": color_names}


func _get_today_date_key() -> String:
	return Time.get_date_string_from_system()


func is_treasure_chest_ready() -> bool:
	return has_treasure_chest() and chest_last_claimed_date != _get_today_date_key()


func get_seconds_until_next_chest() -> int:
	if is_treasure_chest_ready():
		return 0
	var td: Dictionary = Time.get_time_dict_from_system()
	var elapsed_today: int = int(td.get("hour", 0)) * 3600 + int(td.get("minute", 0)) * 60 + int(td.get("second", 0))
	return maxi(60, 86400 - elapsed_today)


func format_chest_cooldown() -> String:
	var secs: int = get_seconds_until_next_chest()
	var hrs: int = int(floor(float(secs) / 3600.0))
	var mins: int = int(floor(float(secs % 3600) / 60.0))
	if hrs > 0:
		return "%dh %02dm" % [hrs, mins]
	return "%dm" % maxi(1, mins)


func format_coins(amount: int) -> String:
	## Formats coin values compactly for mobile UI pills and shop buttons (e.g. 750, 16.5K, 4.8M).
	var abs_v: int = absi(amount)
	if abs_v >= 1000000:
		var m: float = float(amount) / 1000000.0
		if absf(m) >= 100.0 or is_equal_approx(m, round(m)):
			return "%dM" % int(round(m))
		return "%.1fM" % m
	if abs_v >= 10000:
		var k: float = float(amount) / 1000.0
		if absf(k) >= 100.0 or is_equal_approx(k, round(k)):
			return "%dK" % int(round(k))
		return "%.1fK" % k
	return str(amount)


func get_daily_chest_preview() -> Dictionary:
	## Computes today's daily treasure bounty scaled to the player's current fish tier (~0.55x-0.9x fish; 2x w/ Ad).
	var tier_idx: int = clampi(defeated_boss_ids.size(), 0, species_order.size() - 1)
	var ref_sp: FishSpecies = get_species(species_order[tier_idx])
	var ref_cost: float = float(ref_sp.cost_coins) if ref_sp else 30.0
	var soft_decor_bonus: float = 1.0 + (get_decor_income_multiplier() - 1.0) * 0.25
	var raw_coins: float = maxf(120.0, ref_cost * 0.55 * soft_decor_bonus)
	var step: float = 1000.0 if raw_coins >= 50000.0 else (100.0 if raw_coins >= 2000.0 else 5.0)
	var reward_coins: int = maxi(120, int(round(raw_coins / step) * step))
	var reward_pearls: int = 6 + mini(16, defeated_boss_ids.size())
	return {
		"coins": reward_coins,
		"pearls": reward_pearls,
		"opened_count": total_chests_opened + 1,
	}


func claim_daily_chest(multiplier: int = 1) -> Dictionary:
	if not is_treasure_chest_ready():
		return {}
	var mult: int = maxi(1, multiplier)
	var preview: Dictionary = get_daily_chest_preview()
	var gained_coins: int = int(preview.get("coins", 90)) * mult
	var gained_pearls: int = int(preview.get("pearls", 3)) * mult
	chest_last_claimed_date = _get_today_date_key()
	total_chests_opened += 1
	coins += gained_coins
	pearls += gained_pearls
	_dirty = true
	save_game()
	var result: Dictionary = {
		"coins": gained_coins,
		"pearls": gained_pearls,
		"multiplier": mult,
	}
	currency_changed.emit(coins, pearls)
	chest_claimed.emit(result)
	return result


func get_food_xp_per_flake() -> int:
	var xp_per: int = 1
	for decor_id: String in owned_decor_ids:
		var item: DecorItem = get_decor(decor_id)
		if item:
			xp_per += maxi(0, item.food_xp_bonus)
	if has_relic("swift_growth"):
		xp_per += 1
	return xp_per


func get_max_fish_capacity() -> int:
	return 14 if has_relic("tank_expansion") else MAX_FISH_CAPACITY


func has_all_natural_colors_for_species(species_id: String) -> bool:
	var discovered: Array = get_species_discovered_variants(species_id)
	for v: Dictionary in FISH_COLOR_VARIANTS:
		if not discovered.has(str(v.get("id", ""))):
			return false
	return true


func get_shiny_chance(species_id: String = "") -> float:
	## Mythic Rainbow chance: 0.5% base from start, +0.25% per Rainbow relic (up to 1.0%),
	## plus +10% bonus once all 8 natural colors are discovered for that specific fish!
	var chance: float = SHINY_CHANCE
	if has_relic("shiny_blessing"):
		chance += SHINY_RELIC_STEP
	if has_relic("prismatic_luck"):
		chance += SHINY_RELIC_STEP
	if species_id != "" and has_all_natural_colors_for_species(species_id):
		chance += ALL_NATURAL_COLORS_RAINBOW_BONUS
	return chance


func get_stage_multiplier(stage: int) -> float:
	return STAGE_MULTIPLIERS[clampi(stage, 0, STAGE_MULTIPLIERS.size() - 1)]


func get_stage_name(stage: int) -> String:
	return STAGE_NAMES[clampi(stage, 0, STAGE_NAMES.size() - 1)]


func get_species_role(species_id: String) -> Dictionary:
	## Returns the combat role title & concise description for each fish species.
	match species_id:
		"guppy":
			return {
				"role_name": "Swarm Striker",
				"short": "Swarm: +15% speed with 3+ Guppies",
				"desc": "Attacks 15% faster when 3 or more Sunset Guppies fight together.",
			}
		"neon_tetra":
			return {
				"role_name": "Schooling Frenzy",
				"short": "Frenzy: +25% ATK with 3+ Tetras",
				"desc": "Gains +25% ATK when 3 or more Neon Tetras battle side-by-side.",
			}
		"clownfish":
			return {
				"role_name": "Reef Courage",
				"short": "Healer: Heals an ally every 2nd hit",
				"desc": "Every 2nd strike restores HP to the most injured ally (+6 Fry / +10 Adult).",
			}
		"blue_tang":
			return {
				"role_name": "Tail Whip",
				"short": "Control: 28% chance to Stun boss",
				"desc": "28% chance on hit to stun the boss for 1.5s, interrupting its rhythm.",
			}
		"koi":
			return {
				"role_name": "Guardian Taunt",
				"short": "Tank: Draws boss aggro to itself",
				"desc": "Draws boss attacks toward its high-DEF scales to protect fragile allies.",
			}
		"angelfish":
			return {
				"role_name": "Radiant Aura",
				"short": "Support: +15% squad ATK & party heal",
				"desc": "Boosts all allies' ATK by +15% and pulses a healing wave every 2.8s.",
			}
		"pufferfish":
			return {
				"role_name": "Spiky Counter",
				"short": "Thorns: Reflects 35% of boss damage",
				"desc": "Puffs up in combat and reflects 35% of incoming boss damage straight back.",
			}
		"seahorse":
			return {
				"role_name": "Tide Mender",
				"short": "Shield: Bubble-shields an ally every 3rd hit",
				"desc": "Every 3rd strike wraps the lowest-HP ally in a bubble that halves the next hit.",
			}
		"lionfish":
			return {
				"role_name": "Venom Spines",
				"short": "Venom: Stacking DEF-ignoring poison",
				"desc": "Inflicts stacking Venom on hit that deals bonus damage every second, ignoring DEF.",
			}
		"moorish_idol":
			return {
				"role_name": "Armor Breaker",
				"short": "Debuff: Reduces boss DEF by 25% for 4s",
				"desc": "Swift strikes crack boss armor, lowering its DEF by 25% so all allies hit harder.",
			}
		"mandarin_dragonet":
			return {
				"role_name": "Lunar Surge",
				"short": "Night: +35% ATK & +20% speed at Sunset/Night",
				"desc": "Gains +35% ATK and +20% attack speed during Sunset and Bioluminescent Night.",
			}
		"manta_ray":
			return {
				"role_name": "Current Sweeper",
				"short": "Tempo: +15% squad speed & wider Rhythm window",
				"desc": "Boosts all allies' attack speed by +15% and widens Boss Rhythm timing windows.",
			}
		"electric_eel":
			return {
				"role_name": "Chain Shock",
				"short": "Burst: 1.8x lightning & delays boss every 3rd hit",
				"desc": "Every 3rd strike unleashes a 1.8x ATK lightning bolt that delays the boss's next attack.",
			}
		"sunfish":
			return {
				"role_name": "Living Fortress",
				"short": "Mega Tank: Taunts & -30% boss special dmg",
				"desc": "Draws boss aggro with massive HP and reduces boss special attack damage to allies by 30%.",
			}
		"anglerfish":
			return {
				"role_name": "Hypnotic Lure",
				"short": "Crit Aura: +20% squad 2x Critical chance",
				"desc": "Illuminates boss weak points, granting all allied fish a 20% chance to land 2x Crits.",
			}
		"sea_dragon":
			return {
				"role_name": "Starlight Sovereign",
				"short": "Apex: Rhythm Break triggers 1.5x squad flurry",
				"desc": "Whenever you clear a Boss Rhythm Pattern, every living fish immediately strikes for 1.5x ATK!",
			}
		"betta":
			return {
				"role_name": "Imperial Veil",
				"short": "Aura: +20% squad DEF & 15% squad Dodge",
				"desc": "Flowing royal veil fins shelter the whole squad, granting +20% DEF and 15% Dodge to all allies!",
			}
		"oarfish":
			return {
				"role_name": "Astral Tide",
				"short": "Mythic: Every 3rd hit deals 2.2x Meteor & heals squad",
				"desc": "Every 3rd strike calls down a 2.2x ATK Astral Meteor and restores 5% Max HP to all allies!",
			}
		"axolotl":
			return {
				"role_name": "Crystal Rebirth",
				"short": "Regen: Heals 8% Max HP to squad every 2.4s",
				"desc": "Luminous crystal gills pulse an 8% Max HP healing wave to every living ally every 2.4s!",
			}
		"arowana":
			return {
				"role_name": "Emperor's Decree",
				"short": "Sovereign: +25% squad ATK & 1.5x Execute (<25% HP)",
				"desc": "Grants +25% ATK to all allies and unleashes 1.5x Sovereign Execution damage below 25% boss HP!",
			}
		_:
			return {"role_name": "Reef Swimmer", "short": "Balanced fighter", "desc": "Balanced reef fighter."}


func get_fish_combat_stats(species_id: String, stage: int, is_shiny: bool = false, train_hp: int = 0, train_atk: int = 0, train_def: int = 0, charm_id: String = "", quirk_id: String = "", bond_xp: int = 0) -> Dictionary:
	## Computes HP / ATK / DEF scaled by growth stage, Shiny bonus, Shiny Training (up to 2x), Reef Relics, Reef Charm, Personality Quirk, and Bond Level.
	var sp: FishSpecies = get_species(species_id)
	var idx: int = clampi(stage, 0, 2)
	if sp == null:
		return {"max_hp": 30, "atk": 6, "def": 1, "attack_cooldown": 1.25}
	var shiny_mult: float = SHINY_STAT_MULT if is_shiny else 1.0
	var hp_train_mult: float = get_shiny_train_multiplier(train_hp) if is_shiny else 1.0
	var atk_train_mult: float = get_shiny_train_multiplier(train_atk) if is_shiny else 1.0
	var def_train_mult: float = get_shiny_train_multiplier(train_def) if is_shiny else 1.0
	var crystal_mult: float = 1.08 if has_crystal_arch() else 1.0
	var charm: Dictionary = get_charm(charm_id) if charm_id != "" else {}
	var c_hp_mult: float = float(charm.get("hp_mult", 1.0))
	var c_atk_mult: float = float(charm.get("atk_mult", 1.0))
	var c_def_mult: float = float(charm.get("def_mult", 1.0))
	var c_cd_mult: float = float(charm.get("cd_mult", 1.0))
	var q_data: Dictionary = get_fish_quirk(quirk_id) if quirk_id != "" else {}
	var q_hp_mult: float = float(q_data.get("hp_mult", 1.0))
	var q_atk_mult: float = float(q_data.get("atk_mult", 1.0))
	var q_def_mult: float = float(q_data.get("def_mult", 1.0))
	var bond_mult: float = get_bond_stat_multiplier(bond_xp)
	var hp_relic_mult: float = (1.15 if has_relic("reef_heart") else 1.0) * (1.15 if has_relic("leviathan_wrath") else 1.0) * crystal_mult * c_hp_mult * q_hp_mult * bond_mult
	var atk_relic_mult: float = (1.15 if has_relic("shark_fang") else 1.0) * (1.20 if has_relic("leviathan_wrath") else 1.0) * crystal_mult * c_atk_mult * q_atk_mult * bond_mult
	if is_shiny and has_relic("prismatic_luck"):
		atk_relic_mult *= 1.15
	var def_relic_bonus: int = 5 if has_relic("coral_plate") else 0
	var def_relic_mult: float = (1.15 if has_relic("coral_plate") else 1.0) * q_def_mult * bond_mult
	var cd_relic_mult: float = (0.88 if has_relic("leviathan_wrath") else 1.0) * c_cd_mult
	var base_def_val: float = (float(sp.base_def) * STAGE_DEF_MULTIPLIERS[idx] * shiny_mult * def_relic_mult + float(def_relic_bonus)) * c_def_mult
	return {
		"max_hp": maxi(10, int(round(float(sp.base_hp) * STAGE_HP_MULTIPLIERS[idx] * shiny_mult * hp_relic_mult * hp_train_mult))),
		"atk": maxi(2, int(round(float(sp.base_atk) * STAGE_ATK_MULTIPLIERS[idx] * shiny_mult * atk_relic_mult * atk_train_mult))),
		"def": maxi(0, int(round(base_def_val * def_train_mult))),
		"attack_cooldown": maxf(0.32, sp.attack_cooldown * cd_relic_mult),
	}


func get_charm(charm_id: String) -> Dictionary:
	if _charm_by_id.has(charm_id):
		return _charm_by_id[charm_id] as Dictionary
	return {}


func get_charm_for_boss(boss_id: String) -> Dictionary:
	if _charm_by_boss_id.has(boss_id):
		return _charm_by_boss_id[boss_id] as Dictionary
	return {}


func get_charm_owned_count(charm_id: String) -> int:
	return maxi(0, int(owned_charms.get(charm_id, 0)))


func get_charm_equipped_count(charm_id: String) -> int:
	var cnt: int = 0
	for rec: Dictionary in owned_fish:
		if str(rec.get("charm_id", "")) == charm_id:
			cnt += 1
	return cnt


func get_charm_available_count(charm_id: String) -> int:
	return maxi(0, get_charm_owned_count(charm_id) - get_charm_equipped_count(charm_id))


func get_fish_wearing_charm(charm_id: String, exclude_uid: String = "") -> Dictionary:
	for rec: Dictionary in owned_fish:
		var uid: String = str(rec.get("uid", ""))
		if uid != exclude_uid and str(rec.get("charm_id", "")) == charm_id:
			return rec
	return {}


func equip_fish_charm(fish_uid: String, charm_id: String) -> Dictionary:
	## Equips (or unequips if charm_id == "") a Reef Charm on a fish. If all copies are worn, swaps cleanly from another fish!
	var target_idx: int = -1
	for i: int in range(owned_fish.size()):
		if str(owned_fish[i].get("uid", "")) == fish_uid:
			target_idx = i
			break
	if target_idx == -1:
		return {"ok": false, "error": "Fish not found"}

	var target_rec: Dictionary = owned_fish[target_idx]
	if charm_id == "":
		target_rec["charm_id"] = ""
		owned_fish[target_idx] = target_rec
		_dirty = true
		save_game()
		fish_updated.emit(target_rec)
		return {"ok": true, "target": target_rec, "swapped_uid": ""}

	if get_charm(charm_id).is_empty() or get_charm_owned_count(charm_id) <= 0:
		return {"ok": false, "error": "You don't own that Reef Charm yet!"}

	var swapped_uid: String = ""
	if str(target_rec.get("charm_id", "")) != charm_id and get_charm_available_count(charm_id) <= 0:
		for j: int in range(owned_fish.size()):
			if j != target_idx and str(owned_fish[j].get("charm_id", "")) == charm_id:
				var donor: Dictionary = owned_fish[j]
				donor["charm_id"] = ""
				owned_fish[j] = donor
				swapped_uid = str(donor.get("uid", ""))
				fish_updated.emit(donor)
				break

	target_rec["charm_id"] = charm_id
	owned_fish[target_idx] = target_rec
	_dirty = true
	save_game()
	fish_updated.emit(target_rec)
	return {"ok": true, "target": target_rec, "swapped_uid": swapped_uid}


func roll_boss_charm_drop(boss_id: String, is_first_kill: bool) -> Dictionary:
	## Rolls that boss's signature Reef Charm drop (100% guaranteed on first copy; 55% for extra copies up to MAX_CHARM_COPIES).
	var charm: Dictionary = get_charm_for_boss(boss_id)
	if charm.is_empty():
		return {}
	var cid: String = str(charm.get("id", ""))
	var cur_owned: int = get_charm_owned_count(cid)
	if cur_owned >= MAX_CHARM_COPIES:
		return {}
	var guaranteed: bool = is_first_kill or cur_owned == 0
	if not guaranteed and randf() > 0.55:
		return {}
	owned_charms[cid] = cur_owned + 1
	var drop_info: Dictionary = charm.duplicate()
	drop_info["new_count"] = cur_owned + 1
	drop_info["is_new"] = cur_owned == 0
	return drop_info


func get_relic(relic_id: String) -> Dictionary:
	if _relic_by_id.has(relic_id):
		return _relic_by_id[relic_id] as Dictionary
	return {}


func has_relic(relic_id: String) -> bool:
	return unlocked_relic_ids.has(relic_id)


func is_relic_prerequisites_met(relic_id: String) -> bool:
	var r: Dictionary = get_relic(relic_id)
	if r.is_empty():
		return false
	var reqs: Variant = r.get("requires_any", [])
	if not (reqs is Array) or (reqs as Array).is_empty():
		return true
	for parent_id: Variant in (reqs as Array):
		if has_relic(str(parent_id)):
			return true
	return false


func can_unlock_relic(relic_id: String) -> bool:
	if has_relic(relic_id):
		return false
	if not is_relic_prerequisites_met(relic_id):
		return false
	var r: Dictionary = get_relic(relic_id)
	if r.is_empty():
		return false
	return pearls >= int(r.get("cost_pearls", 999))


func unlock_relic(relic_id: String) -> bool:
	if has_relic(relic_id):
		return false
	var r: Dictionary = get_relic(relic_id)
	if r.is_empty():
		return false
	if not is_relic_prerequisites_met(relic_id):
		toast_requested.emit("Unlock a connected parent relic first!")
		return false
	var cost: int = int(r.get("cost_pearls", 999))
	if pearls < cost:
		toast_requested.emit("Need %d Pearls to unlock %s" % [cost, str(r.get("display_name", "Relic"))])
		return false

	pearls -= cost
	unlocked_relic_ids.append(relic_id)
	_dirty = true
	save_game()
	currency_changed.emit(coins, pearls)
	relic_unlocked.emit(relic_id)
	toast_requested.emit("Unlocked Reef Relic: %s!" % str(r.get("display_name", "Relic")))
	return true


func is_shiny_discovered(species_id: String) -> bool:
	return discovered_shiny_fish_ids.has(species_id)


func get_boss_income_multiplier() -> float:
	## Every unique boss beaten permanently boosts coin generation (fast Day-1 hook, tapered mid/late grind!).
	var idx: int = clampi(defeated_boss_ids.size(), 0, BOSS_INCOME_MULTIPLIERS.size() - 1)
	return BOSS_INCOME_MULTIPLIERS[idx]


func get_clam_coin_multiplier() -> float:
	return get_decor_income_multiplier() * get_boss_income_multiplier() * (1.25 if has_relic("pearl_tide") else 1.0)


func get_clam_pearl_bonus() -> float:
	var bonus: float = 0.015 if has_relic("pearl_tide") else 0.0
	if has_atlantis_temple():
		bonus += 0.02
	return bonus


func get_effective_clam_pearl_chance(base_chance: float) -> float:
	## Applies Pearl Tide bonus and a daily soft-cap so players can't AFK-grind the entire Relic tree in 1 day.
	var today: String = _get_today_date_key()
	if clam_pearls_date != today:
		clam_pearls_date = today
		clam_pearls_today = 0
	var chance: float = clampf(base_chance + get_clam_pearl_bonus(), 0.0, 0.25)
	if clam_pearls_today >= DAILY_CLAM_PEARL_SOFT_CAP:
		chance *= 0.15
	return chance


func get_next_undefeated_boss_index() -> int:
	var last_idx: int = boss_catalog.size() - 1
	for i: int in range(boss_catalog.size()):
		var bid: String = str(boss_catalog[i].get("id", ""))
		if not defeated_boss_ids.has(bid):
			return i
	return last_idx


func get_boss_config_by_index(boss_idx: int) -> Dictionary:
	var last_idx: int = boss_catalog.size() - 1
	var clamped_idx: int = clampi(boss_idx, 0, last_idx)
	var entry: Dictionary = boss_catalog[clamped_idx]
	var boss_id: String = str(entry.get("id", "boss_crab"))
	var base_name: String = str(entry.get("display_name", "Giant Reef Crab"))
	var short_name: String = str(entry.get("short_name", base_name))
	var subtitle: String = str(entry.get("subtitle", "Reef Boss"))
	var is_endless: bool = clamped_idx == last_idx
	var already_defeated: bool = defeated_boss_ids.has(boss_id)
	var repeat_lv: int = maxi(1, endless_boss_defeats + 1) if is_endless else 1

	var hp: int = int(entry.get("base_hp", 360))
	var atk_val: int = int(entry.get("base_atk", 17))
	var def_val: int = int(entry.get("base_def", 4))
	var interval: float = float(entry.get("attack_interval", 1.02))
	var r_coins: int = int(entry.get("reward_coins", 180))
	var r_pearls: int = int(entry.get("reward_pearls", 4))

	if is_endless and repeat_lv > 1:
		hp = int(round(float(hp) * pow(1.34, float(repeat_lv - 1))))
		atk_val = int(round(float(atk_val) * pow(1.18, float(repeat_lv - 1))))
		def_val = def_val + (repeat_lv - 1) * 4
		interval = maxf(0.48, interval - float(repeat_lv - 1) * 0.03)
		r_coins = int(round(float(r_coins) * pow(1.28, float(repeat_lv - 1))))
		r_pearls = mini(45, r_pearls + (repeat_lv - 1) * 2)
	elif already_defeated and not is_endless:
		# Refighting an already-defeated boss grants full Coins and half Pearls (min 1)
		r_pearls = maxi(1, int(floor(float(r_pearls) * 0.5)))

	if has_relic("boss_bounty"):
		r_coins = int(round(float(r_coins) * 1.40))
		r_pearls += 5 if (not already_defeated or is_endless) else 2

	var unlocks_fish_name: String = ""
	if not already_defeated and clamped_idx + 1 < species_order.size():
		var next_sp: FishSpecies = get_species(species_order[clamped_idx + 1])
		if next_sp != null:
			unlocks_fish_name = next_sp.display_name

	var display_title: String = "%s Lv.%d" % [base_name, repeat_lv] if is_endless else base_name
	var button_label: String = "Boss: %s Lv.%d" % [short_name, repeat_lv] if is_endless else "Boss: %s" % short_name

	return {
		"index": clamped_idx,
		"id": boss_id,
		"style": str(entry.get("style", "crab")),
		"movement": str(entry.get("movement", "floor")),
		"subtitle": subtitle,
		"level": repeat_lv,
		"is_endless": is_endless,
		"is_defeated": already_defeated,
		"unlocks_fish_name": unlocks_fish_name,
		"display_name": display_title,
		"button_label": button_label,
		"max_hp": hp,
		"atk": atk_val,
		"def": def_val,
		"attack_interval": interval,
		"reward_coins": r_coins,
		"reward_pearls": r_pearls,
	}


func get_next_boss_config() -> Dictionary:
	## Returns the first undefeated boss in the 15-boss ladder; once all 15 fall, Abyssal Leviathan scales endlessly.
	return get_boss_config_by_index(get_next_undefeated_boss_index())


func get_squad_synergy_summary() -> Dictionary:
	## Computes squad combat totals and active synergy callouts for the Boss Challenge preview.
	var counts: Dictionary = {}
	var adult_count: int = 0
	var mastered_count: int = 0
	var total_hp: int = 0
	var total_atk: int = 0

	for rec: Dictionary in owned_fish:
		var sid: String = str(rec.get("species_id", "guppy"))
		var stage: int = clampi(int(rec.get("stage", 0)), 0, 2)
		var shiny: bool = bool(rec.get("is_shiny", false))
		counts[sid] = int(counts.get(sid, 0)) + 1
		if stage >= 2:
			adult_count += 1
		if is_shiny_mastered(rec):
			mastered_count += 1
		var st: Dictionary = get_fish_combat_stats(
			sid, stage, shiny,
			int(rec.get("train_hp", 0)),
			int(rec.get("train_atk", 0)),
			int(rec.get("train_def", 0)),
			str(rec.get("charm_id", ""))
		)
		total_hp += int(st.get("max_hp", 0))
		total_atk += int(st.get("atk", 0))

	var badges: Array[String] = []
	if int(counts.get("sunfish", 0)) > 0:
		badges.append("✓ Mega Tank (Sunfish: Taunt & -30% Special)")
	elif int(counts.get("koi", 0)) > 0:
		badges.append("✓ Tank (Koi: Guardian Taunt)")
	if int(counts.get("clownfish", 0)) > 0 or int(counts.get("angelfish", 0)) > 0:
		badges.append("✓ Healer (Clownfish / Angelfish)")
	if int(counts.get("seahorse", 0)) > 0:
		badges.append("✓ Shield (Seahorse: Bubble Shield)")
	if int(counts.get("blue_tang", 0)) > 0:
		badges.append("✓ Control (Blue Tang: Stun)")
	if int(counts.get("moorish_idol", 0)) > 0:
		badges.append("✓ Debuff (Moorish Idol: -25% Boss DEF)")
	if int(counts.get("lionfish", 0)) > 0:
		badges.append("✓ Venom DoT (Lionfish: Ignores DEF)")
	if int(counts.get("pufferfish", 0)) > 0:
		badges.append("✓ Thorns (Pufferfish: Reflects 35% Dmg)")
	if int(counts.get("electric_eel", 0)) > 0:
		badges.append("✓ Chain Shock (Eel: Delays Boss)")
	if int(counts.get("guppy", 0)) >= 3:
		badges.append("✓ Guppy Swarm (+15% Speed)")
	if int(counts.get("neon_tetra", 0)) >= 3:
		badges.append("✓ Tetra Frenzy (+25% ATK)")
	if int(counts.get("angelfish", 0)) > 0:
		badges.append("✓ Radiant Aura (+15% Squad ATK)")
	if int(counts.get("anglerfish", 0)) > 0:
		badges.append("✓ Crit Aura (+20% 2x Crits)")
	if int(counts.get("manta_ray", 0)) > 0:
		badges.append("✓ Tempo (+15% Speed & Rhythm Window)")
	if int(counts.get("mandarin_dragonet", 0)) > 0 and night_glow >= 0.2:
		badges.append("✓ Night Surge (Mandarin +35% ATK)")
	if int(counts.get("sea_dragon", 0)) > 0:
		badges.append("✓ Starlight Flurry (Rhythm Break -> 1.5x Strike)")
	if int(counts.get("betta", 0)) > 0:
		badges.append("✓ Imperial Veil (+20% Squad DEF & 15% Dodge)")
	if int(counts.get("oarfish", 0)) > 0:
		badges.append("✓ Astral Tide (3rd Hit 2.2x Meteor + Squad Heal)")
	if int(counts.get("axolotl", 0)) > 0:
		badges.append("✓ Crystal Rebirth (8% Squad Heal / 2.4s)")
	if int(counts.get("arowana", 0)) > 0:
		badges.append("✓ Emperor's Decree (+25% Squad ATK & 1.5x Execute)")
	if mastered_count > 0:
		badges.append("★ %d Mastered Rainbow (2x Stats & Immortal!)" % mastered_count)
	if has_relic("phoenix_pearl"):
		badges.append("✓ Phoenix Pearl (1x Battle Revive)")

	return {
		"total_fish": owned_fish.size(),
		"max_fish": get_max_fish_capacity(),
		"adult_count": adult_count,
		"mastered_count": mastered_count,
		"total_hp": total_hp,
		"total_atk": total_atk,
		"badges": badges,
	}


func get_species_unlock_index(species_id: String) -> int:
	var idx: int = species_order.find(species_id)
	return maxi(0, idx)


func is_species_unlocked(species_id: String) -> bool:
	var req_idx: int = get_species_unlock_index(species_id)
	if req_idx <= 0:
		return true
	var boss_entry_idx: int = mini(req_idx - 1, boss_catalog.size() - 1)
	var req_boss_id: String = str(boss_catalog[boss_entry_idx].get("id", ""))
	return defeated_boss_ids.has(req_boss_id)


func get_species_unlock_requirement_text(species_id: String) -> String:
	var req_idx: int = get_species_unlock_index(species_id)
	if req_idx <= 0:
		return "Unlocked"
	var boss_entry_idx: int = mini(req_idx - 1, boss_catalog.size() - 1)
	var boss_name: String = str(boss_catalog[boss_entry_idx].get("display_name", "Boss"))
	return "Defeat %s to unlock" % boss_name


func get_endless_boss_id() -> String:
	if boss_catalog.is_empty():
		return "boss_primordial_sovereign"
	return str(boss_catalog[boss_catalog.size() - 1].get("id", "boss_primordial_sovereign"))


func get_endless_boss_defeats() -> int:
	return endless_boss_defeats


func get_leviathan_defeats() -> int:
	return leviathan_defeats


func _sync_boss_refight_day() -> void:
	var today: String = _get_today_date_key()
	if boss_refights_date != today:
		boss_refights_date = today
		boss_refights_by_boss.clear()


func is_boss_replay(boss_id: String) -> bool:
	## True for already-defeated older bosses (excluding the endless final boss).
	return defeated_boss_ids.has(boss_id) and boss_id != get_endless_boss_id()


func get_boss_refights_remaining(boss_id: String = "") -> int:
	_sync_boss_refight_day()
	if boss_id == "":
		return MAX_DAILY_BOSS_REFIGHTS
	var used: int = maxi(0, int(boss_refights_by_boss.get(boss_id, 0)))
	return maxi(0, MAX_DAILY_BOSS_REFIGHTS - used)


func can_start_boss_fight(boss_id: String) -> bool:
	if is_boss_replay(boss_id):
		return get_boss_refights_remaining(boss_id) > 0
	return true


func record_boss_victory(reward_coins: int, reward_pearls: int, boss_id: String = "boss_crab", rhythm_grade: String = "") -> String:
	## Records a boss win, best Rhythm Rank, consumes a daily per-boss refight charge on older boss replays, and returns any newly unlocked fish name.
	bosses_defeated += 1
	var endless_id: String = get_endless_boss_id()
	if boss_id == "boss_leviathan":
		leviathan_defeats += 1
	if boss_id == endless_id:
		endless_boss_defeats += 1
	coins += maxi(0, reward_coins)
	pearls += maxi(0, reward_pearls)
	var unlocked_new: bool = false
	if not defeated_boss_ids.has(boss_id):
		defeated_boss_ids.append(boss_id)
		unlocked_new = true
	elif boss_id != endless_id:
		_sync_boss_refight_day()
		boss_refights_by_boss[boss_id] = maxi(0, int(boss_refights_by_boss.get(boss_id, 0))) + 1
	var improved_rank: bool = _update_boss_best_rank(boss_id, rhythm_grade)
	last_boss_charm_drop = roll_boss_charm_drop(boss_id, unlocked_new)
	add_squad_bond_xp(6)
	add_quest_progress("win_boss", 1)
	_dirty = true
	save_game()
	currency_changed.emit(coins, pearls)
	if not last_boss_charm_drop.is_empty():
		charm_dropped.emit(last_boss_charm_drop)
	if unlocked_new or improved_rank:
		collection_updated.emit()

	if unlocked_new:
		for i: int in range(boss_catalog.size()):
			if str(boss_catalog[i].get("id", "")) == boss_id:
				if i + 1 < species_order.size():
					var unlocked_sp: FishSpecies = get_species(species_order[i + 1])
					if unlocked_sp:
						return unlocked_sp.display_name
				break
	return ""


func is_fish_discovered(species_id: String) -> bool:
	return discovered_fish_ids.has(species_id)


func is_boss_defeated(boss_id: String) -> bool:
	return defeated_boss_ids.has(boss_id)


func get_boss_best_rank(boss_id: String) -> String:
	return str(boss_best_ranks.get(boss_id, ""))


func get_boss_s_rank_count() -> int:
	var count: int = 0
	for k: Variant in boss_best_ranks.keys():
		if str(boss_best_ranks[k]) == "S":
			count += 1
	return count


func _update_boss_best_rank(boss_id: String, rhythm_grade: String) -> bool:
	var g: String = rhythm_grade.to_upper()
	if not RHYTHM_RANK_ORDER.has(g):
		return false
	var prev: String = str(boss_best_ranks.get(boss_id, ""))
	var prev_score: int = int(RHYTHM_RANK_ORDER.get(prev, 0))
	var new_score: int = int(RHYTHM_RANK_ORDER.get(g, 0))
	if new_score > prev_score:
		boss_best_ranks[boss_id] = g
		return true
	return false


func get_discovered_fish_count() -> int:
	return discovered_fish_ids.size()


func get_defeated_boss_count() -> int:
	return defeated_boss_ids.size()


func remove_fish(fish_uid: String) -> Dictionary:
	## Permanently removes a fish (e.g. when killed by a boss).
	for i: int in range(owned_fish.size()):
		if str(owned_fish[i].get("uid", "")) == fish_uid:
			var removed: Dictionary = owned_fish[i]
			owned_fish.remove_at(i)
			_dirty = true
			save_game()
			fish_removed.emit(fish_uid)
			return removed
	return {}


func get_color_variant_sell_multiplier(color_variant: String) -> float:
	## Rarer color morphs fetch extra gold when released back to the ocean!
	var rarity: String = str(get_fish_color_variant(color_variant).get("rarity", "Common"))
	match rarity:
		"Mythic":
			return SHINY_REFUND_MULT
		"Epic":
			return 1.85
		"Rare":
			return 1.40
		"Uncommon":
			return 1.15
		_:
			return 1.0


func get_fish_release_refund(species_id: String, stage: int, is_shiny: bool = false, color_variant: String = "classic", quirk_id: String = "") -> int:
	## Computes coin refund when releasing a fish back to the ocean (scaled by growth stage, color rarity, Lucky quirk, and relics).
	var sp: FishSpecies = get_species(species_id)
	if sp == null:
		return 30 if is_shiny else 10
	var refund_rates: Array[float] = [0.45, 0.55, 0.65]
	var rate: float = refund_rates[clampi(stage, 0, refund_rates.size() - 1)]
	var color_mult: float = SHINY_REFUND_MULT if is_shiny else get_color_variant_sell_multiplier(color_variant)
	var relic_mult: float = 1.15 if has_relic("swift_growth") else 1.0
	var quirk_mult: float = float(get_fish_quirk(quirk_id).get("sell_mult", 1.0)) if quirk_id != "" else 1.0
	return maxi(5, int(round(float(sp.cost_coins) * rate * color_mult * relic_mult * quirk_mult)))


func release_fish(fish_uid: String) -> Dictionary:
	## Releases a fish back into the ocean for a coin refund, keeping at least 1 fish if low on coins.
	var starter: FishSpecies = get_species("guppy")
	var min_cost: int = starter.cost_coins if starter else 30
	for i: int in range(owned_fish.size()):
		if str(owned_fish[i].get("uid", "")) == fish_uid:
			var record: Dictionary = owned_fish[i]
			if bool(record.get("locked", false)):
				toast_requested.emit("♥ %s is locked! Unlock it first before releasing." % str(record.get("name", "Fish")))
				return {}
			var shiny: bool = bool(record.get("is_shiny", false))
			var refund: int = get_fish_release_refund(
				str(record.get("species_id", "guppy")),
				int(record.get("stage", 0)),
				shiny,
				str(record.get("color_variant", "classic")),
				str(record.get("quirk", ""))
			)
			if owned_fish.size() <= 1 and (coins + refund) < min_cost:
				toast_requested.emit("Cannot release your last fish without enough coins to adopt another!")
				return {}
			owned_fish.remove_at(i)
			coins += refund
			_dirty = true
			save_game()
			currency_changed.emit(coins, pearls)
			fish_removed.emit(fish_uid)
			if shiny:
				toast_requested.emit("Released ★ Rainbow %s back to the ocean! (+%s Coins)" % [str(record.get("name", "Fish")), format_coins(refund)])
			else:
				toast_requested.emit("Released %s back to the ocean! (+%s Coins)" % [str(record.get("name", "Fish")), format_coins(refund)])
			return {"record": record, "refund": refund}
	return {}


func get_release_all_preview() -> Dictionary:
	## Returns {count, shiny_skipped, locked_skipped, refund, can_release} for releasing all unlocked non-Shiny fish.
	var starter: FishSpecies = get_species("guppy")
	var min_cost: int = starter.cost_coins if starter else 30
	var non_shiny_count: int = 0
	var shiny_skipped: int = 0
	var locked_skipped: int = 0
	var total_refund: int = 0
	for record: Dictionary in owned_fish:
		if bool(record.get("is_shiny", false)):
			shiny_skipped += 1
			continue
		if bool(record.get("locked", false)):
			locked_skipped += 1
			continue
		non_shiny_count += 1
		total_refund += get_fish_release_refund(
			str(record.get("species_id", "guppy")),
			int(record.get("stage", 0)),
			false,
			str(record.get("color_variant", "classic"))
		)
	var protected_total: int = shiny_skipped + locked_skipped
	var can_release: bool = non_shiny_count > 0 and (protected_total > 0 or (coins + total_refund >= min_cost))
	return {
		"count": non_shiny_count,
		"shiny_skipped": shiny_skipped,
		"locked_skipped": locked_skipped,
		"protected_skipped": protected_total,
		"refund": total_refund,
		"can_release": can_release,
	}


func release_all_fish() -> Dictionary:
	## Releases every unlocked non-Shiny fish; Shiny and Locked Favorite fish are kept safe.
	var preview: Dictionary = get_release_all_preview()
	if not bool(preview.get("can_release", false)):
		if int(preview.get("count", 0)) == 0 and int(preview.get("protected_skipped", 0)) > 0:
			toast_requested.emit("All remaining fish are Rainbow or Locked favorites!")
		else:
			toast_requested.emit("Need enough coins to adopt a replacement fish before emptying the tank!")
		return {}
	var released_uids: Array[String] = []
	var kept_protected: Array[Dictionary] = []
	for record: Dictionary in owned_fish:
		if bool(record.get("is_shiny", false)) or bool(record.get("locked", false)):
			kept_protected.append(record)
		else:
			released_uids.append(str(record.get("uid", "")))
	var count: int = released_uids.size()
	var protected_skipped: int = kept_protected.size()
	var refund: int = int(preview.get("refund", 0))
	owned_fish = kept_protected
	coins += refund
	_dirty = true
	save_game()
	currency_changed.emit(coins, pearls)
	for uid: String in released_uids:
		fish_removed.emit(uid)
	if protected_skipped > 0:
		toast_requested.emit("Released %d fish (+%s Coins) • Kept %d Rainbow/Locked safe!" % [count, format_coins(refund), protected_skipped])
	else:
		toast_requested.emit("Released all %d fish back to the ocean! (+%s Coins)" % [count, format_coins(refund)])
	return {"count": count, "protected_skipped": protected_skipped, "refund": refund, "uids": released_uids}


func ensure_not_softlocked() -> Dictionary:
	## If all fish perish and the player cannot afford a starter Guppy, gift a rescue fry.
	var starter: FishSpecies = get_species("guppy")
	var min_cost: int = starter.cost_coins if starter else 30
	if owned_fish.is_empty() and coins < min_cost:
		var rescue: Dictionary = _create_fish_record("guppy", 0, 0)
		owned_fish.append(rescue)
		record_fish_variant_discovered("guppy", str(rescue.get("color_variant", "classic")))
		_dirty = true
		save_game()
		fish_added.emit(rescue)
		toast_requested.emit("A stray Sunset Guppy (%s) swam in to help you rebuild!" % rescue["name"])
		return rescue
	return {}


func get_clam_stats(level: int = -1) -> Dictionary:
	var lv: int = clam_level if level <= 0 else level
	var idx: int = clampi(lv - 1, 0, CLAM_LEVEL_DATA.size() - 1)
	return CLAM_LEVEL_DATA[idx]


func get_clam_upgrade_cost() -> int:
	if clam_level >= MAX_CLAM_LEVEL:
		return 0
	return int(get_clam_stats(clam_level).get("upgrade_cost", 0))


func can_upgrade_clam() -> bool:
	if clam_level >= MAX_CLAM_LEVEL:
		return false
	return coins >= get_clam_upgrade_cost()


func upgrade_clam() -> bool:
	if clam_level >= MAX_CLAM_LEVEL:
		toast_requested.emit("Giant Pearl Clam is already at Max Level (%d)!" % MAX_CLAM_LEVEL)
		return false
	var cost: int = get_clam_upgrade_cost()
	if not spend_coins(cost):
		toast_requested.emit("Need %s coins to upgrade Pearl Clam to Lv.%d" % [format_coins(cost), clam_level + 1])
		return false
	clam_level = clampi(clam_level + 1, 1, MAX_CLAM_LEVEL)
	_dirty = true
	save_game()
	var stats: Dictionary = get_clam_stats(clam_level)
	clam_upgraded.emit(clam_level)
	toast_requested.emit("Pearl Clam upgraded to Lv.%d! (%d bubbles per open)" % [
		clam_level, int(stats.get("bubbles", 1))
	])
	return true


func get_offline_coins_per_minute() -> float:
	## Offline bottle earnings scale with your fish squad, decors, and defeated-boss coin multiplier.
	var fish_cpm: float = _get_fish_base_cpm()
	return (fish_cpm + 2.0) * get_decor_income_multiplier() * get_boss_income_multiplier()


func _get_fish_base_cpm() -> float:
	var total: float = 0.0
	for fish_data: Dictionary in owned_fish:
		var sp: FishSpecies = get_species(str(fish_data.get("species_id", "guppy")))
		if sp:
			var stage: int = int(fish_data.get("stage", 0))
			var shiny_bonus: float = 1.3 if bool(fish_data.get("is_shiny", false)) else 1.0
			total += sp.coins_per_minute * get_stage_multiplier(stage) * shiny_bonus
	return total


func add_coins(amount: int) -> void:
	if amount <= 0:
		return
	coins += amount
	_dirty = true
	currency_changed.emit(coins, pearls)


func spend_coins(amount: int) -> bool:
	if amount < 0 or coins < amount:
		return false
	coins -= amount
	_dirty = true
	currency_changed.emit(coins, pearls)
	return true


func can_buy_fish(species_id: String) -> bool:
	if not is_species_unlocked(species_id):
		return false
	if owned_fish.size() >= get_max_fish_capacity():
		return false
	var sp: FishSpecies = get_species(species_id)
	if sp == null:
		return false
	return coins >= sp.cost_coins


func buy_fish(species_id: String) -> Dictionary:
	var sp: FishSpecies = get_species(species_id)
	if sp == null:
		return {}
	if not is_species_unlocked(species_id):
		toast_requested.emit(get_species_unlock_requirement_text(species_id))
		return {}
	var cap: int = get_max_fish_capacity()
	if owned_fish.size() >= cap:
		toast_requested.emit("Tank is full! (%d/%d fish)" % [owned_fish.size(), cap])
		return {}
	if not spend_coins(sp.cost_coins):
		toast_requested.emit("Need %s coins for %s" % [format_coins(sp.cost_coins), sp.display_name])
		return {}

	var rolled_shiny: bool = randf() < get_shiny_chance(species_id)
	var record: Dictionary = _create_fish_record(species_id, 0, 0, rolled_shiny)
	owned_fish.append(record)
	var unlocked_new: bool = false
	if not discovered_fish_ids.has(species_id):
		discovered_fish_ids.append(species_id)
		unlocked_new = true
	if rolled_shiny and not discovered_shiny_fish_ids.has(species_id):
		discovered_shiny_fish_ids.append(species_id)
		unlocked_new = true
	var was_complete: bool = is_species_all_variants_complete(species_id)
	var had_all_natural: bool = has_all_natural_colors_for_species(species_id)
	var var_id: String = str(record.get("color_variant", "classic"))
	if record_fish_variant_discovered(species_id, var_id):
		unlocked_new = true
	var just_completed_colors: bool = (not was_complete) and is_species_all_variants_complete(species_id)
	var just_completed_natural: bool = (not had_all_natural) and has_all_natural_colors_for_species(species_id) and (not just_completed_colors)
	_dirty = true
	save_game()
	fish_added.emit(record)
	if unlocked_new:
		collection_updated.emit()
	var var_data: Dictionary = get_fish_color_variant(var_id)
	var var_name: String = str(var_data.get("name", ""))
	var var_rarity: String = str(var_data.get("rarity", "Common"))
	var var_prefix: String = "" if (var_id == "classic" or var_id == "rainbow") else (var_name + " ")
	if just_completed_colors:
		species_collection_completed.emit(species_id)
		toast_requested.emit("★ PRISMATIC MASTER! Collected ALL color variations of %s!" % sp.display_name)
	elif just_completed_natural:
		toast_requested.emit("★ All 8 natural %s colors found! +10%% Mythic Rainbow chance unlocked!" % sp.display_name)
	elif rolled_shiny:
		toast_requested.emit("RAINBOW! Welcome %s the Rainbow %s! (+25%% stats)" % [record["name"], sp.display_name])
	elif var_rarity == "Epic":
		toast_requested.emit("★ EPIC COLOR! Welcome %s the %s%s!" % [record["name"], var_prefix, sp.display_name])
	elif var_rarity == "Rare":
		toast_requested.emit("★ RARE COLOR! Welcome %s the %s%s!" % [record["name"], var_prefix, sp.display_name])
	else:
		toast_requested.emit("Welcome %s the %s%s!" % [record["name"], var_prefix, sp.display_name])
	return record


func buy_decor(decor_id: String) -> bool:
	if owned_decor_ids.has(decor_id):
		return false
	var item: DecorItem = get_decor(decor_id)
	if item == null:
		return false
	if coins < item.cost_coins or pearls < item.cost_pearls:
		toast_requested.emit("Need %s coins for %s" % [format_coins(item.cost_coins), item.display_name])
		return false

	coins -= item.cost_coins
	pearls -= item.cost_pearls
	owned_decor_ids.append(decor_id)
	_dirty = true
	save_game()
	currency_changed.emit(coins, pearls)
	decor_added.emit(decor_id)
	if item.id == CHEST_DECOR_ID:
		toast_requested.emit("Placed %s! It's glowing open — tap it for daily Coins & Pearls!" % item.display_name)
	elif item.id == BREEDING_NEST_DECOR_ID:
		toast_requested.emit("Placed %s! Tap it to breed 2 fish for a 12h missing-color egg!" % item.display_name)
	elif item.id == LIGHTHOUSE_DECOR_ID:
		toast_requested.emit("Placed %s! (+25%% coins • Wider Boss Rhythm window!)" % item.display_name)
	elif item.id == CRYSTAL_ARCH_DECOR_ID:
		toast_requested.emit("Placed %s! (+30%% coins • +8%% Fish HP & ATK!)" % item.display_name)
	elif item.id == TEMPLE_DECOR_ID:
		toast_requested.emit("Placed %s! (+40%% coins • %dx Food XP • +2%% Pearl chance!)" % [item.display_name, get_food_xp_per_flake()])
	elif item.food_xp_bonus > 0:
		toast_requested.emit("Placed %s! (+%d%% coins • %dx Food XP!)" % [
			item.display_name,
			int(round(item.income_multiplier_bonus * 100.0)),
			get_food_xp_per_flake(),
		])
	else:
		toast_requested.emit("Placed %s! (+%d%% coins)" % [item.display_name, int(round(item.income_multiplier_bonus * 100.0))])
	return true


func record_fish_fed(fish_uid: String) -> Dictionary:
	total_flakes_fed += 1
	var base_xp_gain: int = get_food_xp_per_flake()
	for i: int in range(owned_fish.size()):
		var record: Dictionary = owned_fish[i]
		if str(record.get("uid", "")) == fish_uid:
			var sp: FishSpecies = get_species(str(record.get("species_id", "guppy")))
			var q_id: String = str(record.get("quirk", ""))
			var q_xp_mult: float = float(get_fish_quirk(q_id).get("food_xp_mult", 1.0)) if q_id != "" else 1.0
			var xp_gain: int = maxi(1, int(round(float(base_xp_gain) * q_xp_mult)))
			record["xp"] = int(record.get("xp", 0)) + xp_gain
			record["hunger"] = clampf(float(record.get("hunger", 0.5)) + (0.45 if q_id == "glutton" else 0.35), 0.0, 1.0)
			record["bond_xp"] = clampi(int(record.get("bond_xp", 0)) + 2, 0, MAX_BOND_XP)
			var old_stage: int = int(record.get("stage", 0))
			var new_stage: int = old_stage
			if sp:
				if record["xp"] >= sp.xp_to_adult:
					new_stage = maxi(new_stage, 2)
				elif record["xp"] >= sp.xp_to_juvenile:
					new_stage = maxi(new_stage, 1)
			record["stage"] = new_stage
			owned_fish[i] = record
			_dirty = true
			fish_updated.emit(record)
			if new_stage > old_stage and sp:
				toast_requested.emit("%s grew into a %s!" % [record.get("name", sp.display_name), get_stage_name(new_stage)])
			add_quest_progress("feed_flakes", 1)
			return record
	return {}


func update_fish_hunger(fish_uid: String, hunger_value: float) -> void:
	for i: int in range(owned_fish.size()):
		if str(owned_fish[i].get("uid", "")) == fish_uid:
			owned_fish[i]["hunger"] = clampf(hunger_value, 0.0, 1.0)
			_dirty = true
			return


func increment_shiny_training(fish_uid: String, stat_key: String, levels: int = 1) -> Dictionary:
	## Advances a Shiny fish's HP, ATK, or DEF training level (0..3); maxing all 3 grants 2x stats & Immortal Boss Revive.
	var field: String = ""
	var stat_label: String = ""
	match stat_key:
		"hp":
			field = "train_hp"
			stat_label = "HP"
		"atk":
			field = "train_atk"
			stat_label = "ATK"
		"def":
			field = "train_def"
			stat_label = "DEF"
		_:
			return {}

	for i: int in range(owned_fish.size()):
		var record: Dictionary = owned_fish[i]
		if str(record.get("uid", "")) != fish_uid:
			continue
		if not bool(record.get("is_shiny", false)):
			return {}
		var was_mastered: bool = is_shiny_mastered(record)
		var old_lv: int = clampi(int(record.get(field, 0)), 0, MAX_SHINY_TRAIN_LEVEL)
		var new_lv: int = clampi(old_lv + maxi(1, levels), 0, MAX_SHINY_TRAIN_LEVEL)
		record[field] = new_lv
		owned_fish[i] = record
		total_shiny_trains += 1
		add_quest_progress("shiny_train", 1)
		_dirty = true
		save_game()
		fish_updated.emit(record)
		var now_mastered: bool = is_shiny_mastered(record)
		var fname: String = str(record.get("name", "Rainbow"))
		if now_mastered and not was_mastered:
			toast_requested.emit("★ %s MASTERED! 2x Stats, Immortal Revive & Color Switching unlocked!" % fname)
		elif new_lv >= MAX_SHINY_TRAIN_LEVEL and old_lv < MAX_SHINY_TRAIN_LEVEL:
			toast_requested.emit("★ %s's %s Training MAXED (2x %s)!" % [fname, stat_label, stat_label])
		elif new_lv > old_lv:
			toast_requested.emit("★ %s %s Training Lv.%d/%d (+%d%%)!" % [fname, stat_label, new_lv, MAX_SHINY_TRAIN_LEVEL, get_shiny_train_bonus_percent(new_lv)])
		return record
	return {}


func set_mastered_rainbow_color(fish_uid: String, variant_id: String) -> Dictionary:
	## Lets a maxed-out (3/3/3) Mastered Rainbow fish switch its appearance to any color unlocked in that species' Collection.
	if not is_valid_color_variant(variant_id):
		return {"ok": false, "error": "Invalid color variant"}
	for i: int in range(owned_fish.size()):
		var record: Dictionary = owned_fish[i]
		if str(record.get("uid", "")) != fish_uid:
			continue
		if not is_shiny_mastered(record):
			return {"ok": false, "error": "Max out HP/ATK/DEF (3/3/3) to unlock color switching!"}
		var sid: String = str(record.get("species_id", "guppy"))
		if variant_id != "rainbow" and not is_species_variant_discovered(sid, variant_id):
			return {"ok": false, "error": "Collect this color in your Collection first!"}
		record["color_variant"] = variant_id
		owned_fish[i] = record
		_dirty = true
		save_game()
		fish_updated.emit(record)
		return {"ok": true, "fish": record, "color_variant": variant_id}
	return {"ok": false, "error": "Fish not found"}


func record_bubble_collected(coin_amount: int, pearl_amount: int) -> void:
	total_bubbles_popped += 1
	if coin_amount > 0:
		coins += coin_amount
	if pearl_amount > 0:
		pearls += pearl_amount
		var today: String = _get_today_date_key()
		if clam_pearls_date != today:
			clam_pearls_date = today
			clam_pearls_today = 0
		clam_pearls_today += pearl_amount
	add_quest_progress("pop_bubbles", 1)
	_dirty = true
	currency_changed.emit(coins, pearls)


# ==============================================================================
# DAILY QUESTS, REEF MILESTONES & WATCH-AD BONUS REWARDS
# ==============================================================================
func ensure_daily_quests() -> void:
	var today: String = _get_today_date_key()
	if daily_quests_date == today and daily_quests.size() == 3:
		return
	daily_quests_date = today
	daily_quests.clear()

	# Deterministically pick 3 distinct quests for today's date (always includes 1 cozy + 2 active tasks)
	# Only include Rainbow Training Dojo quest once the player actually owns a Rainbow fish!
	var has_rainbow_fish: bool = false
	for rec: Dictionary in owned_fish:
		if bool(rec.get("is_shiny", false)):
			has_rainbow_fish = true
			break
	var seed_val: int = absi(today.hash())
	var pool_indices: Array[int] = [0, 1, 2, 4, 5]
	if has_rainbow_fish:
		pool_indices.append(3)
	var chosen: Array[int] = []
	chosen.append(seed_val % 2) # Either Bubble Popper or Feeding Frenzy
	pool_indices.erase(chosen[0])
	for _k: int in range(2):
		seed_val = absi((seed_val * 1103515245 + 12345) & 0x7fffffff)
		var pick_i: int = seed_val % pool_indices.size()
		chosen.append(pool_indices[pick_i])
		pool_indices.remove_at(pick_i)

	for idx: int in chosen:
		var tpl: Dictionary = DAILY_QUEST_POOL[idx]
		daily_quests.append({
			"id": str(tpl["id"]),
			"title": str(tpl["title"]),
			"desc": str(tpl["desc"]) % int(tpl["target"]),
			"target": int(tpl["target"]),
			"progress": 0,
			"coin_mult": float(tpl["coin_mult"]),
			"reward_pearls": int(tpl["pearls"]),
			"claimed": false,
		})
	_dirty = true
	quests_updated.emit()


func get_daily_quest_coin_reward(coin_mult: float = 0.25) -> int:
	var tier_idx: int = clampi(defeated_boss_ids.size(), 0, species_order.size() - 1)
	var ref_sp: FishSpecies = get_species(species_order[tier_idx])
	var ref_cost: float = float(ref_sp.cost_coins) if ref_sp else 30.0
	var soft_decor_bonus: float = 1.0 + (get_decor_income_multiplier() - 1.0) * 0.25
	var raw: float = maxf(100.0, ref_cost * coin_mult * soft_decor_bonus)
	var step: float = 1000.0 if raw >= 50000.0 else (100.0 if raw >= 2000.0 else 5.0)
	return maxi(100, int(round(raw / step) * step))


func add_quest_progress(quest_id: String, amount: int = 1) -> void:
	ensure_daily_quests()
	var changed: bool = false
	for i: int in range(daily_quests.size()):
		var q: Dictionary = daily_quests[i]
		if str(q.get("id", "")) == quest_id and not bool(q.get("claimed", false)):
			var tgt: int = maxi(1, int(q.get("target", 1)))
			var old_p: int = int(q.get("progress", 0))
			var new_p: int = mini(tgt, old_p + maxi(1, amount))
			if new_p != old_p:
				q["progress"] = new_p
				daily_quests[i] = q
				changed = true
				if new_p >= tgt and old_p < tgt:
					toast_requested.emit("Daily Quest Ready: %s! Open Quests to claim (or 2x Ad)!" % str(q.get("title", "Quest")))
	if changed:
		_dirty = true
		quests_updated.emit()


func record_boss_parry() -> void:
	total_parries += 1
	add_quest_progress("land_parries", 1)
	_dirty = true
	quests_updated.emit()


func record_battle_spell_cast() -> void:
	add_quest_progress("cast_spells", 1)


func claim_daily_quest(quest_id: String, multiplier: int = 1) -> Dictionary:
	ensure_daily_quests()
	var mult: int = maxi(1, multiplier)
	for i: int in range(daily_quests.size()):
		var q: Dictionary = daily_quests[i]
		if str(q.get("id", "")) != quest_id:
			continue
		if bool(q.get("claimed", false)):
			return {}
		if int(q.get("progress", 0)) < int(q.get("target", 1)):
			return {}
		var c_rew: int = get_daily_quest_coin_reward(float(q.get("coin_mult", 0.35))) * mult
		var p_rew: int = int(q.get("reward_pearls", 4)) * mult
		q["claimed"] = true
		daily_quests[i] = q
		coins += c_rew
		pearls += p_rew
		_dirty = true
		save_game()
		currency_changed.emit(coins, pearls)
		quests_updated.emit()
		return {"coins": c_rew, "pearls": p_rew, "multiplier": mult, "title": str(q.get("title", "Quest"))}
	return {}


func get_milestone_progress(ms: Dictionary) -> int:
	match str(ms.get("metric", "")):
		"bubbles":
			return total_bubbles_popped
		"flakes":
			return total_flakes_fed
		"unique_bosses":
			return defeated_boss_ids.size()
		"shinies":
			return discovered_shiny_fish_ids.size()
		"parries":
			return total_parries
		"mastered":
			var m_cnt: int = 0
			for rec: Dictionary in owned_fish:
				if is_shiny_mastered(rec):
					m_cnt += 1
			return m_cnt
		_:
			return 0


func is_milestone_claimed(ms_id: String) -> bool:
	return claimed_milestone_ids.has(ms_id)


func claim_milestone(ms_id: String, multiplier: int = 1) -> Dictionary:
	if is_milestone_claimed(ms_id):
		return {}
	var mult: int = maxi(1, multiplier)
	for ms: Dictionary in MILESTONE_CATALOG:
		if str(ms.get("id", "")) != ms_id:
			continue
		if get_milestone_progress(ms) < int(ms.get("target", 1)):
			return {}
		var c_rew: int = int(ms.get("coins", 250)) * mult
		var p_rew: int = int(ms.get("pearls", 5)) * mult
		claimed_milestone_ids.append(ms_id)
		coins += c_rew
		pearls += p_rew
		_dirty = true
		save_game()
		currency_changed.emit(coins, pearls)
		quests_updated.emit()
		return {"coins": c_rew, "pearls": p_rew, "multiplier": mult, "title": str(ms.get("title", "Milestone"))}
	return {}


func _sync_ad_bonus_day() -> void:
	var today: String = _get_today_date_key()
	if ad_bonuses_date != today:
		ad_bonuses_date = today
		ad_bonuses_today = 0


func get_ad_bonuses_remaining() -> int:
	_sync_ad_bonus_day()
	return maxi(0, MAX_DAILY_AD_BONUSES - ad_bonuses_today)


func get_ad_bonus_preview() -> Dictionary:
	return {
		"coins": get_daily_quest_coin_reward(0.32),
		"pearls": 4 + mini(8, defeated_boss_ids.size() / 2),
		"remaining": get_ad_bonuses_remaining(),
	}


func claim_ad_bonus() -> Dictionary:
	if get_ad_bonuses_remaining() <= 0:
		return {}
	var prev: Dictionary = get_ad_bonus_preview()
	var c_rew: int = int(prev.get("coins", 150))
	var p_rew: int = int(prev.get("pearls", 5))
	ad_bonuses_today += 1
	coins += c_rew
	pearls += p_rew
	_dirty = true
	save_game()
	currency_changed.emit(coins, pearls)
	quests_updated.emit()
	return {"coins": c_rew, "pearls": p_rew, "remaining": get_ad_bonuses_remaining()}


func get_unclaimed_quest_reward_count() -> int:
	ensure_daily_quests()
	var ready: int = 0
	for q: Dictionary in daily_quests:
		if not bool(q.get("claimed", false)) and int(q.get("progress", 0)) >= int(q.get("target", 1)):
			ready += 1
	for ms: Dictionary in MILESTONE_CATALOG:
		var mid: String = str(ms.get("id", ""))
		if not is_milestone_claimed(mid) and get_milestone_progress(ms) >= int(ms.get("target", 1)):
			ready += 1
	return ready


# ==============================================================================
# LIVE OCEAN EVENTS: GLOWING JELLYFISH DRIFT & WANDERING MERCHANT SEA TURTLE
# ==============================================================================
func reset_jellyfish_cooldown() -> void:
	jellyfish_next_cooldown = randf_range(JELLYFISH_DRIFT_MIN_SECONDS, JELLYFISH_DRIFT_MAX_SECONDS)
	_dirty = true


func reset_merchant_cooldown() -> void:
	merchant_next_cooldown = randf_range(MERCHANT_TURTLE_MIN_SECONDS, MERCHANT_TURTLE_MAX_SECONDS)
	_dirty = true


func claim_jellyfish_reward(is_golden_pearl: bool = false) -> Dictionary:
	## Grants scaled Coins (and Pearls on rare golden-heart jellies) when tapped during a Drift.
	var c_rew: int = get_daily_quest_coin_reward(0.22 if is_golden_pearl else 0.12)
	var p_rew: int = (2 if randf() < 0.35 else 1) if is_golden_pearl else (1 if randf() < 0.14 else 0)
	coins += c_rew
	pearls += p_rew
	total_jellies_tapped += 1
	_dirty = true
	currency_changed.emit(coins, pearls)
	return {"coins": c_rew, "pearls": p_rew}


func generate_merchant_offers() -> Array[Dictionary]:
	## Creates 3 exclusive 1-time flash deals for each Wandering Merchant Sea Turtle visit.
	var tier: int = clampi(defeated_boss_ids.size(), 0, species_order.size() - 1)
	var offers: Array[Dictionary] = []

	# 1. Pearl Smuggler's Crate: Buy Pearls using Coins!
	var crate_pearls: int = 6 + mini(10, tier)
	var crate_coin_cost: int = get_daily_quest_coin_reward(1.15)
	offers.append({
		"id": "pearl_crate",
		"kind": "pearl_crate",
		"title": "Pearl Smuggler's Crate",
		"desc": "Rare trade: exchange Coins directly for +%d glowing Pearls!" % crate_pearls,
		"cost_type": "coins",
		"cost": crate_coin_cost,
		"reward_pearls": crate_pearls,
		"purchased": false,
	})

	# 2. Undiscovered Non-Rainbow Color Morph for an unlocked species!
	var unlocked_pool: Array[String] = []
	var missing_candidates: Array[Dictionary] = []
	for sid: String in species_order:
		if is_species_unlocked(sid):
			unlocked_pool.append(sid)
			var miss_nat: Array[String] = get_missing_natural_color_variants_for_species(sid)
			if not miss_nat.is_empty():
				missing_candidates.append({"sid": sid, "missing": miss_nat, "tier_idx": unlocked_pool.size() - 1})
	if unlocked_pool.is_empty():
		unlocked_pool.append("guppy")

	var egg_sid: String = "guppy"
	var egg_var_id: String = "coral_rose"
	var egg_tier_idx: int = 0
	var is_new_color: bool = false
	if not missing_candidates.is_empty():
		# Bias slightly toward higher unlocked species so the offer stays exciting
		var c_idx: int = missing_candidates.size() - 1 if (missing_candidates.size() > 1 and randf() < 0.50) else (randi() % missing_candidates.size())
		var picked: Dictionary = missing_candidates[c_idx]
		egg_sid = str(picked["sid"])
		egg_tier_idx = int(picked["tier_idx"])
		var miss_list: Array[String] = picked["missing"]
		egg_var_id = miss_list[randi() % miss_list.size()]
		is_new_color = true
	else:
		# Fallback if ALL natural colors of ALL unlocked species are already discovered: offer a Rare/Epic non-rainbow morph
		egg_tier_idx = unlocked_pool.size() - 1 if (unlocked_pool.size() > 1 and randf() < 0.55) else (randi() % unlocked_pool.size())
		egg_sid = unlocked_pool[egg_tier_idx]
		var rare_nat: Array[String] = ["azure_tide", "amethyst", "pearl_frost", "midnight"]
		egg_var_id = rare_nat[randi() % rare_nat.size()]

	var egg_sp: FishSpecies = get_species(egg_sid)
	var egg_sp_name: String = egg_sp.display_name if egg_sp != null else "Sunset Guppy"
	var var_info: Dictionary = get_fish_color_variant(egg_var_id)
	var var_name: String = str(var_info.get("name", "Coral Rose"))
	var var_rarity: String = str(var_info.get("rarity", "Common"))
	var rarity_extra: int = 0
	match var_rarity:
		"Uncommon":
			rarity_extra = 2
		"Rare":
			rarity_extra = 4
		"Epic":
			rarity_extra = 6
	var egg_pearl_cost: int = 6 + mini(12, egg_tier_idx) + rarity_extra
	var offer_desc: String = "NEW color for your collection! Hatches a %s %s (%s morph)." % [var_name, egg_sp_name, var_rarity] if is_new_color else "Rare natural morph! Hatches a %s %s (%s morph, bonus sell gold)." % [var_name, egg_sp_name, var_rarity]
	offers.append({
		"id": "color_egg",
		"kind": "color_egg",
		"title": "★ %s %s (%s)" % [var_name, egg_sp_name, var_rarity],
		"desc": offer_desc,
		"cost_type": "pearls",
		"cost": egg_pearl_cost,
		"species_id": egg_sid,
		"color_variant": egg_var_id,
		"badge_color": var_info.get("badge_color", Color(0.32, 0.70, 0.74, 1.0)),
		"purchased": false,
	})

	# 3. Merchant's Sea-Gift (FREE via short Rewarded Ad!)
	var gift_coins: int = get_daily_quest_coin_reward(0.85)
	var gift_pearls: int = 5 + mini(8, tier / 2)
	offers.append({
		"id": "merchant_ad_gift",
		"kind": "ad_gift",
		"title": "★ Merchant's Sea-Gift",
		"desc": "Watch a short ad for +%s Coins & +%d Pearls — exclusive turtle bonus!" % [format_coins(gift_coins), gift_pearls],
		"cost_type": "ad",
		"cost": 0,
		"reward_coins": gift_coins,
		"reward_pearls": gift_pearls,
		"purchased": false,
	})
	return offers


func purchase_merchant_offer(offer: Dictionary) -> Dictionary:
	var kind: String = str(offer.get("kind", ""))
	if kind == "pearl_crate":
		var cost_c: int = int(offer.get("cost", 100))
		if coins < cost_c:
			return {"ok": false, "error": "Need %s Coins for this crate!" % format_coins(cost_c)}
		var p_amt: int = int(offer.get("reward_pearls", 6))
		coins -= cost_c
		pearls += p_amt
		total_merchant_trades += 1
		_dirty = true
		save_game()
		currency_changed.emit(coins, pearls)
		return {"ok": true, "coins": 0, "pearls": p_amt, "message": "Traded for +%d Pearls!" % p_amt}

	if kind == "color_egg":
		if owned_fish.size() >= get_max_fish_capacity():
			return {"ok": false, "error": "Tank is full (%d/%d)! Release a fish first." % [owned_fish.size(), get_max_fish_capacity()]}
		var cost_p: int = int(offer.get("cost", 8))
		if pearls < cost_p:
			return {"ok": false, "error": "Need %d Pearls for this Color Morph!" % cost_p}
		var sid: String = str(offer.get("species_id", "guppy"))
		var sp: FishSpecies = get_species(sid)
		if sp == null:
			return {"ok": false, "error": "Unknown species"}
		var chosen_var: String = str(offer.get("color_variant", "coral_rose"))
		if chosen_var == "rainbow" or not is_valid_color_variant(chosen_var):
			chosen_var = "coral_rose"
		pearls -= cost_p
		var was_complete: bool = is_species_all_variants_complete(sid)
		var had_all_natural: bool = has_all_natural_colors_for_species(sid)
		var record: Dictionary = _create_fish_record(sid, 0, 0, false, chosen_var)
		owned_fish.append(record)
		var disc_changed: bool = false
		if not discovered_fish_ids.has(sid):
			discovered_fish_ids.append(sid)
			disc_changed = true
		if record_fish_variant_discovered(sid, chosen_var):
			disc_changed = true
		var just_completed: bool = (not was_complete) and is_species_all_variants_complete(sid)
		var just_finished_natural: bool = (not had_all_natural) and has_all_natural_colors_for_species(sid)
		total_merchant_trades += 1
		_dirty = true
		save_game()
		currency_changed.emit(coins, pearls)
		fish_added.emit(record)
		if disc_changed:
			collection_updated.emit()
		if just_completed:
			species_collection_completed.emit(sid)
		quests_updated.emit()
		var v_name: String = str(get_fish_color_variant(chosen_var).get("name", "Classic"))
		var msg: String = "Hatched %s %s (%s)!" % [v_name, sp.display_name, str(record["name"])]
		if just_completed:
			msg = "★ PRISMATIC MASTER! Completed ALL 9 colors of %s!" % sp.display_name
		elif just_finished_natural:
			msg = "★ All 8 colors of %s found! +10%% Mythic Rainbow chance unlocked!" % sp.display_name
		return {"ok": true, "fish": record, "message": msg}

	if kind == "ad_gift":
		var c_amt: int = int(offer.get("reward_coins", 150))
		var p_amt: int = int(offer.get("reward_pearls", 5))
		coins += c_amt
		pearls += p_amt
		total_merchant_trades += 1
		_dirty = true
		save_game()
		currency_changed.emit(coins, pearls)
		return {"ok": true, "coins": c_amt, "pearls": p_amt, "message": "Merchant's Gift: +%s Coins & +%d Pearls!" % [format_coins(c_amt), p_amt]}

	return {"ok": false, "error": "Unknown offer"}


func has_pending_offline_earnings() -> bool:
	return not pending_offline_report.is_empty() and int(pending_offline_report.get("coins", 0)) > 0


func _evaluate_offline_earnings() -> void:
	if last_saved_unix <= 0 or owned_fish.is_empty():
		return
	var now_unix: int = int(Time.get_unix_time_from_system())
	var elapsed: int = maxi(0, now_unix - last_saved_unix)
	if elapsed < MIN_OFFLINE_SECONDS:
		return
	_build_offline_report(elapsed)


func _build_offline_report(raw_elapsed_seconds: int) -> Dictionary:
	var clamped_seconds: int = clampi(raw_elapsed_seconds, MIN_OFFLINE_SECONDS, MAX_OFFLINE_SECONDS)
	var cpm: float = get_offline_coins_per_minute()
	var minutes: float = float(clamped_seconds) / 60.0
	var earned_coins: int = maxi(1, int(round(cpm * minutes * OFFLINE_EFFICIENCY)))
	var earned_pearls: int = mini(4, int(floor(minutes / 120.0)))

	pending_offline_report = {
		"elapsed_seconds": clamped_seconds,
		"was_capped": raw_elapsed_seconds > MAX_OFFLINE_SECONDS,
		"coins": earned_coins,
		"pearls": earned_pearls,
		"coins_per_minute": cpm,
		"fish_count": owned_fish.size(),
	}
	return pending_offline_report


func claim_offline_earnings(multiplier: int = 1) -> Dictionary:
	if pending_offline_report.is_empty():
		return {}
	var mult: int = maxi(1, multiplier)
	var claimed_coins: int = int(pending_offline_report.get("coins", 0)) * mult
	var claimed_pearls: int = int(pending_offline_report.get("pearls", 0)) * mult
	var result: Dictionary = {
		"coins": claimed_coins,
		"pearls": claimed_pearls,
		"multiplier": mult,
	}
	pending_offline_report.clear()
	coins += claimed_coins
	pearls += claimed_pearls
	_dirty = true
	save_game()
	currency_changed.emit(coins, pearls)
	return result


func set_sound_enabled(enabled: bool) -> void:
	sound_enabled = enabled
	AudioManager.set_enabled(sound_enabled)
	_dirty = true
	save_game()


func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled
	AudioManager.set_music_enabled(music_enabled)
	_dirty = true
	save_game()


func set_haptics_enabled(enabled: bool) -> void:
	haptics_enabled = enabled
	AudioManager.set_haptics_enabled(haptics_enabled)
	_dirty = true
	save_game()


func reset_game() -> void:
	## Deletes persisted save data and restores a fresh starter reef.
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	pending_offline_report.clear()
	_init_new_reef()
	save_game()
	currency_changed.emit(coins, pearls)
	game_reset.emit()
	toast_requested.emit("Fish Battle Reef reset! Welcome to your fresh tank.")


func save_game() -> void:
	last_saved_unix = int(Time.get_unix_time_from_system())
	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"coins": coins,
		"pearls": pearls,
		"owned_fish": owned_fish,
		"owned_decor_ids": owned_decor_ids,
		"discovered_fish_ids": discovered_fish_ids,
		"discovered_shiny_fish_ids": discovered_shiny_fish_ids,
		"discovered_fish_variants": discovered_fish_variants,
		"defeated_boss_ids": defeated_boss_ids,
		"boss_best_ranks": boss_best_ranks,
		"unlocked_relic_ids": unlocked_relic_ids,
		"owned_charms": owned_charms,
		"decor_custom_positions": decor_custom_positions,
		"breeding_state": breeding_state,
		"clam_level": clam_level,
		"sound_enabled": sound_enabled,
		"music_enabled": music_enabled,
		"haptics_enabled": haptics_enabled,
		"active_theme_id": active_theme_id,
		"total_bubbles_popped": total_bubbles_popped,
		"total_flakes_fed": total_flakes_fed,
		"bosses_defeated": bosses_defeated,
		"leviathan_defeats": leviathan_defeats,
		"endless_boss_defeats": endless_boss_defeats,
		"chest_last_claimed_date": chest_last_claimed_date,
		"total_chests_opened": total_chests_opened,
		"clam_pearls_today": clam_pearls_today,
		"clam_pearls_date": clam_pearls_date,
		"boss_refights_by_boss": boss_refights_by_boss,
		"boss_refights_date": boss_refights_date,
		"daily_quests_date": daily_quests_date,
		"daily_quests": daily_quests,
		"claimed_milestone_ids": claimed_milestone_ids,
		"total_parries": total_parries,
		"total_shiny_trains": total_shiny_trains,
		"ad_bonuses_today": ad_bonuses_today,
		"ad_bonuses_date": ad_bonuses_date,
		"jellyfish_next_cooldown": jellyfish_next_cooldown,
		"merchant_next_cooldown": merchant_next_cooldown,
		"total_jellies_tapped": total_jellies_tapped,
		"total_merchant_trades": total_merchant_trades,
		"next_fish_uid": _next_fish_uid,
		"last_saved_unix": last_saved_unix,
	}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("GameState: Could not open save file for writing: %s" % SAVE_PATH)
		return
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	_dirty = false


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var raw_text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("GameState: Save file corrupted, starting fresh reef.")
		return false

	var data: Dictionary = parsed
	coins = maxi(0, int(data.get("coins", 50)))
	pearls = maxi(0, int(data.get("pearls", 2)))
	clam_level = clampi(int(data.get("clam_level", 1)), 1, MAX_CLAM_LEVEL)
	sound_enabled = bool(data.get("sound_enabled", true))
	music_enabled = bool(data.get("music_enabled", true))
	haptics_enabled = bool(data.get("haptics_enabled", true))
	active_theme_id = str(data.get("active_theme_id", "tropical_lagoon"))
	total_bubbles_popped = maxi(0, int(data.get("total_bubbles_popped", 0)))
	total_flakes_fed = maxi(0, int(data.get("total_flakes_fed", 0)))
	bosses_defeated = maxi(0, int(data.get("bosses_defeated", 0)))
	leviathan_defeats = maxi(0, int(data.get("leviathan_defeats", 0)))
	endless_boss_defeats = maxi(0, int(data.get("endless_boss_defeats", 0)))
	chest_last_claimed_date = str(data.get("chest_last_claimed_date", ""))
	total_chests_opened = maxi(0, int(data.get("total_chests_opened", 0)))
	clam_pearls_today = maxi(0, int(data.get("clam_pearls_today", 0)))
	clam_pearls_date = str(data.get("clam_pearls_date", ""))
	boss_refights_by_boss.clear()
	var saved_refights: Variant = data.get("boss_refights_by_boss", {})
	if typeof(saved_refights) == TYPE_DICTIONARY:
		for rk: Variant in (saved_refights as Dictionary).keys():
			boss_refights_by_boss[str(rk)] = maxi(0, int((saved_refights as Dictionary)[rk]))
	boss_refights_date = str(data.get("boss_refights_date", ""))
	daily_quests_date = str(data.get("daily_quests_date", ""))
	total_parries = maxi(0, int(data.get("total_parries", 0)))
	total_shiny_trains = maxi(0, int(data.get("total_shiny_trains", 0)))
	ad_bonuses_today = maxi(0, int(data.get("ad_bonuses_today", 0)))
	ad_bonuses_date = str(data.get("ad_bonuses_date", ""))
	jellyfish_next_cooldown = clampf(float(data.get("jellyfish_next_cooldown", randf_range(JELLYFISH_DRIFT_MIN_SECONDS, JELLYFISH_DRIFT_MAX_SECONDS))), 1.0, JELLYFISH_DRIFT_MAX_SECONDS)
	merchant_next_cooldown = clampf(float(data.get("merchant_next_cooldown", randf_range(MERCHANT_TURTLE_MIN_SECONDS, MERCHANT_TURTLE_MAX_SECONDS))), 1.0, MERCHANT_TURTLE_MAX_SECONDS)
	total_jellies_tapped = maxi(0, int(data.get("total_jellies_tapped", 0)))
	total_merchant_trades = maxi(0, int(data.get("total_merchant_trades", 0)))

	daily_quests.clear()
	var saved_q: Variant = data.get("daily_quests", [])
	if saved_q is Array:
		for q_item: Variant in saved_q:
			if q_item is Dictionary:
				daily_quests.append(q_item as Dictionary)

	claimed_milestone_ids.clear()
	var saved_ms: Variant = data.get("claimed_milestone_ids", [])
	if saved_ms is Array:
		for m_id: Variant in saved_ms:
			var mk: String = str(m_id)
			if not claimed_milestone_ids.has(mk):
				claimed_milestone_ids.append(mk)

	_next_fish_uid = maxi(1, int(data.get("next_fish_uid", 1)))
	last_saved_unix = int(data.get("last_saved_unix", int(Time.get_unix_time_from_system())))

	owned_fish.clear()
	var saved_fish: Variant = data.get("owned_fish", [])
	if saved_fish is Array:
		for item: Variant in saved_fish:
			if item is Dictionary:
				var sid: String = str(item.get("species_id", "guppy"))
				if not species_catalog.has(sid):
					sid = "guppy"
				var uid_str: String = str(item.get("uid", "fish_%d" % _next_fish_uid))
				var is_rb: bool = bool(item.get("is_shiny", false))
				var loaded_thp: int = clampi(int(item.get("train_hp", 0)), 0, MAX_SHINY_TRAIN_LEVEL)
				var loaded_tatk: int = clampi(int(item.get("train_atk", 0)), 0, MAX_SHINY_TRAIN_LEVEL)
				var loaded_tdef: int = clampi(int(item.get("train_def", 0)), 0, MAX_SHINY_TRAIN_LEVEL)
				var is_rb_mastered: bool = is_rb and loaded_thp >= MAX_SHINY_TRAIN_LEVEL and loaded_tatk >= MAX_SHINY_TRAIN_LEVEL and loaded_tdef >= MAX_SHINY_TRAIN_LEVEL
				var raw_var: String = str(item.get("color_variant", ""))
				var loaded_var: String
				if is_rb:
					loaded_var = raw_var if (is_rb_mastered and is_valid_color_variant(raw_var)) else "rainbow"
				else:
					loaded_var = raw_var
					if not is_valid_color_variant(loaded_var) or loaded_var == "rainbow":
						# Migrate legacy fish cleanly: keep first fish Classic, give others varied natural morphs
						if owned_fish.is_empty():
							loaded_var = "classic"
						else:
							var h_idx: int = absi(uid_str.hash()) % FISH_COLOR_VARIANTS.size()
							loaded_var = str(FISH_COLOR_VARIANTS[h_idx]["id"])
				var loaded_quirk: String = str(item.get("quirk", ""))
				if not is_valid_quirk(loaded_quirk):
					loaded_quirk = str(FISH_QUIRKS[absi(uid_str.hash()) % FISH_QUIRKS.size()]["id"])
				var loaded_stage: int = clampi(int(item.get("stage", 0)), 0, 2)
				var loaded_xp: int = maxi(0, int(item.get("xp", 0)))
				var loaded_sp: FishSpecies = get_species(sid)
				if loaded_sp != null:
					if loaded_stage >= 2:
						loaded_xp = maxi(loaded_xp, loaded_sp.xp_to_adult)
					elif loaded_stage == 1:
						loaded_xp = maxi(loaded_xp, loaded_sp.xp_to_juvenile)
				owned_fish.append({
					"uid": uid_str,
					"species_id": sid,
					"stage": loaded_stage,
					"xp": loaded_xp,
					"hunger": clampf(float(item.get("hunger", 0.7)), 0.0, 1.0),
					"name": str(item.get("name", "Pebble")),
					"is_shiny": is_rb,
					"color_variant": loaded_var,
					"locked": bool(item.get("locked", false)),
					"train_hp": loaded_thp,
					"train_atk": loaded_tatk,
					"train_def": loaded_tdef,
					"charm_id": str(item.get("charm_id", "")),
					"quirk": loaded_quirk,
					"bond_xp": clampi(int(item.get("bond_xp", 0)), 0, MAX_BOND_XP),
				})

	owned_decor_ids.clear()
	var saved_decor: Variant = data.get("owned_decor_ids", [])
	if saved_decor is Array:
		for d_id: Variant in saved_decor:
			var decor_key: String = str(d_id)
			if decor_catalog.has(decor_key) and not owned_decor_ids.has(decor_key):
				owned_decor_ids.append(decor_key)
	if not owned_decor_ids.has(CLAM_DECOR_ID):
		owned_decor_ids.insert(0, CLAM_DECOR_ID)

	unlocked_relic_ids.clear()
	var saved_relics: Variant = data.get("unlocked_relic_ids", [])
	if saved_relics is Array:
		for r_id: Variant in saved_relics:
			var r_key: String = str(r_id)
			if not get_relic(r_key).is_empty() and not unlocked_relic_ids.has(r_key):
				unlocked_relic_ids.append(r_key)

	owned_charms.clear()
	var saved_charms: Variant = data.get("owned_charms", {})
	if saved_charms is Dictionary:
		for ck: Variant in (saved_charms as Dictionary).keys():
			var c_id: String = str(ck)
			var c_cnt: int = clampi(int((saved_charms as Dictionary)[ck]), 0, MAX_CHARM_COPIES)
			if c_cnt > 0 and not get_charm(c_id).is_empty():
				owned_charms[c_id] = c_cnt

	decor_custom_positions.clear()
	var saved_pos: Variant = data.get("decor_custom_positions", {})
	if saved_pos is Dictionary:
		for dk: Variant in (saved_pos as Dictionary).keys():
			var d_id: String = str(dk)
			var val: Variant = (saved_pos as Dictionary)[dk]
			if decor_catalog.has(d_id) and val is Dictionary:
				decor_custom_positions[d_id] = {
					"nx": clampf(float((val as Dictionary).get("nx", 0.5)), 0.07, 0.93),
					"y_off": clampf(float((val as Dictionary).get("y_off", 0.0)), -120.0, 145.0),
				}

	breeding_state.clear()
	var saved_breed: Variant = data.get("breeding_state", {})
	if saved_breed is Dictionary and not (saved_breed as Dictionary).is_empty():
		var b_dict: Dictionary = saved_breed as Dictionary
		var b_sid: String = str(b_dict.get("species_id", ""))
		if species_catalog.has(b_sid):
			breeding_state = {
				"species_id": b_sid,
				"parent_a_name": str(b_dict.get("parent_a_name", "Fish")),
				"parent_b_name": str(b_dict.get("parent_b_name", "Fish")),
				"start_unix": int(b_dict.get("start_unix", int(Time.get_unix_time_from_system()))),
				"duration_sec": clampi(int(b_dict.get("duration_sec", BREEDING_DURATION_SECONDS)), 60, BREEDING_DURATION_SECONDS),
			}

	if owned_fish.is_empty():
		owned_fish.append(_create_fish_record("guppy", 0, 0))
	elif owned_fish.size() > get_max_fish_capacity():
		owned_fish.resize(get_max_fish_capacity())

	# Restore / backfill collection discoveries for both new and existing saves
	discovered_fish_ids.clear()
	var saved_disc: Variant = data.get("discovered_fish_ids", [])
	if saved_disc is Array:
		for s_id: Variant in saved_disc:
			var key: String = str(s_id)
			if species_catalog.has(key) and not discovered_fish_ids.has(key):
				discovered_fish_ids.append(key)
	for f: Dictionary in owned_fish:
		var sid: String = str(f.get("species_id", "guppy"))
		if species_catalog.has(sid) and not discovered_fish_ids.has(sid):
			discovered_fish_ids.append(sid)

	discovered_shiny_fish_ids.clear()
	var saved_shiny: Variant = data.get("discovered_shiny_fish_ids", [])
	if saved_shiny is Array:
		for sh_id: Variant in saved_shiny:
			var sh_key: String = str(sh_id)
			if species_catalog.has(sh_key) and not discovered_shiny_fish_ids.has(sh_key):
				discovered_shiny_fish_ids.append(sh_key)
	for f: Dictionary in owned_fish:
		if bool(f.get("is_shiny", false)):
			var sid_sh: String = str(f.get("species_id", "guppy"))
			if species_catalog.has(sid_sh) and not discovered_shiny_fish_ids.has(sid_sh):
				discovered_shiny_fish_ids.append(sid_sh)

	discovered_fish_variants.clear()
	var saved_vars: Variant = data.get("discovered_fish_variants", {})
	if saved_vars is Dictionary:
		for sk: Variant in (saved_vars as Dictionary).keys():
			var s_key: String = str(sk)
			var raw_list: Variant = (saved_vars as Dictionary)[sk]
			if species_catalog.has(s_key) and raw_list is Array:
				for v_entry: Variant in (raw_list as Array):
					record_fish_variant_discovered(s_key, str(v_entry))
	for s_disc: String in discovered_fish_ids:
		if get_species_discovered_variants(s_disc).is_empty():
			record_fish_variant_discovered(s_disc, "classic")
	for s_rb: String in discovered_shiny_fish_ids:
		record_fish_variant_discovered(s_rb, "rainbow")
	for f: Dictionary in owned_fish:
		var f_sid: String = str(f.get("species_id", "guppy"))
		var f_var: String = "rainbow" if bool(f.get("is_shiny", false)) else str(f.get("color_variant", "classic"))
		record_fish_variant_discovered(f_sid, f_var)

	defeated_boss_ids.clear()
	boss_best_ranks.clear()
	var saved_bosses: Variant = data.get("defeated_boss_ids", [])
	if saved_bosses is Array:
		for b_id: Variant in saved_bosses:
			var b_key: String = str(b_id)
			if not defeated_boss_ids.has(b_key):
				defeated_boss_ids.append(b_key)
	for i: int in range(mini(bosses_defeated, boss_catalog.size())):
		var bid: String = str(boss_catalog[i].get("id", ""))
		if bid != "" and not defeated_boss_ids.has(bid):
			defeated_boss_ids.append(bid)

	boss_best_ranks.clear()
	var saved_ranks: Variant = data.get("boss_best_ranks", {})
	if saved_ranks is Dictionary:
		for bk: Variant in (saved_ranks as Dictionary).keys():
			var rg: String = str((saved_ranks as Dictionary)[bk]).to_upper()
			if RHYTHM_RANK_ORDER.has(rg):
				boss_best_ranks[str(bk)] = rg

	_dirty = false
	return true
