extends Node2D
## Root gameplay controller for Fish Battle Reef: tank rendering, tap feeding, bubble collection,
## fish & decor spawning, cozy mobile HUD, and offline welcome-back popup trigger.

const FISH_SCENE: PackedScene = preload("res://scenes/entities/FishEntity.tscn")
const FOOD_SCENE: PackedScene = preload("res://scenes/entities/FoodFlake.tscn")
const BUBBLE_SCENE: PackedScene = preload("res://scenes/entities/BubbleDrop.tscn")
const BOSS_CRAB_SCENE: PackedScene = preload("res://scenes/entities/BossCrab.tscn")
const JELLYFISH_SCRIPT: Script = preload("res://scenes/entities/GlowingJellyfish.gd")
const MERCHANT_TURTLE_SCRIPT: Script = preload("res://scenes/entities/MerchantTurtle.gd")
const BOSS_RHYTHM_SCRIPT: Script = preload("res://scenes/entities/BossRhythmController.gd")
const VFX_CLAW_SLASH_TEX: Texture2D = preload("res://assets/sprites/vfx/vfx_claw_slash.png")
const VFX_SHOCKWAVE_TEX: Texture2D = preload("res://assets/sprites/vfx/vfx_shockwave_ring.png")
const VFX_LIGHTNING_TEX: Texture2D = preload("res://assets/sprites/vfx/vfx_lightning_bolt.png")
const VFX_VORTEX_TEX: Texture2D = preload("res://assets/sprites/vfx/vfx_vortex_swirl.png")
const UI_BOSS_MEDALLION_TEX: Texture2D = preload("res://assets/sprites/vfx/ui_boss_medallion.png")
const VFX_WATER_RIPPLE_TEX: Texture2D = preload("res://assets/sprites/vfx/vfx_water_ripple.png")
const VFX_WATER_STREAM_TEX: Texture2D = preload("res://assets/sprites/vfx/vfx_water_stream.png")
const CREATURE_SWIM_SHADER: Shader = preload("res://resources/shaders/creature_swim.gdshader")
const TOUCH_SCROLL_SCRIPT: Script = preload("res://scenes/ui/TouchScrollContainer.gd")

const MAX_ACTIVE_FOOD_FLAKES: int = 24
const TAP_FEED_COOLDOWN: float = 0.12
const CYCLE_PHASE_SECONDS: float = 300.0 # 5 minutes per phase: Day -> Sunset -> Bioluminescent Night
const DAY_CYCLE_DURATION: float = CYCLE_PHASE_SECONDS * 3.0
const CYCLE_BLEND_SECONDS: float = 28.0

@onready var _water_gradient: TextureRect = $BackgroundLayer/WaterGradient
@onready var _atmosphere: Node2D = $TankAtmosphere
@onready var _food_layer: Node2D = $FoodLayer
@onready var _fish_layer: Node2D = $FishLayer
@onready var _boss_layer: Node2D = $BossLayer
@onready var _bubble_layer: Node2D = $BubbleLayer
@onready var _fx_layer: Node2D = $FxLayer

@onready var _coins_label: Label = $HUD/SafeArea/MainVBox/TopBar/CurrencyRow/CoinsPill/CoinsLabel
@onready var _pearls_label: Label = $HUD/SafeArea/MainVBox/TopBar/CurrencyRow/PearlsPill/PearlsLabel
@onready var _rate_label: Label = $HUD/SafeArea/MainVBox/TopBar/ReefInfoPill/ReefInfoVBox/RateLabel
@onready var _quests_btn: Button = $HUD/SafeArea/MainVBox/TopBar/CurrencyRow/QuestsButton
@onready var _collection_btn: Button = $HUD/SafeArea/MainVBox/TopBar/CurrencyRow/CollectionButton
@onready var _settings_btn: Button = $HUD/SafeArea/MainVBox/TopBar/CurrencyRow/SettingsButton
@onready var _boss_banner: PanelContainer = $HUD/SafeArea/MainVBox/BossBanner
@onready var _boss_name_label: Label = $HUD/SafeArea/MainVBox/BossBanner/BossBannerVBox/BossHeaderRow/BossNameLabel
@onready var _boss_hp_label: Label = $HUD/SafeArea/MainVBox/BossBanner/BossBannerVBox/BossHeaderRow/BossHpLabel
@onready var _boss_hp_bar: ProgressBar = $HUD/SafeArea/MainVBox/BossBanner/BossBannerVBox/BossHpBar
@onready var _boss_hp_trail_bar: ProgressBar = $HUD/SafeArea/MainVBox/BossBanner/BossBannerVBox/BossHpBar/BossHpTrailBar
@onready var _decor_edit_banner: PanelContainer = $HUD/SafeArea/MainVBox/DecorEditBanner
@onready var _reset_decor_layout_btn: Button = $HUD/SafeArea/MainVBox/DecorEditBanner/DecorEditRow/ResetDecorLayoutButton
@onready var _done_decor_layout_btn: Button = $HUD/SafeArea/MainVBox/DecorEditBanner/DecorEditRow/DoneDecorLayoutButton
@onready var _toast_panel: PanelContainer = $HUD/SafeArea/MainVBox/ToastPanel
@onready var _toast_label: Label = $HUD/SafeArea/MainVBox/ToastPanel/ToastLabel
@onready var _hint_label: Label = $HUD/SafeArea/MainVBox/HintLabel

@onready var _shop_drawer: PanelContainer = $HUD/SafeArea/MainVBox/BottomArea/ShopDrawer
@onready var _shop_title: Label = $HUD/SafeArea/MainVBox/BottomArea/ShopDrawer/DrawerMargin/DrawerVBox/DrawerHeader/ShopTitle
@onready var _edit_decor_layout_btn: Button = $HUD/SafeArea/MainVBox/BottomArea/ShopDrawer/DrawerMargin/DrawerVBox/DrawerHeader/EditDecorLayoutButton
@onready var _close_drawer_btn: Button = $HUD/SafeArea/MainVBox/BottomArea/ShopDrawer/DrawerMargin/DrawerVBox/DrawerHeader/CloseDrawerButton
@onready var _shop_scroll: ScrollContainer = $HUD/SafeArea/MainVBox/BottomArea/ShopDrawer/DrawerMargin/DrawerVBox/ShopScroll
@onready var _shop_list: VBoxContainer = $HUD/SafeArea/MainVBox/BottomArea/ShopDrawer/DrawerMargin/DrawerVBox/ShopScroll/ShopList

@onready var _reef_rush_btn: Button = $HUD/SafeArea/MainVBox/BottomArea/ReefRushButton
@onready var _reef_rush_bar: ProgressBar = $HUD/SafeArea/MainVBox/BottomArea/ReefRushButton/ReefRushFillBar
@onready var _battle_spell_bar: HBoxContainer = $HUD/SafeArea/MainVBox/BottomArea/BattleSpellBar
@onready var _tidal_heal_btn: Button = $HUD/SafeArea/MainVBox/BottomArea/BattleSpellBar/TidalHealButton
@onready var _reef_surge_btn: Button = $HUD/SafeArea/MainVBox/BottomArea/BattleSpellBar/ReefSurgeButton
@onready var _boss_btn: Button = $HUD/SafeArea/MainVBox/BottomArea/DockBar/BossButton
@onready var _fish_shop_btn: Button = $HUD/SafeArea/MainVBox/BottomArea/DockBar/FishShopButton
@onready var _decor_shop_btn: Button = $HUD/SafeArea/MainVBox/BottomArea/DockBar/DecorShopButton
@onready var _relics_btn: Button = $HUD/SafeArea/MainVBox/BottomArea/DockBar/RelicsButton

@onready var _offline_popup: Control = $ModalLayer/OfflinePopup
@onready var _chest_popup: Control = $ModalLayer/TreasureChestPopup
@onready var _settings_popup: Control = $ModalLayer/SettingsPopup
@onready var _settings_card: PanelContainer = $ModalLayer/SettingsPopup/CenterContainer/Card
@onready var _settings_stats_label: Label = $ModalLayer/SettingsPopup/CenterContainer/Card/Margin/VBox/StatsLabel
@onready var _close_settings_btn: Button = $ModalLayer/SettingsPopup/CenterContainer/Card/Margin/VBox/HeaderRow/CloseSettingsButton
@onready var _sound_toggle_btn: Button = $ModalLayer/SettingsPopup/CenterContainer/Card/Margin/VBox/SoundToggleButton
@onready var _music_toggle_btn: Button = $ModalLayer/SettingsPopup/CenterContainer/Card/Margin/VBox/MusicToggleButton
@onready var _haptics_toggle_btn: Button = $ModalLayer/SettingsPopup/CenterContainer/Card/Margin/VBox/HapticsToggleButton
@onready var _theme_lagoon_btn: Button = $ModalLayer/SettingsPopup/CenterContainer/Card/Margin/VBox/ThemeGrid/ThemeLagoonBtn
@onready var _theme_volcanic_btn: Button = $ModalLayer/SettingsPopup/CenterContainer/Card/Margin/VBox/ThemeGrid/ThemeVolcanicBtn
@onready var _theme_abyss_btn: Button = $ModalLayer/SettingsPopup/CenterContainer/Card/Margin/VBox/ThemeGrid/ThemeAbyssBtn
@onready var _theme_atlantis_btn: Button = $ModalLayer/SettingsPopup/CenterContainer/Card/Margin/VBox/ThemeGrid/ThemeAtlantisBtn
@onready var _reset_btn: Button = $ModalLayer/SettingsPopup/CenterContainer/Card/Margin/VBox/ResetButton
@onready var _confirm_reset_box: VBoxContainer = $ModalLayer/SettingsPopup/CenterContainer/Card/Margin/VBox/ConfirmResetBox
@onready var _cancel_reset_btn: Button = $ModalLayer/SettingsPopup/CenterContainer/Card/Margin/VBox/ConfirmResetBox/ConfirmButtons/CancelResetButton
@onready var _confirm_reset_btn: Button = $ModalLayer/SettingsPopup/CenterContainer/Card/Margin/VBox/ConfirmResetBox/ConfirmButtons/ConfirmResetButton
@onready var _collection_popup: Control = $ModalLayer/CollectionPopup
@onready var _collection_card: PanelContainer = $ModalLayer/CollectionPopup/CenterContainer/Card
@onready var _collection_title_label: Label = $ModalLayer/CollectionPopup/CenterContainer/Card/Margin/VBox/HeaderRow/TitleVBox/TitleLabel
@onready var _collection_progress_label: Label = $ModalLayer/CollectionPopup/CenterContainer/Card/Margin/VBox/HeaderRow/TitleVBox/ProgressLabel
@onready var _close_collection_btn: Button = $ModalLayer/CollectionPopup/CenterContainer/Card/Margin/VBox/HeaderRow/CloseCollectionButton
@onready var _fish_tab_btn: Button = $ModalLayer/CollectionPopup/CenterContainer/Card/Margin/VBox/TabRow/FishTabButton
@onready var _bosses_tab_btn: Button = $ModalLayer/CollectionPopup/CenterContainer/Card/Margin/VBox/TabRow/BossesTabButton
@onready var _collection_scroll: ScrollContainer = $ModalLayer/CollectionPopup/CenterContainer/Card/Margin/VBox/GridScroll
@onready var _collection_grid: GridContainer = $ModalLayer/CollectionPopup/CenterContainer/Card/Margin/VBox/GridScroll/CollectionGrid

@onready var _inspect_popup: Control = $ModalLayer/FishInspectPopup
@onready var _inspect_backdrop: ColorRect = $ModalLayer/FishInspectPopup/Backdrop
@onready var _inspect_card: PanelContainer = $ModalLayer/FishInspectPopup/CenterContainer/Card
@onready var _inspect_icon_slot: CenterContainer = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/HeaderRow/IconSlot
@onready var _inspect_name_label: Label = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/HeaderRow/NameVBox/FishNameLabel
@onready var _inspect_species_label: Label = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/HeaderRow/NameVBox/SpeciesStageLabel
@onready var _close_inspect_btn: Button = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/HeaderRow/CloseInspectButton
@onready var _rename_input: LineEdit = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/RenameLockRow/RenameInput
@onready var _save_name_btn: Button = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/RenameLockRow/SaveNameButton
@onready var _favorite_lock_btn: Button = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/RenameLockRow/FavoriteLockButton
@onready var _inspect_growth_label: Label = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/GrowthVBox/GrowthLabel
@onready var _inspect_growth_bar: ProgressBar = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/GrowthVBox/GrowthBar
@onready var _inspect_hp_label: Label = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/StatsRow/HpPill/HpValue
@onready var _inspect_atk_label: Label = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/StatsRow/AtkPill/AtkValue
@onready var _inspect_def_label: Label = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/StatsRow/DefPill/DefValue
@onready var _inspect_role_title: Label = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/RolePill/RoleVBox/RoleTitleLabel
@onready var _inspect_role_desc: Label = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/RolePill/RoleVBox/RoleDescLabel
@onready var _inspect_bond_title: Label = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/BondPill/BondVBox/BondTitleLabel
@onready var _inspect_bond_desc: Label = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/BondPill/BondVBox/BondDescLabel
@onready var _inspect_bond_bar: ProgressBar = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/BondPill/BondVBox/BondBar
@onready var _inspect_charm_panel: PanelContainer = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/CharmSlotPanel
@onready var _inspect_charm_icon_frame: PanelContainer = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/CharmSlotPanel/CharmHBox/CharmIconFrame
@onready var _inspect_charm_icon_canvas: Control = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/CharmSlotPanel/CharmHBox/CharmIconFrame/CharmIconCanvas
@onready var _inspect_charm_title: Label = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/CharmSlotPanel/CharmHBox/CharmInfoVBox/CharmTitleLabel
@onready var _inspect_charm_desc: Label = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/CharmSlotPanel/CharmHBox/CharmInfoVBox/CharmDescLabel
@onready var _change_charm_btn: Button = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/CharmSlotPanel/CharmHBox/ChangeCharmButton
@onready var _shiny_train_panel: PanelContainer = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/ShinyTrainPanel
@onready var _train_header_label: Label = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/ShinyTrainPanel/TrainVBox/TrainHeaderLabel
@onready var _train_sub_label: Label = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/ShinyTrainPanel/TrainVBox/TrainSubLabel
@onready var _train_hp_btn: Button = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/ShinyTrainPanel/TrainVBox/TrainButtonsRow/TrainHpButton
@onready var _train_atk_btn: Button = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/ShinyTrainPanel/TrainVBox/TrainButtonsRow/TrainAtkButton
@onready var _train_def_btn: Button = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/ShinyTrainPanel/TrainVBox/TrainButtonsRow/TrainDefButton
@onready var _train_buttons_row: HBoxContainer = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/ShinyTrainPanel/TrainVBox/TrainButtonsRow
@onready var _release_btn: Button = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/ReleaseButton
@onready var _release_all_btn: Button = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/ReleaseAllButton
@onready var _confirm_release_box: VBoxContainer = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/ConfirmReleaseBox
@onready var _confirm_release_label: Label = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/ConfirmReleaseBox/ConfirmReleaseLabel
@onready var _cancel_release_btn: Button = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/ConfirmReleaseBox/ConfirmButtons/CancelReleaseButton
@onready var _confirm_release_btn: Button = $ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/ConfirmReleaseBox/ConfirmButtons/ConfirmReleaseButton

@onready var _relics_popup: Control = $ModalLayer/RelicsPopup
@onready var _relics_card: PanelContainer = $ModalLayer/RelicsPopup/CenterContainer/Card
@onready var _relics_pearls_label: Label = $ModalLayer/RelicsPopup/CenterContainer/Card/Margin/VBox/HeaderRow/PearlsBalancePill/PearlsBalanceLabel
@onready var _close_relics_btn: Button = $ModalLayer/RelicsPopup/CenterContainer/Card/Margin/VBox/HeaderRow/CloseRelicsButton
@onready var _relics_scroll: ScrollContainer = $ModalLayer/RelicsPopup/CenterContainer/Card/Margin/VBox/TreeFrame/TreeScroll
@onready var _relics_tree_canvas: Control = $ModalLayer/RelicsPopup/CenterContainer/Card/Margin/VBox/TreeFrame/TreeScroll/TreeCanvas
@onready var _relic_detail_icon_frame: PanelContainer = $ModalLayer/RelicsPopup/CenterContainer/Card/Margin/VBox/DetailPanel/DetailHBox/DetailIconFrame
@onready var _relic_detail_icon_canvas: Control = $ModalLayer/RelicsPopup/CenterContainer/Card/Margin/VBox/DetailPanel/DetailHBox/DetailIconFrame/DetailIconCanvas
@onready var _relic_detail_name: Label = $ModalLayer/RelicsPopup/CenterContainer/Card/Margin/VBox/DetailPanel/DetailHBox/DetailInfo/DetailName
@onready var _relic_detail_desc: Label = $ModalLayer/RelicsPopup/CenterContainer/Card/Margin/VBox/DetailPanel/DetailHBox/DetailInfo/DetailDesc
@onready var _relic_detail_req: Label = $ModalLayer/RelicsPopup/CenterContainer/Card/Margin/VBox/DetailPanel/DetailHBox/DetailInfo/DetailReq
@onready var _unlock_relic_btn: Button = $ModalLayer/RelicsPopup/CenterContainer/Card/Margin/VBox/DetailPanel/DetailHBox/UnlockRelicButton
@onready var _shiny_training_popup: Control = $ModalLayer/ShinyTrainingPopup
@onready var _boss_challenge_popup: Control = $ModalLayer/BossChallengePopup
@onready var _boss_challenge_card: PanelContainer = $ModalLayer/BossChallengePopup/CenterContainer/Card
@onready var _close_boss_picker_btn: Button = $ModalLayer/BossChallengePopup/CenterContainer/Card/Margin/VBox/HeaderRow/CloseBossPickerButton
@onready var _prev_boss_btn: Button = $ModalLayer/BossChallengePopup/CenterContainer/Card/Margin/VBox/PickerRow/PrevBossButton
@onready var _boss_index_label: Label = $ModalLayer/BossChallengePopup/CenterContainer/Card/Margin/VBox/PickerRow/BossIndexLabel
@onready var _next_boss_btn: Button = $ModalLayer/BossChallengePopup/CenterContainer/Card/Margin/VBox/PickerRow/NextBossButton
@onready var _latest_boss_btn: Button = $ModalLayer/BossChallengePopup/CenterContainer/Card/Margin/VBox/PickerRow/LatestBossButton
@onready var _boss_art_rect: TextureRect = $ModalLayer/BossChallengePopup/CenterContainer/Card/Margin/VBox/BossCard/BossHBox/BossArtFrame/ArtMargin/BossArtRect
@onready var _boss_picker_title: Label = $ModalLayer/BossChallengePopup/CenterContainer/Card/Margin/VBox/BossCard/BossHBox/BossInfoVBox/BossTitleLabel
@onready var _boss_picker_sub: Label = $ModalLayer/BossChallengePopup/CenterContainer/Card/Margin/VBox/BossCard/BossHBox/BossInfoVBox/BossSubLabel
@onready var _boss_picker_badge: Label = $ModalLayer/BossChallengePopup/CenterContainer/Card/Margin/VBox/BossCard/BossHBox/BossInfoVBox/BossBadgeLabel
@onready var _boss_picker_stats: Label = $ModalLayer/BossChallengePopup/CenterContainer/Card/Margin/VBox/BossCard/BossHBox/BossInfoVBox/BossStatsLabel
@onready var _boss_picker_rewards: Label = $ModalLayer/BossChallengePopup/CenterContainer/Card/Margin/VBox/BossCard/BossHBox/BossInfoVBox/BossRewardsLabel
@onready var _boss_picker_charm_drop: Label = $ModalLayer/BossChallengePopup/CenterContainer/Card/Margin/VBox/BossCard/BossHBox/BossInfoVBox/BossCharmDropLabel
@onready var _squad_header_label: Label = $ModalLayer/BossChallengePopup/CenterContainer/Card/Margin/VBox/SynergyPanel/SynergyVBox/SquadHeaderLabel
@onready var _synergy_list_label: Label = $ModalLayer/BossChallengePopup/CenterContainer/Card/Margin/VBox/SynergyPanel/SynergyVBox/SynergyListLabel
@onready var _launch_boss_btn: Button = $ModalLayer/BossChallengePopup/CenterContainer/Card/Margin/VBox/LaunchBossButton
@onready var _quests_popup: Control = $ModalLayer/QuestsPopup
@onready var _quests_card: PanelContainer = $ModalLayer/QuestsPopup/CenterContainer/Card
@onready var _close_quests_btn: Button = $ModalLayer/QuestsPopup/CenterContainer/Card/Margin/VBox/HeaderRow/CloseQuestsButton
@onready var _ad_bonus_panel: PanelContainer = $ModalLayer/QuestsPopup/CenterContainer/Card/Margin/VBox/AdBonusPanel
@onready var _ad_bonus_desc: Label = $ModalLayer/QuestsPopup/CenterContainer/Card/Margin/VBox/AdBonusPanel/AdBonusHBox/AdBonusVBox/AdBonusDesc
@onready var _watch_ad_bonus_btn: Button = $ModalLayer/QuestsPopup/CenterContainer/Card/Margin/VBox/AdBonusPanel/AdBonusHBox/WatchAdBonusButton
@onready var _daily_quests_tab_btn: Button = $ModalLayer/QuestsPopup/CenterContainer/Card/Margin/VBox/TabRow/DailyQuestsTabButton
@onready var _milestones_tab_btn: Button = $ModalLayer/QuestsPopup/CenterContainer/Card/Margin/VBox/TabRow/MilestonesTabButton
@onready var _quests_scroll: ScrollContainer = $ModalLayer/QuestsPopup/CenterContainer/Card/Margin/VBox/QuestsScroll
@onready var _quests_list: VBoxContainer = $ModalLayer/QuestsPopup/CenterContainer/Card/Margin/VBox/QuestsScroll/QuestsList
@onready var _merchant_popup: Control = $ModalLayer/MerchantPopup
@onready var _merchant_card: PanelContainer = $ModalLayer/MerchantPopup/CenterContainer/Card
@onready var _close_merchant_btn: Button = $ModalLayer/MerchantPopup/CenterContainer/Card/Margin/VBox/HeaderRow/CloseMerchantButton
@onready var _merchant_offers_list: VBoxContainer = $ModalLayer/MerchantPopup/CenterContainer/Card/Margin/VBox/OffersList
@onready var _charm_picker_popup: Control = $ModalLayer/CharmPickerPopup
@onready var _charm_picker_card: PanelContainer = $ModalLayer/CharmPickerPopup/CenterContainer/Card
@onready var _close_charm_picker_btn: Button = $ModalLayer/CharmPickerPopup/CenterContainer/Card/Margin/VBox/HeaderRow/CloseCharmPickerButton
@onready var _charm_scroll: ScrollContainer = $ModalLayer/CharmPickerPopup/CenterContainer/Card/Margin/VBox/CharmScroll
@onready var _charm_list: VBoxContainer = $ModalLayer/CharmPickerPopup/CenterContainer/Card/Margin/VBox/CharmScroll/CharmList

const TIDAL_HEAL_COOLDOWN: float = 13.0
const REEF_SURGE_COOLDOWN: float = 16.0
const REEF_SURGE_DURATION: float = 4.5
const REEF_RUSH_TOTAL_DURATION: float = 1.80
const REEF_RUSH_IMPACT_DELAY: float = 1.25

var _tidal_heal_cd: float = 0.0
var _reef_surge_cd: float = 0.0
var _reef_surge_active_timer: float = 0.0
var _boss_rhythm: Node2D = null
var _battle_rhythm_perfect: int = 0
var _battle_rhythm_great: int = 0
var _battle_rhythm_miss: int = 0
var _battle_rhythm_max_streak: int = 0
var _reef_rush_charge: float = 0.0
var _reef_rush_ready_announced: bool = false
var _reef_rush_active_timer: float = 0.0
var _reef_rush_impact_done: bool = false
var _reef_rush_haptic_tick: float = 0.0
var _reef_rush_center: Vector2 = Vector2(540.0, 960.0)
var _reef_rush_charging_style: StyleBoxFlat = null
var _reef_rush_ready_style: StyleBoxFlat = null
var _reef_rush_style_state: int = -1 # 0=charging, 1=ready, 2=active
var _spell_ui_tick: float = 0.0
var _water_touch_down: bool = false
var _water_touch_start: Vector2 = Vector2.ZERO
var _water_touch_prev_pos: Vector2 = Vector2.ZERO
var _water_touch_last_ripple: Vector2 = Vector2.ZERO
var _water_touch_dragged: bool = false
var _water_touch_fish: Node2D = null
var _water_trail_pts: Array[Dictionary] = []
var _shake_strength: float = 0.0
var _shake_kick: Vector2 = Vector2.ZERO
var _last_real_usec: int = 0
var _hitstop_real_timer: float = 0.0
var _slowmo_real_timer: float = 0.0
var _slowmo_total_dur: float = 0.55
var _boss_hp_trail_val: float = 0.0
var _boss_hp_trail_hold: float = 0.0
var _boss_hp_flash: float = 0.0
var _hit_sparks: Array[Dictionary] = []
var _slash_flashes: Array[Dictionary] = []
var _combat_beams: Array[Dictionary] = []
var _loot_burst_items: Array[Dictionary] = []
var _battle_embers: Array[Dictionary] = []
var _battle_combo: int = 0
var _battle_combo_timer: float = 0.0
var _battle_combo_scale: float = 1.0
var _boss_vignette_alpha: float = 0.0
var _boss_intro_timer: float = 0.0
var _boss_intro_title: String = ""
var _boss_intro_sub: String = ""
var _ko_flash_alpha: float = 0.0
var _selected_boss_idx: int = 0

var _viewport_size: Vector2 = Vector2(1080, 1920)
var _swim_bounds: Rect2 = Rect2(60, 250, 960, 1280)
var _water_surface_y: float = 215.0
var _sand_floor_y: float = 1600.0

var _time: float = 0.0
var _feed_cooldown: float = 0.0
var _toast_timer: float = 0.0
var _active_shop_tab: String = "" # "", "fish", or "decor"
var _active_collection_tab: String = "fish" # "fish" or "bosses"
var _selected_collection_species_id: String = "" # "" = main grid, else species_id color-variation detail view
var _active_quests_tab: String = "daily" # "daily" or "milestones"
var _ad_request_in_flight: bool = false

var _ambient_bubbles: Array[Dictionary] = []
var _volcano_bubbles: Array[Dictionary] = []
var _bio_motes: Array[Dictionary] = []
var _pebbles: Array[Dictionary] = []
var _decor_textures: Dictionary = {}
var _relic_textures: Dictionary = {}
var _charm_textures: Dictionary = {}
var _boss_textures: Dictionary = {}
var _ripples: Array[Dictionary] = []
var _floating_texts: Array[Dictionary] = []
var _water_grad_res: Gradient = null
var _sunset_amount: float = 0.0
var _last_cycle_label_key: String = ""
var _last_grad_steady_key: String = ""
var _last_boss_btn_fighting: int = -1
var _last_quests_badge_state: int = -1
var _default_font: Font = null
var _active_boss: Node2D = null
var _inspected_fish: Node2D = null
var _inspect_ui_tick: float = 0.0
var _inspect_opened_msec: int = 0
var _pending_release_mode: String = "single" # "single" or "all"
var _selected_relic_id: String = "shiny_blessing"
var _relic_node_buttons: Dictionary = {} # relic_id -> Button
var _relic_node_widgets: Dictionary = {} # relic_id -> {title, cost, icon}
var _shop_fish_buttons: Dictionary = {}  # species_id -> Button
var _shop_decor_buttons: Dictionary = {} # decor_id -> Button
var _shop_clam_upgrade_btn: Button = null
var _cached_back_dune: PackedVector2Array = PackedVector2Array()
var _cached_front_dune: PackedVector2Array = PackedVector2Array()
var _fx_was_active: bool = false
var _phoenix_revive_available: bool = false
var _boss_normal_title: String = ""
var _boss_banner_normal_style: StyleBoxFlat = null
var _boss_banner_telegraph_style: StyleBoxFlat = null
var _last_heal_sfx_msec: int = 0

var _clam_state: String = "closed" # "closed", "opening", "open", "closing"
var _clam_open_amount: float = 0.0
var _clam_timer: float = 2.0
var _clam_bubbles_remaining: int = 0
var _clam_puff_timer: float = 0.0
var _clam_hold_timer: float = 0.0

var _chest_open_amount: float = 0.0
var _chest_was_ready: bool = false
var _chest_jiggle: float = 0.0

var _jelly_drift_remaining: int = 0
var _jelly_spawn_timer: float = 0.0
var _jelly_drift_dir: float = 1.0
var _active_merchant_turtle: Node2D = null
var _merchant_offers: Array[Dictionary] = []

var _decor_edit_mode: bool = false
var _dragged_decor_id: String = ""
var _decor_drag_touch_idx: int = -1
var _decor_drag_offset: Vector2 = Vector2.ZERO
var _breeding_popup: Control = null
var _breeding_scroll: ScrollContainer = null
var _breeding_content_vbox: VBoxContainer = null
var _breeding_progress_bar: ProgressBar = null
var _breeding_time_label: Label = null
var _breeding_ui_tick: float = 0.0

var _change_color_btn: Button = null
var _color_picker_popup: Control = null
var _color_picker_title: Label = null
var _color_picker_sub: Label = null
var _color_picker_grid: GridContainer = null

var _celebration_layer: CanvasLayer = null
var _celebration_canvas: Control = null
var _celebration_fish_rect: TextureRect = null
var _celebration_fish_mat: ShaderMaterial = null
var _celebration_fg_canvas: Control = null
var _celebration_active: bool = false
var _celebration_elapsed: float = 0.0
var _celebration_duration: float = 4.0
var _celebration_dismissing: bool = false
var _celebration_dismiss_elapsed: float = 0.0
var _celebration_species_id: String = ""
var _celebration_species_name: String = ""
var _celebration_queue: Array[String] = []
var _celebration_confetti: Array[Dictionary] = []
var _celebration_fireworks: Array[Dictionary] = []
var _celebration_fw_schedule: Array[Dictionary] = []
var _celebration_shockwaves: Array[Dictionary] = []
var _celebration_orb_colors: Array[Color] = []
var _celebration_orb_lock_fired: bool = false
var _suppress_mastery_during_hatch: bool = false

var _hatch_layer: CanvasLayer = null
var _hatch_canvas: Control = null
var _hatch_fg_canvas: Control = null
var _hatch_baby_rects: Array[TextureRect] = []
var _hatch_baby_mats: Array[ShaderMaterial] = []
var _hatch_active: bool = false
var _hatch_elapsed: float = 0.0
var _hatch_crack_time: float = 0.72
var _hatch_duration: float = 3.6
var _hatch_cracked: bool = false
var _hatch_dismissing: bool = false
var _hatch_dismiss_elapsed: float = 0.0
var _hatch_babies: Array[Dictionary] = []
var _hatch_max_tier: int = 0
var _hatch_primary_color: Color = Color(1.0, 0.88, 0.55, 1.0)
var _hatch_secondary_color: Color = Color(1.0, 0.88, 0.55, 1.0)
var _hatch_is_rainbow: bool = false
var _hatch_shards: Array[Dictionary] = []
var _hatch_sparks: Array[Dictionary] = []
var _hatch_shockwaves: Array[Dictionary] = []
var _hatch_fw_schedule: Array[Dictionary] = []
var _hatch_fw_sparks: Array[Dictionary] = []

var _boss_victory_layer: CanvasLayer = null
var _boss_victory_canvas: Control = null
var _boss_victory_active: bool = false
var _boss_victory_delay: float = 0.0
var _boss_victory_pending: Dictionary = {}
var _boss_victory_data: Dictionary = {}
var _boss_victory_elapsed: float = 0.0
var _boss_victory_duration: float = 4.6
var _boss_victory_dismissing: bool = false
var _boss_victory_dismiss_elapsed: float = 0.0
var _boss_victory_confetti: Array[Dictionary] = []
var _boss_victory_embers: Array[Dictionary] = []
var _boss_victory_shockwaves: Array[Dictionary] = []
var _boss_victory_fw_schedule: Array[Dictionary] = []
var _boss_victory_fw_sparks: Array[Dictionary] = []

var _update_popup: Control = null
var _update_title_lbl: Label = null
var _update_version_lbl: Label = null
var _update_msg_lbl: Label = null
var _update_notes_lbl: Label = null
var _update_now_btn: Button = null
var _update_later_btn: Button = null
var _pending_update_info: Dictionary = {}
var _update_dismissed_session: bool = false


func _ready() -> void:
	add_to_group("tank_controller")
	_default_font = ThemeDB.fallback_font
	_update_layout_metrics()
	get_viewport().size_changed.connect(_on_viewport_size_changed)

	_init_ambient_elements()
	_setup_day_night_gradient()
	_build_breeding_popup()
	_build_color_picker_popup()
	_build_update_popup()
	_build_prismatic_celebration_overlay()
	_build_egg_hatch_overlay()
	_build_boss_victory_overlay()
	_apply_hud_styles()
	_connect_signals()
	_spawn_existing_fish()
	_refresh_hud()
	_update_day_night_cycle(0.0)
	_chest_was_ready = GameState.is_treasure_chest_ready()
	_chest_open_amount = 1.0 if _chest_was_ready else 0.0

	_atmosphere.draw.connect(_on_atmosphere_draw)
	_fx_layer.draw.connect(_on_fx_draw)

	_boss_rhythm = BOSS_RHYTHM_SCRIPT.new() as Node2D
	add_child(_boss_rhythm)
	_boss_rhythm.call("update_layout", _viewport_size, _water_surface_y, _sand_floor_y)
	_boss_rhythm.connect("beat_judged", _on_rhythm_beat_judged)
	_boss_rhythm.connect("pattern_completed", _on_rhythm_pattern_completed)

	# Trigger Message-in-a-Bottle modal if offline earnings accumulated
	if GameState.has_pending_offline_earnings():
		call_deferred("_show_offline_popup", GameState.pending_offline_report)

	# Check remote version.json for Google Play updates without blocking startup
	var upd_mgr: Node = get_node_or_null("/root/UpdateManager")
	if upd_mgr != null:
		upd_mgr.connect("update_available", _on_update_available)
		upd_mgr.call_deferred("check_for_updates")


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _process(delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var real_dt: float = clampf(float(now_usec - _last_real_usec) / 1000000.0, 0.001, 0.08) if _last_real_usec > 0 else delta
	_last_real_usec = now_usec
	_update_time_scale(real_dt)
	_time += delta
	if _feed_cooldown > 0.0:
		_feed_cooldown = maxf(0.0, _feed_cooldown - delta)

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false

	_update_day_night_cycle(delta)
	_update_ambient_bubbles(delta)
	_update_volcano_bubbles(delta)
	_update_bio_motes(delta)
	_update_pearl_clam(delta)
	_update_treasure_chest(delta)
	_update_ocean_events(delta)
	_update_battle_spells(delta)
	_update_boss_aa_juice(delta, real_dt)
	_update_screen_shake(delta)
	_update_fx(delta)
	_update_egg_hatch_celebration(real_dt)
	_update_boss_victory_celebration(real_dt)
	_update_prismatic_celebration(real_dt)

	if _inspect_popup.visible:
		if not is_instance_valid(_inspected_fish) or not bool(_inspected_fish.call("is_alive")):
			_close_fish_inspect()
		else:
			_inspect_ui_tick += delta
			if _inspect_ui_tick >= 0.25:
				_inspect_ui_tick = 0.0
				_refresh_fish_inspect_values()

	if _breeding_popup != null and _breeding_popup.visible and GameState.is_breeding_active():
		_breeding_ui_tick += delta
		if _breeding_ui_tick >= 1.0:
			_breeding_ui_tick = 0.0
			if GameState.is_breeding_ready():
				if is_instance_valid(_breeding_time_label):
					_refresh_breeding_ui()
			elif is_instance_valid(_breeding_progress_bar) and is_instance_valid(_breeding_time_label):
				var rem_sec: int = GameState.get_breeding_remaining_seconds()
				var dur_sec: int = maxi(1, int(GameState.breeding_state.get("duration_sec", GameState.BREEDING_DURATION_SECONDS)))
				_breeding_progress_bar.value = clampf(1.0 - float(rem_sec) / float(dur_sec), 0.0, 1.0) * 100.0
				_breeding_time_label.text = "Time Remaining: %s" % GameState.format_breeding_remaining()
			else:
				_refresh_breeding_ui()

	# Decay cozy finger-ripple water play wake trail
	for ti: int in range(_water_trail_pts.size() - 1, -1, -1):
		var pt: Dictionary = _water_trail_pts[ti]
		var rem: float = float(pt["life"]) - delta
		if rem <= 0.0:
			_water_trail_pts.remove_at(ti)
		else:
			pt["life"] = rem

	_atmosphere.queue_redraw()
	var fx_active: bool = (not _ripples.is_empty()) or (not _floating_texts.is_empty()) or (not _water_trail_pts.is_empty()) or (not _hit_sparks.is_empty()) or (not _slash_flashes.is_empty()) or (not _combat_beams.is_empty()) or (not _loot_burst_items.is_empty()) or (not _battle_embers.is_empty()) or _reef_rush_active_timer > 0.0 or _boss_vignette_alpha > 0.01 or _boss_intro_timer > 0.0 or _ko_flash_alpha > 0.01 or _battle_combo > 0
	if fx_active or _fx_was_active:
		_fx_layer.queue_redraw()
		_fx_was_active = fx_active


func _unhandled_input(event: InputEvent) -> void:
	if _hatch_active or _celebration_active or _boss_victory_active or _offline_popup.visible or _chest_popup.visible or _settings_popup.visible or _collection_popup.visible or _inspect_popup.visible or _relics_popup.visible or _shiny_training_popup.visible or _boss_challenge_popup.visible or _quests_popup.visible or _merchant_popup.visible or _charm_picker_popup.visible or (_color_picker_popup != null and _color_picker_popup.visible) or (_breeding_popup != null and _breeding_popup.visible) or (_update_popup != null and _update_popup.visible):
		return

	if _decor_edit_mode:
		_handle_decor_edit_input(event)
		return

	# Highest priority during Boss Rhythm Phases: route taps & directional swipes to BossRhythmController!
	if is_instance_valid(_active_boss) and is_instance_valid(_boss_rhythm) and bool(_boss_rhythm.call("is_active")):
		if bool(_boss_rhythm.call("handle_input_event", event)):
			get_viewport().set_input_as_handled()
			return

	# Handle ongoing Finger-Ripple Water Play & Cozy Petting drag/release (cozy idle mode only)
	if _water_touch_down:
		if event is InputEventScreenDrag or (event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0):
			var drag_pos: Vector2 = event.position
			if not _water_touch_dragged and drag_pos.distance_to(_water_touch_start) >= 22.0:
				_water_touch_dragged = true
				_water_touch_last_ripple = drag_pos
				_handle_water_finger_play(drag_pos, true)
			elif _water_touch_dragged:
				_handle_water_finger_play(drag_pos, false)
			get_viewport().set_input_as_handled()
			return
		elif (event is InputEventScreenTouch and not event.pressed) or (event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			var was_dragged: bool = _water_touch_dragged
			var tap_start: Vector2 = _water_touch_start
			var tap_fish: Node2D = _water_touch_fish
			_water_touch_down = false
			_water_touch_dragged = false
			_water_touch_fish = null
			if not was_dragged and not is_instance_valid(_active_boss):
				if is_instance_valid(tap_fish):
					_open_fish_inspect(tap_fish)
				elif tap_start.y >= _water_surface_y - 40.0 and tap_start.y <= _sand_floor_y + 40.0:
					_try_drop_food(tap_start)
			get_viewport().set_input_as_handled()
			return

	var tap_pos: Vector2 = Vector2.ZERO
	var is_tap: bool = false

	if event is InputEventScreenTouch and event.pressed:
		tap_pos = event.position
		is_tap = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap_pos = event.position
		is_tap = true

	if not is_tap:
		return

	# Close open drawer if tapping open water above it
	if _shop_drawer.visible:
		_close_shop_drawer()
		return

	# 0b. Check tapping rare Live Ocean Event visitors (Wandering Merchant Turtle & Glowing Jellyfish!)
	if not is_instance_valid(_active_boss):
		if is_instance_valid(_active_merchant_turtle) and bool(_active_merchant_turtle.call("contains_point", tap_pos)):
			_active_merchant_turtle.call("on_tapped")
			get_viewport().set_input_as_handled()
			return
		var tapped_jelly: Node2D = _find_jellyfish_at(tap_pos)
		if tapped_jelly != null:
			tapped_jelly.call("collect")
			get_viewport().set_input_as_handled()
			return

	# 1. Check tappable coin/pearl bubbles first for crisp mobile feel (and allow seamless swipe-to-pop!)
	var popped_bubble: Node = _find_bubble_at(tap_pos)
	if popped_bubble != null and popped_bubble.has_method("collect"):
		var pv_v: Variant = popped_bubble.get("pearl_value")
		var is_pearl_b: bool = (int(pv_v) > 0) if pv_v != null else false
		popped_bubble.call("collect")
		_spawn_ripple(tap_pos, Color(0.92, 0.68, 1.0, 0.90) if is_pearl_b else Color(1.0, 0.92, 0.52, 0.85), 58.0)
		if not is_instance_valid(_active_boss):
			_water_touch_down = true
			_water_touch_start = tap_pos
			_water_touch_prev_pos = tap_pos
			_water_touch_last_ripple = tap_pos
			_water_touch_dragged = true
			_water_touch_fish = null
		get_viewport().set_input_as_handled()
		return

	# 2. Check tapping the Sunken Treasure Chest or Coral Breeding Nest (disabled during boss fights so Parry stays clear)
	if not is_instance_valid(_active_boss) and _is_point_on_treasure_chest(tap_pos):
		_on_treasure_chest_tapped()
		get_viewport().set_input_as_handled()
		return
	if not is_instance_valid(_active_boss) and _is_point_on_breeding_nest(tap_pos):
		_open_breeding_popup()
		get_viewport().set_input_as_handled()
		return

	# 3. Cozy Tank Mode: distinguish Tap (Inspect Fish / Drop Food) from Drag (Finger-Ripple Water Play & Petting)!
	if not is_instance_valid(_active_boss):
		if tap_pos.y >= _water_surface_y - 40.0 and tap_pos.y <= _sand_floor_y + 40.0:
			_water_touch_down = true
			_water_touch_start = tap_pos
			_water_touch_prev_pos = tap_pos
			_water_touch_last_ripple = tap_pos
			_water_touch_dragged = false
			_water_touch_fish = _find_fish_at(tap_pos)
			get_viewport().set_input_as_handled()
			return

	# 4. Open water taps outside boss fights drop food (Rally command removed in favor of Rhythm Boss Combat)
	if not is_instance_valid(_active_boss) and tap_pos.y >= _water_surface_y - 40.0 and tap_pos.y <= _sand_floor_y + 40.0:
		_try_drop_food(tap_pos)
		get_viewport().set_input_as_handled()


func _connect_signals() -> void:
	GameState.currency_changed.connect(_on_currency_changed)
	GameState.fish_added.connect(_on_fish_added)
	GameState.fish_updated.connect(_on_fish_updated)
	GameState.fish_removed.connect(_on_fish_removed)
	GameState.decor_added.connect(_on_decor_added)
	GameState.decor_layout_changed.connect(func() -> void: _atmosphere.queue_redraw())
	GameState.breeding_updated.connect(_on_breeding_updated)
	GameState.clam_upgraded.connect(_on_clam_upgraded)
	GameState.relic_unlocked.connect(_on_relic_unlocked)
	GameState.collection_updated.connect(_on_collection_updated)
	GameState.species_collection_completed.connect(_on_species_collection_completed)
	GameState.quests_updated.connect(_on_quests_updated)
	GameState.toast_requested.connect(_show_toast)
	GameState.game_reset.connect(_on_game_reset)

	_boss_btn.pressed.connect(_on_boss_button_pressed)
	_reef_rush_btn.pressed.connect(_on_reef_rush_pressed)
	_tidal_heal_btn.pressed.connect(_on_tidal_heal_pressed)
	_reef_surge_btn.pressed.connect(_on_reef_surge_pressed)
	_fish_shop_btn.pressed.connect(func() -> void: _toggle_shop_tab("fish"))
	_decor_shop_btn.pressed.connect(func() -> void: _toggle_shop_tab("decor"))
	_relics_btn.pressed.connect(_open_relics_popup)
	_close_relics_btn.pressed.connect(_close_relics_popup)
	_unlock_relic_btn.pressed.connect(_on_unlock_relic_pressed)
	_relics_tree_canvas.draw.connect(_on_relics_tree_draw)
	_relics_tree_canvas.resized.connect(_layout_relic_node_buttons)
	_relic_detail_icon_canvas.draw.connect(_on_relic_detail_icon_draw)
	_close_drawer_btn.pressed.connect(_close_shop_drawer)
	_edit_decor_layout_btn.pressed.connect(_enter_decor_edit_mode)
	_reset_decor_layout_btn.pressed.connect(_on_reset_decor_layout_pressed)
	_done_decor_layout_btn.pressed.connect(func() -> void: _exit_decor_edit_mode(true))
	_quests_btn.pressed.connect(_open_quests_popup)
	_close_quests_btn.pressed.connect(_close_quests_popup)
	_daily_quests_tab_btn.pressed.connect(func() -> void: _select_quests_tab("daily"))
	_milestones_tab_btn.pressed.connect(func() -> void: _select_quests_tab("milestones"))
	_watch_ad_bonus_btn.pressed.connect(_on_watch_ad_bonus_pressed)
	_close_merchant_btn.pressed.connect(_close_merchant_popup)
	_collection_btn.pressed.connect(_open_collection_popup)
	_close_collection_btn.pressed.connect(_close_collection_popup)
	_fish_tab_btn.pressed.connect(func() -> void: _select_collection_tab("fish"))
	_bosses_tab_btn.pressed.connect(func() -> void: _select_collection_tab("bosses"))
	_settings_btn.pressed.connect(_open_settings_popup)
	_close_settings_btn.pressed.connect(_close_settings_popup)
	_sound_toggle_btn.pressed.connect(_on_sound_toggle_pressed)
	_music_toggle_btn.pressed.connect(_on_music_toggle_pressed)
	_haptics_toggle_btn.pressed.connect(_on_haptics_toggle_pressed)
	_theme_lagoon_btn.pressed.connect(func() -> void: _on_theme_button_pressed("tropical_lagoon"))
	_theme_volcanic_btn.pressed.connect(func() -> void: _on_theme_button_pressed("volcanic_caldera"))
	_theme_abyss_btn.pressed.connect(func() -> void: _on_theme_button_pressed("deep_abyss"))
	_theme_atlantis_btn.pressed.connect(func() -> void: _on_theme_button_pressed("golden_atlantis"))
	GameState.theme_changed.connect(_on_theme_changed)
	_reset_btn.pressed.connect(_on_reset_requested)
	_cancel_reset_btn.pressed.connect(_on_reset_cancelled)
	_confirm_reset_btn.pressed.connect(_on_reset_confirmed)
	_close_inspect_btn.pressed.connect(_close_fish_inspect)
	_change_charm_btn.pressed.connect(_open_charm_picker)
	_close_charm_picker_btn.pressed.connect(_close_charm_picker)
	_inspect_charm_icon_canvas.draw.connect(_on_inspect_charm_icon_draw)
	_save_name_btn.pressed.connect(_on_save_fish_name_pressed)
	_rename_input.text_submitted.connect(func(_t: String) -> void: _on_save_fish_name_pressed())
	_favorite_lock_btn.pressed.connect(_on_favorite_lock_pressed)
	_release_btn.pressed.connect(_on_release_requested)
	_release_all_btn.pressed.connect(_on_release_all_requested)
	_cancel_release_btn.pressed.connect(_on_release_cancelled)
	_confirm_release_btn.pressed.connect(_on_release_confirmed)
	_inspect_backdrop.gui_input.connect(_on_inspect_backdrop_input)
	_train_hp_btn.pressed.connect(func() -> void: _on_train_stat_pressed("hp"))
	_train_atk_btn.pressed.connect(func() -> void: _on_train_stat_pressed("atk"))
	_train_def_btn.pressed.connect(func() -> void: _on_train_stat_pressed("def"))
	_shiny_training_popup.training_completed.connect(_on_shiny_training_completed)
	_close_boss_picker_btn.pressed.connect(_close_boss_challenge_popup)
	_prev_boss_btn.pressed.connect(func() -> void: _step_selected_boss(-1))
	_next_boss_btn.pressed.connect(func() -> void: _step_selected_boss(1))
	_latest_boss_btn.pressed.connect(_select_latest_boss)
	_launch_boss_btn.pressed.connect(_on_launch_selected_boss_pressed)
	_offline_popup.claimed.connect(_on_offline_claimed)
	_chest_popup.claimed.connect(_on_chest_claimed)


func _on_viewport_size_changed() -> void:
	_update_layout_metrics()
	_rebuild_seafloor_geometry()
	for child: Node in _fish_layer.get_children():
		if child.has_method("update_bounds"):
			child.call("update_bounds", _swim_bounds)
	if is_instance_valid(_active_boss) and _active_boss.has_method("update_bounds"):
		_active_boss.call("update_bounds", _sand_floor_y, 130.0, maxf(260.0, _viewport_size.x - 130.0), _water_surface_y + 70.0)
	if _celebration_active:
		_update_celebration_fish_layout()
	if _hatch_active:
		_update_hatch_babies_layout()


func _update_layout_metrics() -> void:
	_viewport_size = get_viewport_rect().size
	_water_surface_y = maxf(210.0, _viewport_size.y * 0.115)
	_sand_floor_y = _viewport_size.y - maxf(255.0, _viewport_size.y * 0.155)
	_swim_bounds = Rect2(
		64.0,
		_water_surface_y + 42.0,
		maxf(200.0, _viewport_size.x - 128.0),
		maxf(240.0, _sand_floor_y - _water_surface_y - 105.0)
	)
	if is_instance_valid(_boss_rhythm) and _boss_rhythm.has_method("update_layout"):
		_boss_rhythm.call("update_layout", _viewport_size, _water_surface_y, _sand_floor_y)


func _init_ambient_elements() -> void:
	_ambient_bubbles.clear()
	for i: int in range(18):
		_ambient_bubbles.append({
			"x": randf_range(0.05, 0.95),
			"y": randf_range(0.15, 0.92),
			"r": randf_range(3.5, 11.0),
			"speed": randf_range(22.0, 56.0),
			"phase": randf_range(0.0, TAU),
		})

	_pebbles.clear()
	var pebble_palette: Array[Color] = [
		Color(0.76, 0.67, 0.54, 1.0),
		Color(0.68, 0.6, 0.49, 1.0),
		Color(0.84, 0.76, 0.62, 1.0),
		Color(0.56, 0.58, 0.56, 1.0),
	]
	for i: int in range(26):
		_pebbles.append({
			"nx": randf_range(0.03, 0.97),
			"ny_offset": randf_range(16.0, 125.0),
			"rx": randf_range(14.0, 34.0),
			"ry": randf_range(8.0, 17.0),
			"color": pebble_palette[i % pebble_palette.size()],
			"poly": PackedVector2Array(),
		})
	_rebuild_seafloor_geometry()

	_volcano_bubbles.clear()
	for i: int in range(22):
		_volcano_bubbles.append({
			"progress": randf_range(0.0, 1.0),
			"speed": randf_range(0.22, 0.38),
			"r": randf_range(5.0, 13.5),
			"wobble_amp": randf_range(12.0, 34.0),
			"phase": randf_range(0.0, TAU),
		})

	_bio_motes.clear()
	var mote_colors: Array[Color] = [
		Color(0.26, 0.96, 1.0, 1.0),
		Color(0.76, 0.56, 1.0, 1.0),
		Color(0.42, 1.0, 0.82, 1.0),
		Color(1.0, 0.88, 0.48, 1.0),
	]
	for i: int in range(28):
		_bio_motes.append({
			"x": randf_range(0.04, 0.96),
			"y": randf_range(0.14, 0.84),
			"vx": randf_range(-0.012, 0.012),
			"vy": randf_range(-0.014, 0.008),
			"r": randf_range(2.2, 5.2),
			"phase": randf_range(0.0, TAU),
			"color": mote_colors[i % mote_colors.size()],
		})


func _rebuild_seafloor_geometry() -> void:
	## Precomputes static seafloor dune and pebble polygons once per viewport resize (0 trig/frame).
	var w: float = _viewport_size.x
	var h: float = _viewport_size.y
	var segs: int = 24

	_cached_back_dune = PackedVector2Array()
	_cached_back_dune.append(Vector2(0.0, h))
	for i: int in range(segs + 1):
		var t: float = float(i) / float(segs)
		_cached_back_dune.append(Vector2(t * w, _sand_floor_y - 26.0 + sin(t * PI * 2.4 + 0.5) * 26.0))
	_cached_back_dune.append(Vector2(w, h))

	_cached_front_dune = PackedVector2Array()
	_cached_front_dune.append(Vector2(0.0, h))
	for i: int in range(segs + 1):
		var t: float = float(i) / float(segs)
		_cached_front_dune.append(Vector2(t * w, _sand_floor_y + 6.0 + cos(t * PI * 2.0) * 20.0))
	_cached_front_dune.append(Vector2(w, h))

	for p: Dictionary in _pebbles:
		var px: float = float(p["nx"]) * w
		var py: float = _sand_floor_y + float(p["ny_offset"])
		var rx: float = float(p["rx"])
		var ry: float = float(p["ry"])
		var pts := PackedVector2Array()
		for k: int in range(12):
			var a: float = (TAU / 12.0) * float(k)
			pts.append(Vector2(px + cos(a) * rx, py + sin(a) * ry))
		p["poly"] = pts


func _setup_day_night_gradient() -> void:
	if _water_gradient == null:
		return
	var tex: GradientTexture2D = _water_gradient.texture as GradientTexture2D
	if tex != null and tex.gradient != null:
		var dup_tex: GradientTexture2D = tex.duplicate(true) as GradientTexture2D
		_water_gradient.texture = dup_tex
		_water_grad_res = dup_tex.gradient


func _update_day_night_cycle(delta: float) -> void:
	GameState.day_cycle_phase = fposmod(GameState.day_cycle_phase + delta / DAY_CYCLE_DURATION, 1.0)
	var elapsed_sec: float = GameState.day_cycle_phase * DAY_CYCLE_DURATION
	var phase_idx: int = clampi(int(floor(elapsed_sec / CYCLE_PHASE_SECONDS)), 0, 2)
	var in_phase_sec: float = elapsed_sec - float(phase_idx) * CYCLE_PHASE_SECONDS
	var blend_start: float = CYCLE_PHASE_SECONDS - CYCLE_BLEND_SECONDS

	# 3 five-minute phases: Day (5m) -> Sunset (5m) -> Bioluminescent Night (5m), themed by active Tank Theme!
	var active_theme: Dictionary = GameState.get_active_theme()
	var day_c: Array = active_theme.get("day_water", [
		Color(0.33, 0.83, 0.86, 1.0), Color(0.14, 0.56, 0.71, 1.0),
		Color(0.08, 0.33, 0.49, 1.0), Color(0.05, 0.20, 0.34, 1.0),
	])
	var sunset_c: Array = active_theme.get("sunset_water", [
		Color(0.95, 0.60, 0.42, 1.0), Color(0.68, 0.34, 0.50, 1.0),
		Color(0.27, 0.20, 0.44, 1.0), Color(0.11, 0.11, 0.26, 1.0),
	])
	var night_c: Array = active_theme.get("night_water", [
		Color(0.07, 0.17, 0.36, 1.0), Color(0.04, 0.11, 0.26, 1.0),
		Color(0.025, 0.065, 0.18, 1.0), Color(0.015, 0.035, 0.11, 1.0),
	])
	var dawn_c: Array = [
		(day_c[0] as Color).lerp(sunset_c[0] as Color, 0.45),
		(day_c[1] as Color).lerp(sunset_c[1] as Color, 0.35),
		(day_c[2] as Color).lerp(night_c[2] as Color, 0.25),
		(day_c[3] as Color).lerp(night_c[3] as Color, 0.25),
	]

	var from_pal: Array = day_c
	var to_pal: Array = day_c
	var blend_t: float = 0.0

	if phase_idx == 0:
		# Sunlit Day (5 min) -> smoothly blends to Sunset in final 28s
		if in_phase_sec < blend_start:
			from_pal = day_c
			to_pal = day_c
			blend_t = 0.0
			GameState.night_glow = 0.0
			_sunset_amount = 0.0
		else:
			var t: float = smoothstep(blend_start, CYCLE_PHASE_SECONDS, in_phase_sec)
			from_pal = day_c
			to_pal = sunset_c
			blend_t = t
			GameState.night_glow = t * 0.25
			_sunset_amount = t
	elif phase_idx == 1:
		# Golden Sunset (5 min) -> smoothly blends to Bioluminescent Night in final 28s
		if in_phase_sec < blend_start:
			from_pal = sunset_c
			to_pal = sunset_c
			blend_t = 0.0
			GameState.night_glow = 0.28
			_sunset_amount = 1.0
		else:
			var t: float = smoothstep(blend_start, CYCLE_PHASE_SECONDS, in_phase_sec)
			from_pal = sunset_c
			to_pal = night_c
			blend_t = t
			GameState.night_glow = lerpf(0.28, 1.0, t)
			_sunset_amount = 1.0 - t
	else:
		# Bioluminescent Night (5 min) -> smoothly transitions through Dawn back to Day in final 28s
		if in_phase_sec < blend_start:
			from_pal = night_c
			to_pal = night_c
			blend_t = 0.0
			GameState.night_glow = 1.0
			_sunset_amount = 0.0
		else:
			var t: float = smoothstep(blend_start, CYCLE_PHASE_SECONDS, in_phase_sec)
			if t < 0.5:
				var half_t: float = t * 2.0
				from_pal = night_c
				to_pal = dawn_c
				blend_t = half_t
				GameState.night_glow = lerpf(1.0, 0.25, half_t)
				_sunset_amount = half_t * 0.45
			else:
				var half_t: float = (t - 0.5) * 2.0
				from_pal = dawn_c
				to_pal = day_c
				blend_t = half_t
				GameState.night_glow = lerpf(0.25, 0.0, half_t)
				_sunset_amount = (1.0 - half_t) * 0.45

	var is_steady: bool = in_phase_sec < blend_start
	var steady_key: String = "%s_%d" % [GameState.active_theme_id, phase_idx] if is_steady else ""
	if not is_steady or steady_key != _last_grad_steady_key:
		_last_grad_steady_key = steady_key
		if _water_grad_res != null and _water_grad_res.get_point_count() >= 4:
			for i: int in range(4):
				_water_grad_res.set_color(i, from_pal[i].lerp(to_pal[i], blend_t))

	_refresh_day_night_label(phase_idx, in_phase_sec)


func _refresh_day_night_label(phase_idx: int, in_phase_sec: float) -> void:
	if _rate_label == null:
		return
	var remain_sec: int = maxi(0, int(ceil(CYCLE_PHASE_SECONDS - in_phase_sec)))
	var mins: int = int(floor(float(remain_sec) / 60.0))
	var secs: int = remain_sec % 60
	var phase_name: String = "Day" if phase_idx == 0 else ("Sunset" if phase_idx == 1 else "Night")
	var fish_cnt: int = GameState.owned_fish.size()
	var fish_cap: int = GameState.get_max_fish_capacity()
	var key: String = "%d_%d_%d_%d" % [phase_idx, remain_sec, fish_cnt, fish_cap]
	if key == _last_cycle_label_key:
		return
	_last_cycle_label_key = key
	_rate_label.text = "%s %d:%02d  •  %d/%d fish" % [
		phase_name, mins, secs, fish_cnt, fish_cap
	]
	var label_col: Color = Color(0.75, 0.94, 0.98, 0.96) if phase_idx == 0 else (
		Color(1.0, 0.84, 0.62, 0.98) if phase_idx == 1 else Color(0.74, 0.88, 1.0, 0.98)
	)
	_rate_label.add_theme_color_override("font_color", label_col)


func _spawn_existing_fish() -> void:
	for record: Dictionary in GameState.owned_fish:
		_spawn_fish_entity(record, false)


func _spawn_fish_entity(record: Dictionary, entrance_splash: bool) -> void:
	var species_id: String = str(record.get("species_id", "guppy"))
	var sp: FishSpecies = GameState.get_species(species_id)
	if sp == null:
		return

	var fish: Node2D = FISH_SCENE.instantiate() as Node2D
	_fish_layer.add_child(fish)

	if entrance_splash:
		fish.global_position = _find_spaced_spawn_pos(true)
		_spawn_ripple(fish.global_position, Color(0.78, 0.98, 1.0, 0.9), 74.0)
	else:
		fish.global_position = _find_spaced_spawn_pos(false)

	fish.call("configure", record, sp, _swim_bounds)
	fish.connect("ate_food", _on_fish_ate_food)
	fish.connect("took_damage", _on_fish_took_damage)
	fish.connect("died", _on_fish_died)
	fish.connect("revived_by_phoenix", _on_fish_revived_by_phoenix)
	fish.connect("shiny_downed", _on_fish_shiny_downed)
	fish.connect("shiny_revived", _on_fish_shiny_revived)
	fish.connect("ally_healed", _on_fish_ally_healed)
	fish.connect("bubble_shielded", _on_fish_bubble_shielded)
	fish.connect("critical_hit", _on_fish_critical_hit)
	fish.connect("thorns_reflected", _on_fish_thorns_reflected)
	fish.connect("dodged", _on_fish_dodged)
	fish.connect("petted", _on_fish_petted)
	fish.connect("combat_vfx_requested", _on_fish_combat_vfx)


func _find_spaced_spawn_pos(near_surface: bool) -> Vector2:
	var min_x: float = _swim_bounds.position.x + 90.0
	var max_x: float = _swim_bounds.end.x - 90.0
	var min_y: float = _water_surface_y + 46.0 if near_surface else _swim_bounds.position.y + 90.0
	var max_y: float = _water_surface_y + 120.0 if near_surface else _swim_bounds.end.y - 90.0

	var best_pos := Vector2(randf_range(min_x, max_x), randf_range(min_y, max_y))
	var best_clearance: float = -1.0

	for _attempt: int in range(14):
		var candidate := Vector2(randf_range(min_x, max_x), randf_range(min_y, max_y))
		var nearest: float = 99999.0
		for child: Node in _fish_layer.get_children():
			if child is Node2D and child.get("species") != null:
				nearest = minf(nearest, candidate.distance_to((child as Node2D).global_position))
		if nearest > best_clearance:
			best_clearance = nearest
			best_pos = candidate
			if best_clearance >= 220.0:
				break

	return best_pos


func _find_bubble_at(world_pos: Vector2) -> Node:
	var children: Array[Node] = _bubble_layer.get_children()
	# Check topmost coin/pearl bubbles first (skip jellyfish, merchant turtle & boss hazards sharing this layer)
	for i: int in range(children.size() - 1, -1, -1):
		var bubble: Node = children[i]
		if not bubble.is_in_group("bubble_drops"):
			continue
		if bubble.has_method("contains_point") and bool(bubble.call("contains_point", world_pos)):
			return bubble
	return null


func _find_fish_at(world_pos: Vector2) -> Node2D:
	var best_fish: Node2D = null
	var best_z: int = -999999
	for child: Node in _fish_layer.get_children():
		if not (child is Node2D):
			continue
		if child.has_method("contains_point") and bool(child.call("contains_point", world_pos)):
			var node_2d: Node2D = child as Node2D
			if node_2d.z_index >= best_z:
				best_z = node_2d.z_index
				best_fish = node_2d
	return best_fish


func _open_fish_inspect(fish: Node2D) -> void:
	if is_instance_valid(_active_boss):
		return
	if is_instance_valid(_inspected_fish) and _inspected_fish.has_method("set_selected"):
		_inspected_fish.call("set_selected", false)

	_close_shop_drawer()
	_close_settings_popup()
	_close_collection_popup()
	_close_quests_popup()

	_inspected_fish = fish
	if _inspected_fish.has_method("set_selected"):
		_inspected_fish.call("set_selected", true)

	_confirm_release_box.visible = false
	_release_btn.visible = true
	_release_all_btn.visible = true
	_pending_release_mode = "single"

	var snap: Dictionary = _inspected_fish.call("get_inspect_snapshot")
	var sp: FishSpecies = GameState.get_species(str(snap.get("species_id", "guppy")))
	_rename_input.text = str(snap.get("name", "Pebble"))
	for child: Node in _inspect_icon_slot.get_children():
		child.queue_free()
	if sp != null:
		_inspect_icon_slot.add_child(_build_fish_icon(sp, false, str(snap.get("color_variant", "classic"))))

	_refresh_fish_inspect_values()
	_inspect_opened_msec = Time.get_ticks_msec()
	_inspect_popup.visible = true
	AudioManager.play_ui_tap()


func _refresh_fish_inspect_values() -> void:
	if not is_instance_valid(_inspected_fish):
		return
	var snap: Dictionary = _inspected_fish.call("get_inspect_snapshot")
	var species_id: String = str(snap.get("species_id", "guppy"))
	var sp: FishSpecies = GameState.get_species(species_id)
	var stage: int = int(snap.get("stage", 0))
	var xp: int = int(snap.get("xp", 0))
	var fish_name: String = str(snap.get("name", "Fish"))
	var is_shiny: bool = bool(snap.get("is_shiny", false))
	var is_locked: bool = bool(snap.get("is_locked", false))
	var train_hp: int = int(snap.get("train_hp", 0))
	var train_atk: int = int(snap.get("train_atk", 0))
	var train_def: int = int(snap.get("train_def", 0))
	var is_mastered: bool = bool(snap.get("is_mastered", false))
	var sp_name: String = sp.display_name if sp else "Fish"

	var lock_prefix: String = "♥ " if is_locked else ""
	if is_mastered:
		_inspect_name_label.text = "%s★ %s [MASTERED]" % [lock_prefix, fish_name]
	else:
		_inspect_name_label.text = "%s%s%s" % [lock_prefix, "★ " if is_shiny else "", fish_name]
	_inspect_name_label.add_theme_color_override("font_color", Color(0.74, 0.5, 0.04, 1.0) if is_shiny else Color(0.11, 0.29, 0.39, 1.0))
	_favorite_lock_btn.text = "♥ Locked" if is_locked else "♡ Lock"
	if is_locked:
		_style_pill_button(_favorite_lock_btn, Color(0.86, 0.54, 0.12, 1.0), Color(1.0, 0.99, 0.94, 1.0))
	else:
		_style_pill_button(_favorite_lock_btn, Color(0.32, 0.48, 0.58, 1.0), Color(0.96, 0.98, 1.0, 1.0))
	var var_id: String = str(snap.get("color_variant", "rainbow" if is_shiny else "classic"))
	var var_data: Dictionary = GameState.get_fish_color_variant(var_id)
	var var_name: String = str(var_data.get("name", "Classic"))
	var var_rarity: String = str(var_data.get("rarity", "Common"))
	if is_shiny:
		if is_mastered and var_id != "rainbow":
			_inspect_species_label.text = "Mastered %s • %s • %s" % [
				sp_name,
				var_name,
				GameState.get_stage_name(stage),
			]
		else:
			_inspect_species_label.text = "%s%s • %s" % [
				"Mastered Rainbow " if is_mastered else "Rainbow ",
				sp_name,
				GameState.get_stage_name(stage),
			]
	else:
		var rare_tag: String = (" (%s)" % var_rarity) if var_rarity in ["Rare", "Epic"] else ""
		_inspect_species_label.text = "%s  •  %s%s Morph  •  %s" % [
			sp_name,
			var_name,
			rare_tag,
			GameState.get_stage_name(stage),
		]

	if stage >= 2 or sp == null:
		_inspect_growth_label.text = "Adult — Max Growth (2x Combat Power!)"
		_inspect_growth_bar.max_value = 1.0
		_inspect_growth_bar.value = 1.0
	elif stage == 0:
		var need: int = maxi(1, sp.xp_to_juvenile)
		_inspect_growth_label.text = "Growth: Fry → Juvenile  (%d / %d XP)" % [mini(xp, need), need]
		_inspect_growth_bar.max_value = float(need)
		_inspect_growth_bar.value = float(mini(xp, need))
	else:
		var prev: int = sp.xp_to_juvenile
		var need: int = maxi(1, sp.xp_to_adult - prev)
		var prog: int = clampi(xp - prev, 0, need)
		_inspect_growth_label.text = "Growth: Juvenile → Adult  (%d / %d XP)" % [prog, need]
		_inspect_growth_bar.max_value = float(need)
		_inspect_growth_bar.value = float(prog)

	var hp_tag: String = "HP (+%d%%)" % GameState.get_shiny_train_bonus_percent(train_hp) if (is_shiny and train_hp > 0) else "HP"
	var atk_tag: String = "ATK (+%d%%)" % GameState.get_shiny_train_bonus_percent(train_atk) if (is_shiny and train_atk > 0) else "ATK"
	var def_tag: String = "DEF (+%d%%)" % GameState.get_shiny_train_bonus_percent(train_def) if (is_shiny and train_def > 0) else "DEF"
	_inspect_hp_label.text = "%s\n%d / %d" % [hp_tag, int(snap.get("current_hp", 0)), int(snap.get("max_hp", 1))]
	_inspect_atk_label.text = "%s\n%d" % [atk_tag, int(snap.get("atk", 0))]
	_inspect_def_label.text = "%s\n%d" % [def_tag, int(snap.get("def", 0))]

	var role: Dictionary = GameState.get_species_role(species_id)
	_inspect_role_title.text = "Role: %s" % str(role.get("role_name", "Reef Swimmer"))
	_inspect_role_desc.text = str(role.get("desc", "Balanced reef fighter."))

	var q_id: String = str(snap.get("quirk", "daredevil"))
	var q_data: Dictionary = GameState.get_fish_quirk(q_id)
	var b_xp: int = int(snap.get("bond_xp", 0))
	var b_lvl: int = GameState.get_bond_level(b_xp)
	var b_pct: int = int(round((GameState.get_bond_stat_multiplier(b_xp) - 1.0) * 100.0))
	var b_bonus: String = " (+%d%% Stats)" % b_pct if b_pct > 0 else ""
	_inspect_bond_title.text = "Quirk: %s  •  Bond %s Lv.%d%s" % [
		str(q_data.get("name", "Daredevil")),
		GameState.get_bond_hearts_text(b_xp),
		b_lvl,
		b_bonus,
	]
	_inspect_bond_desc.text = "%s  •  Drag finger in tank to play & pet!" % str(q_data.get("short", ""))
	_inspect_bond_bar.max_value = float(GameState.MAX_BOND_XP)
	_inspect_bond_bar.value = float(b_xp)

	var eq_charm_id: String = str(snap.get("charm_id", ""))
	var eq_charm: Dictionary = GameState.get_charm(eq_charm_id) if eq_charm_id != "" else {}
	if not eq_charm.is_empty():
		_inspect_charm_title.text = "Reef Charm: %s (%s)" % [str(eq_charm["name"]), str(eq_charm["rarity"])]
		_inspect_charm_desc.text = str(eq_charm["summary"])
		_change_charm_btn.text = "Change"
	else:
		var total_owned_charms: int = 0
		for v: Variant in GameState.owned_charms.values():
			total_owned_charms += int(v)
		_inspect_charm_title.text = "Reef Charm: None"
		_inspect_charm_desc.text = "Tap Equip to assign one of your %d collected boss charms!" % total_owned_charms if total_owned_charms > 0 else "Defeat reef bosses to loot their unique Reef Charms!"
		_change_charm_btn.text = "Equip"
	_inspect_charm_icon_canvas.queue_redraw()

	# Rainbow Training Dojo panel (exclusive to Rainbow fish)
	_shiny_train_panel.visible = is_shiny
	if is_shiny:
		var max_lv: int = GameState.MAX_SHINY_TRAIN_LEVEL
		if is_mastered:
			_train_header_label.text = "★ MASTERED RAINBOW — 2x STATS & IMMORTAL!"
			_train_sub_label.text = "2x HP/ATK/DEF • Immortal Revive • Change color anytime!"
			_train_buttons_row.visible = false
			if _change_color_btn != null:
				_change_color_btn.visible = true
				_change_color_btn.disabled = false
				var col_prog: Dictionary = GameState.get_species_variant_progress(species_id)
				_change_color_btn.text = "★ Change Color  (Active: %s • %d/%d)" % [
					var_name,
					int(col_prog.get("found", 1)),
					int(col_prog.get("total", 9)),
				]
		else:
			_train_header_label.text = "★ Rainbow Training Dojo  (HP %d/%d • ATK %d/%d • DEF %d/%d)" % [train_hp, max_lv, train_atk, max_lv, train_def, max_lv]
			_train_sub_label.text = "Play 3 stat minigames! Reach 3/3 in all 3 for 2x Stats, Immortal Revive & Color Swap!"
			_train_buttons_row.visible = true
			if _change_color_btn != null:
				_change_color_btn.visible = false
			var in_battle: bool = is_instance_valid(_active_boss)
			_train_hp_btn.text = "HP ★ MAX\n(2x)" if train_hp >= max_lv else "Train HP\n%d/%d" % [train_hp, max_lv]
			_train_hp_btn.disabled = in_battle or train_hp >= max_lv
			_train_atk_btn.text = "ATK ★ MAX\n(2x)" if train_atk >= max_lv else "Train ATK\n%d/%d" % [train_atk, max_lv]
			_train_atk_btn.disabled = in_battle or train_atk >= max_lv
			_train_def_btn.text = "DEF ★ MAX\n(2x)" if train_def >= max_lv else "Train DEF\n%d/%d" % [train_def, max_lv]
			_train_def_btn.disabled = in_battle or train_def >= max_lv

	var refund: int = GameState.get_fish_release_refund(species_id, stage, is_shiny, var_id)
	var all_preview: Dictionary = GameState.get_release_all_preview()
	var all_count: int = int(all_preview.get("count", 0))
	var protected_skipped: int = int(all_preview.get("protected_skipped", 0))
	var all_refund: int = int(all_preview.get("refund", 0))
	var can_release_all: bool = bool(all_preview.get("can_release", false))
	var can_release_one: bool = (not is_locked) and (GameState.owned_fish.size() > 1 or (GameState.coins + refund >= 30))

	if is_instance_valid(_active_boss):
		_release_btn.text = "Cannot Release in Battle"
		_release_btn.disabled = true
		_release_all_btn.text = "Cannot Release in Battle"
		_release_all_btn.disabled = true
	else:
		if is_locked:
			_release_btn.text = "♥ Locked Favorite (Unlock to Release)"
			_release_btn.disabled = true
		elif can_release_one:
			if is_shiny:
				_release_btn.text = "Release ★ Rainbow (+%s Coins)" % GameState.format_coins(refund)
			else:
				_release_btn.text = "Release to Ocean (+%s Coins)" % GameState.format_coins(refund)
			_release_btn.disabled = false
		else:
			_release_btn.text = "Last Fish in Tank"
			_release_btn.disabled = true

		if can_release_all and (all_count > 1 or (all_count == 1 and (is_shiny or is_locked))):
			if protected_skipped > 0:
				_release_all_btn.text = "Release %d Normal (+%s • Keeps %d Safe)" % [all_count, GameState.format_coins(all_refund), protected_skipped]
			else:
				_release_all_btn.text = "Release All %d Fish (+%s Coins)" % [all_count, GameState.format_coins(all_refund)]
			_release_all_btn.disabled = false
		elif all_count == 0 and protected_skipped > 0:
			_release_all_btn.text = "All Fish Protected (Rainbow / Locked)"
			_release_all_btn.disabled = true
		else:
			_release_all_btn.text = "Release All Fish"
			_release_all_btn.disabled = true

	if _pending_release_mode == "all":
		if protected_skipped > 0:
			_confirm_release_label.text = "Release %d normal fish for +%s Coins? (%d Rainbow/Locked fish will be kept safe!)" % [all_count, GameState.format_coins(all_refund), protected_skipped]
		else:
			_confirm_release_label.text = "Release ALL %d fish in your tank back to the ocean for +%s Coins?" % [all_count, GameState.format_coins(all_refund)]
	else:
		if is_shiny:
			_confirm_release_label.text = "Release ★ Rainbow %s back to the ocean for +%s Coins?" % [fish_name, GameState.format_coins(refund)]
		else:
			_confirm_release_label.text = "Release %s back to the ocean for +%s Coins?" % [fish_name, GameState.format_coins(refund)]


func _close_fish_inspect() -> void:
	if is_instance_valid(_inspected_fish) and _inspected_fish.has_method("set_selected"):
		_inspected_fish.call("set_selected", false)
	_inspected_fish = null
	if _inspect_popup.visible:
		AudioManager.play_ui_tap()
	_inspect_popup.visible = false
	_charm_picker_popup.visible = false
	if _color_picker_popup != null:
		_color_picker_popup.visible = false
	_confirm_release_box.visible = false
	_release_btn.visible = true
	_release_all_btn.visible = true
	_pending_release_mode = "single"


func _open_charm_picker() -> void:
	if is_instance_valid(_active_boss) or not is_instance_valid(_inspected_fish):
		return
	AudioManager.play_ui_tap()
	_refresh_charm_picker_ui()
	_charm_picker_popup.visible = true


func _close_charm_picker() -> void:
	if _charm_picker_popup.visible:
		AudioManager.play_ui_tap()
	_charm_picker_popup.visible = false


func _build_update_popup() -> void:
	var modal_layer: CanvasLayer = $ModalLayer
	_update_popup = Control.new()
	_update_popup.name = "UpdatePopup"
	_update_popup.visible = false
	_update_popup.set_anchors_preset(Control.PRESET_FULL_RECT)
	_update_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_layer.add_child(_update_popup)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.03, 0.10, 0.18, 0.80)
	_update_popup.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_update_popup.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(860, 0)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.99, 0.96, 0.89, 0.99)
	card_style.border_color = Color(0.18, 0.66, 0.78, 1.0)
	card_style.set_border_width_all(5)
	card_style.set_corner_radius_all(34)
	card_style.shadow_color = Color(0.02, 0.08, 0.14, 0.42)
	card_style.shadow_size = 24
	card_style.set_content_margin_all(34)
	card.add_theme_stylebox_override("panel", card_style)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	card.add_child(vbox)

	# Top App Icon Medallion
	var icon_center := CenterContainer.new()
	vbox.add_child(icon_center)
	var icon_frame := PanelContainer.new()
	icon_frame.custom_minimum_size = Vector2(138, 138)
	var icon_style := StyleBoxFlat.new()
	icon_style.bg_color = Color(0.06, 0.24, 0.38, 1.0)
	icon_style.border_color = Color(1.0, 0.82, 0.28, 1.0)
	icon_style.set_border_width_all(4)
	icon_style.set_corner_radius_all(30)
	icon_style.set_content_margin_all(8)
	icon_frame.add_theme_stylebox_override("panel", icon_style)
	icon_center.add_child(icon_frame)

	var icon_rect := TextureRect.new()
	icon_rect.custom_minimum_size = Vector2(118, 118)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists("res://icon_192.png"):
		icon_rect.texture = load("res://icon_192.png") as Texture2D
	icon_frame.add_child(icon_rect)

	_update_title_lbl = Label.new()
	_update_title_lbl.text = "Update Available!"
	_update_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_update_title_lbl.add_theme_font_size_override("font_size", 42)
	_update_title_lbl.add_theme_color_override("font_color", Color(0.09, 0.26, 0.38, 1.0))
	vbox.add_child(_update_title_lbl)

	# Version Transition Pill (v1.0.0 -> v1.1.0)
	var ver_center := CenterContainer.new()
	vbox.add_child(ver_center)
	var ver_pill := PanelContainer.new()
	var ver_style := StyleBoxFlat.new()
	ver_style.bg_color = Color(0.10, 0.42, 0.54, 1.0)
	ver_style.border_color = Color(1.0, 0.86, 0.34, 1.0)
	ver_style.set_border_width_all(3)
	ver_style.set_corner_radius_all(18)
	ver_style.content_margin_left = 22
	ver_style.content_margin_right = 22
	ver_style.content_margin_top = 8
	ver_style.content_margin_bottom = 8
	ver_pill.add_theme_stylebox_override("panel", ver_style)
	ver_center.add_child(ver_pill)

	_update_version_lbl = Label.new()
	_update_version_lbl.text = "v1.0.0  →  v1.1.0"
	_update_version_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_update_version_lbl.add_theme_font_size_override("font_size", 24)
	_update_version_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.68, 1.0))
	ver_pill.add_child(_update_version_lbl)

	_update_msg_lbl = Label.new()
	_update_msg_lbl.text = "A new version of Fish Battle Reef is available on Google Play!"
	_update_msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_update_msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_update_msg_lbl.add_theme_font_size_override("font_size", 23)
	_update_msg_lbl.add_theme_color_override("font_color", Color(0.24, 0.36, 0.44, 1.0))
	vbox.add_child(_update_msg_lbl)

	# Scrollable "What's New" Release Notes Box
	var notes_panel := PanelContainer.new()
	notes_panel.custom_minimum_size = Vector2(0, 260)
	var notes_style := StyleBoxFlat.new()
	notes_style.bg_color = Color(0.94, 0.90, 0.80, 1.0)
	notes_style.border_color = Color(0.76, 0.69, 0.56, 0.90)
	notes_style.set_border_width_all(2)
	notes_style.set_corner_radius_all(20)
	notes_style.set_content_margin_all(18)
	notes_panel.add_theme_stylebox_override("panel", notes_style)
	vbox.add_child(notes_panel)

	var notes_vbox := VBoxContainer.new()
	notes_vbox.add_theme_constant_override("separation", 8)
	notes_panel.add_child(notes_vbox)

	var whats_new_hdr := Label.new()
	whats_new_hdr.text = "★ What's New"
	whats_new_hdr.add_theme_font_size_override("font_size", 23)
	whats_new_hdr.add_theme_color_override("font_color", Color(0.14, 0.42, 0.52, 1.0))
	notes_vbox.add_child(whats_new_hdr)

	var notes_scroll := ScrollContainer.new()
	notes_scroll.set_script(TOUCH_SCROLL_SCRIPT)
	notes_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	notes_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	notes_vbox.add_child(notes_scroll)

	_update_notes_lbl = Label.new()
	_update_notes_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_update_notes_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_update_notes_lbl.add_theme_font_size_override("font_size", 21)
	_update_notes_lbl.add_theme_color_override("font_color", Color(0.20, 0.30, 0.38, 1.0))
	notes_scroll.add_child(_update_notes_lbl)

	# Action Buttons
	_update_now_btn = Button.new()
	_update_now_btn.custom_minimum_size = Vector2(0, 88)
	_update_now_btn.text = "Update on Google Play"
	_update_now_btn.add_theme_font_size_override("font_size", 29)
	_style_pill_button(_update_now_btn, Color(0.14, 0.68, 0.48, 1.0), Color(1.0, 0.99, 0.96, 1.0))
	_update_now_btn.pressed.connect(_on_update_now_pressed)
	vbox.add_child(_update_now_btn)

	_update_later_btn = Button.new()
	_update_later_btn.custom_minimum_size = Vector2(0, 68)
	_update_later_btn.text = "Later"
	_update_later_btn.add_theme_font_size_override("font_size", 24)
	_style_pill_button(_update_later_btn, Color(0.74, 0.72, 0.66, 0.95), Color(0.22, 0.30, 0.36, 1.0))
	_update_later_btn.pressed.connect(_on_update_later_pressed)
	vbox.add_child(_update_later_btn)


func _on_update_available(version_info: Dictionary) -> void:
	if _update_dismissed_session and not bool(version_info.get("resolved_force_update", false)):
		return
	_pending_update_info = version_info.duplicate(true)
	_try_show_pending_update_popup()


func _try_show_pending_update_popup() -> void:
	if _pending_update_info.is_empty() or _update_popup == null or _update_popup.visible:
		return
	if is_instance_valid(_active_boss) or _hatch_active or _celebration_active or _boss_victory_active or _offline_popup.visible:
		return
	_show_update_popup(_pending_update_info)
	_pending_update_info.clear()


func _show_update_popup(version_info: Dictionary) -> void:
	if _update_popup == null:
		return
	var title_txt: String = str(version_info.get("title", "Update Available!")).strip_edges()
	if title_txt.is_empty() or title_txt == "UPDATE AVAILABLE":
		title_txt = "Update Available!"
	var remote_ver: String = str(version_info.get("latest_version", "")).strip_edges()
	var msg_txt: String = str(version_info.get("message", "A new version of Fish Battle Reef is available on Google Play!")).strip_edges()
	var notes_txt: String = str(version_info.get("release_notes", "• Performance improvements and new reef content!")).strip_edges()
	var force_upd: bool = bool(version_info.get("resolved_force_update", bool(version_info.get("force_update", false))))
	var upd_mgr: Node = get_node_or_null("/root/UpdateManager")
	var local_ver: String = str(upd_mgr.get("CURRENT_VERSION_NAME")) if upd_mgr != null else "1.0.0"

	_update_title_lbl.text = title_txt
	_update_version_lbl.text = "v%s  →  v%s" % [local_ver, remote_ver if remote_ver != "" else "New"]
	_update_msg_lbl.text = msg_txt
	_update_notes_lbl.text = notes_txt
	_update_later_btn.visible = not force_upd
	_update_popup.visible = true
	AudioManager.play_ui_tap()


func _on_update_now_pressed() -> void:
	AudioManager.play_purchase()
	var upd_mgr: Node = get_node_or_null("/root/UpdateManager")
	if upd_mgr != null:
		upd_mgr.call("open_store_page")


func _on_update_later_pressed() -> void:
	AudioManager.play_ui_tap()
	_update_dismissed_session = true
	if _update_popup != null:
		_update_popup.visible = false


func _build_color_picker_popup() -> void:
	# 1. Inject the Mastered Rainbow "Change Color" button into FishInspect's ShinyTrainPanel
	var train_vbox: VBoxContainer = _train_buttons_row.get_parent() as VBoxContainer
	if train_vbox != null:
		var color_btn := Button.new()
		color_btn.name = "ChangeColorButton"
		color_btn.custom_minimum_size = Vector2(0, 68)
		color_btn.add_theme_font_size_override("font_size", 24)
		color_btn.clip_text = true
		color_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		color_btn.text = "★ Change Color"
		color_btn.visible = false
		_style_pill_button(color_btn, Color(0.56, 0.28, 0.78, 1.0), Color(1.0, 0.99, 0.96, 1.0))
		color_btn.pressed.connect(_open_color_picker)
		train_vbox.add_child(color_btn)
		_change_color_btn = color_btn

	# 2. Build the dedicated Mastered Color Switcher modal inside ModalLayer
	var modal_layer: Node = $ModalLayer
	var root_ctrl := Control.new()
	root_ctrl.name = "ColorPickerPopup"
	root_ctrl.visible = false
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.add_child(root_ctrl)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.03, 0.10, 0.18, 0.76)
	backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT):
			_close_color_picker()
	)
	root_ctrl.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(880, 960)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.98, 0.96, 0.91, 1.0)
	card_style.border_color = Color(0.76, 0.44, 0.92, 1.0)
	card_style.set_border_width_all(5)
	card_style.set_corner_radius_all(32)
	card_style.set_content_margin_all(28)
	card.add_theme_stylebox_override("panel", card_style)
	center.add_child(card)

	var outer_vbox := VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 16)
	card.add_child(outer_vbox)

	var header := HBoxContainer.new()
	outer_vbox.add_child(header)

	var title_vbox := VBoxContainer.new()
	title_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vbox.add_theme_constant_override("separation", 4)
	header.add_child(title_vbox)

	var title_lbl := Label.new()
	title_lbl.text = "★ Mastered Color Switcher"
	title_lbl.add_theme_font_size_override("font_size", 36)
	title_lbl.add_theme_color_override("font_color", Color(0.42, 0.16, 0.58, 1.0))
	title_vbox.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "Choose any color unlocked in your Collection! Keeps 2x stats & Golden Crown."
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.add_theme_font_size_override("font_size", 20)
	sub_lbl.add_theme_color_override("font_color", Color(0.28, 0.40, 0.48, 1.0))
	title_vbox.add_child(sub_lbl)

	var close_btn := Button.new()
	close_btn.text = "Done"
	close_btn.custom_minimum_size = Vector2(124, 62)
	close_btn.add_theme_font_size_override("font_size", 24)
	_style_pill_button(close_btn, Color(0.24, 0.46, 0.56, 1.0), Color(1.0, 0.99, 0.96, 1.0))
	close_btn.pressed.connect(_close_color_picker)
	header.add_child(close_btn)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	outer_vbox.add_child(grid)

	_color_picker_popup = root_ctrl
	_color_picker_title = title_lbl
	_color_picker_sub = sub_lbl
	_color_picker_grid = grid


func _open_color_picker() -> void:
	if not is_instance_valid(_inspected_fish) or _color_picker_popup == null:
		return
	var snap: Dictionary = _inspected_fish.call("get_inspect_snapshot")
	if not bool(snap.get("is_mastered", false)):
		return
	AudioManager.play_ui_tap()
	_refresh_color_picker_ui()
	_color_picker_popup.visible = true


func _close_color_picker() -> void:
	if _color_picker_popup != null and _color_picker_popup.visible:
		AudioManager.play_ui_tap()
		_color_picker_popup.visible = false


func _refresh_color_picker_ui() -> void:
	if _color_picker_grid == null or not is_instance_valid(_inspected_fish):
		return
	for child: Node in _color_picker_grid.get_children():
		child.queue_free()

	var snap: Dictionary = _inspected_fish.call("get_inspect_snapshot")
	var sid: String = str(snap.get("species_id", "guppy"))
	var fish_name: String = str(snap.get("name", "Rainbow"))
	var active_var: String = str(snap.get("color_variant", "rainbow"))
	var sp: FishSpecies = GameState.get_species(sid)
	var sp_name: String = sp.display_name if sp != null else "Fish"
	var prog: Dictionary = GameState.get_species_variant_progress(sid)

	_color_picker_title.text = "★ %s's Colors" % fish_name
	_color_picker_sub.text = "%s Collection (%d/%d unlocked) • Keeps 2x Stats & Golden Crown!" % [
		sp_name,
		int(prog.get("found", 1)),
		int(prog.get("total", 9)),
	]

	for v: Dictionary in GameState.get_all_collectible_color_variants():
		var vid: String = str(v.get("id", "classic"))
		var vname: String = str(v.get("name", "Classic"))
		var v_rarity: String = str(v.get("rarity", "Common"))
		var is_rb: bool = vid == "rainbow"
		var unlocked: bool = is_rb or GameState.is_species_variant_discovered(sid, vid)
		var is_active: bool = vid == active_var
		var badge_col: Color = v.get("badge_color", Color(0.28, 0.56, 0.66, 1.0))

		var tile_btn := Button.new()
		tile_btn.custom_minimum_size = Vector2(252, 240)
		tile_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile_btn.disabled = not unlocked
		tile_btn.text = ""

		var sb := StyleBoxFlat.new()
		if is_active:
			sb.bg_color = Color(1.0, 0.96, 0.82, 1.0)
			sb.border_color = Color(0.94, 0.66, 0.10, 1.0)
			sb.set_border_width_all(5)
		elif unlocked:
			sb.bg_color = Color(0.99, 0.98, 0.95, 1.0)
			sb.border_color = badge_col
			sb.set_border_width_all(3)
		else:
			sb.bg_color = Color(0.84, 0.87, 0.88, 0.72)
			sb.border_color = Color(0.58, 0.66, 0.70, 0.55)
			sb.set_border_width_all(2)
		sb.set_corner_radius_all(22)
		sb.set_content_margin_all(12)
		var sb_hover := sb.duplicate() as StyleBoxFlat
		sb_hover.bg_color = sb.bg_color.lightened(0.04)
		var sb_pressed := sb.duplicate() as StyleBoxFlat
		sb_pressed.bg_color = sb.bg_color.darkened(0.05)
		tile_btn.add_theme_stylebox_override("normal", sb)
		tile_btn.add_theme_stylebox_override("hover", sb_hover)
		tile_btn.add_theme_stylebox_override("pressed", sb_pressed)
		tile_btn.add_theme_stylebox_override("disabled", sb)

		var vbox := VBoxContainer.new()
		vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_theme_constant_override("separation", 6)
		tile_btn.add_child(vbox)

		var art_box := PanelContainer.new()
		art_box.custom_minimum_size = Vector2(180, 118)
		art_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		art_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var art_sb := StyleBoxFlat.new()
		art_sb.bg_color = Color(0.07, 0.22, 0.34, 0.96) if unlocked else Color(0.14, 0.20, 0.26, 0.85)
		art_sb.border_color = Color(1.0, 0.84, 0.32, 0.92) if is_active else Color(0.45, 0.78, 0.86, 0.45)
		art_sb.set_border_width_all(2)
		art_sb.set_corner_radius_all(16)
		art_sb.set_content_margin_all(8)
		art_box.add_theme_stylebox_override("panel", art_sb)
		vbox.add_child(art_box)

		if sp != null and sp.custom_texture != null:
			var tex_rect := TextureRect.new()
			tex_rect.texture = sp.custom_texture
			tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if not unlocked:
				tex_rect.modulate = Color(0.05, 0.14, 0.22, 0.90)
			elif vid != "classic":
				tex_rect.material = _create_fish_variant_material(vid)
			art_box.add_child(tex_rect)

		var name_lbl := Label.new()
		name_lbl.text = ("★ " + vname) if is_rb else vname
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.add_theme_font_size_override("font_size", 22)
		name_lbl.add_theme_color_override("font_color", Color(0.62, 0.18, 0.62, 1.0) if (is_rb and unlocked) else (Color(0.11, 0.29, 0.39, 1.0) if unlocked else Color(0.40, 0.48, 0.52, 1.0)))
		vbox.add_child(name_lbl)

		var tag_lbl := Label.new()
		tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_lbl.add_theme_font_size_override("font_size", 18)
		if is_active:
			tag_lbl.text = "✓ Active"
			tag_lbl.add_theme_color_override("font_color", Color(0.76, 0.48, 0.04, 1.0))
		elif unlocked:
			tag_lbl.text = v_rarity
			tag_lbl.add_theme_color_override("font_color", badge_col)
		else:
			tag_lbl.text = "Locked • Collect"
			tag_lbl.add_theme_color_override("font_color", Color(0.46, 0.52, 0.56, 1.0))
		vbox.add_child(tag_lbl)

		if unlocked:
			var picked_vid: String = vid
			tile_btn.pressed.connect(func() -> void: _on_select_mastered_color(picked_vid))
		_color_picker_grid.add_child(tile_btn)


func _on_select_mastered_color(variant_id: String) -> void:
	if not is_instance_valid(_inspected_fish):
		return
	var snap: Dictionary = _inspected_fish.call("get_inspect_snapshot")
	var fish_uid: String = str(snap.get("uid", ""))
	var fish_name: String = str(snap.get("name", "Rainbow"))
	var res: Dictionary = GameState.set_mastered_rainbow_color(fish_uid, variant_id)
	if bool(res.get("ok", false)):
		if _inspected_fish.has_method("apply_color_variant_update"):
			_inspected_fish.call("apply_color_variant_update", variant_id)
		var v_name: String = str(GameState.get_fish_color_variant(variant_id).get("name", "Rainbow"))
		AudioManager.play_bubble_pop(true)
		AudioManager.play_haptic_light()
		_spawn_ripple(_inspected_fish.global_position, GameState.get_fish_color_variant(variant_id).get("badge_color", Color(1.0, 0.88, 0.36, 1.0)), 72.0)
		_show_toast("★ Changed %s's color to %s!" % [fish_name, v_name])
		var sp_refresh: FishSpecies = GameState.get_species(str(snap.get("species_id", "guppy")))
		if sp_refresh != null:
			for icon_child: Node in _inspect_icon_slot.get_children():
				_inspect_icon_slot.remove_child(icon_child)
				icon_child.queue_free()
			_inspect_icon_slot.add_child(_build_fish_icon(sp_refresh, false, variant_id))
		_refresh_fish_inspect_values()
		_refresh_color_picker_ui()
	else:
		_show_toast(str(res.get("error", "Cannot change color.")))


func _get_charm_tex(charm_style: String) -> Texture2D:
	if _charm_textures.has(charm_style):
		return _charm_textures[charm_style] as Texture2D
	var path: String = "res://assets/sprites/charms/charm_%s.png" % charm_style
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_charm_textures[charm_style] = tex
	return tex


func _on_inspect_charm_icon_draw() -> void:
	if not is_instance_valid(_inspected_fish):
		return
	var snap: Dictionary = _inspected_fish.call("get_inspect_snapshot")
	var cid: String = str(snap.get("charm_id", ""))
	if cid == "":
		var c: Vector2 = _inspect_charm_icon_canvas.size * 0.5
		_inspect_charm_icon_canvas.draw_arc(c, 22.0, 0.0, TAU, 24, Color(0.56, 0.72, 0.80, 0.55), 3.0, true)
		_inspect_charm_icon_canvas.draw_line(c + Vector2(-9.0, 0.0), c + Vector2(9.0, 0.0), Color(0.68, 0.84, 0.90, 0.70), 3.0, true)
		_inspect_charm_icon_canvas.draw_line(c + Vector2(0.0, -9.0), c + Vector2(0.0, 9.0), Color(0.68, 0.84, 0.90, 0.70), 3.0, true)
		return
	var charm: Dictionary = GameState.get_charm(cid)
	if not charm.is_empty():
		_draw_charm_icon(_inspect_charm_icon_canvas, charm, false)


func _refresh_charm_picker_ui() -> void:
	for child: Node in _charm_list.get_children():
		child.queue_free()
	if not is_instance_valid(_inspected_fish):
		return

	var snap: Dictionary = _inspected_fish.call("get_inspect_snapshot")
	var fish_uid: String = str(snap.get("uid", ""))
	var cur_charm_id: String = str(snap.get("charm_id", ""))

	# Optional Unequip button at top if fish currently wears a charm
	if cur_charm_id != "":
		var unequip_btn := Button.new()
		unequip_btn.custom_minimum_size = Vector2(0, 72)
		unequip_btn.add_theme_font_size_override("font_size", 24)
		unequip_btn.text = "Unequip Current Reef Charm"
		_style_pill_button(unequip_btn, Color(0.76, 0.34, 0.24, 1.0), Color(1.0, 0.98, 0.96, 1.0))
		unequip_btn.pressed.connect(func() -> void: _on_select_charm(""))
		_charm_list.add_child(unequip_btn)

	# Sort owned charms first, then locked undiscovered boss charms
	var owned_list: Array[Dictionary] = []
	var locked_list: Array[Dictionary] = []
	for c: Dictionary in GameState.CHARM_CATALOG:
		if GameState.get_charm_owned_count(str(c["id"])) > 0:
			owned_list.append(c)
		else:
			locked_list.append(c)

	for c: Dictionary in owned_list:
		_charm_list.add_child(_build_charm_picker_row(c, fish_uid, cur_charm_id, false))
	for c: Dictionary in locked_list:
		_charm_list.add_child(_build_charm_picker_row(c, fish_uid, cur_charm_id, true))

	if _charm_scroll.has_method("apply_touch_filters"):
		_charm_scroll.call_deferred("apply_touch_filters")


func _build_charm_picker_row(charm: Dictionary, fish_uid: String, cur_charm_id: String, locked: bool) -> PanelContainer:
	var cid: String = str(charm.get("id", ""))
	var rarity: String = str(charm.get("rarity", "Rare"))
	var owned_cnt: int = GameState.get_charm_owned_count(cid)
	var avail_cnt: int = GameState.get_charm_available_count(cid)
	var is_equipped_here: bool = (cid == cur_charm_id)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	if locked:
		sb.bg_color = Color(0.86, 0.84, 0.78, 0.72)
		sb.border_color = Color(0.52, 0.58, 0.62, 0.55)
	elif is_equipped_here:
		sb.bg_color = Color(0.99, 0.96, 0.84, 1.0)
		sb.border_color = Color(0.92, 0.66, 0.14, 0.96)
	else:
		sb.bg_color = Color(0.99, 0.97, 0.92, 0.98)
		sb.border_color = _get_rarity_border_color(rarity)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(20)
	sb.set_content_margin_all(14)
	card.add_theme_stylebox_override("panel", sb)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	card.add_child(hbox)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(82, 82)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color(0.08, 0.22, 0.34, 0.94) if not locked else Color(0.14, 0.22, 0.28, 0.72)
	fsb.border_color = _get_rarity_border_color(rarity) if not locked else Color(0.42, 0.50, 0.54, 0.50)
	fsb.set_border_width_all(2)
	fsb.set_corner_radius_all(16)
	fsb.set_content_margin_all(6)
	frame.add_theme_stylebox_override("panel", fsb)
	hbox.add_child(frame)

	var icon_c := Control.new()
	icon_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon_c.draw.connect(_draw_charm_icon.bind(icon_c, charm, locked))
	frame.add_child(icon_c)

	var info_v := VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.alignment = BoxContainer.ALIGNMENT_CENTER
	info_v.add_theme_constant_override("separation", 3)
	hbox.add_child(info_v)

	var title_l := Label.new()
	title_l.text = ("%s [%s]" % [str(charm["name"]), rarity]) if not locked else ("???  •  Drops from %s" % str(charm["boss_name"]))
	title_l.add_theme_font_size_override("font_size", 23)
	title_l.add_theme_color_override("font_color", Color(0.44, 0.50, 0.54, 1.0) if locked else Color(0.11, 0.29, 0.39, 1.0))
	info_v.add_child(title_l)

	var desc_l := Label.new()
	if locked:
		desc_l.text = "Defeat %s to loot (%s)" % [str(charm["boss_name"]), str(charm["summary"])]
	else:
		desc_l.text = "%s  •  Owned: %d (%d free)" % [str(charm["summary"]), owned_cnt, avail_cnt]
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_l.add_theme_font_size_override("font_size", 19)
	desc_l.add_theme_color_override("font_color", Color(0.36, 0.44, 0.48, 0.90) if locked else Color(0.20, 0.42, 0.46, 1.0))
	info_v.add_child(desc_l)

	if not locked:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(168, 72)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.add_theme_font_size_override("font_size", 21)
		if is_equipped_here:
			btn.text = "✓ Equipped"
			btn.disabled = true
			_style_pill_button(btn, Color(0.24, 0.60, 0.46, 0.9), Color(0.98, 1.0, 0.98, 1.0))
		elif avail_cnt > 0:
			btn.text = "Equip"
			_style_pill_button(btn, Color(0.54, 0.32, 0.78, 1.0), Color(1.0, 0.98, 1.0, 1.0))
			btn.pressed.connect(func() -> void: _on_select_charm(cid))
		else:
			var wearer: Dictionary = GameState.get_fish_wearing_charm(cid, fish_uid)
			btn.text = "Move from\n%s" % str(wearer.get("name", "Ally"))
			_style_pill_button(btn, Color(0.76, 0.48, 0.14, 1.0), Color(1.0, 0.99, 0.94, 1.0))
			btn.pressed.connect(func() -> void: _on_select_charm(cid))
		hbox.add_child(btn)

	return card


func _get_rarity_border_color(rarity: String) -> Color:
	match rarity:
		"Mythic":
			return Color(0.26, 0.88, 0.98, 1.0)
		"Legendary":
			return Color(1.0, 0.76, 0.16, 1.0)
		"Epic":
			return Color(0.68, 0.38, 0.94, 0.96)
		_:
			return Color(0.32, 0.74, 0.80, 0.90)


func _on_select_charm(charm_id: String) -> void:
	if not is_instance_valid(_inspected_fish):
		return
	var uid: String = str(_inspected_fish.get("fish_uid"))
	var res: Dictionary = GameState.equip_fish_charm(uid, charm_id)
	if not bool(res.get("ok", false)):
		_show_toast(str(res.get("error", "Could not equip charm.")))
		return

	# Sync live FishEntity nodes (both target and any swapped donor!)
	_inspected_fish.call("apply_charm_update", charm_id)
	var swapped_uid: String = str(res.get("swapped_uid", ""))
	if swapped_uid != "":
		for child: Node in _fish_layer.get_children():
			if str(child.get("fish_uid")) == swapped_uid and child.has_method("apply_charm_update"):
				child.call("apply_charm_update", "")
				break

	AudioManager.play_purchase()
	AudioManager.play_haptic_light()
	if charm_id == "":
		_show_toast("Unequipped Reef Charm.")
	else:
		var c: Dictionary = GameState.get_charm(charm_id)
		_show_toast("Equipped %s on %s!" % [str(c.get("name", "Charm")), str(_inspected_fish.get("nickname"))])
	_charm_picker_popup.visible = false
	_refresh_fish_inspect_values()


func _draw_charm_icon(canvas: Control, charm: Dictionary, locked: bool) -> void:
	## Draws custom Nano Banana charm sprite if available, otherwise a crisp color-coded medallion placeholder.
	var c: Vector2 = canvas.size * 0.5
	var style: String = str(charm.get("style", "crab"))
	var tex: Texture2D = _get_charm_tex(style)
	if tex != null:
		var side: float = minf(canvas.size.x, canvas.size.y) * 0.92
		var rect := Rect2(c - Vector2(side * 0.5, side * 0.5), Vector2(side, side))
		var mod: Color = Color(0.06, 0.14, 0.22, 0.88) if locked else Color.WHITE
		canvas.draw_texture_rect(tex, rect, false, mod)
		return

	var r: float = minf(canvas.size.x, canvas.size.y) * 0.42
	var p_col: Color = Color(0.18, 0.26, 0.32, 0.90) if locked else (charm.get("primary_color", Color(0.86, 0.30, 0.24, 1.0)) as Color)
	var s_col: Color = Color(0.42, 0.52, 0.58, 0.65) if locked else (charm.get("secondary_color", Color(1.0, 0.86, 0.36, 1.0)) as Color)
	var rarity_col: Color = Color(0.38, 0.46, 0.52, 0.6) if locked else _get_rarity_border_color(str(charm.get("rarity", "Rare")))

	# Medallion base & ornate gold/rarity bezel
	canvas.draw_circle(c, r, p_col)
	canvas.draw_arc(c, r, 0.0, TAU, 24, rarity_col, 3.2, true)
	canvas.draw_arc(c, r * 0.78, 0.0, TAU, 20, s_col * Color(1, 1, 1, 0.55), 1.6, true)

	# Distinct placeholder emblem silhouette per boss charm
	match style:
		"crab", "nautilus", "sea_turtle":
			# Armored shell hex crest
			var hex := _icon_ellipse(c, r * 0.52, r * 0.44, 6)
			canvas.draw_colored_polygon(hex, s_col)
		"shark", "orca", "moray":
			# Sharp fang / dorsal fin
			var fang := PackedVector2Array([
				c + Vector2(-r * 0.34, -r * 0.42), c + Vector2(r * 0.34, -r * 0.42), c + Vector2(0.0, r * 0.48)
			])
			canvas.draw_colored_polygon(fang, s_col)
		"spearfish", "sawshark", "phoenix_ray":
			# Lightning spear / feather star
			var bolt := PackedVector2Array([
				c + Vector2(0.0, -r * 0.54), c + Vector2(r * 0.24, -r * 0.06), c + Vector2(r * 0.48, 0.0),
				c + Vector2(r * 0.16, r * 0.16), c + Vector2(0.0, r * 0.54), c + Vector2(-r * 0.16, r * 0.16),
				c + Vector2(-r * 0.48, 0.0), c + Vector2(-r * 0.24, -r * 0.06),
			])
			canvas.draw_colored_polygon(bolt, s_col)
		"squid", "jellyfish":
			# Luminous ink vial / bell orb
			canvas.draw_circle(c + Vector2(0.0, -r * 0.06), r * 0.36, s_col)
			canvas.draw_rect(Rect2(c + Vector2(-r * 0.16, -r * 0.54), Vector2(r * 0.32, r * 0.18)), s_col, true)
		"kraken", "magma_lobster":
			# Ring / molten core gem
			canvas.draw_arc(c, r * 0.36, 0.0, TAU, 18, s_col, 5.0, true)
			canvas.draw_circle(c, r * 0.16, Color.WHITE if not locked else s_col)
		"hammerhead":
			# T-shaped hammerhead war crest
			canvas.draw_rect(Rect2(c + Vector2(-r * 0.48, -r * 0.36), Vector2(r * 0.96, r * 0.24)), s_col, true)
			canvas.draw_rect(Rect2(c + Vector2(-r * 0.14, -r * 0.16), Vector2(r * 0.28, r * 0.56)), s_col, true)
		_:
			# Leviathan Sovereign Crown Sigil
			var cr := PackedVector2Array([
				c + Vector2(-r * 0.46, r * 0.30), c + Vector2(-r * 0.50, -r * 0.24), c + Vector2(-r * 0.18, r * 0.04),
				c + Vector2(0.0, -r * 0.44), c + Vector2(r * 0.18, r * 0.04), c + Vector2(r * 0.50, -r * 0.24), c + Vector2(r * 0.46, r * 0.30),
			])
			canvas.draw_colored_polygon(cr, s_col)


func _on_inspect_backdrop_input(event: InputEvent) -> void:
	if Time.get_ticks_msec() - _inspect_opened_msec < 180:
		return
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventScreenTouch and event.pressed):
		_close_fish_inspect()


func _on_train_stat_pressed(stat_key: String) -> void:
	if Time.get_ticks_msec() - _inspect_opened_msec < 180:
		return
	if not is_instance_valid(_inspected_fish) or is_instance_valid(_active_boss):
		return
	var uid: String = str(_inspected_fish.get("fish_uid"))
	if _shiny_training_popup.has_method("open_training"):
		_shiny_training_popup.call("open_training", uid, stat_key)


func _on_save_fish_name_pressed() -> void:
	if not is_instance_valid(_inspected_fish):
		return
	var uid: String = str(_inspected_fish.get("fish_uid"))
	var updated: Dictionary = GameState.rename_fish(uid, _rename_input.text)
	if not updated.is_empty():
		if _inspected_fish.has_method("apply_profile_update"):
			_inspected_fish.call("apply_profile_update", updated)
		_rename_input.text = str(updated.get("name", _rename_input.text))
		_rename_input.release_focus()
		AudioManager.play_ui_tap()
		_refresh_fish_inspect_values()


func _on_favorite_lock_pressed() -> void:
	if Time.get_ticks_msec() - _inspect_opened_msec < 180:
		return
	if not is_instance_valid(_inspected_fish):
		return
	var uid: String = str(_inspected_fish.get("fish_uid"))
	var updated: Dictionary = GameState.toggle_fish_lock(uid)
	if not updated.is_empty():
		if _inspected_fish.has_method("apply_profile_update"):
			_inspected_fish.call("apply_profile_update", updated)
		AudioManager.play_ui_tap()
		AudioManager.play_haptic_light()
		_refresh_fish_inspect_values()


func _on_shiny_training_completed(fish_uid: String, _stat_key: String, updated_record: Dictionary) -> void:
	for child: Node in _fish_layer.get_children():
		if is_instance_valid(child) and str(child.get("fish_uid")) == fish_uid:
			if child.has_method("apply_training_update"):
				child.call("apply_training_update", updated_record)
			if child is Node2D:
				_spawn_ripple((child as Node2D).global_position, Color(1.0, 0.9, 0.36, 0.95), 110.0)
			break
	if _inspect_popup.visible and is_instance_valid(_inspected_fish):
		_refresh_fish_inspect_values()


func _on_release_requested() -> void:
	if Time.get_ticks_msec() - _inspect_opened_msec < 180:
		return
	if not is_instance_valid(_inspected_fish) or is_instance_valid(_active_boss) or _release_btn.disabled:
		return
	AudioManager.play_ui_tap()
	_pending_release_mode = "single"
	_refresh_fish_inspect_values()
	_release_btn.visible = false
	_release_all_btn.visible = false
	_confirm_release_box.visible = true


func _on_release_all_requested() -> void:
	if Time.get_ticks_msec() - _inspect_opened_msec < 180:
		return
	if is_instance_valid(_active_boss) or _release_all_btn.disabled:
		return
	AudioManager.play_ui_tap()
	_pending_release_mode = "all"
	_refresh_fish_inspect_values()
	_release_btn.visible = false
	_release_all_btn.visible = false
	_confirm_release_box.visible = true


func _on_release_cancelled() -> void:
	AudioManager.play_ui_tap()
	_confirm_release_box.visible = false
	_release_btn.visible = true
	_release_all_btn.visible = true
	_pending_release_mode = "single"


func _on_release_confirmed() -> void:
	if _pending_release_mode == "all":
		var res_all: Dictionary = GameState.release_all_fish()
		if not res_all.is_empty():
			var refund_all: int = int(res_all.get("refund", 0))
			var released_uids: Array = res_all.get("uids", []) as Array
			for child: Node in _fish_layer.get_children():
				if not (child is Node2D):
					continue
				var child_uid: String = str(child.get("fish_uid"))
				if released_uids.has(child_uid) and child.has_method("release_to_ocean"):
					_spawn_ripple((child as Node2D).global_position, Color(0.68, 0.96, 1.0, 0.78), 64.0)
					child.call("release_to_ocean")
			_spawn_floating_text(_viewport_size * 0.5, "+%d Coins" % refund_all, Color(1.0, 0.9, 0.36, 1.0))
			AudioManager.play_purchase()
		if is_instance_valid(_inspected_fish) and _inspected_fish.has_method("set_selected"):
			_inspected_fish.call("set_selected", false)
	else:
		if not is_instance_valid(_inspected_fish):
			_close_fish_inspect()
			return
		var fish_node: Node2D = _inspected_fish
		var snap: Dictionary = fish_node.call("get_inspect_snapshot")
		var uid: String = str(snap.get("uid", ""))
		var pos: Vector2 = fish_node.global_position
		var res: Dictionary = GameState.release_fish(uid)
		if not res.is_empty():
			var refund: int = int(res.get("refund", 0))
			if fish_node.has_method("release_to_ocean"):
				fish_node.call("release_to_ocean")
			_spawn_ripple(pos, Color(0.68, 0.96, 1.0, 0.85), 76.0)
			_spawn_floating_text(pos + Vector2(0.0, -24.0), "+%d Coins" % refund, Color(1.0, 0.9, 0.36, 1.0))
			AudioManager.play_purchase()

	_inspected_fish = null
	_inspect_popup.visible = false
	_charm_picker_popup.visible = false
	if _color_picker_popup != null:
		_color_picker_popup.visible = false
	_confirm_release_box.visible = false
	_release_btn.visible = true
	_release_all_btn.visible = true
	_pending_release_mode = "single"


func _try_drop_food(world_pos: Vector2) -> void:
	if _feed_cooldown > 0.0:
		return
	if _food_layer.get_child_count() >= MAX_ACTIVE_FOOD_FLAKES:
		return

	_feed_cooldown = TAP_FEED_COOLDOWN
	if _hint_label.visible:
		_hint_label.visible = false

	var clamped_x: float = clampf(world_pos.x, _swim_bounds.position.x, _swim_bounds.end.x)
	var clamped_y: float = clampf(world_pos.y, _water_surface_y + 8.0, _sand_floor_y - 36.0)
	var drop_origin := Vector2(clamped_x, clamped_y)
	_spawn_ripple(drop_origin, Color(0.84, 0.97, 1.0, 0.72), 46.0)
	AudioManager.play_water_plop()

	# Drop a cozy pinch of 2-3 flakes
	var count: int = mini(3, MAX_ACTIVE_FOOD_FLAKES - _food_layer.get_child_count())
	for i: int in range(count):
		var flake: Node2D = FOOD_SCENE.instantiate() as Node2D
		flake.global_position = drop_origin + Vector2(randf_range(-28.0, 28.0), randf_range(-12.0, 12.0))
		flake.set("bottom_y", _sand_floor_y - randf_range(8.0, 24.0))
		_food_layer.add_child(flake)


func _on_boss_button_pressed() -> void:
	if is_instance_valid(_active_boss):
		_flee_boss_fight()
		return
	if GameState.owned_fish.is_empty():
		_show_toast("Adopt fish first before challenging a Boss!")
		return
	_open_boss_challenge_popup()


func _open_boss_challenge_popup() -> void:
	if is_instance_valid(_active_boss):
		return
	_exit_decor_edit_mode(true)
	AudioManager.play_ui_tap()
	_close_shop_drawer()
	_close_fish_inspect()
	_close_settings_popup()
	_close_collection_popup()
	_close_relics_popup()
	_close_quests_popup()
	_selected_boss_idx = GameState.get_next_undefeated_boss_index()
	_refresh_boss_challenge_ui()
	_boss_challenge_popup.visible = true


func _close_boss_challenge_popup() -> void:
	if _boss_challenge_popup.visible:
		AudioManager.play_ui_tap()
	_boss_challenge_popup.visible = false


func _step_selected_boss(delta_idx: int) -> void:
	var max_unlocked_idx: int = GameState.get_next_undefeated_boss_index()
	var next_idx: int = clampi(_selected_boss_idx + delta_idx, 0, max_unlocked_idx)
	if next_idx != _selected_boss_idx:
		_selected_boss_idx = next_idx
		AudioManager.play_ui_tap()
		_refresh_boss_challenge_ui()


func _select_latest_boss() -> void:
	var latest: int = GameState.get_next_undefeated_boss_index()
	if _selected_boss_idx != latest:
		_selected_boss_idx = latest
		AudioManager.play_ui_tap()
		_refresh_boss_challenge_ui()


func _refresh_boss_challenge_ui() -> void:
	var max_unlocked_idx: int = GameState.get_next_undefeated_boss_index()
	_selected_boss_idx = clampi(_selected_boss_idx, 0, max_unlocked_idx)
	var cfg: Dictionary = GameState.get_boss_config_by_index(_selected_boss_idx)

	_prev_boss_btn.disabled = _selected_boss_idx <= 0
	_next_boss_btn.disabled = _selected_boss_idx >= max_unlocked_idx
	_latest_boss_btn.disabled = _selected_boss_idx == max_unlocked_idx
	_boss_index_label.text = "Boss %d / %d" % [_selected_boss_idx + 1, GameState.boss_catalog.size()]

	var b_style: String = str(cfg.get("style", "crab"))
	var b_tex: Texture2D = _get_boss_sprite_texture(b_style)
	_boss_art_rect.texture = b_tex

	var b_name: String = str(cfg.get("display_name", "Giant Reef Crab"))
	_boss_picker_title.text = b_name
	_boss_picker_sub.text = str(cfg.get("subtitle", "Reef Boss"))

	var b_id: String = str(cfg.get("id", "boss_crab"))
	var unlocks_fish: String = str(cfg.get("unlocks_fish_name", ""))
	var is_replay: bool = GameState.is_boss_replay(b_id)
	var refights_left: int = GameState.get_boss_refights_remaining(b_id)
	var can_fight: bool = GameState.can_start_boss_fight(b_id)

	if bool(cfg.get("is_endless", false)):
		_boss_picker_badge.text = "ENDLESS BOSS • Lv.%d (Scales every victory!)" % int(cfg.get("level", 1))
		_boss_picker_badge.add_theme_color_override("font_color", Color(0.62, 0.24, 0.78, 1.0))
	elif is_replay:
		if refights_left > 0:
			_boss_picker_badge.text = "DEFEATED • Refights Left Today: %d / %d" % [refights_left, GameState.MAX_DAILY_BOSS_REFIGHTS]
			_boss_picker_badge.add_theme_color_override("font_color", Color(0.18, 0.56, 0.44, 1.0))
		else:
			_boss_picker_badge.text = "DEFEATED • Today's Refights Used (0 / %d) — Resets Tomorrow" % GameState.MAX_DAILY_BOSS_REFIGHTS
			_boss_picker_badge.add_theme_color_override("font_color", Color(0.76, 0.22, 0.18, 1.0))
	elif unlocks_fish != "":
		_boss_picker_badge.text = "NEXT BOSS • Unlocks %s!" % unlocks_fish
		_boss_picker_badge.add_theme_color_override("font_color", Color(0.76, 0.44, 0.04, 1.0))
	else:
		_boss_picker_badge.text = "NEXT PROGRESSION BOSS"
		_boss_picker_badge.add_theme_color_override("font_color", Color(0.76, 0.44, 0.04, 1.0))

	var r_def: Dictionary = BOSS_RHYTHM_SCRIPT.get_boss_pattern_def(b_style, false)
	var r_title: String = str(r_def.get("title", "TIDAL CLASH"))
	var r_steps: Array = r_def.get("steps", [])
	var r_icons: PackedStringArray = []
	for st_v: Variant in r_steps:
		r_icons.append(BOSS_RHYTHM_SCRIPT._kind_short_icon(str((st_v as Dictionary).get("kind", "tap"))))
	var best_rk: String = GameState.get_boss_best_rank(b_id)
	var rk_tag: String = ("  •  Best: %s-Rank" % best_rk) if best_rk != "" else ""
	_boss_picker_stats.text = "HP %s • ATK %d • DEF %d\n♪ %s (%s)%s" % [
		GameState.format_coins(int(cfg.get("max_hp", 360))),
		int(cfg.get("atk", 17)),
		int(cfg.get("def", 4)),
		r_title,
		" ".join(r_icons),
		rk_tag,
	]
	_boss_picker_rewards.text = "Victory Bounty: +%s Coins • +%d Pearls" % [
		GameState.format_coins(int(cfg.get("reward_coins", 180))),
		int(cfg.get("reward_pearls", 4)),
	]
	var boss_charm: Dictionary = GameState.get_charm_for_boss(b_id)
	if not boss_charm.is_empty():
		var cid: String = str(boss_charm["id"])
		var owned_c: int = GameState.get_charm_owned_count(cid)
		var drop_tag: String = "100% First Drop" if owned_c == 0 else ("Maxed (%d/%d)" % [owned_c, GameState.MAX_CHARM_COPIES] if owned_c >= GameState.MAX_CHARM_COPIES else "55% Drop • Owned: %d/%d" % [owned_c, GameState.MAX_CHARM_COPIES])
		_boss_picker_charm_drop.text = "Charm Loot: %s (%s) — %s" % [str(boss_charm["name"]), str(boss_charm["summary"]), drop_tag]
		_boss_picker_charm_drop.visible = true
	else:
		_boss_picker_charm_drop.visible = false

	var syn: Dictionary = GameState.get_squad_synergy_summary()
	_squad_header_label.text = "Your Squad: %d/%d Fish (%d Adult)  •  HP %s  •  ATK %s" % [
		int(syn.get("total_fish", 0)),
		int(syn.get("max_fish", 10)),
		int(syn.get("adult_count", 0)),
		GameState.format_coins(int(syn.get("total_hp", 0))),
		GameState.format_coins(int(syn.get("total_atk", 0))),
	]
	var badges: Array = syn.get("badges", []) as Array
	if badges.is_empty():
		_synergy_list_label.text = "No squad synergies active yet — feed fish to Adult or adopt 3+ Guppies, a Tank (Koi), or a Healer (Clownfish)!"
		_synergy_list_label.add_theme_color_override("font_color", Color(0.56, 0.36, 0.16, 1.0))
	else:
		var lines: PackedStringArray = PackedStringArray()
		for b: Variant in badges:
			lines.append(str(b))
		_synergy_list_label.text = "  •  ".join(lines)
		_synergy_list_label.add_theme_color_override("font_color", Color(0.14, 0.42, 0.30, 1.0))

	_launch_boss_btn.disabled = not can_fight
	if is_replay and not can_fight:
		_launch_boss_btn.text = "Daily Refights Used (0/%d) — Resets Tomorrow" % GameState.MAX_DAILY_BOSS_REFIGHTS
	elif is_replay:
		_launch_boss_btn.text = "Refight %s (%d/%d left today)" % [b_name, refights_left, GameState.MAX_DAILY_BOSS_REFIGHTS]
	else:
		_launch_boss_btn.text = "Challenge %s!" % b_name


func _on_launch_selected_boss_pressed() -> void:
	if is_instance_valid(_active_boss) or GameState.owned_fish.is_empty():
		return
	var cfg: Dictionary = GameState.get_boss_config_by_index(_selected_boss_idx)
	if not GameState.can_start_boss_fight(str(cfg.get("id", ""))):
		_show_toast("Daily refight limit reached for %s (%d/%d)! Try another boss or come back tomorrow." % [str(cfg.get("display_name", "this boss")), GameState.MAX_DAILY_BOSS_REFIGHTS, GameState.MAX_DAILY_BOSS_REFIGHTS])
		_refresh_boss_challenge_ui()
		return
	_boss_challenge_popup.visible = false
	_start_boss_fight(cfg)


func _start_boss_fight(cfg: Dictionary) -> void:
	if is_instance_valid(_active_boss) or GameState.owned_fish.is_empty():
		return

	_set_boss_fight_menu_lock(true)
	var boss: Node2D = BOSS_CRAB_SCENE.instantiate() as Node2D
	_boss_layer.add_child(boss)
	boss.call("configure", cfg, _sand_floor_y, 130.0, maxf(260.0, _viewport_size.x - 130.0), _water_surface_y + 70.0)
	boss.connect("hp_changed", _on_boss_hp_changed)
	boss.connect("damage_taken", _on_boss_damage_taken)
	boss.connect("defeated", _on_boss_defeated)
	boss.connect("retreated", _on_boss_retreated)
	boss.connect("telegraph_started", _on_boss_telegraph_started)
	boss.connect("telegraph_ended", _on_boss_telegraph_ended)
	boss.connect("rhythm_phase_requested", _on_boss_rhythm_phase_requested)
	boss.connect("rhythm_punish_hit", _on_boss_rhythm_punish_hit)
	boss.connect("parried", _on_boss_parried)
	boss.connect("aoe_cleave_hit", _on_boss_aoe_cleave_hit)
	boss.connect("enraged", _on_boss_enraged)
	boss.connect("stunned", _on_boss_stunned)
	boss.connect("venom_ticked", _on_boss_venom_ticked)
	boss.connect("armor_broken", _on_boss_armor_broken)
	_active_boss = boss

	var max_hp: int = int(cfg.get("max_hp", 240))
	var b_name: String = str(cfg.get("display_name", "Giant Reef Crab"))
	_boss_normal_title = "%s  (ATK %d • DEF %d)" % [
		b_name,
		int(cfg.get("atk", 14)),
		int(cfg.get("def", 3)),
	]
	_boss_name_label.text = _boss_normal_title
	if _boss_banner_normal_style != null:
		_boss_banner.add_theme_stylebox_override("panel", _boss_banner_normal_style)
	_boss_hp_bar.max_value = float(max_hp)
	_boss_hp_bar.value = float(max_hp)
	_boss_hp_trail_bar.max_value = float(max_hp)
	_boss_hp_trail_bar.value = float(max_hp)
	_boss_hp_trail_val = float(max_hp)
	_boss_hp_trail_hold = 0.0
	_boss_hp_flash = 0.0
	_battle_combo = 0
	_battle_combo_timer = 0.0
	_battle_combo_scale = 1.0
	_boss_intro_timer = 0.95
	_boss_intro_title = b_name.to_upper()
	_boss_intro_sub = "LV.%d REEF BOSS" % int(cfg.get("level", 1))
	_boss_hp_label.text = "%d / %d HP" % [max_hp, max_hp]
	_boss_banner.visible = true
	_battle_rhythm_perfect = 0
	_battle_rhythm_great = 0
	_battle_rhythm_miss = 0
	_battle_rhythm_max_streak = 0
	if is_instance_valid(_boss_rhythm):
		_boss_rhythm.call("cancel_pattern")
		_boss_rhythm.call("reset_streak")
	_reset_battle_spells(true)
	_refresh_boss_button()
	_phoenix_revive_available = GameState.has_relic("phoenix_pearl")
	AudioManager.play_boss_appear()
	AudioManager.set_boss_enraged(false)
	AudioManager.set_music_mode("boss")
	_trigger_screen_shake(8.5)
	_show_toast("%s approaches! Your fish rush to defend the reef!" % b_name)


func _flee_boss_fight() -> void:
	if not is_instance_valid(_active_boss):
		return
	var boss_node: Node2D = _active_boss
	var b_name: String = str(boss_node.get("boss_name")) if boss_node.get("boss_name") != null else "the boss"
	_active_boss = null
	if is_instance_valid(_boss_rhythm):
		_boss_rhythm.call("cancel_pattern")
	_reset_time_scale_immediate()
	_boss_intro_timer = 0.0
	_battle_combo = 0
	_battle_combo_timer = 0.0
	_battle_embers.clear()
	if boss_node.has_method("flee_battle"):
		boss_node.call("flee_battle")
	else:
		boss_node.queue_free()
	_boss_banner.visible = false
	if _boss_banner_normal_style != null:
		_boss_banner.add_theme_stylebox_override("panel", _boss_banner_normal_style)
	_set_boss_fight_menu_lock(false)
	_reset_battle_spells(false)
	_refresh_boss_button()
	AudioManager.set_music_mode("reef")
	AudioManager.play_ui_tap()
	AudioManager.play_haptic_medium()
	_show_toast("Fled from %s! Your remaining fish swam to safety." % b_name)
	GameState.ensure_not_softlocked()


func _reset_battle_spells(show_bar: bool) -> void:
	_tidal_heal_cd = 0.0
	_reef_surge_cd = 0.0
	_reef_surge_active_timer = 0.0
	_reef_rush_charge = 0.0
	_reef_rush_ready_announced = false
	_reef_rush_active_timer = 0.0
	_reef_rush_impact_done = false
	_reef_rush_haptic_tick = 0.0
	_reef_rush_style_state = -1
	_spell_ui_tick = 0.0
	for child: Node in _fish_layer.get_children():
		if is_instance_valid(child):
			if child.has_method("end_reef_rush"):
				child.call("end_reef_rush")
	_battle_spell_bar.visible = show_bar
	_reef_rush_btn.visible = show_bar
	if show_bar:
		_refresh_battle_spell_buttons()


func _update_battle_spells(delta: float) -> void:
	if not _battle_spell_bar.visible:
		return
	if not is_instance_valid(_active_boss):
		_reset_battle_spells(false)
		return
	var any_active: bool = false
	var finished_now: bool = false
	if _tidal_heal_cd > 0.0:
		_tidal_heal_cd = maxf(0.0, _tidal_heal_cd - delta)
		any_active = true
		if _tidal_heal_cd <= 0.0:
			finished_now = true
	if _reef_surge_cd > 0.0:
		_reef_surge_cd = maxf(0.0, _reef_surge_cd - delta)
		any_active = true
		if _reef_surge_cd <= 0.0:
			finished_now = true
	if _reef_surge_active_timer > 0.0:
		_reef_surge_active_timer = maxf(0.0, _reef_surge_active_timer - delta)
		any_active = true
		if _reef_surge_active_timer <= 0.0:
			finished_now = true
	if _reef_rush_active_timer > 0.0:
		_update_reef_rush_sequence(delta)
		any_active = true
		if _reef_rush_active_timer <= 0.0:
			finished_now = true
	elif _reef_rush_charge >= 100.0:
		# Subtle bright pulse on ready Ultimate button
		var p: float = 0.92 + 0.08 * sin(_time * 8.0)
		_reef_rush_btn.modulate = Color(1.0, 0.96 + 0.04 * p, 0.85 + 0.15 * p, 1.0)
	if finished_now:
		_spell_ui_tick = 0.0
		_refresh_battle_spell_buttons()
	elif any_active:
		_spell_ui_tick += delta
		if _spell_ui_tick >= 0.10:
			_spell_ui_tick = 0.0
			_refresh_battle_spell_buttons()


func _refresh_battle_spell_buttons() -> void:
	if _tidal_heal_cd <= 0.01:
		_tidal_heal_btn.disabled = false
		_tidal_heal_btn.text = "Tidal Heal (+22% HP)"
		_tidal_heal_btn.modulate.a = 1.0
	else:
		_tidal_heal_btn.disabled = true
		_tidal_heal_btn.text = "Tidal Heal (%.1fs)" % _tidal_heal_cd
		_tidal_heal_btn.modulate.a = 0.62

	if _reef_surge_active_timer > 0.01:
		_reef_surge_btn.disabled = true
		_reef_surge_btn.text = "SURGE! (%.1fs)" % _reef_surge_active_timer
		_reef_surge_btn.modulate.a = 1.0
	elif _reef_surge_cd <= 0.01:
		_reef_surge_btn.disabled = false
		_reef_surge_btn.text = "Reef Surge (+35% Spd)"
		_reef_surge_btn.modulate.a = 1.0
	else:
		_reef_surge_btn.disabled = true
		_reef_surge_btn.text = "Reef Surge (%.1fs)" % _reef_surge_cd
		_reef_surge_btn.modulate.a = 0.62

	_reef_rush_bar.value = clampf(_reef_rush_charge, 0.0, 100.0)
	if _reef_rush_active_timer > 0.01:
		_reef_rush_btn.disabled = true
		_reef_rush_btn.text = "★ REEF RUSH VORTEX! ★"
		_reef_rush_btn.modulate = Color(1.0, 0.98, 0.88, 1.0)
		if _reef_rush_style_state != 2 and _reef_rush_ready_style != null:
			_reef_rush_style_state = 2
			_reef_rush_btn.add_theme_stylebox_override("disabled", _reef_rush_ready_style)
	elif _reef_rush_charge >= 100.0:
		_reef_rush_btn.disabled = false
		_reef_rush_btn.text = "★ UNLEASH REEF RUSH! ★  (TAP!)"
		if _reef_rush_style_state != 1 and _reef_rush_ready_style != null:
			_reef_rush_style_state = 1
			_reef_rush_btn.add_theme_stylebox_override("normal", _reef_rush_ready_style)
			_reef_rush_btn.add_theme_stylebox_override("hover", _reef_rush_ready_style)
			_reef_rush_btn.add_theme_stylebox_override("pressed", _reef_rush_ready_style)
	else:
		_reef_rush_btn.disabled = true
		_reef_rush_btn.modulate = Color(1.0, 1.0, 1.0, 0.95)
		var r_streak: int = int(_boss_rhythm.call("get_streak")) if is_instance_valid(_boss_rhythm) else 0
		var r_hint: String = ("★ Streak x%d!" % r_streak) if r_streak >= 2 else "Match Boss Rhythm!"
		_reef_rush_btn.text = "Reef Rush %d%%  •  %s" % [int(floor(_reef_rush_charge)), r_hint]
		if _reef_rush_style_state != 0 and _reef_rush_charging_style != null:
			_reef_rush_style_state = 0
			_reef_rush_btn.add_theme_stylebox_override("disabled", _reef_rush_charging_style)
			_reef_rush_btn.add_theme_stylebox_override("normal", _reef_rush_charging_style)


func _add_reef_rush_charge(amount: float) -> void:
	if not is_instance_valid(_active_boss) or _reef_rush_active_timer > 0.0 or amount <= 0.0:
		return
	var prev: float = _reef_rush_charge
	_reef_rush_charge = clampf(_reef_rush_charge + amount, 0.0, 100.0)
	if _reef_rush_charge >= 100.0 and prev < 100.0 and not _reef_rush_ready_announced:
		_reef_rush_ready_announced = true
		AudioManager.play_parry_success()
		AudioManager.play_haptic_medium()
		_spawn_ripple(_viewport_size * Vector2(0.5, 0.5), Color(1.0, 0.90, 0.32, 0.92), 240.0)
		_spawn_floating_text(_viewport_size * Vector2(0.5, 0.36), "★ REEF RUSH READY! ★", Color(1.0, 0.94, 0.36, 1.0))
		_show_toast("★ REEF RUSH 100%! Tap the glowing bar for a synchronized School Vortex! ★")
	_refresh_battle_spell_buttons()


func _on_reef_rush_pressed() -> void:
	if not is_instance_valid(_active_boss) or _reef_rush_charge < 100.0 or _reef_rush_active_timer > 0.0:
		return
	var living: Array[Node2D] = []
	for child: Node in _fish_layer.get_children():
		if is_instance_valid(child) and child is Node2D and child.has_method("is_alive") and bool(child.call("is_alive")):
			living.append(child as Node2D)
	if living.is_empty():
		return
	_reef_rush_charge = 0.0
	_reef_rush_ready_announced = false
	if is_instance_valid(_boss_rhythm):
		_boss_rhythm.call("cancel_pattern")
	_reef_rush_center = _active_boss.call("get_combat_center") if _active_boss.has_method("get_combat_center") else _active_boss.global_position
	if _active_boss.has_method("apply_rush_stagger"):
		_active_boss.call("apply_rush_stagger", REEF_RUSH_TOTAL_DURATION + 0.35)
	_reef_rush_active_timer = REEF_RUSH_TOTAL_DURATION
	_reef_rush_impact_done = false
	_reef_rush_haptic_tick = 0.0
	var total: int = living.size()
	for i: int in range(total):
		if living[i].has_method("start_reef_rush"):
			living[i].call("start_reef_rush", _reef_rush_center, i, total)
	_spawn_ripple(_reef_rush_center, Color(0.32, 0.98, 1.0, 0.96), 290.0)
	_spawn_ripple(_reef_rush_center, Color(1.0, 0.90, 0.32, 0.92), 180.0)
	_spawn_floating_text(_reef_rush_center + Vector2(0, -110), "★ REEF RUSH! ★", Color(1.0, 0.95, 0.42, 1.0))
	AudioManager.play_parry_success()
	AudioManager.play_haptic_medium()
	_trigger_screen_shake(8.0)
	GameState.record_battle_spell_cast()
	_refresh_battle_spell_buttons()


func _update_reef_rush_sequence(delta: float) -> void:
	if not is_instance_valid(_active_boss) or not bool(_active_boss.call("is_alive")):
		_reef_rush_active_timer = 0.0
		_reef_rush_impact_done = false
		for child: Node in _fish_layer.get_children():
			if is_instance_valid(child) and child.has_method("end_reef_rush"):
				child.call("end_reef_rush")
		return
	_reef_rush_center = _active_boss.call("get_combat_center") if _active_boss.has_method("get_combat_center") else _active_boss.global_position
	var elapsed: float = REEF_RUSH_TOTAL_DURATION - _reef_rush_active_timer
	_reef_rush_active_timer = maxf(0.0, _reef_rush_active_timer - delta)

	for child: Node in _fish_layer.get_children():
		if is_instance_valid(child) and child.has_method("update_reef_rush_center"):
			child.call("update_reef_rush_center", _reef_rush_center)

	if not _reef_rush_impact_done:
		_reef_rush_haptic_tick += delta
		if _reef_rush_haptic_tick >= 0.24:
			_reef_rush_haptic_tick -= 0.24
			AudioManager.play_haptic_light()
			_trigger_screen_shake(lerpf(3.5, 9.5, clampf(elapsed / REEF_RUSH_IMPACT_DELAY, 0.0, 1.0)))
		if elapsed >= REEF_RUSH_IMPACT_DELAY:
			_execute_reef_rush_impact()
	elif _reef_rush_active_timer <= 0.0:
		for child: Node in _fish_layer.get_children():
			if is_instance_valid(child) and child.has_method("end_reef_rush"):
				child.call("end_reef_rush")


func _execute_reef_rush_impact() -> void:
	_reef_rush_impact_done = true
	if not is_instance_valid(_active_boss) or not bool(_active_boss.call("is_alive")):
		return
	var squad_atk_sum: int = 0
	var rush_fish_count: int = 0
	for child: Node in _fish_layer.get_children():
		if is_instance_valid(child) and child.has_method("is_alive") and bool(child.call("is_alive")):
			squad_atk_sum += maxi(1, int(child.get("atk")))
			rush_fish_count += 1
			if child.has_method("trigger_reef_rush_impact"):
				child.call("trigger_reef_rush_impact", _reef_rush_center)
	var boss_max: int = maxi(40, int(_active_boss.get("max_hp")))
	var raw_rush: int = int(round(float(squad_atk_sum) * 2.6 + float(boss_max) * 0.14))
	var min_rush: int = maxi(40, int(round(float(boss_max) * 0.15)))
	var max_rush: int = maxi(60, int(round(float(boss_max) * 0.28)))
	var rush_dmg: int = clampi(raw_rush, min_rush, max_rush)
	var actual_dmg: int = rush_dmg
	if _active_boss.has_method("take_raw_damage"):
		actual_dmg = int(_active_boss.call("take_raw_damage", rush_dmg))
	_spawn_ripple(_reef_rush_center, Color(1.0, 0.94, 0.36, 0.98), 340.0)
	_spawn_ripple(_reef_rush_center, Color(0.32, 0.98, 1.0, 0.96), 240.0)
	_spawn_ripple(_reef_rush_center, Color(1.0, 1.0, 1.0, 0.95), 145.0)
	_spawn_hit_sparks(_reef_rush_center, 34, Color(1.0, 0.92, 0.36, 1.0), 220.0, 620.0, true)
	_spawn_slash_flash(_reef_rush_center, 0.0, 145.0, Color(1.0, 0.96, 0.56, 1.0), "cross")
	_spawn_floating_text(_reef_rush_center + Vector2(0, -64), "★ REEF RUSH! -%d ★" % actual_dmg, Color(1.0, 0.96, 0.38, 1.0), 50, true)
	_add_battle_combo(10)
	_trigger_hitstop(0.085)
	AudioManager.play_parry_success()
	AudioManager.play_haptic_heavy()
	_trigger_screen_shake(22.0, Vector2(0.0, -1.0))
	_show_toast("★ REEF RUSH! %d fish slammed for %d dmg + 3s Surge & +12%% HP! ★" % [rush_fish_count, actual_dmg])


func _on_tidal_heal_pressed() -> void:
	if not is_instance_valid(_active_boss) or _tidal_heal_cd > 0.01:
		return
	_tidal_heal_cd = TIDAL_HEAL_COOLDOWN
	var healed_count: int = 0
	for child: Node in _fish_layer.get_children():
		if not is_instance_valid(child) or not (child is Node2D):
			continue
		if child.has_method("is_alive") and not bool(child.call("is_alive")):
			continue
		var m_hp: int = maxi(1, int(child.get("max_hp")))
		var heal_amt: int = maxi(12, int(round(float(m_hp) * 0.22)))
		if child.has_method("receive_ally_heal"):
			var actual: int = int(child.call("receive_ally_heal", heal_amt))
			var pos: Vector2 = (child as Node2D).global_position
			_spawn_ripple(pos, Color(0.36, 0.96, 0.72, 0.85), 62.0)
			if actual > 0:
				_spawn_floating_text(pos + Vector2(0, -28), "+%d HP" % actual, Color(0.42, 1.0, 0.68, 1.0))
			healed_count += 1
	_spawn_ripple(_viewport_size * Vector2(0.5, 0.52), Color(0.34, 0.96, 0.82, 0.72), 260.0)
	_spawn_floating_text(_viewport_size * Vector2(0.5, 0.44), "TIDAL HEAL!", Color(0.46, 1.0, 0.78, 1.0))
	AudioManager.play_ally_heal()
	AudioManager.play_haptic_medium()
	_trigger_screen_shake(5.0)
	GameState.record_battle_spell_cast()
	_add_reef_rush_charge(10.0)
	_refresh_battle_spell_buttons()
	if healed_count > 0:
		_show_toast("Tidal Heal washed over %d fish (+22%% Max HP)!" % healed_count)


func _on_reef_surge_pressed() -> void:
	if not is_instance_valid(_active_boss) or _reef_surge_cd > 0.01:
		return
	_reef_surge_cd = REEF_SURGE_COOLDOWN
	_reef_surge_active_timer = REEF_SURGE_DURATION
	var buffed_count: int = 0
	for child: Node in _fish_layer.get_children():
		if not is_instance_valid(child) or not (child is Node2D):
			continue
		if child.has_method("is_alive") and not bool(child.call("is_alive")):
			continue
		if child.has_method("apply_reef_surge"):
			child.call("apply_reef_surge", REEF_SURGE_DURATION)
			_spawn_ripple((child as Node2D).global_position, Color(1.0, 0.84, 0.26, 0.88), 64.0)
			buffed_count += 1
	_spawn_ripple(_viewport_size * Vector2(0.5, 0.52), Color(1.0, 0.82, 0.24, 0.85), 290.0)
	_spawn_floating_text(_viewport_size * Vector2(0.5, 0.42), "REEF SURGE!", Color(1.0, 0.92, 0.34, 1.0))
	AudioManager.play_parry_success()
	AudioManager.play_haptic_heavy()
	_trigger_screen_shake(7.5)
	GameState.record_battle_spell_cast()
	_add_reef_rush_charge(10.0)
	_refresh_battle_spell_buttons()
	if buffed_count > 0:
		_show_toast("Reef Surge! %d fish gain +35%% speed & +20%% ATK for 4.5s!" % buffed_count)


func _trigger_screen_shake(strength: float, kick_dir: Vector2 = Vector2.ZERO) -> void:
	_shake_strength = minf(24.0, maxf(_shake_strength, strength))
	if kick_dir.length_squared() > 0.001:
		_shake_kick = (_shake_kick + kick_dir.normalized() * minf(26.0, strength * 1.15)).limit_length(30.0)


func _update_screen_shake(delta: float) -> void:
	if _shake_kick.length_squared() > 0.25:
		_shake_kick = _shake_kick.lerp(Vector2.ZERO, clampf(delta * 18.0, 0.0, 1.0))
	else:
		_shake_kick = Vector2.ZERO
	if _shake_strength <= 0.05 and _shake_kick == Vector2.ZERO:
		if _fish_layer.position != Vector2.ZERO:
			for layer: Node2D in [_atmosphere, _fish_layer, _boss_layer, _food_layer, _bubble_layer, _fx_layer]:
				layer.position = Vector2.ZERO
		_shake_strength = 0.0
		return
	var jitter := Vector2(randf_range(-_shake_strength, _shake_strength), randf_range(-_shake_strength, _shake_strength)) if _shake_strength > 0.05 else Vector2.ZERO
	var offset: Vector2 = jitter + _shake_kick
	for layer: Node2D in [_atmosphere, _fish_layer, _boss_layer, _food_layer, _bubble_layer, _fx_layer]:
		layer.position = offset
	_shake_strength = maxf(0.0, _shake_strength - delta * 34.0)


func _trigger_hitstop(real_sec: float) -> void:
	if _slowmo_real_timer > 0.0:
		return
	_hitstop_real_timer = maxf(_hitstop_real_timer, clampf(real_sec, 0.02, 0.11))
	Engine.time_scale = 0.06


func _trigger_ko_slowmo(real_sec: float = 0.56) -> void:
	_hitstop_real_timer = 0.0
	_slowmo_total_dur = maxf(0.25, real_sec)
	_slowmo_real_timer = _slowmo_total_dur
	Engine.time_scale = 0.24


func _reset_time_scale_immediate() -> void:
	_hitstop_real_timer = 0.0
	_slowmo_real_timer = 0.0
	Engine.time_scale = 1.0


func _update_time_scale(real_dt: float) -> void:
	if _hitstop_real_timer > 0.0:
		_hitstop_real_timer = maxf(0.0, _hitstop_real_timer - real_dt)
		if _hitstop_real_timer <= 0.0:
			Engine.time_scale = 1.0
	elif _slowmo_real_timer > 0.0:
		_slowmo_real_timer = maxf(0.0, _slowmo_real_timer - real_dt)
		var prog: float = 1.0 - clampf(_slowmo_real_timer / maxf(0.1, _slowmo_total_dur), 0.0, 1.0)
		Engine.time_scale = lerpf(0.24, 1.0, prog * prog)
		if _slowmo_real_timer <= 0.0:
			Engine.time_scale = 1.0


func _add_battle_combo(hits: int = 1) -> void:
	if not is_instance_valid(_active_boss) or hits <= 0:
		return
	_battle_combo += hits
	_battle_combo_timer = 3.2
	_battle_combo_scale = 1.38


func _update_boss_aa_juice(delta: float, real_dt: float) -> void:
	var fighting: bool = is_instance_valid(_active_boss)
	var target_vig: float = 1.0 if fighting else 0.0
	_boss_vignette_alpha = move_toward(_boss_vignette_alpha, target_vig, real_dt * (2.6 if fighting else 2.0))

	if _boss_intro_timer > 0.0:
		_boss_intro_timer = maxf(0.0, _boss_intro_timer - real_dt)
	if _ko_flash_alpha > 0.0:
		_ko_flash_alpha = maxf(0.0, _ko_flash_alpha - real_dt * 1.8)

	# Souls-like delayed Boss HP trail bar
	if _boss_banner.visible:
		if _boss_hp_trail_hold > 0.0:
			_boss_hp_trail_hold = maxf(0.0, _boss_hp_trail_hold - real_dt)
		elif _boss_hp_trail_val > _boss_hp_bar.value:
			var speed: float = maxf(float(_boss_hp_bar.max_value) * 0.62, (_boss_hp_trail_val - _boss_hp_bar.value) * 3.8)
			_boss_hp_trail_val = move_toward(_boss_hp_trail_val, _boss_hp_bar.value, speed * real_dt)
			_boss_hp_trail_bar.value = _boss_hp_trail_val
		if _boss_hp_flash > 0.0:
			_boss_hp_flash = maxf(0.0, _boss_hp_flash - real_dt * 4.5)
			_boss_hp_bar.modulate = Color(1.0 + _boss_hp_flash * 0.45, 1.0 + _boss_hp_flash * 0.35, 1.0 + _boss_hp_flash * 0.35, 1.0)
		elif _boss_hp_bar.modulate != Color.WHITE:
			_boss_hp_bar.modulate = Color.WHITE

	# Hit combo decay & pop spring
	if _battle_combo > 0:
		_battle_combo_scale = lerpf(_battle_combo_scale, 1.0, clampf(real_dt * 12.0, 0.0, 1.0))
		_battle_combo_timer -= delta
		if _battle_combo_timer <= 0.0 or not fighting:
			_battle_combo = 0
			_battle_combo_timer = 0.0

	# Enrage rising abyssal embers
	if fighting and _active_boss.has_method("is_enraged") and bool(_active_boss.call("is_enraged")):
		if _battle_embers.size() < 24 and randf() < delta * 14.0:
			_battle_embers.append({
				"pos": Vector2(randf_range(40.0, _viewport_size.x - 40.0), _sand_floor_y + randf_range(-30.0, 20.0)),
				"vel": Vector2(randf_range(-34.0, 34.0), randf_range(-210.0, -110.0)),
				"r": randf_range(3.5, 7.5),
				"life": randf_range(1.2, 2.2),
				"max_life": 2.2,
			})
	for ei: int in range(_battle_embers.size() - 1, -1, -1):
		var em: Dictionary = _battle_embers[ei]
		em["pos"] = (em["pos"] as Vector2) + (em["vel"] as Vector2) * delta
		em["life"] = float(em["life"]) - delta
		if float(em["life"]) <= 0.0:
			_battle_embers.remove_at(ei)


func _spawn_hit_sparks(pos: Vector2, count: int, color: Color, speed_min: float = 120.0, speed_max: float = 340.0, include_droplets: bool = true) -> void:
	for i: int in range(count):
		if _hit_sparks.size() >= 110:
			_hit_sparks.pop_front()
		var a: float = randf_range(0.0, TAU)
		var spd: float = randf_range(speed_min, speed_max)
		var max_l: float = randf_range(0.18, 0.36)
		var is_drop: bool = include_droplets and (i % 3 == 0)
		_hit_sparks.append({
			"pos": pos + Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0)),
			"vel": Vector2(cos(a), sin(a)) * spd,
			"color": Color(0.68, 0.98, 1.0, 1.0) if is_drop else color,
			"size": randf_range(4.0, 7.5) if is_drop else randf_range(9.0, 18.0),
			"life": max_l,
			"max_life": max_l,
			"is_droplet": is_drop,
		})


func _spawn_slash_flash(pos: Vector2, angle: float, radius: float, color: Color, kind: String = "slash") -> void:
	if _slash_flashes.size() >= 28:
		_slash_flashes.pop_front()
	var dur: float = 0.24 if kind == "cross" else 0.19
	_slash_flashes.append({
		"pos": pos,
		"angle": angle,
		"radius": radius,
		"color": color,
		"kind": kind,
		"life": dur,
		"max_life": dur,
	})


func _spawn_ko_loot_fountain(origin: Vector2, has_charm_drop: bool) -> void:
	var total: int = 20 if has_charm_drop else 16
	for i: int in range(total):
		var kind: String = "charm" if (has_charm_drop and i < 3) else ("pearl" if i % 3 == 0 else "coin")
		var ang: float = randf_range(-PI * 0.88, -PI * 0.12)
		var spd: float = randf_range(280.0, 560.0)
		_loot_burst_items.append({
			"pos": origin + Vector2(randf_range(-24.0, 24.0), randf_range(-16.0, 16.0)),
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"kind": kind,
			"r": 14.0 if kind == "charm" else (11.0 if kind == "pearl" else 10.0),
			"life": randf_range(1.15, 1.75),
			"max_life": 1.75,
			"spin": randf_range(0.0, TAU),
		})


func _on_fish_combat_vfx(kind: String, from_pos: Vector2, to_pos: Vector2, color: Color) -> void:
	if _combat_beams.size() >= 36:
		_combat_beams.pop_front()
	var dur: float = 0.26 if kind == "water_slash" else (0.34 if kind in ["heal_beam", "shield_arc"] else 0.28)
	_combat_beams.append({
		"kind": kind,
		"from": from_pos,
		"to": to_pos,
		"color": color,
		"life": dur,
		"max_life": dur,
	})
	if kind == "water_slash":
		var slash_a: float = (to_pos - from_pos).angle()
		_spawn_slash_flash(to_pos + Vector2(randf_range(-22.0, 22.0), randf_range(-22.0, 22.0)), slash_a, randf_range(44.0, 62.0), color, "slash")
	elif kind in ["lightning_bolt", "venom_dart", "energy_orb"]:
		_spawn_hit_sparks(to_pos, 6, color, 110.0, 260.0, false)


func _set_boss_fight_menu_lock(locked: bool) -> void:
	if locked:
		_water_touch_down = false
		_water_touch_dragged = false
		_water_touch_fish = null
		_water_trail_pts.clear()
		_exit_decor_edit_mode(false)
		_close_shop_drawer()
		_close_fish_inspect()
		_close_settings_popup()
		_close_collection_popup()
		_close_relics_popup()
		_close_quests_popup()
		_close_breeding_popup()
		_dismiss_ocean_events()
		_chest_popup.visible = false
		_shiny_training_popup.visible = false
		_boss_challenge_popup.visible = false
		_charm_picker_popup.visible = false
		_hint_label.visible = false
	var dim_alpha: float = 0.42 if locked else 1.0
	for btn: Button in [_fish_shop_btn, _decor_shop_btn, _relics_btn, _quests_btn, _collection_btn, _settings_btn]:
		if btn != null:
			btn.disabled = locked
			btn.modulate.a = dim_alpha


func _on_boss_hp_changed(current_hp: int, max_hp: int) -> void:
	var old_val: float = _boss_hp_bar.value
	var new_val: float = float(maxi(0, current_hp))
	_boss_hp_bar.max_value = float(maxi(1, max_hp))
	_boss_hp_bar.value = new_val
	_boss_hp_trail_bar.max_value = float(maxi(1, max_hp))
	if new_val < old_val:
		if _boss_hp_trail_val < old_val:
			_boss_hp_trail_val = old_val
		_boss_hp_trail_bar.value = _boss_hp_trail_val
		var drop_frac: float = (old_val - new_val) / float(maxi(1, max_hp))
		if drop_frac >= 0.04:
			_boss_hp_trail_hold = 0.22
			_boss_hp_flash = 1.0
		else:
			_boss_hp_trail_hold = maxf(_boss_hp_trail_hold, 0.12)
			_boss_hp_flash = maxf(_boss_hp_flash, 0.45)
	else:
		_boss_hp_trail_val = new_val
		_boss_hp_trail_bar.value = new_val
	_boss_hp_label.text = "%d / %d HP" % [maxi(0, current_hp), maxi(1, max_hp)]


func _on_boss_damage_taken(amount: int, world_pos: Vector2) -> void:
	_spawn_floating_text(world_pos, "-%d" % amount, Color(1.0, 0.95, 0.68, 1.0), 30, false)
	_spawn_hit_sparks(world_pos, 5, Color(1.0, 0.92, 0.56, 1.0), 110.0, 260.0, true)
	_add_battle_combo(1)
	AudioManager.play_fish_hit_boss()
	_add_reef_rush_charge(1.6)


func _on_boss_defeated(world_pos: Vector2, reward_coins: int, reward_pearls: int, boss_name: String, boss_id: String) -> void:
	_active_boss = null
	if is_instance_valid(_boss_rhythm):
		_boss_rhythm.call("cancel_pattern")
	_boss_banner.visible = false
	if _boss_banner_normal_style != null:
		_boss_banner.add_theme_stylebox_override("panel", _boss_banner_normal_style)
	_set_boss_fight_menu_lock(false)
	_reset_battle_spells(false)
	var rhythm_report: Dictionary = _compute_rhythm_grade_report(reward_coins, reward_pearls)
	var bonus_coins: int = int(rhythm_report.get("bonus_coins", 0))
	var bonus_pearls: int = int(rhythm_report.get("bonus_pearls", 0))
	var total_coins: int = reward_coins + bonus_coins
	var total_pearls: int = reward_pearls + bonus_pearls
	var grade_str: String = str(rhythm_report.get("grade", ""))
	var unlocked_fish_name: String = GameState.record_boss_victory(total_coins, total_pearls, boss_id, grade_str)
	# Sync +6 Bond XP gained from fighting together onto all surviving fish nodes!
	for child: Node in _fish_layer.get_children():
		if is_instance_valid(child) and child.has_method("refresh_bond_from_record"):
			var uid_s: String = str(child.get("fish_uid"))
			for rec: Dictionary in GameState.owned_fish:
				if str(rec.get("uid", "")) == uid_s:
					child.call("refresh_bond_from_record", rec)
					break
	_refresh_boss_button()
	if _shop_drawer.visible:
		_populate_shop_list()
	AudioManager.set_music_mode("reef")
	AudioManager.play_boss_victory()

	# Heroic AA Slow-Mo KO + Radial Golden Flash + Physical Coin/Pearl Loot Fountain!
	_trigger_ko_slowmo(0.56)
	_ko_flash_alpha = 0.72
	_boss_intro_timer = 0.0
	_battle_combo = 0
	_battle_combo_timer = 0.0
	_battle_embers.clear()
	_trigger_screen_shake(20.0, Vector2(0.0, -1.0))
	_spawn_hit_sparks(world_pos, 32, Color(1.0, 0.90, 0.36, 1.0), 190.0, 580.0, true)
	_spawn_slash_flash(world_pos, 0.0, 165.0, Color(1.0, 0.96, 0.58, 1.0), "cross")
	_spawn_ripple(world_pos, Color(1.0, 0.88, 0.36, 0.95), 240.0)
	_spawn_floating_text(world_pos + Vector2(0, -30), "+%s Coins!" % GameState.format_coins(total_coins), Color(1.0, 0.9, 0.36, 1.0), 42, true)
	_spawn_floating_text(world_pos + Vector2(0, -86), "+%d Pearls!" % total_pearls, Color(1.0, 0.82, 1.0, 1.0), 40, true)
	var drop: Dictionary = GameState.last_boss_charm_drop
	_spawn_ko_loot_fountain(world_pos, not drop.is_empty())
	var drop_suffix: String = ""
	if not drop.is_empty():
		var cname: String = str(drop.get("name", "Reef Charm"))
		_spawn_ripple(world_pos, Color(0.76, 0.48, 1.0, 0.96), 210.0)
		_spawn_floating_text(world_pos + Vector2(0, -124), "★ LOOT: %s!" % cname, Color(0.92, 0.78, 1.0, 1.0))
		drop_suffix = " • Looted %s!" % cname
	var grade_suffix: String = (" • %s-Rank Rhythm!" % grade_str) if grade_str != "" else ""
	var coin_mult: float = GameState.get_boss_income_multiplier()
	var boost_note: String = " • Coin Gen %.1fx!" % coin_mult if unlocked_fish_name != "" else ""
	if unlocked_fish_name != "":
		_show_toast("Defeated %s! Unlocked %s!%s%s%s" % [boss_name, unlocked_fish_name, boost_note, grade_suffix, drop_suffix])
	else:
		_show_toast("Victory! Defeated %s! (+%s C, +%d P)%s%s" % [boss_name, GameState.format_coins(total_coins), total_pearls, grade_suffix, drop_suffix])

	# Launch the Epic Full-Screen Boss Victory Celebration right after the 0.44s heroic KO slow-mo burst!
	var b_style: String = "crab"
	for b_cfg: Dictionary in GameState.boss_catalog:
		if str(b_cfg.get("id", "")) == boss_id:
			b_style = str(b_cfg.get("style", "crab"))
			break
	_queue_boss_victory_celebration({
		"boss_id": boss_id,
		"boss_name": boss_name,
		"boss_style": b_style,
		"reward_coins": total_coins,
		"reward_pearls": total_pearls,
		"unlocked_fish_name": unlocked_fish_name,
		"coin_mult": coin_mult,
		"charm_drop": drop.duplicate(true) if not drop.is_empty() else {},
		"rhythm_report": rhythm_report,
	})


func _on_boss_retreated() -> void:
	_active_boss = null
	if is_instance_valid(_boss_rhythm):
		_boss_rhythm.call("cancel_pattern")
	_reset_time_scale_immediate()
	_boss_intro_timer = 0.0
	_battle_combo = 0
	_battle_combo_timer = 0.0
	_battle_embers.clear()
	_boss_banner.visible = false
	if _boss_banner_normal_style != null:
		_boss_banner.add_theme_stylebox_override("panel", _boss_banner_normal_style)
	_set_boss_fight_menu_lock(false)
	_reset_battle_spells(false)
	_refresh_boss_button()
	AudioManager.set_music_mode("reef")
	_show_toast("The reef boss prevailed and slipped back into the deep...")
	GameState.ensure_not_softlocked()


func _on_boss_telegraph_started(special_name: String) -> void:
	AudioManager.play_boss_telegraph()
	_boss_name_label.text = "♪ %s — MATCH THE RHYTHM!" % special_name
	if _boss_banner_telegraph_style != null:
		_boss_banner.add_theme_stylebox_override("panel", _boss_banner_telegraph_style)
	if is_instance_valid(_active_boss) and _active_boss.has_method("get_combat_center"):
		var c: Vector2 = _active_boss.call("get_combat_center")
		_spawn_ripple(c, Color(1.0, 0.78, 0.28, 0.85), 140.0)


func _on_boss_rhythm_phase_requested(boss_style: String, special_name: String, is_enraged: bool, window_bonus: float) -> void:
	if not is_instance_valid(_boss_rhythm):
		return
	_toast_panel.visible = false
	_toast_timer = 0.0
	var info: Dictionary = _boss_rhythm.call("start_pattern", boss_style, is_enraged, window_bonus)
	var summary: String = str(info.get("summary", ""))
	if summary != "":
		_boss_name_label.text = "♪ %s  [%s]" % [special_name, summary]


func _compute_rhythm_grade_report(base_coins: int, base_pearls: int) -> Dictionary:
	var total_beats: int = _battle_rhythm_perfect + _battle_rhythm_great + _battle_rhythm_miss
	if total_beats <= 0:
		# Blitz KO before the first rhythm phase starts -> award full S-Rank!
		return {
			"grade": "S",
			"is_blitz": true,
			"accuracy_pct": 100,
			"perfect": 0,
			"great": 0,
			"miss": 0,
			"max_streak": 0,
			"bonus_pct": 20,
			"bonus_coins": maxi(10, int(round(float(base_coins) * 0.20))),
			"bonus_pearls": maxi(1, int(round(float(base_pearls) * 0.20))),
		}
	var weighted: float = float(_battle_rhythm_perfect) + float(_battle_rhythm_great) * 0.78
	var acc: float = clampf(weighted / float(total_beats), 0.0, 1.0)
	var acc_pct: int = int(round(acc * 100.0))
	var grade: String = "C"
	var bonus_pct: int = 0
	var bonus_coins: int = 0
	var bonus_pearls: int = 0
	if (acc >= 0.90 and _battle_rhythm_miss == 0) or acc >= 0.92:
		grade = "S"
		bonus_pct = 20
		bonus_coins = maxi(10, int(round(float(base_coins) * 0.20)))
		bonus_pearls = maxi(1, int(round(float(base_pearls) * 0.20)))
	elif acc >= 0.75:
		grade = "A"
		bonus_pct = 10
		bonus_coins = maxi(5, int(round(float(base_coins) * 0.10)))
		bonus_pearls = 1
	elif acc >= 0.50:
		grade = "B"
		bonus_pct = 5
		bonus_coins = maxi(5, int(round(float(base_coins) * 0.05)))
		bonus_pearls = 0
	return {
		"grade": grade,
		"accuracy_pct": acc_pct,
		"perfect": _battle_rhythm_perfect,
		"great": _battle_rhythm_great,
		"miss": _battle_rhythm_miss,
		"max_streak": _battle_rhythm_max_streak,
		"bonus_pct": bonus_pct,
		"bonus_coins": bonus_coins,
		"bonus_pearls": bonus_pearls,
	}


func _on_rhythm_beat_judged(grade: String, world_pos: Vector2, is_swipe: bool, swipe_dir: Vector2, streak: int) -> void:
	if not is_instance_valid(_active_boss) or not bool(_active_boss.call("is_alive")):
		return
	var boss_c: Vector2 = _active_boss.call("get_combat_center") if _active_boss.has_method("get_combat_center") else _active_boss.global_position
	if grade == "perfect":
		_battle_rhythm_perfect += 1
		_battle_rhythm_max_streak = maxi(_battle_rhythm_max_streak, streak)
	elif grade == "great":
		_battle_rhythm_great += 1
		_battle_rhythm_max_streak = maxi(_battle_rhythm_max_streak, streak)
	else:
		_battle_rhythm_miss += 1
	if grade == "perfect" or grade == "great":
		var is_perf: bool = (grade == "perfect")
		var chip_dmg: int = int(_active_boss.call("on_rhythm_beat_hit", is_perf, streak))
		_add_battle_combo(3 if is_perf else 2)
		_add_reef_rush_charge(11.0 if is_perf else 6.5)
		_trigger_hitstop(0.032 if is_perf else 0.018)
		_trigger_screen_shake(8.5 if is_perf else 4.5, swipe_dir if is_swipe else Vector2(0.0, -1.0))
		var fx_col: Color = Color(1.0, 0.94, 0.36, 1.0) if is_perf else Color(0.42, 0.98, 1.0, 1.0)
		_spawn_hit_sparks(world_pos, 14 if is_perf else 8, fx_col, 150.0, 380.0, true)
		_spawn_slash_flash(boss_c + Vector2(randf_range(-28.0, 28.0), randf_range(-22.0, 22.0)), swipe_dir.angle() if is_swipe else randf_range(-0.6, 0.6), 92.0 if is_perf else 64.0, fx_col, "cross" if is_perf else "slash")
		if chip_dmg > 0:
			_spawn_floating_text(boss_c + Vector2(randf_range(-24.0, 24.0), -44.0), "-%d" % chip_dmg, fx_col, 36 if is_perf else 30, is_perf)
	else:
		# Missed beat or wrong swipe direction -> heavy boss punishment strike on your fish!
		_active_boss.call("on_rhythm_beat_missed")
	_refresh_battle_spell_buttons()


func _on_boss_rhythm_punish_hit(origin: Vector2, damage: int, hit_count: int) -> void:
	_spawn_ripple(origin, Color(1.0, 0.20, 0.16, 0.96), 290.0)
	_spawn_hit_sparks(origin, 18, Color(1.0, 0.30, 0.20, 1.0), 170.0, 440.0, true)
	_trigger_screen_shake(18.0, Vector2(0.0, 1.0))
	if hit_count > 0:
		_spawn_floating_text(origin + Vector2(0.0, -72.0), "BOSS CRUSH! -%d" % damage, Color(1.0, 0.32, 0.24, 1.0), 42, true)


func _on_rhythm_pattern_completed(perfect_count: int, great_count: int, miss_count: int, total_beats: int, world_center: Vector2) -> void:
	if not is_instance_valid(_active_boss):
		return
	var res: Dictionary = _active_boss.call("on_rhythm_pattern_finished", perfect_count, great_count, miss_count, total_beats)
	var outcome: String = str(res.get("result", ""))
	var dealt: int = int(res.get("damage", 0))
	if outcome == "all_perfect":
		AudioManager.play_rhythm_break(true)
		_spawn_floating_text(world_center + Vector2(0.0, -64.0), "★ ALL PERFECT! RHYTHM BREAK! ★", Color(1.0, 0.96, 0.38, 1.0), 44, true)
	elif outcome == "full_clear":
		AudioManager.play_rhythm_break(false)
		_spawn_floating_text(world_center + Vector2(0.0, -56.0), "★ RHYTHM BREAK! ★", Color(0.54, 1.0, 0.92, 1.0), 42, true)
	elif outcome == "partial" and dealt > 0:
		AudioManager.play_stun_hit()
		_spawn_floating_text(world_center + Vector2(0.0, -48.0), "GUARD COUNTER! -%d" % dealt, Color(0.62, 0.96, 1.0, 1.0), 34, false)
	elif outcome == "failed":
		_show_toast("Missed the rhythm! Watch the beat rings & arrows to protect your squad!")
	_refresh_battle_spell_buttons()


func _on_boss_telegraph_ended() -> void:
	if _boss_normal_title != "":
		_boss_name_label.text = _boss_normal_title
	if _boss_banner_normal_style != null:
		_boss_banner.add_theme_stylebox_override("panel", _boss_banner_normal_style)


func _on_boss_parried(counter_damage: int, world_pos: Vector2) -> void:
	GameState.record_boss_parry()
	_add_reef_rush_charge(26.0)
	_add_battle_combo(5)
	_trigger_hitstop(0.065)
	AudioManager.play_parry_success()
	_trigger_screen_shake(16.0, Vector2(0.0, -1.0))
	_spawn_hit_sparks(world_pos, 22, Color(1.0, 0.94, 0.36, 1.0), 180.0, 480.0, true)
	_spawn_slash_flash(world_pos, 0.0, 125.0, Color(1.0, 0.96, 0.62, 1.0), "cross")
	_spawn_ripple(world_pos, Color(1.0, 0.92, 0.36, 0.95), 180.0)
	_spawn_ripple(world_pos, Color(1.0, 1.0, 0.88, 0.9), 105.0)
	_spawn_floating_text(world_pos + Vector2(0, -48), "PARRY! -%d" % counter_damage, Color(1.0, 0.94, 0.38, 1.0), 48, true)

	# Celestial Sea Dragon Apex Skill: Perfect Parry triggers an immediate 1.5x squad flurry!
	var has_sea_dragon: bool = false
	for child: Node in _fish_layer.get_children():
		if not is_instance_valid(child):
			continue
		if child.has_method("is_alive") and not bool(child.call("is_alive")):
			continue
		var sp: FishSpecies = child.get("species") as FishSpecies
		if sp != null and sp.id == "sea_dragon":
			has_sea_dragon = true
			break

	if has_sea_dragon and is_instance_valid(_active_boss) and bool(_active_boss.call("is_alive")):
		_spawn_ripple(world_pos, Color(0.46, 0.96, 1.0, 0.95), 210.0)
		_spawn_floating_text(world_pos + Vector2(0, -90), "STARLIGHT FLURRY!", Color(0.58, 0.98, 1.0, 1.0))
		for child: Node in _fish_layer.get_children():
			if is_instance_valid(_active_boss) and bool(_active_boss.call("is_alive")) and child.has_method("trigger_flurry_strike"):
				child.call("trigger_flurry_strike", _active_boss)
		_show_toast("Perfect Parry + Starlight Flurry! Sea Dragon led a 1.5x squad strike!")
	else:
		_show_toast("Perfect Parry! Stunned boss & dealt %d counter damage!" % counter_damage)


func _on_boss_venom_ticked(amount: int, world_pos: Vector2) -> void:
	_spawn_floating_text(world_pos, "Venom -%d" % amount, Color(0.84, 0.42, 1.0, 1.0))


func _on_boss_armor_broken(world_pos: Vector2) -> void:
	_spawn_floating_text(world_pos, "ARMOR BROKEN!", Color(1.0, 0.84, 0.34, 1.0))
	_spawn_ripple(world_pos, Color(1.0, 0.82, 0.32, 0.78), 72.0)


func _on_fish_bubble_shielded(world_pos: Vector2) -> void:
	_spawn_floating_text(world_pos + Vector2(0, -24), "SHIELD!", Color(0.58, 0.96, 1.0, 1.0))
	_spawn_ripple(world_pos, Color(0.55, 0.96, 1.0, 0.72), 52.0)
	AudioManager.play_ally_heal()


func _on_fish_critical_hit(amount: int, world_pos: Vector2) -> void:
	_spawn_floating_text(world_pos, "CRIT! -%d" % amount, Color(1.0, 0.86, 0.22, 1.0), 44, true)
	_spawn_hit_sparks(world_pos, 14, Color(1.0, 0.86, 0.24, 1.0), 160.0, 420.0, false)
	_spawn_slash_flash(world_pos, randf_range(-0.6, 0.6), 88.0, Color(1.0, 0.94, 0.44, 1.0), "cross")
	_trigger_hitstop(0.036)
	_trigger_screen_shake(7.5, Vector2(randf_range(-1.0, 1.0), -0.8))
	_add_battle_combo(2)
	AudioManager.play_crit_hit()
	_add_reef_rush_charge(3.5)


func _on_fish_thorns_reflected(amount: int, world_pos: Vector2) -> void:
	_spawn_floating_text(world_pos, "Thorns -%d" % amount, Color(1.0, 0.74, 0.32, 1.0))


func _on_fish_dodged(world_pos: Vector2) -> void:
	_spawn_floating_text(world_pos, "DODGE!", Color(0.46, 0.96, 1.0, 1.0))
	_spawn_ripple(world_pos, Color(0.46, 0.96, 1.0, 0.72), 48.0)


func _handle_water_finger_play(world_pos: Vector2, force_ripple: bool) -> void:
	## Dragging a finger across the cozy tank makes sparkling water currents, lets nearby fish surf/chase, and pets any fish touched!
	if is_instance_valid(_active_boss):
		return
	var clamped := Vector2(
		clampf(world_pos.x, _swim_bounds.position.x, _swim_bounds.end.x),
		clampf(world_pos.y, _water_surface_y, _sand_floor_y)
	)
	var prev_pos: Vector2 = _water_touch_prev_pos
	var drag_vec: Vector2 = clamped - prev_pos
	_water_touch_prev_pos = clamped
	var drag_len: float = drag_vec.length()
	var wave_dir: Vector2 = drag_vec.normalized() if drag_len > 1.0 else Vector2.ZERO
	var wave_strength: float = clampf(drag_len / 26.0, 0.35, 1.35) if not force_ripple else 0.95

	if force_ripple or clamped.distance_to(_water_touch_last_ripple) >= 24.0:
		_water_touch_last_ripple = clamped
		_water_trail_pts.append({
			"pos": clamped,
			"life": 0.48,
			"flip_y": -1.0 if (_water_trail_pts.size() % 2 == 1) else 1.0,
			"strength": wave_strength,
		})
		if _water_trail_pts.size() > 28:
			_water_trail_pts.pop_front()
		_spawn_ripple(clamped, Color(0.72, 0.98, 1.0, 0.72), 54.0 + wave_strength * 14.0)
		if drag_len >= 12.0 or force_ripple:
			_spawn_hit_sparks(clamped, 2, Color(0.78, 0.99, 1.0, 0.92), 38.0, 125.0, true)

	# Pop any coin or pearl bubbles swept by the finger drag wave (segment-tested so fast swipes never miss!)
	for bnode: Node in get_tree().get_nodes_in_group("bubble_drops"):
		if not is_instance_valid(bnode) or not (bnode is Node2D):
			continue
		if bnode.has_method("is_collected") and bool(bnode.call("is_collected")):
			continue
		var b2d: Node2D = bnode as Node2D
		var bpos: Vector2 = b2d.global_position
		var hr_v: Variant = b2d.get("hit_radius")
		var hit_r: float = maxf(float(hr_v) if hr_v != null else 74.0, 74.0)
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(bpos, prev_pos, clamped) if drag_len > 1.0 else clamped
		if bpos.distance_to(closest) <= hit_r and b2d.has_method("collect"):
			var pv_v: Variant = b2d.get("pearl_value")
			var is_pearl_b: bool = (int(pv_v) > 0) if pv_v != null else false
			b2d.call("collect")
			_spawn_ripple(bpos, Color(0.92, 0.68, 1.0, 0.92) if is_pearl_b else Color(1.0, 0.92, 0.52, 0.88), 62.0)

	# Displace & swirl nearby food flakes along the drag wave current!
	for fnode: Node in get_tree().get_nodes_in_group("food_flakes"):
		if is_instance_valid(fnode) and fnode.has_method("apply_water_wave"):
			fnode.call("apply_water_wave", clamped, wave_dir, wave_strength)
	for child: Node in _fish_layer.get_children():
		if not is_instance_valid(child) or not (child is Node2D):
			continue
		var f: Node2D = child as Node2D
		var d: float = f.global_position.distance_to(clamped)
		if d <= 68.0 and f.has_method("on_petted"):
			f.call("on_petted", clamped)
		elif d <= 300.0 and f.has_method("react_to_finger_ripple"):
			f.call("react_to_finger_ripple", clamped)


func _on_fish_petted(world_pos: Vector2, bond_xp_gained: int, leveled_up: bool, new_level: int, bonus_coins: int) -> void:
	_spawn_ripple(world_pos, Color(1.0, 0.56, 0.78, 0.88), 64.0)
	AudioManager.play_haptic_light()
	if leveled_up:
		AudioManager.play_parry_success()
		_spawn_ripple(world_pos, Color(1.0, 0.88, 0.42, 0.95), 115.0)
		_spawn_floating_text(world_pos + Vector2(0, -14), "♥ BOND LV.%d! ♥" % new_level, Color(1.0, 0.62, 0.84, 1.0))
	elif bond_xp_gained > 0:
		AudioManager.play_bubble_pop(true)
		_spawn_floating_text(world_pos, "♥ +Bond", Color(1.0, 0.66, 0.84, 1.0))
	else:
		_spawn_floating_text(world_pos, "♥", Color(1.0, 0.66, 0.84, 0.95))
	if bonus_coins > 0:
		_spawn_floating_text(world_pos + Vector2(0, -48), "Lucky +%s C!" % GameState.format_coins(bonus_coins), Color(1.0, 0.92, 0.36, 1.0))


func _on_boss_aoe_cleave_hit(origin: Vector2, radius: float, hit_count: int) -> void:
	if hit_count >= 1:
		_spawn_hit_sparks(origin, 10 if hit_count >= 2 else 6, Color(1.0, 0.36, 0.22, 1.0), 140.0, 340.0, true)
		_spawn_ripple(origin, Color(1.0, 0.52, 0.22, 0.78), minf(radius, 215.0))
		_trigger_screen_shake(8.5 if hit_count >= 2 else 4.5, Vector2(0.0, 1.0))


func _on_boss_enraged(world_pos: Vector2) -> void:
	AudioManager.play_boss_appear()
	AudioManager.set_boss_enraged(true)
	_trigger_screen_shake(14.0)
	_spawn_ripple(world_pos, Color(1.0, 0.18, 0.14, 0.94), 220.0)
	_spawn_floating_text(world_pos + Vector2(0, -78), "ENRAGED!", Color(1.0, 0.26, 0.18, 1.0))
	if not _boss_normal_title.begins_with("[ENRAGED] "):
		_boss_normal_title = "[ENRAGED] " + _boss_normal_title
		if is_instance_valid(_active_boss) and not bool(_active_boss.call("is_telegraphing")):
			_boss_name_label.text = _boss_normal_title
	_show_toast("Boss ENRAGED! Attacks faster with wider AoE strikes!")


func _on_boss_stunned(world_pos: Vector2) -> void:
	AudioManager.play_stun_hit()
	_spawn_ripple(world_pos, Color(0.42, 0.96, 1.0, 0.88), 96.0)
	_spawn_floating_text(world_pos + Vector2(0, -28), "STUNNED!", Color(0.55, 0.98, 1.0, 1.0))


func _on_fish_ally_healed(amount: int, world_pos: Vector2, healer_pos: Vector2) -> void:
	_spawn_floating_text(world_pos + Vector2(0, -22), "+%d HP" % amount, Color(0.45, 0.98, 0.62, 1.0), 30, false)
	_spawn_ripple(world_pos, Color(0.42, 0.96, 0.62, 0.68), 46.0)
	if healer_pos.distance_to(world_pos) > 24.0:
		_on_fish_combat_vfx("heal_beam", healer_pos, world_pos, Color(0.42, 1.0, 0.68, 1.0))
	var now: int = Time.get_ticks_msec()
	if now - _last_heal_sfx_msec >= 220:
		_last_heal_sfx_msec = now
		AudioManager.play_ally_heal()


func _on_fish_took_damage(amount: int, world_pos: Vector2) -> void:
	_spawn_floating_text(world_pos, "-%d" % amount, Color(1.0, 0.34, 0.28, 1.0), 34, false)
	_spawn_hit_sparks(world_pos, 6, Color(1.0, 0.36, 0.28, 1.0), 90.0, 230.0, true)
	AudioManager.play_boss_pinch()


func _on_fish_died(_fish_uid: String, fish_name: String, world_pos: Vector2) -> void:
	_spawn_ripple(world_pos, Color(1.0, 0.35, 0.35, 0.8), 64.0)
	_spawn_floating_text(world_pos + Vector2(0, -18), "%s fell!" % fish_name, Color(1.0, 0.45, 0.42, 1.0))
	AudioManager.play_fish_die()
	_trigger_screen_shake(7.0)
	_show_toast("%s fell in battle and was lost!" % fish_name)
	_refresh_hud()


func try_consume_phoenix_revive() -> bool:
	if _phoenix_revive_available:
		_phoenix_revive_available = false
		return true
	return false


func _on_fish_revived_by_phoenix(fish_name: String, world_pos: Vector2) -> void:
	_spawn_ripple(world_pos, Color(1.0, 0.82, 0.3, 0.95), 115.0)
	_spawn_floating_text(world_pos + Vector2(0, -28), "PHOENIX REVIVE!", Color(1.0, 0.9, 0.42, 1.0))
	AudioManager.play_shiny_hatch()
	_show_toast("Phoenix Pearl revived %s with 60%% HP!" % fish_name)


func _on_fish_shiny_downed(fish_name: String, world_pos: Vector2) -> void:
	_spawn_ripple(world_pos, Color(1.0, 0.88, 0.38, 0.9), 88.0)
	_spawn_floating_text(world_pos + Vector2(0, -28), "★ REVIVING...", Color(1.0, 0.92, 0.44, 1.0))
	AudioManager.play_ally_heal()
	AudioManager.play_haptic_medium()


func _on_fish_shiny_revived(fish_name: String, world_pos: Vector2) -> void:
	_spawn_ripple(world_pos, Color(0.96, 0.56, 1.0, 0.98), 135.0)
	_spawn_floating_text(world_pos + Vector2(0, -34), "★ RAINBOW REVIVE!", Color(1.0, 0.92, 0.56, 1.0))
	AudioManager.play_shiny_hatch()
	_show_toast("★ Mastered Rainbow %s revived at 100%% HP!" % fish_name)


func _on_fish_removed(_fish_uid: String) -> void:
	_refresh_hud()
	if _shop_drawer.visible:
		_populate_shop_list()


func _refresh_boss_button() -> void:
	var is_fighting: int = 1 if is_instance_valid(_active_boss) else 0
	if is_fighting == 1:
		_boss_btn.disabled = false
		_boss_btn.text = "Flee Fight"
		if _last_boss_btn_fighting != 1:
			_last_boss_btn_fighting = 1
			_style_pill_button(_boss_btn, Color(0.84, 0.46, 0.14, 1.0), Color(1.0, 0.98, 0.94, 1.0))
	else:
		var cfg: Dictionary = GameState.get_next_boss_config()
		_boss_btn.disabled = false
		_boss_btn.text = str(cfg.get("button_label", "Boss: Reef Crab"))
		if _last_boss_btn_fighting != 0:
			_last_boss_btn_fighting = 0
			_style_pill_button(_boss_btn, Color(0.86, 0.27, 0.23, 1.0), Color(1.0, 0.97, 0.95, 1.0))


func _spawn_bubble_drop(world_pos: Vector2, coin_value: int, pearl_value: int) -> void:
	var bubble: Node2D = BUBBLE_SCENE.instantiate() as Node2D
	bubble.global_position = world_pos
	bubble.call("setup", coin_value, pearl_value, _water_surface_y + 38.0)
	bubble.connect("collected", _on_bubble_collected)
	_bubble_layer.add_child(bubble)


func _get_decor_default_y(decor_style: String) -> float:
	match decor_style:
		"shell":
			return _sand_floor_y + 86.0
		"chest":
			return _sand_floor_y + 62.0
		"coral":
			return _sand_floor_y + 94.0
		"volcano":
			return _sand_floor_y + 92.0
		"kelp":
			return _sand_floor_y + 36.0
		"breeding_nest":
			return _sand_floor_y + 142.0
		"anemone":
			return _sand_floor_y + 50.0
		"lighthouse":
			return _sand_floor_y + 14.0
		"crystal":
			return _sand_floor_y - 14.0
		"temple":
			return _sand_floor_y + 4.0
		_:
			return _sand_floor_y + 40.0


func _get_decor_base_pos(item: DecorItem, w: float = -1.0) -> Vector2:
	var vw: float = w if w > 0.0 else _viewport_size.x
	var nx: float = GameState.get_decor_anchor_x(item.id)
	var y_off: float = GameState.get_decor_y_offset(item.id)
	return Vector2(nx * vw, _get_decor_default_y(item.decor_style) + y_off)


func _get_clam_world_pos() -> Vector2:
	var item: DecorItem = GameState.get_decor(GameState.CLAM_DECOR_ID)
	if item != null:
		return _get_decor_base_pos(item)
	return Vector2(0.27 * _viewport_size.x, _sand_floor_y + 16.0)


func _get_chest_world_pos() -> Vector2:
	var item: DecorItem = GameState.get_decor(GameState.CHEST_DECOR_ID)
	if item != null:
		return _get_decor_base_pos(item)
	return Vector2(0.45 * _viewport_size.x, _sand_floor_y + 22.0)


func _get_volcano_world_pos() -> Vector2:
	var item: DecorItem = GameState.get_decor(GameState.VOLCANO_DECOR_ID)
	if item != null:
		return _get_decor_base_pos(item)
	return Vector2(0.76 * _viewport_size.x, _sand_floor_y + 14.0)


func _is_point_on_treasure_chest(world_pos: Vector2) -> bool:
	if not GameState.has_treasure_chest():
		return false
	var chest_center: Vector2 = _get_chest_world_pos() + Vector2(0.0, -34.0)
	var delta: Vector2 = world_pos - chest_center
	return absf(delta.x) <= 78.0 and absf(delta.y) <= 74.0


func _get_breeding_nest_world_pos() -> Vector2:
	var item: DecorItem = GameState.get_decor(GameState.BREEDING_NEST_DECOR_ID)
	if item != null:
		return _get_decor_base_pos(item)
	return Vector2(0.554 * _viewport_size.x, _sand_floor_y + 142.0)


func _is_point_on_breeding_nest(world_pos: Vector2) -> bool:
	if not GameState.has_breeding_nest():
		return false
	var nest_center: Vector2 = _get_breeding_nest_world_pos() + Vector2(0.0, -38.0)
	var delta: Vector2 = world_pos - nest_center
	return absf(delta.x) <= 84.0 and absf(delta.y) <= 78.0


func _build_breeding_popup() -> void:
	var modal_layer: Node = $ModalLayer
	var root_ctrl := Control.new()
	root_ctrl.name = "BreedingPopup"
	root_ctrl.visible = false
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.add_child(root_ctrl)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.03, 0.11, 0.19, 0.74)
	root_ctrl.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(880, 900)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.98, 0.95, 0.89, 1.0)
	card_style.border_color = Color(0.94, 0.50, 0.70, 1.0)
	card_style.set_border_width_all(5)
	card_style.set_corner_radius_all(32)
	card_style.set_content_margin_all(32)
	card.add_theme_stylebox_override("panel", card_style)
	center.add_child(card)

	var outer_vbox := VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 18)
	card.add_child(outer_vbox)

	var header := HBoxContainer.new()
	outer_vbox.add_child(header)

	var title_vbox := VBoxContainer.new()
	title_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vbox.add_theme_constant_override("separation", 4)
	header.add_child(title_vbox)

	var title_lbl := Label.new()
	title_lbl.text = "Coral Breeding Nest"
	title_lbl.add_theme_font_size_override("font_size", 40)
	title_lbl.add_theme_color_override("font_color", Color(0.46, 0.16, 0.34, 1.0))
	title_vbox.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "Pair 2 same-species fish (12h) -> Missing-color baby! (Ad = 2!)"
	sub_lbl.add_theme_font_size_override("font_size", 21)
	sub_lbl.add_theme_color_override("font_color", Color(0.32, 0.44, 0.52, 1.0))
	title_vbox.add_child(sub_lbl)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(124, 64)
	close_btn.add_theme_font_size_override("font_size", 24)
	_style_pill_button(close_btn, Color(0.24, 0.46, 0.56, 1.0), Color(1.0, 0.99, 0.96, 1.0))
	close_btn.pressed.connect(_close_breeding_popup)
	header.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_script(TOUCH_SCROLL_SCRIPT)
	outer_vbox.add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 16)
	scroll.add_child(content)

	_breeding_popup = root_ctrl
	_breeding_scroll = scroll
	_breeding_content_vbox = content


func _open_breeding_popup() -> void:
	if is_instance_valid(_active_boss) or not GameState.has_breeding_nest() or _breeding_popup == null:
		return
	_exit_decor_edit_mode(true)
	AudioManager.play_ui_tap()
	_close_shop_drawer()
	_close_settings_popup()
	_close_collection_popup()
	_close_fish_inspect()
	_close_relics_popup()
	_close_quests_popup()
	_close_boss_challenge_popup()
	_breeding_ui_tick = 0.0
	_refresh_breeding_ui()
	_breeding_popup.visible = true


func _close_breeding_popup() -> void:
	if _breeding_popup == null:
		return
	if _breeding_popup.visible:
		AudioManager.play_ui_tap()
	_breeding_popup.visible = false


func _on_breeding_updated() -> void:
	if _breeding_popup != null and _breeding_popup.visible:
		_refresh_breeding_ui()
	if _shop_drawer.visible and _active_shop_tab == "decor":
		_populate_shop_list()


func _refresh_breeding_ui() -> void:
	if _breeding_content_vbox == null:
		return
	_breeding_progress_bar = null
	_breeding_time_label = null
	for child: Node in _breeding_content_vbox.get_children():
		child.queue_free()

	if GameState.is_breeding_active():
		var sid: String = str(GameState.breeding_state.get("species_id", "guppy"))
		var sp: FishSpecies = GameState.get_species(sid)
		var sp_name: String = sp.display_name if sp != null else sid
		var pa: String = str(GameState.breeding_state.get("parent_a_name", "Fish"))
		var pb: String = str(GameState.breeding_state.get("parent_b_name", "Fish"))
		var is_ready: bool = GameState.is_breeding_ready()
		var missing_cnt: int = GameState.get_missing_color_variants_for_species(sid).size()

		var panel := PanelContainer.new()
		var p_style := StyleBoxFlat.new()
		p_style.bg_color = Color(1.0, 0.96, 0.88, 1.0) if is_ready else Color(0.95, 0.93, 0.98, 1.0)
		p_style.border_color = Color(0.98, 0.72, 0.18, 1.0) if is_ready else Color(0.86, 0.46, 0.68, 0.92)
		p_style.set_border_width_all(4)
		p_style.set_corner_radius_all(24)
		p_style.set_content_margin_all(26)
		panel.add_theme_stylebox_override("panel", p_style)
		_breeding_content_vbox.add_child(panel)

		var box := VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 16)
		panel.add_child(box)

		if sp != null:
			var icon_holder := CenterContainer.new()
			icon_holder.add_child(_build_fish_icon(sp, false, "classic"))
			box.add_child(icon_holder)

		var heading := Label.new()
		heading.text = ("★ %s Egg Ready to Hatch! ★" % sp_name) if is_ready else ("Incubating %s Egg..." % sp_name)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading.add_theme_font_size_override("font_size", 32)
		heading.add_theme_color_override("font_color", Color(0.62, 0.24, 0.08, 1.0) if is_ready else Color(0.38, 0.16, 0.42, 1.0))
		box.add_child(heading)

		var parents_lbl := Label.new()
		parents_lbl.text = "Parents: %s & %s  •  %d Missing Color%s Left" % [pa, pb, missing_cnt, "" if missing_cnt == 1 else "s"]
		parents_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		parents_lbl.add_theme_font_size_override("font_size", 22)
		parents_lbl.add_theme_color_override("font_color", Color(0.24, 0.42, 0.50, 1.0))
		box.add_child(parents_lbl)

		if is_ready:
			var free_slots: int = maxi(0, GameState.get_max_fish_capacity() - GameState.owned_fish.size())
			var slots_lbl := Label.new()
			slots_lbl.text = "Free Tank Slots: %d  (Hatch 1 = 1 slot • Watch Ad 2x = 2 slots)" % free_slots
			slots_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			slots_lbl.add_theme_font_size_override("font_size", 21)
			slots_lbl.add_theme_color_override("font_color", Color(0.18, 0.52, 0.34, 1.0) if free_slots >= 2 else Color(0.76, 0.34, 0.16, 1.0))
			box.add_child(slots_lbl)

			var hatch1_btn := Button.new()
			hatch1_btn.custom_minimum_size = Vector2(0, 82)
			hatch1_btn.add_theme_font_size_override("font_size", 26)
			hatch1_btn.text = "Hatch 1 Baby (New Missing Color!)" if missing_cnt > 0 else "Hatch 1 Baby"
			hatch1_btn.disabled = free_slots < 1 or _ad_request_in_flight
			_style_pill_button(hatch1_btn, Color(0.20, 0.62, 0.52, 1.0), Color(1.0, 0.99, 0.96, 1.0))
			hatch1_btn.pressed.connect(func() -> void: _on_hatch_breeding_pressed(false))
			box.add_child(hatch1_btn)

			var hatch2_btn := Button.new()
			hatch2_btn.custom_minimum_size = Vector2(0, 88)
			hatch2_btn.add_theme_font_size_override("font_size", 26)
			hatch2_btn.text = "★ Watch Ad -> Hatch 2 Babies (2 New Colors!)" if missing_cnt >= 2 else "★ Watch Ad -> Hatch 2 Babies!"
			hatch2_btn.disabled = free_slots < 2 or _ad_request_in_flight
			_style_pill_button(hatch2_btn, Color(0.92, 0.56, 0.14, 1.0), Color(0.18, 0.08, 0.02, 1.0))
			hatch2_btn.pressed.connect(func() -> void: _on_hatch_breeding_pressed(true))
			box.add_child(hatch2_btn)

			if free_slots < 2:
				var tip := Label.new()
				tip.text = "Tip: Release fish in your tank to free up slots — your ready egg stays safe!"
				tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				tip.add_theme_font_size_override("font_size", 19)
				tip.add_theme_color_override("font_color", Color(0.48, 0.36, 0.26, 0.95))
				box.add_child(tip)
		else:
			var rem_sec: int = GameState.get_breeding_remaining_seconds()
			var dur_sec: int = maxi(1, int(GameState.breeding_state.get("duration_sec", GameState.BREEDING_DURATION_SECONDS)))
			var pct: float = clampf(1.0 - float(rem_sec) / float(dur_sec), 0.0, 1.0)

			var bar := ProgressBar.new()
			bar.custom_minimum_size = Vector2(0, 34)
			bar.max_value = 100.0
			bar.value = pct * 100.0
			bar.show_percentage = false
			_breeding_progress_bar = bar
			box.add_child(bar)

			var time_lbl := Label.new()
			time_lbl.text = "Time Remaining: %s" % GameState.format_breeding_remaining()
			_breeding_time_label = time_lbl
			time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			time_lbl.add_theme_font_size_override("font_size", 28)
			time_lbl.add_theme_color_override("font_color", Color(0.48, 0.18, 0.44, 1.0))
			box.add_child(time_lbl)

			var info_lbl := Label.new()
			info_lbl.text = "Hatches a guaranteed color variation you don't own yet!\nWatch an Ad when ready to hatch 2 babies with 2 different missing colors!"
			info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info_lbl.add_theme_font_size_override("font_size", 20)
			info_lbl.add_theme_color_override("font_color", Color(0.28, 0.42, 0.50, 0.95))
			box.add_child(info_lbl)

			var cancel_btn := Button.new()
			cancel_btn.custom_minimum_size = Vector2(240, 56)
			cancel_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			cancel_btn.text = "Cancel Egg"
			cancel_btn.add_theme_font_size_override("font_size", 21)
			_style_pill_button(cancel_btn, Color(0.68, 0.34, 0.34, 0.92), Color(1.0, 0.98, 0.96, 1.0))
			cancel_btn.pressed.connect(func() -> void:
				AudioManager.play_ui_tap()
				GameState.cancel_breeding()
			)
			box.add_child(cancel_btn)
	else:
		# Idle Nest: show every species with 2+ fish in tank so player can start breeding!
		var pairs: Array[Dictionary] = GameState.get_breedable_species_pairs()
		if pairs.is_empty():
			var empty_card := PanelContainer.new()
			var es := StyleBoxFlat.new()
			es.bg_color = Color(0.95, 0.92, 0.86, 1.0)
			es.border_color = Color(0.76, 0.66, 0.58, 0.78)
			es.set_border_width_all(3)
			es.set_corner_radius_all(22)
			es.set_content_margin_all(28)
			empty_card.add_theme_stylebox_override("panel", es)
			var elbl := Label.new()
			elbl.text = "No Same-Species Pairs Ready Yet!\n\nAdopt at least 2 fish of the same species in the Fish Shop, then tap here to start a 12h Reef Egg for a color you haven't collected yet!"
			elbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			elbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			elbl.add_theme_font_size_override("font_size", 23)
			elbl.add_theme_color_override("font_color", Color(0.24, 0.38, 0.46, 1.0))
			empty_card.add_child(elbl)
			_breeding_content_vbox.add_child(empty_card)
		else:
			for p: Dictionary in pairs:
				var sid: String = str(p["species_id"])
				var sp: FishSpecies = GameState.get_species(sid)
				if sp == null:
					continue
				var missing_cnt: int = int(p["missing_count"])
				var total_v: int = int(p["total_variants"])
				var row := PanelContainer.new()
				var rs := StyleBoxFlat.new()
				rs.bg_color = Color(0.99, 0.97, 0.92, 1.0)
				rs.border_color = Color(0.88, 0.48, 0.68, 0.85)
				rs.set_border_width_all(3)
				rs.set_corner_radius_all(20)
				rs.set_content_margin_all(16)
				row.add_theme_stylebox_override("panel", rs)

				var hb := HBoxContainer.new()
				hb.add_theme_constant_override("separation", 16)
				row.add_child(hb)

				hb.add_child(_build_fish_icon(sp, false, "classic"))

				var info := VBoxContainer.new()
				info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				info.alignment = BoxContainer.ALIGNMENT_CENTER
				info.add_theme_constant_override("separation", 4)
				hb.add_child(info)

				var nl := Label.new()
				nl.text = "%s (%d in tank)" % [sp.display_name, int(p["count"])]
				nl.add_theme_font_size_override("font_size", 25)
				nl.add_theme_color_override("font_color", Color(0.14, 0.30, 0.40, 1.0))
				info.add_child(nl)

				var dl := Label.new()
				dl.text = ("Pair: %s & %s • %d/%d colors missing!" % [str(p["parent_a_name"]), str(p["parent_b_name"]), missing_cnt, total_v]) if missing_cnt > 0 else ("Pair: %s & %s • ★ All 9/9 Colors Collected!" % [str(p["parent_a_name"]), str(p["parent_b_name"])])
				dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				dl.add_theme_font_size_override("font_size", 19)
				dl.add_theme_color_override("font_color", Color(0.64, 0.24, 0.56, 1.0) if missing_cnt > 0 else Color(0.24, 0.54, 0.38, 1.0))
				info.add_child(dl)

				var breed_btn := Button.new()
				breed_btn.custom_minimum_size = Vector2(180, 68)
				breed_btn.text = "Breed\n(12h)"
				breed_btn.add_theme_font_size_override("font_size", 22)
				_style_pill_button(breed_btn, Color(0.88, 0.38, 0.60, 1.0), Color(1.0, 0.99, 0.96, 1.0))
				breed_btn.pressed.connect(_on_breed_pair_pressed.bind(sid))
				hb.add_child(breed_btn)

				_breeding_content_vbox.add_child(row)

	if _breeding_scroll != null and _breeding_scroll.has_method("apply_touch_filters"):
		_breeding_scroll.call_deferred("apply_touch_filters")


func _on_breed_pair_pressed(species_id: String) -> void:
	var res: Dictionary = GameState.start_breeding(species_id)
	if bool(res.get("ok", false)):
		AudioManager.play_purchase()
		AudioManager.play_haptic_light()
		_spawn_ripple(_get_breeding_nest_world_pos() + Vector2(0.0, -34.0), Color(1.0, 0.58, 0.78, 0.9), 110.0)
	else:
		_show_toast(str(res.get("error", "Could not start breeding.")))


func _on_hatch_breeding_pressed(use_ad_2x: bool) -> void:
	if _ad_request_in_flight:
		return
	var wanted: int = 2 if use_ad_2x else 1
	var free_slots: int = GameState.get_max_fish_capacity() - GameState.owned_fish.size()
	if free_slots < wanted:
		_show_toast("Need %d free tank slot%s! Release a fish first — your egg stays safe." % [wanted, "s" if wanted > 1 else ""])
		return

	if not use_ad_2x:
		_execute_breeding_hatch(1)
		return

	_ad_request_in_flight = true
	_refresh_breeding_ui()
	AdManager.show_rewarded_ad("breeding_nest_2x_babies", func(reward_granted: bool) -> void:
		_ad_request_in_flight = false
		if reward_granted:
			_execute_breeding_hatch(2)
		else:
			_show_toast("Ad skipped — your ready egg is still waiting in the Nest!")
			_refresh_breeding_ui()
	)


func _execute_breeding_hatch(baby_count: int) -> void:
	_suppress_mastery_during_hatch = true
	var res: Dictionary = GameState.claim_breeding_babies(baby_count)
	_suppress_mastery_during_hatch = false
	if bool(res.get("ok", false)):
		var raw_babies: Array = res.get("babies", []) as Array
		var babies: Array[Dictionary] = []
		for b: Variant in raw_babies:
			if b is Dictionary:
				babies.append(b as Dictionary)
		_close_breeding_popup()
		_start_egg_hatch_celebration(babies)
		var nest_col: Color = _hatch_primary_color
		nest_col.a = 0.96
		_spawn_ripple(_get_breeding_nest_world_pos() + Vector2(0.0, -40.0), nest_col, 185.0 if _hatch_max_tier >= 2 else 145.0)
	else:
		_show_toast(str(res.get("error", "Could not hatch egg.")))
		if _breeding_popup != null and _breeding_popup.visible:
			_refresh_breeding_ui()


func _update_treasure_chest(delta: float) -> void:
	if not GameState.has_treasure_chest():
		_chest_open_amount = 0.0
		_chest_was_ready = false
		_chest_jiggle = 0.0
		return
	var is_ready: bool = GameState.is_treasure_chest_ready()
	if is_ready and not _chest_was_ready:
		_chest_was_ready = true
		_spawn_ripple(_get_chest_world_pos() + Vector2(0.0, -36.0), Color(1.0, 0.88, 0.36, 0.9), 96.0)
		AudioManager.play_clam_open()
	elif not is_ready:
		_chest_was_ready = false

	var target: float = 1.0 if is_ready else 0.0
	_chest_open_amount = move_toward(_chest_open_amount, target, delta * 2.4)
	if _chest_jiggle > 0.0:
		_chest_jiggle = maxf(0.0, _chest_jiggle - delta * 4.5)


func _on_treasure_chest_tapped() -> void:
	var cpos: Vector2 = _get_chest_world_pos() + Vector2(0.0, -36.0)
	if GameState.is_treasure_chest_ready():
		_close_shop_drawer()
		_close_settings_popup()
		_close_collection_popup()
		_close_fish_inspect()
		_close_relics_popup()
		_close_quests_popup()
		_spawn_ripple(cpos, Color(1.0, 0.9, 0.42, 0.92), 88.0)
		AudioManager.play_ui_tap()
		var preview: Dictionary = GameState.get_daily_chest_preview()
		if _chest_popup.has_method("show_treasure"):
			_chest_popup.call("show_treasure", preview)
	else:
		_chest_jiggle = 1.0
		_spawn_ripple(cpos, Color(0.84, 0.94, 1.0, 0.55), 52.0)
		AudioManager.play_ui_tap()
		_show_toast("Daily Treasure Chest refills tomorrow! (Opens in %s)" % GameState.format_chest_cooldown())


func _on_chest_claimed(result: Dictionary) -> void:
	var c: int = int(result.get("coins", 0))
	var p: int = int(result.get("pearls", 0))
	var mult: int = int(result.get("multiplier", 1))
	var cpos: Vector2 = _get_chest_world_pos() + Vector2(0.0, -52.0)
	AudioManager.play_bottle_collect(mult >= 2)
	_spawn_ripple(cpos, Color(1.0, 0.9, 0.36, 0.95), 140.0)
	if mult >= 2:
		_spawn_ripple(cpos, Color(1.0, 0.82, 1.0, 0.9), 185.0)
	_spawn_floating_text(cpos + Vector2(0.0, -10.0), "+%s Coins!" % GameState.format_coins(c), Color(1.0, 0.92, 0.36, 1.0))
	_spawn_floating_text(cpos + Vector2(0.0, -56.0), "+%d Pearls!" % p, Color(1.0, 0.82, 1.0, 1.0))
	var suffix: String = " (2x Ad Bonus!)" if mult >= 2 else ""
	_show_toast("Daily Treasure: +%s Coins & +%d Pearls%s" % [GameState.format_coins(c), p, suffix])
	if _shop_drawer.visible:
		_populate_shop_list()


func get_volcano_updraft_info() -> Dictionary:
	if not GameState.has_bubble_volcano():
		return {"active": false}
	var vpos: Vector2 = _get_volcano_world_pos()
	return {
		"active": true,
		"base": vpos + Vector2(0.0, -76.0),
		"top_y": _water_surface_y + 110.0,
	}


func get_decor_inspection_points() -> Array[Dictionary]:
	## Returns seafloor positions of all currently placed decor items for fish idle curiosity.
	var points: Array[Dictionary] = []
	for decor_id: String in GameState.owned_decor_ids:
		var item: DecorItem = GameState.get_decor(decor_id)
		if item == null:
			continue
		var d_base: Vector2 = _get_decor_base_pos(item)
		var inspect_y: float = d_base.y - (42.0 if item.decor_style in ["shell", "chest"] else (86.0 if item.decor_style == "volcano" else (112.0 if item.decor_style in ["lighthouse", "crystal", "temple"] else 68.0)))
		points.append({
			"id": item.id,
			"style": item.decor_style,
			"pos": Vector2(d_base.x, inspect_y),
		})
	return points


func spawn_fish_play_ripple(world_pos: Vector2, color: Color = Color(0.84, 0.98, 1.0, 0.65)) -> void:
	_spawn_ripple(world_pos, color, 48.0)


func _update_pearl_clam(delta: float) -> void:
	var stats: Dictionary = GameState.get_clam_stats(GameState.clam_level)
	var speed_mult: float = 1.0 + GameState.get_decor_happiness_bonus()

	match _clam_state:
		"closed":
			_clam_open_amount = maxf(0.0, _clam_open_amount - delta * 2.5)
			_clam_timer -= delta * speed_mult
			if _clam_timer <= 0.0:
				_clam_state = "opening"
		"opening":
			_clam_open_amount = minf(1.0, _clam_open_amount + delta * 2.3)
			if _clam_open_amount >= 1.0:
				_clam_state = "open"
				_clam_bubbles_remaining = maxi(1, int(stats.get("bubbles", 1)))
				_clam_puff_timer = 0.05
				_clam_hold_timer = 0.55
				_spawn_ripple(_get_clam_world_pos() + Vector2(0.0, -34.0), Color(0.98, 0.9, 1.0, 0.72), 62.0)
				AudioManager.play_clam_open()
		"open":
			if _clam_bubbles_remaining > 0:
				_clam_puff_timer -= delta
				if _clam_puff_timer <= 0.0:
					_release_clam_bubble(stats)
					_clam_bubbles_remaining -= 1
					_clam_puff_timer = 0.16
			else:
				_clam_hold_timer -= delta
				if _clam_hold_timer <= 0.0:
					_clam_state = "closing"
		"closing":
			_clam_open_amount = maxf(0.0, _clam_open_amount - delta * 2.2)
			if _clam_open_amount <= 0.0:
				_clam_state = "closed"
				_clam_timer = maxf(1.8, float(stats.get("interval", 6.2)))


func _release_clam_bubble(stats: Dictionary) -> void:
	var clam_pos: Vector2 = _get_clam_world_pos()
	var total_in_burst: int = maxi(1, int(stats.get("bubbles", 1)))
	var idx: int = total_in_burst - _clam_bubbles_remaining
	var spread_t: float = 0.0 if total_in_burst <= 1 else (float(idx) / float(total_in_burst - 1)) - 0.5
	var spawn_pos: Vector2 = clam_pos + Vector2(spread_t * 96.0 + randf_range(-10.0, 10.0), -44.0)

	var pearl_chance: float = GameState.get_effective_clam_pearl_chance(float(stats.get("pearl_chance", 0.008)))
	var is_pearl: bool = randf() < pearl_chance
	var base_coin: float = float(stats.get("coin_value", 3))
	var c_val: int = 0 if is_pearl else maxi(1, int(round(base_coin * GameState.get_clam_coin_multiplier())))
	var p_val: int = 1 if is_pearl else 0
	_spawn_bubble_drop(spawn_pos, c_val, p_val)


func _on_clam_upgraded(_new_level: int) -> void:
	_refresh_hud()
	_atmosphere.queue_redraw()
	_spawn_ripple(_get_clam_world_pos() + Vector2(0.0, -30.0), Color(1.0, 0.92, 0.52, 0.92), 95.0)
	AudioManager.play_purchase()
	if _clam_state == "closed":
		_clam_timer = 0.15
	if _shop_drawer.visible:
		_populate_shop_list()


func _on_bubble_collected(coin_value: int, pearl_value: int, world_pos: Vector2) -> void:
	GameState.record_bubble_collected(coin_value, pearl_value)
	AudioManager.play_bubble_pop(pearl_value > 0)
	if pearl_value > 0:
		_spawn_floating_text(world_pos, "+%d Pearl" % pearl_value, Color(1.0, 0.82, 1.0, 1.0))
	elif coin_value > 0:
		_spawn_floating_text(world_pos, "+%d" % coin_value, Color(1.0, 0.9, 0.36, 1.0))


func _on_fish_ate_food(_fish_uid: String, _new_stage: int, grew_up: bool) -> void:
	if grew_up:
		AudioManager.play_fish_grow()
		_refresh_hud()
	else:
		AudioManager.play_fish_chomp()


func _on_currency_changed(_coins: int, _pearls: int) -> void:
	_refresh_hud()
	if _shop_drawer.visible:
		_refresh_shop_affordability()
	if _relics_popup.visible:
		_refresh_relics_ui()
	if _merchant_popup.visible:
		_refresh_merchant_offers_ui()


func _on_fish_added(fish_data: Dictionary) -> void:
	_spawn_fish_entity(fish_data, true)
	if bool(fish_data.get("is_shiny", false)):
		AudioManager.play_shiny_hatch()
		_spawn_floating_text(Vector2(_viewport_size.x * 0.5, _water_surface_y + 130.0), "★ RAINBOW FISH! ★", Color(1.0, 0.86, 0.56, 1.0))
		_spawn_ripple(Vector2(_viewport_size.x * 0.5, _water_surface_y + 110.0), Color(0.92, 0.56, 1.0, 0.95), 145.0)
	else:
		var v_data: Dictionary = GameState.get_fish_color_variant(str(fish_data.get("color_variant", "classic")))
		var v_rarity: String = str(v_data.get("rarity", "Common"))
		if v_rarity == "Epic":
			AudioManager.play_shiny_hatch()
			_spawn_floating_text(Vector2(_viewport_size.x * 0.5, _water_surface_y + 130.0), "★ EPIC %s! ★" % str(v_data.get("name", "")).to_upper(), Color(0.76, 0.54, 1.0, 1.0))
			_spawn_ripple(Vector2(_viewport_size.x * 0.5, _water_surface_y + 110.0), Color(0.72, 0.46, 1.0, 0.9), 125.0)
		elif v_rarity == "Rare":
			AudioManager.play_purchase()
			_spawn_floating_text(Vector2(_viewport_size.x * 0.5, _water_surface_y + 130.0), "★ RARE %s!" % str(v_data.get("name", "")).to_upper(), Color(0.46, 0.88, 1.0, 1.0))
			_spawn_ripple(Vector2(_viewport_size.x * 0.5, _water_surface_y + 110.0), Color(0.36, 0.82, 1.0, 0.85), 95.0)
		else:
			AudioManager.play_purchase()
	_refresh_hud()
	if _shop_drawer.visible:
		_populate_shop_list()


func _on_relic_unlocked(_relic_id: String) -> void:
	AudioManager.play_relic_unlock()
	for child: Node in _fish_layer.get_children():
		if child.has_method("refresh_relic_stats"):
			child.call("refresh_relic_stats")
	_refresh_hud()
	if _shop_drawer.visible:
		_populate_shop_list()
	if _relics_popup.visible:
		_refresh_relics_ui()


func _on_fish_updated(_fish_data: Dictionary) -> void:
	_refresh_hud()


func _on_decor_added(decor_id: String) -> void:
	AudioManager.play_purchase()
	if decor_id == GameState.CHEST_DECOR_ID:
		_chest_open_amount = 0.0
		_chest_was_ready = false
	elif decor_id == GameState.CRYSTAL_ARCH_DECOR_ID:
		for child: Node in _fish_layer.get_children():
			if child.has_method("refresh_relic_stats"):
				child.call("refresh_relic_stats")
	_refresh_hud()
	_atmosphere.queue_redraw()
	if _shop_drawer.visible:
		_populate_shop_list()


func _refresh_hud() -> void:
	_coins_label.text = "%s Coins" % GameState.format_coins(GameState.coins)
	_pearls_label.text = "%d Pearls" % GameState.pearls
	_last_cycle_label_key = ""
	var elapsed_sec: float = GameState.day_cycle_phase * DAY_CYCLE_DURATION
	var phase_idx: int = clampi(int(floor(elapsed_sec / CYCLE_PHASE_SECONDS)), 0, 2)
	var in_phase_sec: float = elapsed_sec - float(phase_idx) * CYCLE_PHASE_SECONDS
	_refresh_day_night_label(phase_idx, in_phase_sec)
	_refresh_boss_button()
	_refresh_quests_button_badge()


func _show_toast(message: String) -> void:
	_toast_label.text = message
	_toast_panel.visible = true
	_toast_timer = 2.8


func _show_offline_popup(report: Dictionary) -> void:
	if _offline_popup.has_method("show_report"):
		_offline_popup.call("show_report", report)


func _open_collection_popup() -> void:
	if is_instance_valid(_active_boss):
		return
	_exit_decor_edit_mode(true)
	AudioManager.play_ui_tap()
	_close_shop_drawer()
	_close_settings_popup()
	_close_quests_popup()
	_selected_collection_species_id = ""
	_refresh_collection_ui()
	_collection_popup.visible = true


func _close_collection_popup() -> void:
	if _collection_popup.visible:
		AudioManager.play_ui_tap()
	_selected_collection_species_id = ""
	_collection_popup.visible = false


func _open_quests_popup() -> void:
	if is_instance_valid(_active_boss):
		return
	_exit_decor_edit_mode(true)
	AudioManager.play_ui_tap()
	_close_shop_drawer()
	_close_settings_popup()
	_close_collection_popup()
	_close_fish_inspect()
	_close_relics_popup()
	_close_boss_challenge_popup()
	GameState.ensure_daily_quests()
	_refresh_quests_ui()
	_quests_popup.visible = true


func _close_quests_popup() -> void:
	if _quests_popup.visible:
		AudioManager.play_ui_tap()
	_quests_popup.visible = false


func _select_quests_tab(tab_name: String) -> void:
	AudioManager.play_ui_tap()
	_active_quests_tab = tab_name
	_refresh_quests_ui()


func _on_quests_updated() -> void:
	_refresh_quests_button_badge()
	if _quests_popup.visible:
		_refresh_quests_ui()


func _refresh_quests_button_badge() -> void:
	if _quests_btn == null:
		return
	var ready_cnt: int = GameState.get_unclaimed_quest_reward_count()
	var badge_state: int = 1 if ready_cnt > 0 else 0
	_quests_btn.text = ("Quests (%d)" % ready_cnt) if badge_state == 1 else "Quests"
	if badge_state != _last_quests_badge_state:
		_last_quests_badge_state = badge_state
		if badge_state == 1:
			_style_pill_button(_quests_btn, Color(0.90, 0.58, 0.10, 0.98), Color(1.0, 0.99, 0.94, 1.0))
		else:
			_style_pill_button(_quests_btn, Color(0.20, 0.52, 0.68, 0.95), Color(0.98, 0.99, 1.0, 1.0))
		for sb_name: String in ["normal", "hover", "pressed", "disabled"]:
			var sb: StyleBoxFlat = _quests_btn.get_theme_stylebox(sb_name) as StyleBoxFlat
			if sb != null:
				sb.content_margin_left = 8
				sb.content_margin_right = 8


func _refresh_quests_ui() -> void:
	GameState.ensure_daily_quests()
	var ad_prev: Dictionary = GameState.get_ad_bonus_preview()
	var ad_left: int = int(ad_prev.get("remaining", 0))
	var ad_coins: int = int(ad_prev.get("coins", 120))
	var ad_pearls: int = int(ad_prev.get("pearls", 5))
	if ad_left > 0:
		_ad_bonus_desc.text = "Watch a short ad for +%s Coins & +%d Pearls! (%d/%d left today)" % [
			GameState.format_coins(ad_coins), ad_pearls, ad_left, GameState.MAX_DAILY_AD_BONUSES
		]
		_watch_ad_bonus_btn.disabled = _ad_request_in_flight
		_watch_ad_bonus_btn.text = "Watch Ad\n(%d/%d left)" % [ad_left, GameState.MAX_DAILY_AD_BONUSES]
	else:
		_ad_bonus_desc.text = "All %d Sponsor Bonus Chests claimed today! Resets tomorrow." % GameState.MAX_DAILY_AD_BONUSES
		_watch_ad_bonus_btn.disabled = true
		_watch_ad_bonus_btn.text = "Claimed\n(0/%d)" % GameState.MAX_DAILY_AD_BONUSES

	var dq_done: int = 0
	var dq_ready: int = 0
	for q: Dictionary in GameState.daily_quests:
		if bool(q.get("claimed", false)):
			dq_done += 1
		elif int(q.get("progress", 0)) >= int(q.get("target", 1)):
			dq_ready += 1

	var ms_done: int = 0
	var ms_ready: int = 0
	for ms: Dictionary in GameState.MILESTONE_CATALOG:
		var mid: String = str(ms.get("id", ""))
		if GameState.is_milestone_claimed(mid):
			ms_done += 1
		elif GameState.get_milestone_progress(ms) >= int(ms.get("target", 1)):
			ms_ready += 1

	_daily_quests_tab_btn.text = "Daily Quests (%d/%d)%s" % [dq_done, GameState.daily_quests.size(), " ★" if dq_ready > 0 else ""]
	_milestones_tab_btn.text = "Milestones (%d/%d)%s" % [ms_done, GameState.MILESTONE_CATALOG.size(), " ★" if ms_ready > 0 else ""]

	if _active_quests_tab == "daily":
		_style_pill_button(_daily_quests_tab_btn, Color(0.18, 0.56, 0.68, 1.0), Color(1.0, 0.99, 0.96, 1.0))
		_style_pill_button(_milestones_tab_btn, Color(0.76, 0.72, 0.64, 0.92), Color(0.22, 0.34, 0.4, 1.0))
	else:
		_style_pill_button(_daily_quests_tab_btn, Color(0.76, 0.72, 0.64, 0.92), Color(0.22, 0.34, 0.4, 1.0))
		_style_pill_button(_milestones_tab_btn, Color(0.56, 0.34, 0.78, 1.0), Color(1.0, 0.98, 1.0, 1.0))

	for child: Node in _quests_list.get_children():
		child.queue_free()

	if _active_quests_tab == "daily":
		for q: Dictionary in GameState.daily_quests:
			var qid: String = str(q.get("id", ""))
			var prog: int = int(q.get("progress", 0))
			var tgt: int = maxi(1, int(q.get("target", 1)))
			var claimed: bool = bool(q.get("claimed", false))
			var c_rew: int = GameState.get_daily_quest_coin_reward(float(q.get("coin_mult", 0.35)))
			var p_rew: int = int(q.get("reward_pearls", 4))
			_quests_list.add_child(_build_quest_card(
				str(q.get("title", "Daily Quest")),
				str(q.get("desc", "")),
				prog, tgt, c_rew, p_rew, claimed,
				func() -> void: _on_claim_daily_quest(qid, false),
				func() -> void: _on_claim_daily_quest(qid, true)
			))
	else:
		for ms: Dictionary in GameState.MILESTONE_CATALOG:
			var mid: String = str(ms.get("id", ""))
			var prog: int = GameState.get_milestone_progress(ms)
			var tgt: int = maxi(1, int(ms.get("target", 1)))
			var claimed: bool = GameState.is_milestone_claimed(mid)
			var c_rew: int = int(ms.get("coins", 250))
			var p_rew: int = int(ms.get("pearls", 5))
			_quests_list.add_child(_build_quest_card(
				str(ms.get("title", "Milestone")),
				str(ms.get("desc", "")),
				prog, tgt, c_rew, p_rew, claimed,
				func() -> void: _on_claim_milestone(mid, false),
				func() -> void: _on_claim_milestone(mid, true)
			))

	if _quests_scroll.has_method("apply_touch_filters"):
		_quests_scroll.call_deferred("apply_touch_filters")


func _build_quest_card(title_text: String, desc_text: String, progress: int, target: int, reward_coins: int, reward_pearls: int, claimed: bool, on_claim_1x: Callable, on_claim_2x_ad: Callable) -> PanelContainer:
	var is_ready: bool = (not claimed) and (progress >= target)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var sb := StyleBoxFlat.new()
	if claimed:
		sb.bg_color = Color(0.86, 0.84, 0.78, 0.75)
		sb.border_color = Color(0.54, 0.62, 0.64, 0.6)
	elif is_ready:
		sb.bg_color = Color(0.99, 0.96, 0.84, 1.0)
		sb.border_color = Color(0.92, 0.66, 0.14, 0.96)
	else:
		sb.bg_color = Color(0.99, 0.97, 0.92, 0.96)
		sb.border_color = Color(0.32, 0.68, 0.74, 0.72)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(22)
	sb.set_content_margin_all(18)
	card.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	card.add_child(vbox)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	vbox.add_child(top_row)

	var t_lbl := Label.new()
	t_lbl.text = ("✓ " if claimed else ("★ " if is_ready else "")) + title_text
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.add_theme_font_size_override("font_size", 26)
	t_lbl.add_theme_color_override("font_color", Color(0.42, 0.48, 0.50, 1.0) if claimed else (Color(0.64, 0.36, 0.02, 1.0) if is_ready else Color(0.11, 0.29, 0.39, 1.0)))
	top_row.add_child(t_lbl)

	var rew_lbl := Label.new()
	rew_lbl.text = "+%s C • +%d P" % [GameState.format_coins(reward_coins), reward_pearls]
	rew_lbl.add_theme_font_size_override("font_size", 22)
	rew_lbl.add_theme_color_override("font_color", Color(0.42, 0.48, 0.50, 0.9) if claimed else Color(0.16, 0.52, 0.34, 1.0))
	top_row.add_child(rew_lbl)

	var d_lbl := Label.new()
	d_lbl.text = desc_text
	d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_lbl.add_theme_font_size_override("font_size", 21)
	d_lbl.add_theme_color_override("font_color", Color(0.24, 0.40, 0.46, 0.95))
	vbox.add_child(d_lbl)

	var prog_row := HBoxContainer.new()
	prog_row.add_theme_constant_override("separation", 12)
	vbox.add_child(prog_row)

	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 22)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.max_value = float(target)
	bar.value = float(mini(progress, target))
	bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.14, 0.28, 0.36, 0.20)
	bar_bg.set_corner_radius_all(10)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color(0.50, 0.58, 0.60, 0.85) if claimed else (Color(0.94, 0.68, 0.14, 1.0) if is_ready else Color(0.22, 0.72, 0.66, 1.0))
	bar_fill.set_corner_radius_all(10)
	bar.add_theme_stylebox_override("background", bar_bg)
	bar.add_theme_stylebox_override("fill", bar_fill)
	prog_row.add_child(bar)

	var pct_lbl := Label.new()
	pct_lbl.text = "%d / %d" % [mini(progress, target), target]
	pct_lbl.add_theme_font_size_override("font_size", 21)
	pct_lbl.add_theme_color_override("font_color", Color(0.18, 0.36, 0.44, 1.0))
	prog_row.add_child(pct_lbl)

	if is_ready:
		var btn_row := HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 12)
		vbox.add_child(btn_row)

		var claim_btn := Button.new()
		claim_btn.custom_minimum_size = Vector2(0, 72)
		claim_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		claim_btn.add_theme_font_size_override("font_size", 23)
		claim_btn.text = "Claim (1x)"
		claim_btn.disabled = _ad_request_in_flight
		_style_pill_button(claim_btn, Color(0.18, 0.62, 0.48, 1.0), Color(0.99, 1.0, 0.98, 1.0))
		claim_btn.pressed.connect(on_claim_1x)
		btn_row.add_child(claim_btn)

		var ad_btn := Button.new()
		ad_btn.custom_minimum_size = Vector2(0, 72)
		ad_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ad_btn.add_theme_font_size_override("font_size", 23)
		ad_btn.text = "★ 2x Watch Ad (+%s C, +%d P)" % [GameState.format_coins(reward_coins * 2), reward_pearls * 2]
		ad_btn.disabled = _ad_request_in_flight
		_style_pill_button(ad_btn, Color(0.90, 0.56, 0.10, 1.0), Color(1.0, 0.99, 0.94, 1.0))
		ad_btn.pressed.connect(on_claim_2x_ad)
		btn_row.add_child(ad_btn)
	elif claimed:
		var done_lbl := Label.new()
		done_lbl.text = "✓ Reward Claimed"
		done_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		done_lbl.add_theme_font_size_override("font_size", 21)
		done_lbl.add_theme_color_override("font_color", Color(0.24, 0.54, 0.40, 1.0))
		vbox.add_child(done_lbl)

	return card


func _on_claim_daily_quest(quest_id: String, use_ad_2x: bool) -> void:
	if _ad_request_in_flight:
		return
	if not use_ad_2x:
		var res: Dictionary = GameState.claim_daily_quest(quest_id, 1)
		_present_quest_reward(res, false)
		return
	_ad_request_in_flight = true
	_refresh_quests_ui()
	AudioManager.play_ui_tap()
	AdManager.show_rewarded_ad("daily_quest_2x_" + quest_id, func(reward_granted: bool) -> void:
		_ad_request_in_flight = false
		if reward_granted:
			var res: Dictionary = GameState.claim_daily_quest(quest_id, 2)
			_present_quest_reward(res, true)
		else:
			_show_toast("Ad skipped — your Daily Quest is still ready to claim!")
			_refresh_quests_ui()
	)


func _on_claim_milestone(ms_id: String, use_ad_2x: bool) -> void:
	if _ad_request_in_flight:
		return
	if not use_ad_2x:
		var res: Dictionary = GameState.claim_milestone(ms_id, 1)
		_present_quest_reward(res, false)
		return
	_ad_request_in_flight = true
	_refresh_quests_ui()
	AudioManager.play_ui_tap()
	AdManager.show_rewarded_ad("milestone_2x_" + ms_id, func(reward_granted: bool) -> void:
		_ad_request_in_flight = false
		if reward_granted:
			var res: Dictionary = GameState.claim_milestone(ms_id, 2)
			_present_quest_reward(res, true)
		else:
			_show_toast("Ad skipped — your Milestone reward is still ready to claim!")
			_refresh_quests_ui()
	)


func _on_watch_ad_bonus_pressed() -> void:
	if _ad_request_in_flight or GameState.get_ad_bonuses_remaining() <= 0:
		return
	_ad_request_in_flight = true
	_refresh_quests_ui()
	AudioManager.play_ui_tap()
	AdManager.show_rewarded_ad("sponsor_bonus_chest", func(reward_granted: bool) -> void:
		_ad_request_in_flight = false
		if reward_granted:
			var res: Dictionary = GameState.claim_ad_bonus()
			if not res.is_empty():
				var c: int = int(res.get("coins", 0))
				var p: int = int(res.get("pearls", 0))
				AudioManager.play_bottle_collect(true)
				AudioManager.play_haptic_medium()
				_spawn_floating_text(_viewport_size * Vector2(0.5, 0.44), "+%s Coins & +%d Pearls!" % [GameState.format_coins(c), p], Color(1.0, 0.92, 0.36, 1.0))
				_show_toast("Sponsor Bonus Chest: +%s Coins & +%d Pearls! (%d left today)" % [
					GameState.format_coins(c), p, int(res.get("remaining", 0))
				])
		else:
			_show_toast("Ad skipped — Sponsor Bonus Chest not claimed.")
		_refresh_quests_ui()
	)


func _present_quest_reward(res: Dictionary, doubled: bool) -> void:
	if res.is_empty():
		return
	var c: int = int(res.get("coins", 0))
	var p: int = int(res.get("pearls", 0))
	var title_txt: String = str(res.get("title", "Quest"))
	AudioManager.play_bottle_collect(doubled)
	AudioManager.play_haptic_medium()
	_spawn_floating_text(_viewport_size * Vector2(0.5, 0.46), "+%s C • +%d P" % [GameState.format_coins(c), p], Color(1.0, 0.92, 0.38, 1.0))
	var suffix: String = " (2x Ad Bonus!)" if doubled else ""
	_show_toast("%s Claimed: +%s Coins & +%d Pearls%s" % [title_txt, GameState.format_coins(c), p, suffix])
	_refresh_quests_ui()


# ==============================================================================
# LIVE OCEAN EVENTS: GLOWING JELLYFISH DRIFT (5-10m) & MERCHANT SEA TURTLE (30m)
# ==============================================================================
func _update_ocean_events(delta: float) -> void:
	# Pause event countdowns during Boss Battles so players never miss a visitor while fighting
	if is_instance_valid(_active_boss):
		return

	# 1. Glowing Jellyfish Drift every 5-10 minutes
	if _jelly_drift_remaining > 0:
		_jelly_spawn_timer -= delta
		if _jelly_spawn_timer <= 0.0:
			_spawn_drifting_jellyfish()
			_jelly_drift_remaining -= 1
			_jelly_spawn_timer = randf_range(1.35, 2.25)
	else:
		GameState.jellyfish_next_cooldown -= delta
		if GameState.jellyfish_next_cooldown <= 0.0:
			trigger_jellyfish_drift()

	# 2. Wandering Merchant Sea Turtle every 15-30 minutes
	if not is_instance_valid(_active_merchant_turtle):
		GameState.merchant_next_cooldown -= delta
		if GameState.merchant_next_cooldown <= 0.0:
			trigger_merchant_turtle()


func trigger_jellyfish_drift() -> void:
	if is_instance_valid(_active_boss):
		return
	GameState.reset_jellyfish_cooldown()
	_jelly_drift_remaining = randi_range(6, 9)
	_jelly_spawn_timer = 0.2
	_jelly_drift_dir = 1.0 if randf() > 0.5 else -1.0
	AudioManager.play_clam_open()
	AudioManager.play_haptic_light()
	_show_toast("★ Glowing Jellyfish Drift! Tap drifting jellies before they swim away!")


func _spawn_drifting_jellyfish() -> void:
	var jelly: Node2D = JELLYFISH_SCRIPT.new() as Node2D
	var start_x: float = -74.0 if _jelly_drift_dir > 0.0 else (_viewport_size.x + 74.0)
	var exit_x: float = (_viewport_size.x + 92.0) if _jelly_drift_dir > 0.0 else -92.0
	var y_min: float = _water_surface_y + 115.0
	var y_max: float = maxf(y_min + 80.0, _sand_floor_y - 220.0)
	var start_y: float = randf_range(y_min, y_max)
	var spd: float = randf_range(66.0, 96.0)
	var is_golden: bool = randf() < 0.28
	_bubble_layer.add_child(jelly)
	jelly.call("setup", Vector2(start_x, start_y), _jelly_drift_dir, exit_x, spd, is_golden)
	jelly.connect("caught", _on_jellyfish_caught)


func _find_jellyfish_at(world_pos: Vector2) -> Node2D:
	var jellies: Array[Node] = get_tree().get_nodes_in_group("ocean_jellyfish")
	for i: int in range(jellies.size() - 1, -1, -1):
		var j: Node = jellies[i]
		if j is Node2D and j.has_method("contains_point") and bool(j.call("contains_point", world_pos)):
			return j as Node2D
	return null


func _on_jellyfish_caught(is_golden: bool, world_pos: Vector2) -> void:
	var rew: Dictionary = GameState.claim_jellyfish_reward(is_golden)
	var c: int = int(rew.get("coins", 0))
	var p: int = int(rew.get("pearls", 0))
	AudioManager.play_bubble_pop(p > 0 or is_golden)
	AudioManager.play_haptic_medium() if (p > 0 or is_golden) else AudioManager.play_haptic_light()
	var rip_col: Color = Color(1.0, 0.90, 0.38, 0.92) if is_golden else Color(0.42, 0.96, 1.0, 0.88)
	_spawn_ripple(world_pos, rip_col, 88.0 if is_golden else 68.0)
	if c > 0:
		_spawn_floating_text(world_pos + Vector2(0.0, -10.0), "+%s Coins" % GameState.format_coins(c), Color(1.0, 0.92, 0.42, 1.0))
	if p > 0:
		_spawn_floating_text(world_pos + Vector2(0.0, -52.0), "+%d Pearl%s!" % [p, "s" if p > 1 else ""], Color(1.0, 0.82, 1.0, 1.0))


func trigger_merchant_turtle() -> void:
	if is_instance_valid(_active_boss) or is_instance_valid(_active_merchant_turtle):
		return
	GameState.reset_merchant_cooldown()
	var dir_x: float = 1.0 if randf() > 0.5 else -1.0
	var start_x: float = -120.0 if dir_x > 0.0 else (_viewport_size.x + 120.0)
	var exit_x: float = (_viewport_size.x + 150.0) if dir_x > 0.0 else -150.0
	var swim_y: float = clampf(_water_surface_y + (_sand_floor_y - _water_surface_y) * 0.36, _water_surface_y + 150.0, _sand_floor_y - 260.0)
	var cross_speed: float = (_viewport_size.x + 270.0) / 26.0 # ~26 seconds to cross the screen

	var turtle: Node2D = MERCHANT_TURTLE_SCRIPT.new() as Node2D
	_bubble_layer.add_child(turtle)
	turtle.call("setup", Vector2(start_x, swim_y), dir_x, exit_x, cross_speed)
	turtle.connect("tapped", _on_merchant_turtle_tapped)
	turtle.connect("departed", _on_merchant_turtle_departed)
	_active_merchant_turtle = turtle

	AudioManager.play_clam_open()
	AudioManager.play_haptic_medium()
	_show_toast("★ Wandering Merchant Sea Turtle! Tap it before it swims away!")


func _on_merchant_turtle_tapped() -> void:
	if is_instance_valid(_active_boss):
		return
	AudioManager.play_ui_tap()
	AudioManager.play_haptic_medium()
	if is_instance_valid(_active_merchant_turtle):
		_spawn_ripple(_active_merchant_turtle.global_position, Color(1.0, 0.88, 0.36, 0.92), 115.0)
	_close_shop_drawer()
	_close_settings_popup()
	_close_collection_popup()
	_close_fish_inspect()
	_close_relics_popup()
	_close_quests_popup()
	_close_boss_challenge_popup()
	_merchant_offers = GameState.generate_merchant_offers()
	_refresh_merchant_offers_ui()
	_merchant_popup.visible = true


func _close_merchant_popup() -> void:
	if _merchant_popup.visible:
		AudioManager.play_ui_tap()
	_merchant_popup.visible = false
	if is_instance_valid(_active_merchant_turtle) and _active_merchant_turtle.has_method("resume_and_depart"):
		_active_merchant_turtle.call("resume_and_depart")


func _on_merchant_turtle_departed(was_visited: bool) -> void:
	_active_merchant_turtle = null
	if not was_visited and not is_instance_valid(_active_boss):
		_show_toast("The Merchant Turtle swam into the deep... Next visit in 15-30 min!")


func _dismiss_ocean_events() -> void:
	_jelly_drift_remaining = 0
	_merchant_popup.visible = false
	for j: Node in get_tree().get_nodes_in_group("ocean_jellyfish"):
		if j.has_method("dismiss_early"):
			j.call("dismiss_early")
	if is_instance_valid(_active_merchant_turtle):
		if _active_merchant_turtle.has_method("dismiss_early"):
			_active_merchant_turtle.call("dismiss_early")
		_active_merchant_turtle = null


func _refresh_merchant_offers_ui() -> void:
	for child: Node in _merchant_offers_list.get_children():
		child.queue_free()

	for idx: int in range(_merchant_offers.size()):
		var offer: Dictionary = _merchant_offers[idx]
		var bought: bool = bool(offer.get("purchased", false))
		var cost_type: String = str(offer.get("cost_type", "coins"))
		var cost: int = int(offer.get("cost", 0))

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := StyleBoxFlat.new()
		if bought:
			sb.bg_color = Color(0.86, 0.84, 0.78, 0.78)
			sb.border_color = Color(0.54, 0.62, 0.64, 0.60)
		elif cost_type == "ad":
			sb.bg_color = Color(1.0, 0.94, 0.76, 0.98)
			sb.border_color = Color(0.92, 0.66, 0.14, 0.95)
		elif str(offer.get("kind", "")) == "color_egg":
			sb.bg_color = Color(0.99, 0.97, 0.94, 0.98)
			sb.border_color = offer.get("badge_color", Color(0.32, 0.70, 0.74, 0.90))
		else:
			sb.bg_color = Color(0.99, 0.97, 0.92, 0.98)
			sb.border_color = Color(0.32, 0.70, 0.74, 0.80)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(22)
		sb.set_content_margin_all(18)
		card.add_theme_stylebox_override("panel", sb)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 16)
		card.add_child(hbox)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.alignment = BoxContainer.ALIGNMENT_CENTER
		info_v.add_theme_constant_override("separation", 4)
		hbox.add_child(info_v)

		var title_l := Label.new()
		title_l.text = ("✓ " if bought else "") + str(offer.get("title", "Deal"))
		title_l.add_theme_font_size_override("font_size", 26)
		title_l.add_theme_color_override("font_color", Color(0.42, 0.48, 0.50, 1.0) if bought else Color(0.11, 0.29, 0.39, 1.0))
		info_v.add_child(title_l)

		var desc_l := Label.new()
		desc_l.text = str(offer.get("desc", ""))
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_l.add_theme_font_size_override("font_size", 20)
		desc_l.add_theme_color_override("font_color", Color(0.24, 0.40, 0.46, 0.95))
		info_v.add_child(desc_l)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(220, 82)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.add_theme_font_size_override("font_size", 22)
		if bought:
			btn.text = "✓ Traded"
			btn.disabled = true
			_style_pill_button(btn, Color(0.26, 0.58, 0.46, 0.8), Color(0.95, 1.0, 0.96, 1.0))
		elif cost_type == "ad":
			btn.text = "Watch Ad\n(FREE!)"
			btn.disabled = _ad_request_in_flight
			_style_pill_button(btn, Color(0.90, 0.56, 0.10, 1.0), Color(1.0, 0.99, 0.94, 1.0))
		elif cost_type == "pearls":
			var tank_full: bool = str(offer.get("kind", "")) == "color_egg" and GameState.owned_fish.size() >= GameState.get_max_fish_capacity()
			btn.text = "Tank Full" if tank_full else ("Buy\n%d Pearls" % cost)
			btn.disabled = tank_full or GameState.pearls < cost
			_style_pill_button(btn, Color(0.58, 0.34, 0.80, 1.0), Color(1.0, 0.98, 1.0, 1.0))
		else:
			btn.text = "Trade\n%s C" % GameState.format_coins(cost)
			btn.disabled = GameState.coins < cost
			_style_pill_button(btn, Color(0.18, 0.62, 0.52, 1.0), Color(0.99, 1.0, 0.98, 1.0))

		var offer_idx: int = idx
		btn.pressed.connect(func() -> void: _on_buy_merchant_offer(offer_idx))
		hbox.add_child(btn)
		_merchant_offers_list.add_child(card)


func _on_buy_merchant_offer(idx: int) -> void:
	if idx < 0 or idx >= _merchant_offers.size():
		return
	var offer: Dictionary = _merchant_offers[idx]
	if bool(offer.get("purchased", false)):
		return

	if str(offer.get("cost_type", "")) == "ad":
		if _ad_request_in_flight:
			return
		_ad_request_in_flight = true
		_refresh_merchant_offers_ui()
		AudioManager.play_ui_tap()
		AdManager.show_rewarded_ad("merchant_turtle_gift", func(reward_granted: bool) -> void:
			_ad_request_in_flight = false
			if reward_granted:
				var res: Dictionary = GameState.purchase_merchant_offer(offer)
				if bool(res.get("ok", false)):
					offer["purchased"] = true
					_merchant_offers[idx] = offer
					AudioManager.play_bottle_collect(true)
					AudioManager.play_haptic_medium()
					_show_toast(str(res.get("message", "Merchant gift claimed!")))
			else:
				_show_toast("Ad skipped — Merchant's Sea-Gift is still available!")
			if _merchant_popup.visible:
				_refresh_merchant_offers_ui()
		)
		return

	var res: Dictionary = GameState.purchase_merchant_offer(offer)
	if bool(res.get("ok", false)):
		offer["purchased"] = true
		_merchant_offers[idx] = offer
		AudioManager.play_purchase()
		AudioManager.play_haptic_medium()
		_show_toast(str(res.get("message", "Trade complete!")))
		_refresh_merchant_offers_ui()
	else:
		_show_toast(str(res.get("error", "Cannot trade right now.")))


func _select_collection_tab(tab_name: String) -> void:
	AudioManager.play_ui_tap()
	_selected_collection_species_id = ""
	_active_collection_tab = tab_name
	_refresh_collection_ui()


func _open_fish_collection_variants(species_id: String) -> void:
	AudioManager.play_ui_tap()
	_active_collection_tab = "fish"
	_selected_collection_species_id = species_id
	_refresh_collection_ui()


func _on_collection_updated() -> void:
	if _collection_popup.visible:
		_refresh_collection_ui()


func _refresh_collection_ui() -> void:
	var fish_found: int = GameState.get_discovered_fish_count()
	var fish_total: int = GameState.species_order.size()
	var boss_found: int = GameState.get_defeated_boss_count()
	var boss_total: int = GameState.boss_catalog.size()

	for child: Node in _collection_grid.get_children():
		child.queue_free()

	# Selected Fish Color-Variations Detail View!
	if _active_collection_tab == "fish" and _selected_collection_species_id != "":
		var sp: FishSpecies = GameState.get_species(_selected_collection_species_id)
		if sp != null:
			var sp_unlocked: bool = GameState.is_fish_discovered(sp.id)
			var prog: Dictionary = GameState.get_species_variant_progress(sp.id)
			var v_found: int = int(prog["found"])
			var v_total: int = int(prog["total"])
			var v_complete: bool = bool(prog["complete"])
			var has_all_nat: bool = GameState.has_all_natural_colors_for_species(sp.id)
			var rb_pct: float = GameState.get_shiny_chance(sp.id) * 100.0
			var prog_suffix: String = "  •  ★ PRISMATIC MASTER!" if v_complete else ("  •  ★ Rainbow %.1f%% (+10%% Boost!)" % rb_pct if has_all_nat else "  •  All 8 others = +10%% Rainbow!")
			_collection_title_label.text = "%s Colors" % (sp.display_name if sp_unlocked else "???")
			_collection_progress_label.text = "%d / %d Color Variations%s" % [
				v_found,
				v_total,
				prog_suffix,
			]
			_fish_tab_btn.text = "← Back to All Fish"
			_style_pill_button(_fish_tab_btn, Color(0.24, 0.44, 0.56, 1.0), Color(1.0, 0.99, 0.96, 1.0))
			_bosses_tab_btn.visible = false
			_collection_grid.columns = 3
			for v_data: Dictionary in GameState.get_all_collectible_color_variants():
				var vid: String = str(v_data.get("id", "classic"))
				var discovered: bool = GameState.is_species_variant_discovered(sp.id, vid)
				_collection_grid.add_child(_build_color_variant_slot(sp, v_data, discovered))
			_collection_scroll.scroll_vertical = 0
			if _collection_scroll.has_method("apply_touch_filters"):
				_collection_scroll.call_deferred("apply_touch_filters")
			return
		_selected_collection_species_id = ""

	_collection_title_label.text = "Reef Collection"
	_bosses_tab_btn.visible = true
	_collection_grid.columns = 2
	_fish_tab_btn.text = "Fish (%d/%d)" % [fish_found, fish_total]
	_bosses_tab_btn.text = "Bosses (%d/%d)" % [boss_found, boss_total]

	if _active_collection_tab == "fish":
		var mastered_species_cnt: int = 0
		for sid: String in GameState.species_order:
			if GameState.is_species_all_variants_complete(sid):
				mastered_species_cnt += 1
		var m_suffix: String = "  •  ★ %d Prismatic Master" % mastered_species_cnt if mastered_species_cnt > 0 else "  •  Tap any fish for colors"
		_collection_progress_label.text = "%d / %d Fish Discovered%s" % [fish_found, fish_total, m_suffix]
		_style_pill_button(_fish_tab_btn, Color(0.18, 0.56, 0.68, 1.0), Color(1.0, 0.99, 0.96, 1.0))
		_style_pill_button(_bosses_tab_btn, Color(0.76, 0.72, 0.64, 0.92), Color(0.22, 0.34, 0.4, 1.0))
	else:
		var s_cnt: int = GameState.get_boss_s_rank_count()
		var s_suffix: String = ("  •  ★ %d S-Rank" % s_cnt) if s_cnt > 0 else ""
		_collection_progress_label.text = "%d / %d Bosses Defeated%s" % [boss_found, boss_total, s_suffix]
		_style_pill_button(_fish_tab_btn, Color(0.76, 0.72, 0.64, 0.92), Color(0.22, 0.34, 0.4, 1.0))
		_style_pill_button(_bosses_tab_btn, Color(0.84, 0.29, 0.24, 1.0), Color(1.0, 0.98, 0.96, 1.0))

	if _active_collection_tab == "fish":
		for species_id: String in GameState.species_order:
			var sp: FishSpecies = GameState.get_species(species_id)
			if sp:
				_collection_grid.add_child(_build_fish_collection_slot(sp, GameState.is_fish_discovered(species_id)))
	else:
		for boss_entry: Dictionary in GameState.boss_catalog:
			var boss_id: String = str(boss_entry.get("id", "boss_crab"))
			_collection_grid.add_child(_build_boss_collection_slot(boss_entry, GameState.is_boss_defeated(boss_id)))
	if _collection_scroll.has_method("apply_touch_filters"):
		_collection_scroll.call_deferred("apply_touch_filters")


func _build_fish_collection_slot(sp: FishSpecies, unlocked: bool) -> PanelContainer:
	var prog: Dictionary = GameState.get_species_variant_progress(sp.id)
	var v_found: int = int(prog["found"])
	var v_total: int = int(prog["total"])
	var all_complete: bool = bool(prog["complete"])

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 355)
	var style := StyleBoxFlat.new()
	if all_complete:
		# Prismatic Master Trophy Card!
		style.bg_color = Color(1.0, 0.96, 0.84, 1.0)
		style.border_color = Color(1.0, 0.76, 0.14, 1.0)
		style.set_border_width_all(5)
	elif unlocked:
		style.bg_color = Color(0.99, 0.97, 0.91, 1.0)
		match sp.rarity:
			"Mythic":
				style.border_color = Color(0.28, 0.88, 0.98, 1.0)
			"Legendary":
				style.border_color = Color(1.0, 0.76, 0.16, 1.0)
			"Epic":
				style.border_color = Color(0.68, 0.38, 0.92, 0.96)
			"Rare":
				style.border_color = Color(0.94, 0.74, 0.28, 0.95)
			_:
				style.border_color = Color(0.32, 0.72, 0.78, 0.88)
		style.set_border_width_all(3)
	else:
		style.bg_color = Color(0.86, 0.83, 0.76, 0.88)
		style.border_color = Color(0.56, 0.62, 0.64, 0.62)
		style.set_border_width_all(3)
	style.set_corner_radius_all(24)
	style.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 8)
	card.add_child(vbox)

	# Framed icon / silhouette slot
	var slot_frame := PanelContainer.new()
	slot_frame.custom_minimum_size = Vector2(0, 152)
	var frame_style := StyleBoxFlat.new()
	if all_complete:
		frame_style.bg_color = Color(0.14, 0.19, 0.42, 0.98)
		frame_style.border_color = Color(1.0, 0.84, 0.28, 0.96)
		frame_style.set_border_width_all(3)
	else:
		frame_style.bg_color = Color(0.08, 0.28, 0.42, 0.96) if unlocked else Color(0.11, 0.22, 0.29, 0.78)
		frame_style.border_color = Color(0.48, 0.86, 0.92, 0.68) if unlocked else Color(0.36, 0.5, 0.56, 0.48)
		frame_style.set_border_width_all(2)
	frame_style.set_corner_radius_all(18)
	slot_frame.add_theme_stylebox_override("panel", frame_style)
	vbox.add_child(slot_frame)

	if sp.custom_texture != null:
		var margin := MarginContainer.new()
		margin.set_anchors_preset(Control.PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left", 14)
		margin.add_theme_constant_override("margin_top", 10)
		margin.add_theme_constant_override("margin_right", 14)
		margin.add_theme_constant_override("margin_bottom", 10)
		var tex := TextureRect.new()
		tex.texture = sp.custom_texture
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if not unlocked:
			tex.modulate = Color(0.05, 0.14, 0.22, 0.90)
		elif all_complete:
			# Showcase animated Rainbow sheen on Prismatic Master completed cards!
			tex.material = _create_fish_variant_material("rainbow")
		margin.add_child(tex)
		slot_frame.add_child(margin)
	else:
		var canvas := Control.new()
		canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
		canvas.draw.connect(_draw_fish_artwork.bind(canvas, sp, 1.55, not unlocked))
		slot_frame.add_child(canvas)

	# Cool Rainbow Ribbon + Golden Crown Master Crest overlay when ALL 9/9 color variations are unlocked!
	if all_complete:
		var crest := Control.new()
		crest.set_anchors_preset(Control.PRESET_FULL_RECT)
		crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crest.draw.connect(_draw_prismatic_master_crest.bind(crest))
		slot_frame.add_child(crest)

	# Mini 9-pip Color Variation progress strip right beneath the portrait
	var pip_canvas := Control.new()
	pip_canvas.custom_minimum_size = Vector2(0, 18)
	pip_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pip_canvas.draw.connect(_draw_variant_progress_pips.bind(pip_canvas, sp.id))
	vbox.add_child(pip_canvas)

	var title := Label.new()
	title.text = ("★ " + sp.display_name) if all_complete else (sp.display_name if unlocked else "???")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", Color(0.58, 0.30, 0.04, 1.0) if all_complete else (Color(0.11, 0.29, 0.39, 1.0) if unlocked else Color(0.36, 0.44, 0.48, 1.0)))
	vbox.add_child(title)

	var sub := Label.new()
	if all_complete:
		sub.text = "★ PRISMATIC MASTER (%d/%d) ★" % [v_found, v_total]
		sub.add_theme_color_override("font_color", Color(0.68, 0.24, 0.62, 1.0))
	elif unlocked:
		var adult_stats: Dictionary = GameState.get_fish_combat_stats(sp.id, 2)
		var rb_tag: String = "  •  ★ Rainbow" if GameState.is_shiny_discovered(sp.id) else ""
		sub.text = "%s • HP %d / ATK %d%s" % [sp.rarity, int(adult_stats["max_hp"]), int(adult_stats["atk"]), rb_tag]
		sub.add_theme_color_override("font_color", Color(0.66, 0.28, 0.68, 1.0) if rb_tag != "" else Color(0.24, 0.44, 0.52, 1.0))
	else:
		sub.text = "Adopt in Fish Shop"
		sub.add_theme_color_override("font_color", Color(0.42, 0.48, 0.52, 0.9))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 18)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(sub)

	# Tap button to open all 9 color variations for this fish
	var colors_btn := Button.new()
	colors_btn.custom_minimum_size = Vector2(0, 44)
	colors_btn.add_theme_font_size_override("font_size", 19)
	if all_complete:
		colors_btn.text = "★ All %d/%d Colors ›" % [v_found, v_total]
		_style_pill_button(colors_btn, Color(0.76, 0.38, 0.78, 1.0), Color(1.0, 0.99, 0.94, 1.0))
	else:
		colors_btn.text = "Colors (%d/%d) ›" % [v_found, v_total]
		_style_pill_button(colors_btn, Color(0.18, 0.54, 0.66, 1.0) if unlocked else Color(0.46, 0.54, 0.58, 0.92), Color(1.0, 0.99, 0.96, 1.0))
	colors_btn.pressed.connect(_open_fish_collection_variants.bind(sp.id))
	vbox.add_child(colors_btn)

	return card


func _build_color_variant_slot(sp: FishSpecies, variant_data: Dictionary, discovered: bool) -> PanelContainer:
	var vid: String = str(variant_data.get("id", "classic"))
	var vname: String = str(variant_data.get("name", "Classic"))
	var is_rb: bool = vid == "rainbow"
	var badge_col: Color = variant_data.get("badge_color", Color(0.28, 0.52, 0.62, 1.0)) as Color

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 240)
	var style := StyleBoxFlat.new()
	if discovered:
		style.bg_color = Color(1.0, 0.96, 0.88, 1.0) if is_rb else Color(0.99, 0.97, 0.91, 1.0)
		style.border_color = Color(0.96, 0.54, 0.84, 1.0) if is_rb else badge_col
		style.set_border_width_all(4 if is_rb else 3)
	else:
		style.bg_color = Color(0.86, 0.83, 0.76, 0.86)
		style.border_color = Color(0.68, 0.50, 0.72, 0.75) if is_rb else Color(0.56, 0.62, 0.64, 0.58)
		style.set_border_width_all(3 if is_rb else 2)
	style.set_corner_radius_all(20)
	style.set_content_margin_all(12)
	card.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	var slot_frame := PanelContainer.new()
	slot_frame.custom_minimum_size = Vector2(0, 124)
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = (Color(0.14, 0.18, 0.40, 0.96) if is_rb else Color(0.08, 0.28, 0.42, 0.96)) if discovered else Color(0.11, 0.21, 0.28, 0.78)
	frame_style.border_color = (Color(1.0, 0.84, 0.42, 0.90) if is_rb else badge_col.lightened(0.2)) if discovered else Color(0.36, 0.48, 0.55, 0.46)
	frame_style.set_border_width_all(2)
	frame_style.set_corner_radius_all(14)
	slot_frame.add_theme_stylebox_override("panel", frame_style)
	vbox.add_child(slot_frame)

	if sp.custom_texture != null:
		var margin := MarginContainer.new()
		margin.set_anchors_preset(Control.PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left", 10)
		margin.add_theme_constant_override("margin_top", 8)
		margin.add_theme_constant_override("margin_right", 10)
		margin.add_theme_constant_override("margin_bottom", 8)
		var tex := TextureRect.new()
		tex.texture = sp.custom_texture
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if not discovered:
			tex.modulate = Color(0.05, 0.14, 0.22, 0.90)
		elif vid != "classic":
			tex.material = _create_fish_variant_material(vid)
		margin.add_child(tex)
		slot_frame.add_child(margin)

	var name_lbl := Label.new()
	name_lbl.text = ("★ " + vname) if is_rb else vname
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 21)
	name_lbl.add_theme_color_override("font_color", Color(0.68, 0.22, 0.64, 1.0) if (is_rb and discovered) else (Color(0.11, 0.29, 0.39, 1.0) if discovered else Color(0.36, 0.44, 0.48, 1.0)))
	vbox.add_child(name_lbl)

	var v_rarity: String = str(variant_data.get("rarity", "Common"))
	var rar_col: Color
	match v_rarity:
		"Mythic":
			rar_col = Color(0.74, 0.22, 0.66, 1.0)
		"Epic":
			rar_col = Color(0.56, 0.24, 0.84, 1.0)
		"Rare":
			rar_col = Color(0.14, 0.48, 0.82, 1.0)
		"Uncommon":
			rar_col = Color(0.16, 0.58, 0.36, 1.0)
		_:
			rar_col = Color(0.38, 0.48, 0.54, 1.0)

	var status_lbl := Label.new()
	if discovered:
		status_lbl.text = "✓ %s" % v_rarity
		status_lbl.add_theme_color_override("font_color", rar_col)
	elif is_rb:
		var rb_pct: float = GameState.get_shiny_chance(sp.id) * 100.0
		var pct_str: String = ("%.1f%%" % rb_pct) if fmod(rb_pct * 10.0, 10.0) != 0.0 else ("%.0f%%" % rb_pct)
		if absf(rb_pct - 0.75) < 0.01 or absf(rb_pct - 10.75) < 0.01:
			pct_str = "%.2f%%" % rb_pct
		status_lbl.text = "Mythic • %s" % pct_str
		status_lbl.add_theme_color_override("font_color", Color(0.68, 0.24, 0.66, 0.96))
	else:
		status_lbl.text = "%s • ???" % v_rarity
		status_lbl.add_theme_color_override("font_color", rar_col * Color(1, 1, 1, 0.82))
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_lbl.add_theme_font_size_override("font_size", 17)
	vbox.add_child(status_lbl)

	return card


func _draw_variant_progress_pips(canvas: Control, species_id: String) -> void:
	var variants: Array[Dictionary] = GameState.get_all_collectible_color_variants()
	var n: int = variants.size()
	if n <= 0:
		return
	var spacing: float = 20.0
	var total_w: float = float(n - 1) * spacing
	var start_x: float = (canvas.size.x - total_w) * 0.5
	var cy: float = canvas.size.y * 0.5
	for i: int in range(n):
		var v: Dictionary = variants[i]
		var vid: String = str(v.get("id", "classic"))
		var got: bool = GameState.is_species_variant_discovered(species_id, vid)
		var cx: float = start_x + float(i) * spacing
		var r: float = 6.5 if vid == "rainbow" else 5.5
		if got:
			if vid == "rainbow":
				canvas.draw_circle(Vector2(cx, cy), r + 1.5, Color(1.0, 0.86, 0.28, 0.95))
				canvas.draw_circle(Vector2(cx, cy), r - 0.8, Color(0.94, 0.38, 0.82, 1.0))
			else:
				var col: Color = v.get("badge_color", Color(0.28, 0.52, 0.62, 1.0)) as Color
				canvas.draw_circle(Vector2(cx, cy), r, col)
				canvas.draw_arc(Vector2(cx, cy), r, 0.0, TAU, 14, Color(1.0, 1.0, 1.0, 0.8), 1.4, true)
		else:
			canvas.draw_circle(Vector2(cx, cy), r - 0.8, Color(0.68, 0.72, 0.74, 0.45))
			canvas.draw_arc(Vector2(cx, cy), r - 0.8, 0.0, TAU, 12, Color(0.44, 0.52, 0.56, 0.65), 1.3, true)


func _draw_prismatic_master_crest(canvas: Control) -> void:
	## Draws the illustrated relic_shiny completion badge in the top-right corner on 9/9 completed fish.
	var w: float = canvas.size.x
	var h: float = canvas.size.y
	if w < 40.0 or h < 40.0:
		return

	# Illustrated relic_shiny icon badge in top-right corner
	var c := Vector2(w - 28.0, 28.0)
	var shiny_tex: Texture2D = _get_relic_tex("shiny")
	if shiny_tex != null:
		canvas.draw_circle(c, 24.0, Color(1.0, 0.90, 0.44, 0.28))
		var aspect: float = float(shiny_tex.get_width()) / maxf(1.0, float(shiny_tex.get_height()))
		var icon_h: float = 42.0
		var icon_w: float = icon_h * aspect
		var dst := Rect2(c - Vector2(icon_w * 0.5, icon_h * 0.5), Vector2(icon_w, icon_h))
		canvas.draw_texture_rect(shiny_tex, dst, false)
	else:
		canvas.draw_circle(c, 19.0, Color(1.0, 0.84, 0.22, 0.96))
		canvas.draw_arc(c, 19.0, 0.0, TAU, 24, Color(1.0, 0.97, 0.78, 0.98), 2.5, true)


func _draw_boss_rank_badge(canvas: Control, rank: String) -> void:
	## Draws a crisp sculpted Rhythm Rank medallion (S / A / B / C) in the top-right corner of a boss portrait.
	var w: float = canvas.size.x
	var h: float = canvas.size.y
	if w < 40.0 or h < 40.0 or rank == "":
		return
	var c := Vector2(w - 30.0, 30.0)
	var col: Color
	var bg: Color
	match rank:
		"S":
			col = Color(1.0, 0.90, 0.24, 1.0)
			bg = Color(0.28, 0.16, 0.03, 0.96)
		"A":
			col = Color(0.38, 0.96, 1.0, 1.0)
			bg = Color(0.05, 0.24, 0.30, 0.96)
		"B":
			col = Color(0.78, 0.90, 1.0, 1.0)
			bg = Color(0.10, 0.18, 0.28, 0.96)
		_:
			col = Color(1.0, 0.62, 0.44, 1.0)
			bg = Color(0.24, 0.10, 0.10, 0.96)
	var r: float = 23.0
	canvas.draw_circle(c, r + 5.0, Color(col.r, col.g, col.b, 0.28))
	canvas.draw_circle(c, r, bg)
	canvas.draw_arc(c, r, 0.0, TAU, 28, col, 3.4, true)
	canvas.draw_arc(c, r - 4.0, 0.0, TAU, 24, Color(1.0, 0.98, 0.88, 0.55), 1.4, true)
	if _default_font != null:
		canvas.draw_string(_default_font, c + Vector2(-22.0 + 1.5, 10.5), rank, HORIZONTAL_ALIGNMENT_CENTER, 44.0, 26, Color(0.06, 0.03, 0.06, 0.85))
		canvas.draw_string(_default_font, c + Vector2(-22.0, 9.0), rank, HORIZONTAL_ALIGNMENT_CENTER, 44.0, 26, col)


func _build_boss_collection_slot(boss_entry: Dictionary, unlocked: bool) -> PanelContainer:
	var boss_id: String = str(boss_entry.get("id", "boss_crab"))
	var best_rank: String = GameState.get_boss_best_rank(boss_id) if unlocked else ""
	var is_s_rank: bool = (best_rank == "S")

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 345)
	var style := StyleBoxFlat.new()
	if is_s_rank:
		style.bg_color = Color(1.0, 0.96, 0.84, 1.0)
		style.border_color = Color(1.0, 0.76, 0.14, 1.0)
		style.set_border_width_all(5)
	elif unlocked:
		style.bg_color = Color(0.99, 0.96, 0.9, 1.0)
		style.border_color = Color(0.88, 0.34, 0.26, 0.92)
		style.set_border_width_all(3)
	else:
		style.bg_color = Color(0.86, 0.83, 0.76, 0.88)
		style.border_color = Color(0.56, 0.62, 0.64, 0.62)
		style.set_border_width_all(3)
	style.set_corner_radius_all(24)
	style.set_content_margin_all(18)
	card.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 8)
	card.add_child(vbox)

	var slot_frame := PanelContainer.new()
	slot_frame.custom_minimum_size = Vector2(0, 170)
	var frame_style := StyleBoxFlat.new()
	if is_s_rank:
		frame_style.bg_color = Color(0.20, 0.14, 0.26, 0.98)
		frame_style.border_color = Color(1.0, 0.84, 0.28, 0.96)
		frame_style.set_border_width_all(3)
	else:
		frame_style.bg_color = Color(0.18, 0.14, 0.2, 0.94) if unlocked else Color(0.11, 0.22, 0.29, 0.78)
		frame_style.border_color = Color(0.96, 0.44, 0.34, 0.75) if unlocked else Color(0.36, 0.5, 0.56, 0.48)
		frame_style.set_border_width_all(2)
	frame_style.set_corner_radius_all(18)
	slot_frame.add_theme_stylebox_override("panel", frame_style)
	vbox.add_child(slot_frame)

	var boss_style: String = str(boss_entry.get("style", "crab"))
	var boss_tex: Texture2D = _get_boss_sprite_texture(boss_style)
	if boss_tex != null:
		var b_margin := MarginContainer.new()
		b_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
		b_margin.add_theme_constant_override("margin_left", 12)
		b_margin.add_theme_constant_override("margin_top", 8)
		b_margin.add_theme_constant_override("margin_right", 12)
		b_margin.add_theme_constant_override("margin_bottom", 8)
		var b_tex := TextureRect.new()
		b_tex.texture = boss_tex
		b_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		b_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if not unlocked:
			b_tex.modulate = Color(0.05, 0.14, 0.22, 0.90)
		b_margin.add_child(b_tex)
		slot_frame.add_child(b_margin)
	else:
		var canvas := Control.new()
		canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
		canvas.draw.connect(_draw_boss_artwork.bind(canvas, boss_style, not unlocked))
		slot_frame.add_child(canvas)

	if best_rank != "":
		var rank_overlay := Control.new()
		rank_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		rank_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rank_overlay.draw.connect(_draw_boss_rank_badge.bind(rank_overlay, best_rank))
		slot_frame.add_child(rank_overlay)

	var title := Label.new()
	var b_disp: String = str(boss_entry.get("display_name", "Giant Reef Crab"))
	title.text = ("★ " + b_disp) if is_s_rank else (b_disp if unlocked else "???")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", Color(0.58, 0.30, 0.04, 1.0) if is_s_rank else (Color(0.48, 0.14, 0.12, 1.0) if unlocked else Color(0.36, 0.44, 0.48, 1.0)))
	vbox.add_child(title)

	var sub := Label.new()
	if unlocked:
		if boss_id == GameState.get_endless_boss_id():
			sub.text = "%s • Defeated x%d" % [str(boss_entry.get("subtitle", "Boss")), maxi(1, GameState.get_endless_boss_defeats())]
		else:
			sub.text = "%s • Defeated!" % str(boss_entry.get("subtitle", "Boss"))
		sub.add_theme_color_override("font_color", Color(0.36, 0.28, 0.28, 1.0))
	else:
		sub.text = "Defeat in Boss Battle"
		sub.add_theme_color_override("font_color", Color(0.42, 0.48, 0.52, 0.9))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 18)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(sub)

	if unlocked:
		var rk_lbl := Label.new()
		rk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rk_lbl.add_theme_font_size_override("font_size", 19)
		if best_rank == "S":
			rk_lbl.text = "★ Best Rhythm: S-RANK ★"
			rk_lbl.add_theme_color_override("font_color", Color(0.72, 0.44, 0.02, 1.0))
		elif best_rank == "A":
			rk_lbl.text = "♪ Best Rhythm: A-Rank"
			rk_lbl.add_theme_color_override("font_color", Color(0.08, 0.52, 0.62, 1.0))
		elif best_rank == "B":
			rk_lbl.text = "♪ Best Rhythm: B-Rank"
			rk_lbl.add_theme_color_override("font_color", Color(0.24, 0.42, 0.62, 1.0))
		elif best_rank == "C":
			rk_lbl.text = "♪ Best Rhythm: C-Rank"
			rk_lbl.add_theme_color_override("font_color", Color(0.68, 0.32, 0.20, 1.0))
		else:
			rk_lbl.text = "♪ Best Rhythm: Unranked"
			rk_lbl.add_theme_color_override("font_color", Color(0.46, 0.50, 0.52, 0.92))
		vbox.add_child(rk_lbl)

	return card


func _open_settings_popup() -> void:
	if is_instance_valid(_active_boss):
		return
	_exit_decor_edit_mode(true)
	AudioManager.play_ui_tap()
	_close_shop_drawer()
	_close_quests_popup()
	_reset_btn.visible = true
	_confirm_reset_box.visible = false
	_refresh_sound_toggle_button()
	_refresh_music_toggle_button()
	_refresh_haptics_toggle_button()
	_refresh_theme_buttons()
	_settings_stats_label.text = "Fish: %d/%d  •  Clam: Lv.%d/%d  •  Bosses: %d\nBubbles Popped: %d  •  Flakes Fed: %d" % [
		GameState.owned_fish.size(),
		GameState.get_max_fish_capacity(),
		GameState.clam_level,
		GameState.MAX_CLAM_LEVEL,
		GameState.bosses_defeated,
		GameState.total_bubbles_popped,
		GameState.total_flakes_fed,
	]
	_settings_popup.visible = true


func _close_settings_popup() -> void:
	if _settings_popup.visible:
		AudioManager.play_ui_tap()
	_settings_popup.visible = false
	_reset_btn.visible = true
	_confirm_reset_box.visible = false


func _on_sound_toggle_pressed() -> void:
	GameState.set_sound_enabled(not GameState.sound_enabled)
	_refresh_sound_toggle_button()
	_refresh_music_toggle_button()
	_refresh_haptics_toggle_button()
	if GameState.sound_enabled:
		AudioManager.play_ui_tap()


func _refresh_sound_toggle_button() -> void:
	if GameState.sound_enabled:
		_sound_toggle_btn.text = "Sound Effects: ON"
		_style_pill_button(_sound_toggle_btn, Color(0.22, 0.62, 0.52, 1.0), Color(1.0, 0.99, 0.96, 1.0))
	else:
		_sound_toggle_btn.text = "Sound Effects: OFF"
		_style_pill_button(_sound_toggle_btn, Color(0.38, 0.46, 0.52, 1.0), Color(0.92, 0.95, 0.97, 1.0))


func _on_music_toggle_pressed() -> void:
	GameState.set_music_enabled(not GameState.music_enabled)
	_refresh_music_toggle_button()
	AudioManager.play_ui_tap()


func _refresh_music_toggle_button() -> void:
	if GameState.music_enabled:
		_music_toggle_btn.text = "Music: ON"
		_style_pill_button(_music_toggle_btn, Color(0.22, 0.62, 0.52, 1.0), Color(1.0, 0.99, 0.96, 1.0))
	else:
		_music_toggle_btn.text = "Music: OFF"
		_style_pill_button(_music_toggle_btn, Color(0.38, 0.46, 0.52, 1.0), Color(0.92, 0.95, 0.97, 1.0))


func _on_haptics_toggle_pressed() -> void:
	GameState.set_haptics_enabled(not GameState.haptics_enabled)
	_refresh_haptics_toggle_button()
	AudioManager.play_ui_tap()
	if GameState.haptics_enabled:
		AudioManager.play_haptic_medium()


func _refresh_haptics_toggle_button() -> void:
	if GameState.haptics_enabled:
		_haptics_toggle_btn.text = "Haptics: ON"
		_style_pill_button(_haptics_toggle_btn, Color(0.22, 0.62, 0.52, 1.0), Color(1.0, 0.99, 0.96, 1.0))
	else:
		_haptics_toggle_btn.text = "Haptics: OFF"
		_style_pill_button(_haptics_toggle_btn, Color(0.38, 0.46, 0.52, 1.0), Color(0.92, 0.95, 0.97, 1.0))


func _on_theme_button_pressed(theme_id: String) -> void:
	AudioManager.play_ui_tap()
	if GameState.set_active_theme(theme_id):
		AudioManager.play_haptic_light()
		_refresh_theme_buttons()


func _on_theme_changed(_theme_id: String) -> void:
	_last_grad_steady_key = ""
	_update_day_night_cycle(0.0)
	_atmosphere.queue_redraw()
	_refresh_theme_buttons()


func _refresh_theme_buttons() -> void:
	var pairs: Array = [
		["tropical_lagoon", _theme_lagoon_btn],
		["volcanic_caldera", _theme_volcanic_btn],
		["deep_abyss", _theme_abyss_btn],
		["golden_atlantis", _theme_atlantis_btn],
	]
	for pair: Array in pairs:
		var tid: String = str(pair[0])
		var btn: Button = pair[1] as Button
		if btn == null:
			continue
		var th: Dictionary = GameState.get_theme(tid)
		var unlocked: bool = GameState.is_theme_unlocked(tid)
		var is_active: bool = GameState.active_theme_id == tid
		var swatch: Color = th.get("swatch", Color(0.2, 0.6, 0.7, 1.0)) as Color
		if unlocked:
			btn.disabled = false
			btn.text = ("✓ " if is_active else "") + str(th.get("name", "Theme"))
			var bg: Color = swatch if is_active else swatch.darkened(0.22)
			_style_pill_button(btn, bg, Color(1.0, 0.99, 0.95, 1.0))
			if is_active:
				var sb: StyleBoxFlat = (btn.get_theme_stylebox("normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
				sb.border_color = Color(1.0, 0.90, 0.36, 1.0)
				sb.set_border_width_all(4)
				btn.add_theme_stylebox_override("normal", sb)
		else:
			btn.disabled = true
			btn.text = "%s\n(Beat %d Bosses)" % [str(th.get("name", "Theme")), int(th.get("req_bosses", 5))]
			_style_pill_button(btn, Color(0.32, 0.38, 0.44, 0.85), Color(0.84, 0.88, 0.92, 0.85))


func _on_reset_requested() -> void:
	AudioManager.play_ui_tap()
	_reset_btn.visible = false
	_confirm_reset_box.visible = true


func _on_reset_cancelled() -> void:
	AudioManager.play_ui_tap()
	_confirm_reset_box.visible = false
	_reset_btn.visible = true


func _on_reset_confirmed() -> void:
	_close_settings_popup()
	GameState.reset_game()


func _open_relics_popup() -> void:
	if is_instance_valid(_active_boss):
		return
	_exit_decor_edit_mode(true)
	AudioManager.play_ui_tap()
	_close_shop_drawer()
	_close_settings_popup()
	_close_collection_popup()
	_close_fish_inspect()
	_close_quests_popup()
	_build_relic_node_buttons()
	_refresh_relics_ui()
	_relics_popup.visible = true
	call_deferred("_layout_relic_node_buttons")


func _close_relics_popup() -> void:
	if _relics_popup.visible:
		AudioManager.play_ui_tap()
	_relics_popup.visible = false


func _build_relic_node_buttons() -> void:
	if not _relic_node_buttons.is_empty():
		return
	for relic: Dictionary in GameState.relic_catalog:
		var rid: String = str(relic.get("id", ""))
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(186, 126)
		btn.size = Vector2(186, 126)
		btn.text = ""
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui_tap()
			_selected_relic_id = rid
			_refresh_relics_ui()
		)
		_relics_tree_canvas.add_child(btn)

		var margin := MarginContainer.new()
		margin.set_anchors_preset(Control.PRESET_FULL_RECT)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_theme_constant_override("margin_left", 8)
		margin.add_theme_constant_override("margin_top", 6)
		margin.add_theme_constant_override("margin_right", 8)
		margin.add_theme_constant_override("margin_bottom", 6)
		btn.add_child(margin)

		var vbox := VBoxContainer.new()
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_theme_constant_override("separation", 2)
		margin.add_child(vbox)

		var icon_c := Control.new()
		icon_c.name = "RelicIcon"
		icon_c.custom_minimum_size = Vector2(62, 56)
		icon_c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_c.draw.connect(_draw_relic_icon.bind(icon_c, str(relic.get("icon", "heart")), rid))
		vbox.add_child(icon_c)

		var title_lbl := Label.new()
		title_lbl.name = "TitleLabel"
		title_lbl.text = str(relic.get("short_name", "Relic"))
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_lbl.add_theme_font_size_override("font_size", 20)
		vbox.add_child(title_lbl)

		var cost_lbl := Label.new()
		cost_lbl.name = "CostLabel"
		cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost_lbl.add_theme_font_size_override("font_size", 17)
		vbox.add_child(cost_lbl)

		_relic_node_buttons[rid] = btn
		_relic_node_widgets[rid] = {
			"title": title_lbl,
			"cost": cost_lbl,
			"icon": icon_c,
		}
	if _relics_scroll.has_method("apply_touch_filters"):
		_relics_scroll.call_deferred("apply_touch_filters")


func _layout_relic_node_buttons() -> void:
	var canvas_size: Vector2 = _relics_tree_canvas.size
	if canvas_size.x < 10.0 or canvas_size.y < 10.0:
		return
	for relic: Dictionary in GameState.relic_catalog:
		var rid: String = str(relic.get("id", ""))
		var btn: Button = _relic_node_buttons.get(rid, null) as Button
		if btn == null:
			continue
		var cx: float = float(relic.get("nx", 0.5)) * canvas_size.x
		var cy: float = float(relic.get("ny", 0.5)) * canvas_size.y
		btn.position = Vector2(cx - btn.size.x * 0.5, cy - btn.size.y * 0.5)
	_relics_tree_canvas.queue_redraw()
	if _relic_detail_icon_canvas != null:
		_relic_detail_icon_canvas.queue_redraw()


func _refresh_relics_ui() -> void:
	_relics_pearls_label.text = "%d Pearls" % GameState.pearls

	for relic: Dictionary in GameState.relic_catalog:
		var rid: String = str(relic.get("id", ""))
		var btn: Button = _relic_node_buttons.get(rid, null) as Button
		if btn == null:
			continue
		var owned: bool = GameState.has_relic(rid)
		var prereq_ok: bool = GameState.is_relic_prerequisites_met(rid)
		var selected: bool = (rid == _selected_relic_id)

		var bg: Color
		var border: Color
		if owned:
			bg = Color(0.18, 0.54, 0.44, 0.96)
			border = Color(1.0, 0.92, 0.5, 1.0)
		elif prereq_ok:
			bg = Color(0.28, 0.22, 0.46, 0.96)
			border = Color(0.92, 0.72, 1.0, 0.95)
		else:
			bg = Color(0.12, 0.2, 0.26, 0.86)
			border = Color(0.36, 0.46, 0.52, 0.6)

		var style := StyleBoxFlat.new()
		style.bg_color = bg
		style.border_color = Color(1.0, 1.0, 1.0, 1.0) if selected else border
		style.set_border_width_all(5 if selected else 3)
		style.set_corner_radius_all(22)
		btn.add_theme_stylebox_override("normal", style)
		btn.add_theme_stylebox_override("hover", style)
		btn.add_theme_stylebox_override("pressed", style)

		var widgets: Dictionary = _relic_node_widgets.get(rid, {}) as Dictionary
		var t_l: Label = widgets.get("title", null) as Label
		var c_l: Label = widgets.get("cost", null) as Label
		var ic: Control = widgets.get("icon", null) as Control
		if t_l:
			t_l.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92, 1.0) if (owned or prereq_ok) else Color(0.68, 0.75, 0.8, 0.85))
		if c_l:
			if owned:
				c_l.text = "UNLOCKED"
				c_l.add_theme_color_override("font_color", Color(1.0, 0.94, 0.56, 1.0))
			elif prereq_ok:
				c_l.text = "%d Pearls" % int(relic.get("cost_pearls", 3))
				c_l.add_theme_color_override("font_color", Color(0.98, 0.82, 1.0, 1.0))
			else:
				c_l.text = "Locked (%d P)" % int(relic.get("cost_pearls", 3))
				c_l.add_theme_color_override("font_color", Color(0.62, 0.7, 0.75, 0.8))
		if ic:
			ic.queue_redraw()

	# Update bottom detail panel for selected relic
	var sel: Dictionary = GameState.get_relic(_selected_relic_id)
	if not sel.is_empty():
		var rid: String = str(sel.get("id", ""))
		var owned: bool = GameState.has_relic(rid)
		var prereq_ok: bool = GameState.is_relic_prerequisites_met(rid)
		var cost: int = int(sel.get("cost_pearls", 3))
		_relic_detail_name.text = str(sel.get("display_name", "Relic"))
		_relic_detail_desc.text = str(sel.get("description", ""))

		if owned:
			_relic_detail_req.visible = false
			_unlock_relic_btn.text = "Unlocked"
			_unlock_relic_btn.disabled = true
			_style_pill_button(_unlock_relic_btn, Color(0.24, 0.62, 0.52, 1.0), Color(0.98, 1.0, 0.98, 1.0))
		elif not prereq_ok:
			var reqs: Array = sel.get("requires_any", [])
			var req_names: Array[String] = []
			for pid: Variant in reqs:
				var parent_r: Dictionary = GameState.get_relic(str(pid))
				if not parent_r.is_empty():
					req_names.append(str(parent_r.get("display_name", "")))
			_relic_detail_req.text = "Requires: " + " or ".join(req_names)
			_relic_detail_req.visible = true
			_unlock_relic_btn.text = "Locked"
			_unlock_relic_btn.disabled = true
			_style_pill_button(_unlock_relic_btn, Color(0.36, 0.42, 0.48, 0.85), Color(0.84, 0.88, 0.9, 0.9))
		else:
			_relic_detail_req.visible = false
			_unlock_relic_btn.text = "Unlock (%d P)" % cost
			_unlock_relic_btn.disabled = GameState.pearls < cost
			_style_pill_button(_unlock_relic_btn, Color(0.62, 0.34, 0.82, 1.0), Color(1.0, 0.98, 1.0, 1.0))

	_relics_tree_canvas.queue_redraw()
	if _relic_detail_icon_canvas != null:
		_relic_detail_icon_canvas.queue_redraw()


func _on_unlock_relic_pressed() -> void:
	GameState.unlock_relic(_selected_relic_id)


func _on_relics_tree_draw() -> void:
	var cs: Vector2 = _relics_tree_canvas.size
	if cs.x < 10.0 or cs.y < 10.0:
		return
	for relic: Dictionary in GameState.relic_catalog:
		var child_id: String = str(relic.get("id", ""))
		var child_pos := Vector2(float(relic.get("nx", 0.5)) * cs.x, float(relic.get("ny", 0.5)) * cs.y)
		var reqs: Variant = relic.get("requires_any", [])
		if not (reqs is Array):
			continue
		for pid_v: Variant in (reqs as Array):
			var parent_id: String = str(pid_v)
			var parent_r: Dictionary = GameState.get_relic(parent_id)
			if parent_r.is_empty():
				continue
			var parent_pos := Vector2(float(parent_r.get("nx", 0.5)) * cs.x, float(parent_r.get("ny", 0.5)) * cs.y)
			var active_link: bool = GameState.has_relic(parent_id)
			var both_owned: bool = active_link and GameState.has_relic(child_id)
			var col: Color = Color(1.0, 0.88, 0.44, 0.95) if both_owned else (Color(0.76, 0.62, 0.98, 0.85) if active_link else Color(0.32, 0.46, 0.56, 0.5))
			_relics_tree_canvas.draw_line(parent_pos, child_pos, col, 6.0 if both_owned else 4.5, true)


func _get_relic_tex(icon_kind: String) -> Texture2D:
	if _relic_textures.has(icon_kind):
		return _relic_textures[icon_kind] as Texture2D
	var path: String = "res://assets/sprites/relics/relic_%s.png" % icon_kind
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_relic_textures[icon_kind] = tex
	return tex


func _on_relic_detail_icon_draw() -> void:
	var sel: Dictionary = GameState.get_relic(_selected_relic_id)
	if sel.is_empty():
		return
	_draw_relic_icon(_relic_detail_icon_canvas, str(sel.get("icon", "shiny")), str(sel.get("id", "")))


func _draw_relic_icon(canvas: Control, icon_kind: String, relic_id: String) -> void:
	var c: Vector2 = canvas.size * 0.5
	var owned: bool = GameState.has_relic(relic_id)
	var is_ready: bool = GameState.is_relic_prerequisites_met(relic_id)
	var tex: Texture2D = _get_relic_tex(icon_kind)
	if tex != null:
		var side: float = minf(canvas.size.x, canvas.size.y) * 0.94
		var rect := Rect2(c - Vector2(side * 0.5, side * 0.5), Vector2(side, side))
		var mod: Color = Color.WHITE if (owned or is_ready) else Color(0.62, 0.72, 0.80, 0.56)
		canvas.draw_texture_rect(tex, rect, false, mod)
		return
	var alpha: float = 1.0 if (owned or is_ready) else 0.45
	var star := PackedVector2Array([
		c + Vector2(0.0, -16.0), c + Vector2(5.0, -5.0), c + Vector2(16.0, 0.0), c + Vector2(5.0, 5.0),
		c + Vector2(0.0, 16.0), c + Vector2(-5.0, 5.0), c + Vector2(-16.0, 0.0), c + Vector2(-5.0, -5.0),
	])
	canvas.draw_colored_polygon(star, Color(1.0, 0.9, 0.36, alpha))


func _on_game_reset() -> void:
	_exit_decor_edit_mode(false)
	_close_shop_drawer()
	_close_settings_popup()
	_close_collection_popup()
	_close_fish_inspect()
	_close_relics_popup()
	_close_quests_popup()
	_close_breeding_popup()
	_dismiss_ocean_events()
	_offline_popup.visible = false
	_chest_popup.visible = false
	_shiny_training_popup.visible = false
	_boss_challenge_popup.visible = false
	_charm_picker_popup.visible = false
	_stop_egg_hatch_celebration()
	_stop_boss_victory_celebration()
	_stop_prismatic_celebration()

	for child: Node in _fish_layer.get_children():
		child.queue_free()
	for child: Node in _boss_layer.get_children():
		child.queue_free()
	for child: Node in _food_layer.get_children():
		child.queue_free()
	for child: Node in _bubble_layer.get_children():
		child.queue_free()
	_active_boss = null
	if is_instance_valid(_boss_rhythm):
		_boss_rhythm.call("cancel_pattern")
	_boss_banner.visible = false
	if _boss_banner_normal_style != null:
		_boss_banner.add_theme_stylebox_override("panel", _boss_banner_normal_style)
	_set_boss_fight_menu_lock(false)
	_reset_battle_spells(false)
	_refresh_boss_button()
	AudioManager.set_music_mode("reef")
	_clam_state = "closed"
	_clam_open_amount = 0.0
	_clam_timer = 2.0
	_clam_bubbles_remaining = 0
	_chest_open_amount = 0.0
	_chest_was_ready = false
	_chest_jiggle = 0.0
	_ripples.clear()
	_floating_texts.clear()

	_hint_label.visible = true
	_spawn_existing_fish()
	_refresh_hud()
	_atmosphere.queue_redraw()


func _on_offline_claimed(result: Dictionary) -> void:
	var c: int = int(result.get("coins", 0))
	var p: int = int(result.get("pearls", 0))
	var mult: int = int(result.get("multiplier", 1))
	AudioManager.play_bottle_collect(mult >= 2)
	var suffix: String = " (2x Bonus!)" if mult >= 2 else ""
	if p > 0:
		_show_toast("Collected +%s coins & +%d pearls%s" % [GameState.format_coins(c), p, suffix])
	else:
		_show_toast("Collected +%s coins%s" % [GameState.format_coins(c), suffix])
	_spawn_floating_text(_viewport_size * 0.5, "+%s Coins!" % GameState.format_coins(c), Color(1.0, 0.92, 0.42, 1.0))
	call_deferred("_try_show_pending_update_popup")


func _toggle_shop_tab(tab_name: String) -> void:
	if is_instance_valid(_active_boss):
		return
	_exit_decor_edit_mode(true)
	AudioManager.play_ui_tap()
	if _shop_drawer.visible and _active_shop_tab == tab_name:
		_close_shop_drawer()
		return
	_active_shop_tab = tab_name
	_shop_title.text = "Adopt New Fish" if tab_name == "fish" else "Reef Decorations"
	_edit_decor_layout_btn.visible = (tab_name == "decor")
	_shop_scroll.scroll_vertical = 0
	_populate_shop_list()
	_shop_drawer.visible = true


func _enter_decor_edit_mode() -> void:
	if is_instance_valid(_active_boss):
		return
	AudioManager.play_ui_tap()
	AudioManager.play_haptic_light()
	_close_shop_drawer()
	_close_fish_inspect()
	_close_settings_popup()
	_close_collection_popup()
	_close_relics_popup()
	_close_quests_popup()
	_close_boss_challenge_popup()
	_decor_edit_mode = true
	_dragged_decor_id = ""
	_decor_drag_touch_idx = -1
	_hint_label.visible = false
	_decor_edit_banner.visible = true
	_atmosphere.queue_redraw()
	_show_toast("Drag any decor along the seafloor to arrange your reef!")


func _exit_decor_edit_mode(save_changes: bool = true) -> void:
	if not _decor_edit_mode:
		return
	_decor_edit_mode = false
	_dragged_decor_id = ""
	_decor_drag_touch_idx = -1
	_decor_edit_banner.visible = false
	if save_changes:
		GameState.save_game()
		AudioManager.play_ui_tap()
		_show_toast("Tank decor layout saved!")
	_atmosphere.queue_redraw()


func _on_reset_decor_layout_pressed() -> void:
	AudioManager.play_ui_tap()
	AudioManager.play_haptic_medium()
	_dragged_decor_id = ""
	GameState.reset_decor_positions()


func _get_decor_drag_center(item: DecorItem) -> Vector2:
	var bp: Vector2 = _get_decor_base_pos(item)
	var lift: float = 82.0 if item.decor_style in ["lighthouse", "crystal", "temple"] else (58.0 if item.decor_style in ["volcano", "kelp"] else 46.0)
	return bp + Vector2(0.0, -lift)


func _find_decor_at(world_pos: Vector2) -> String:
	var best_id: String = ""
	var best_dist: float = 116.0
	# Prefer closest owned decor center (with slight preference for foreground decors)
	for decor_id: String in GameState.owned_decor_ids:
		var item: DecorItem = GameState.get_decor(decor_id)
		if item == null:
			continue
		var c: Vector2 = _get_decor_drag_center(item)
		var d: float = world_pos.distance_to(c)
		if d < best_dist:
			best_dist = d
			best_id = decor_id
	return best_id


func _handle_decor_edit_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var tev: InputEventScreenTouch = event as InputEventScreenTouch
		if tev.pressed:
			if _dragged_decor_id == "":
				_begin_decor_drag(tev.position, tev.index)
		elif tev.index == _decor_drag_touch_idx:
			_end_decor_drag()
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var dev: InputEventScreenDrag = event as InputEventScreenDrag
		if _dragged_decor_id != "" and dev.index == _decor_drag_touch_idx:
			_update_decor_drag(dev.position)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _dragged_decor_id == "":
					_begin_decor_drag(mb.position, -99)
			elif _decor_drag_touch_idx == -99:
				_end_decor_drag()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if _dragged_decor_id != "" and _decor_drag_touch_idx == -99:
			_update_decor_drag(mm.position)
			get_viewport().set_input_as_handled()


func _begin_decor_drag(pos: Vector2, idx: int) -> void:
	var hit_id: String = _find_decor_at(pos)
	if hit_id == "":
		return
	var item: DecorItem = GameState.get_decor(hit_id)
	if item == null:
		return
	_dragged_decor_id = hit_id
	_decor_drag_touch_idx = idx
	_decor_drag_offset = pos - _get_decor_base_pos(item)
	AudioManager.play_ui_tap()
	AudioManager.play_haptic_light()
	_atmosphere.queue_redraw()


func _update_decor_drag(pos: Vector2) -> void:
	var item: DecorItem = GameState.get_decor(_dragged_decor_id)
	if item == null:
		return
	var target_base: Vector2 = pos - _decor_drag_offset
	var default_y: float = _get_decor_default_y(item.decor_style)
	var nx: float = clampf(target_base.x / maxf(1.0, _viewport_size.x), 0.07, 0.93)
	var y_off: float = clampf(target_base.y - default_y, -120.0, 145.0)
	GameState.set_decor_position(_dragged_decor_id, nx, y_off)


func _end_decor_drag() -> void:
	if _dragged_decor_id != "":
		var item: DecorItem = GameState.get_decor(_dragged_decor_id)
		if item != null:
			_spawn_ripple(_get_decor_base_pos(item) + Vector2(0.0, -24.0), Color(1.0, 0.90, 0.44, 0.85), 76.0)
		AudioManager.play_haptic_light()
		GameState.save_game()
	_dragged_decor_id = ""
	_decor_drag_touch_idx = -1
	_atmosphere.queue_redraw()


func _close_shop_drawer() -> void:
	_shop_drawer.visible = false
	_active_shop_tab = ""


func _populate_shop_list() -> void:
	var saved_scroll: int = _shop_scroll.scroll_vertical
	_shop_fish_buttons.clear()
	_shop_decor_buttons.clear()
	_shop_clam_upgrade_btn = null
	for child: Node in _shop_list.get_children():
		child.queue_free()

	if _active_shop_tab == "fish":
		for species_id: String in GameState.species_order:
			var sp: FishSpecies = GameState.get_species(species_id)
			if sp:
				_shop_list.add_child(_build_fish_shop_row(sp))
	elif _active_shop_tab == "decor":
		for decor_id: String in GameState.decor_order:
			var item: DecorItem = GameState.get_decor(decor_id)
			if item:
				_shop_list.add_child(_build_decor_shop_row(item))
	_shop_scroll.set_deferred("scroll_vertical", saved_scroll)
	if _shop_scroll.has_method("apply_touch_filters"):
		_shop_scroll.call_deferred("apply_touch_filters")


func _refresh_shop_affordability() -> void:
	## Fast in-place button state update on currency ticks (avoids rebuilding 160+ UI nodes per bubble pop).
	if _active_shop_tab == "fish":
		for species_id: String in _shop_fish_buttons.keys():
			var btn: Button = _shop_fish_buttons[species_id] as Button
			if is_instance_valid(btn):
				btn.disabled = (not GameState.is_species_unlocked(species_id)) or (not GameState.can_buy_fish(species_id))
	elif _active_shop_tab == "decor":
		if is_instance_valid(_shop_clam_upgrade_btn):
			var is_max: bool = GameState.clam_level >= GameState.MAX_CLAM_LEVEL
			_shop_clam_upgrade_btn.disabled = is_max or (not GameState.can_upgrade_clam())
		for decor_id: String in _shop_decor_buttons.keys():
			var btn: Button = _shop_decor_buttons[decor_id] as Button
			if not is_instance_valid(btn):
				continue
			if GameState.owned_decor_ids.has(decor_id):
				continue
			var item: DecorItem = GameState.get_decor(decor_id)
			if item:
				btn.disabled = GameState.coins < item.cost_coins


func _build_fish_shop_row(sp: FishSpecies) -> PanelContainer:
	var unlocked: bool = GameState.is_species_unlocked(sp.id)
	var row := PanelContainer.new()
	var row_style := StyleBoxFlat.new()
	if unlocked:
		row_style.bg_color = Color(0.11, 0.31, 0.43, 0.72)
		row_style.border_color = Color(0.42, 0.82, 0.88, 0.45)
	else:
		row_style.bg_color = Color(0.08, 0.18, 0.25, 0.65)
		row_style.border_color = Color(0.34, 0.44, 0.5, 0.4)
	row_style.set_border_width_all(2)
	row_style.set_corner_radius_all(20)
	row_style.set_content_margin_all(18)
	row.add_theme_stylebox_override("panel", row_style)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	row.add_child(hbox)

	hbox.add_child(_build_fish_icon(sp, not unlocked))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	hbox.add_child(info)

	var name_lbl := Label.new()
	name_lbl.text = "%s  (%s)" % [sp.display_name, sp.rarity] if unlocked else "???  (Locked)"
	name_lbl.add_theme_font_size_override("font_size", 28)
	name_lbl.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0, 1.0) if unlocked else Color(0.7, 0.78, 0.84, 0.9))
	info.add_child(name_lbl)

	var stats_lbl := Label.new()
	if unlocked:
		var adult_stats: Dictionary = GameState.get_fish_combat_stats(sp.id, 2)
		stats_lbl.text = "HP %d→%d  •  ATK %d→%d  •  DEF %d→%d" % [
			sp.base_hp, int(adult_stats["max_hp"]),
			sp.base_atk, int(adult_stats["atk"]),
			sp.base_def, int(adult_stats["def"]),
		]
		stats_lbl.add_theme_color_override("font_color", Color(0.75, 0.93, 0.97, 0.95))
	else:
		stats_lbl.text = GameState.get_species_unlock_requirement_text(sp.id)
		stats_lbl.add_theme_color_override("font_color", Color(0.96, 0.78, 0.54, 0.92))
	stats_lbl.add_theme_font_size_override("font_size", 22)
	info.add_child(stats_lbl)

	if unlocked:
		var role: Dictionary = GameState.get_species_role(sp.id)
		var role_lbl := Label.new()
		role_lbl.text = str(role.get("short", ""))
		role_lbl.add_theme_font_size_override("font_size", 19)
		role_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.54, 0.96))
		info.add_child(role_lbl)

	var buy_btn := Button.new()
	buy_btn.custom_minimum_size = Vector2(210, 74)
	buy_btn.text = "%s Coins" % GameState.format_coins(sp.cost_coins) if unlocked else "Locked"
	buy_btn.disabled = (not unlocked) or (not GameState.can_buy_fish(sp.id))
	buy_btn.add_theme_font_size_override("font_size", 26)
	_style_pill_button(buy_btn, Color(0.94, 0.66, 0.18, 1.0), Color(0.22, 0.12, 0.02, 1.0))
	buy_btn.pressed.connect(func() -> void: GameState.buy_fish(sp.id))
	hbox.add_child(buy_btn)
	_shop_fish_buttons[sp.id] = buy_btn

	return row


func _build_decor_shop_row(item: DecorItem) -> PanelContainer:
	if item.id == GameState.CLAM_DECOR_ID:
		return _build_clam_upgrade_row(item)

	var owned: bool = GameState.owned_decor_ids.has(item.id)
	var row := PanelContainer.new()
	var row_style := StyleBoxFlat.new()
	row_style.bg_color = Color(0.11, 0.31, 0.43, 0.72)
	row_style.border_color = Color(0.42, 0.82, 0.88, 0.45)
	row_style.set_border_width_all(2)
	row_style.set_corner_radius_all(20)
	row_style.set_content_margin_all(18)
	row.add_theme_stylebox_override("panel", row_style)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	row.add_child(hbox)

	hbox.add_child(_build_decor_icon(item, false))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	hbox.add_child(info)

	var name_lbl := Label.new()
	name_lbl.text = item.display_name
	name_lbl.add_theme_font_size_override("font_size", 28)
	name_lbl.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0, 1.0))
	info.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = item.description
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 21)
	desc_lbl.add_theme_color_override("font_color", Color(0.75, 0.93, 0.97, 0.95))
	info.add_child(desc_lbl)

	var buy_btn := Button.new()
	buy_btn.custom_minimum_size = Vector2(210, 74)
	if owned and item.id == GameState.CHEST_DECOR_ID:
		if GameState.is_treasure_chest_ready():
			buy_btn.text = "Open Now!"
			buy_btn.disabled = false
			buy_btn.add_theme_font_size_override("font_size", 24)
			_style_pill_button(buy_btn, Color(0.96, 0.72, 0.18, 1.0), Color(0.22, 0.12, 0.02, 1.0))
			buy_btn.pressed.connect(_on_treasure_chest_tapped)
		else:
			buy_btn.text = "Next: %s" % GameState.format_chest_cooldown()
			buy_btn.disabled = true
			buy_btn.add_theme_font_size_override("font_size", 21)
			_style_pill_button(buy_btn, Color(0.28, 0.65, 0.54, 1.0), Color(0.96, 1.0, 0.98, 1.0))
	elif owned and item.id == GameState.BREEDING_NEST_DECOR_ID:
		buy_btn.disabled = false
		if GameState.is_breeding_ready():
			buy_btn.text = "★ Hatch Now!"
			buy_btn.add_theme_font_size_override("font_size", 23)
			_style_pill_button(buy_btn, Color(0.96, 0.68, 0.16, 1.0), Color(0.22, 0.10, 0.02, 1.0))
		elif GameState.is_breeding_active():
			buy_btn.text = "Egg: %s" % GameState.format_breeding_remaining()
			buy_btn.add_theme_font_size_override("font_size", 21)
			_style_pill_button(buy_btn, Color(0.76, 0.36, 0.58, 1.0), Color(1.0, 0.98, 0.96, 1.0))
		else:
			buy_btn.text = "Open Nest"
			buy_btn.add_theme_font_size_override("font_size", 24)
			_style_pill_button(buy_btn, Color(0.88, 0.42, 0.62, 1.0), Color(1.0, 0.99, 0.96, 1.0))
		buy_btn.pressed.connect(_open_breeding_popup)
	else:
		buy_btn.text = "Placed" if owned else "%s Coins" % GameState.format_coins(item.cost_coins)
		buy_btn.disabled = owned or GameState.coins < item.cost_coins
		buy_btn.add_theme_font_size_override("font_size", 26)
		var bg: Color = Color(0.28, 0.65, 0.54, 1.0) if owned else Color(0.94, 0.66, 0.18, 1.0)
		var fg: Color = Color(0.96, 1.0, 0.98, 1.0) if owned else Color(0.22, 0.12, 0.02, 1.0)
		_style_pill_button(buy_btn, bg, fg)
		buy_btn.pressed.connect(func() -> void: GameState.buy_decor(item.id))
	hbox.add_child(buy_btn)
	_shop_decor_buttons[item.id] = buy_btn

	return row


func _build_clam_upgrade_row(item: DecorItem) -> PanelContainer:
	var lv: int = GameState.clam_level
	var is_max: bool = lv >= GameState.MAX_CLAM_LEVEL
	var cur_stats: Dictionary = GameState.get_clam_stats(lv)
	var cost: int = GameState.get_clam_upgrade_cost()

	var row := PanelContainer.new()
	var row_style := StyleBoxFlat.new()
	row_style.bg_color = Color(0.14, 0.34, 0.48, 0.86)
	row_style.border_color = Color(1.0, 0.86, 0.56, 0.78)
	row_style.set_border_width_all(3)
	row_style.set_corner_radius_all(20)
	row_style.set_content_margin_all(18)
	row.add_theme_stylebox_override("panel", row_style)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	row.add_child(hbox)

	hbox.add_child(_build_decor_icon(item, true))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	hbox.add_child(info)

	var name_lbl := Label.new()
	name_lbl.text = "%s  (Lv.%d/%d)" % [item.display_name, lv, GameState.MAX_CLAM_LEVEL]
	name_lbl.add_theme_font_size_override("font_size", 28)
	name_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.82, 1.0))
	info.add_child(name_lbl)

	var c_mult: float = GameState.get_clam_coin_multiplier()
	var cur_coins_eff: int = maxi(1, int(round(float(cur_stats["coin_value"]) * c_mult)))
	var desc_lbl := Label.new()
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if is_max:
		desc_lbl.text = "MAX! %d bubbles • %s Coins/bubble (%.1fx Boss Boost) • %.1fs" % [
			int(cur_stats["bubbles"]),
			GameState.format_coins(cur_coins_eff),
			GameState.get_boss_income_multiplier(),
			float(cur_stats["interval"]),
		]
	else:
		var next_stats: Dictionary = GameState.get_clam_stats(lv + 1)
		var next_coins_eff: int = maxi(1, int(round(float(next_stats["coin_value"]) * c_mult)))
		desc_lbl.text = "Bubbles: %d→%d • %s→%s Coins/bubble • %.1f→%.1fs" % [
			int(cur_stats["bubbles"]), int(next_stats["bubbles"]),
			GameState.format_coins(cur_coins_eff), GameState.format_coins(next_coins_eff),
			float(cur_stats["interval"]), float(next_stats["interval"]),
		]
	desc_lbl.add_theme_font_size_override("font_size", 20)
	desc_lbl.add_theme_color_override("font_color", Color(0.84, 0.96, 1.0, 0.96))
	info.add_child(desc_lbl)

	var upgrade_btn := Button.new()
	upgrade_btn.custom_minimum_size = Vector2(225, 74)
	upgrade_btn.text = "MAX Lv.%d" % GameState.MAX_CLAM_LEVEL if is_max else "Upgrade (%s)" % GameState.format_coins(cost)
	upgrade_btn.disabled = is_max or not GameState.can_upgrade_clam()
	upgrade_btn.add_theme_font_size_override("font_size", 24)
	var bg: Color = Color(0.28, 0.65, 0.54, 1.0) if is_max else Color(0.95, 0.68, 0.18, 1.0)
	var fg: Color = Color(0.96, 1.0, 0.98, 1.0) if is_max else Color(0.22, 0.12, 0.02, 1.0)
	_style_pill_button(upgrade_btn, bg, fg)
	upgrade_btn.pressed.connect(func() -> void: GameState.upgrade_clam())
	hbox.add_child(upgrade_btn)
	_shop_clam_upgrade_btn = upgrade_btn

	return row


func _build_icon_badge(highlight_gold: bool) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(84, 84)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.23, 0.35, 0.95)
	style.border_color = Color(1.0, 0.86, 0.48, 0.88) if highlight_gold else Color(0.46, 0.86, 0.92, 0.62)
	style.set_border_width_all(3)
	style.set_corner_radius_all(18)
	style.set_content_margin_all(4)
	badge.add_theme_stylebox_override("panel", style)
	return badge


func _get_boss_sprite_texture(boss_style: String) -> Texture2D:
	if _boss_textures.has(boss_style):
		return _boss_textures[boss_style] as Texture2D
	var path: String = "res://assets/sprites/bosses/boss_%s.png" % boss_style
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_boss_textures[boss_style] = tex
	return tex


func _create_fish_variant_material(color_variant: String) -> ShaderMaterial:
	var v: Dictionary = GameState.get_fish_color_variant(color_variant)
	var is_rb: bool = color_variant == "rainbow"
	var mat := ShaderMaterial.new()
	mat.shader = CREATURE_SWIM_SHADER
	mat.set_shader_parameter("wave_amp", 0.0)
	mat.set_shader_parameter("rainbow_mode", 1.0 if is_rb else 0.0)
	mat.set_shader_parameter("hue_shift", float(v.get("hue_shift", 0.0)))
	mat.set_shader_parameter("sat_mult", float(v.get("sat_mult", 1.0)))
	mat.set_shader_parameter("val_mult", float(v.get("val_mult", 1.0)))
	mat.set_shader_parameter("accent_tint", v.get("accent", Vector3.ONE))
	return mat


func _build_fish_icon(sp: FishSpecies, as_silhouette: bool = false, color_variant: String = "classic") -> PanelContainer:
	var badge: PanelContainer = _build_icon_badge((not as_silhouette) and (sp.rarity == "Rare" or color_variant == "rainbow"))
	if sp.custom_texture != null:
		var pad := MarginContainer.new()
		pad.set_anchors_preset(Control.PRESET_FULL_RECT)
		pad.add_theme_constant_override("margin_left", 6)
		pad.add_theme_constant_override("margin_top", 6)
		pad.add_theme_constant_override("margin_right", 6)
		pad.add_theme_constant_override("margin_bottom", 6)
		var tex := TextureRect.new()
		tex.texture = sp.custom_texture
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if as_silhouette:
			tex.modulate = Color(0.05, 0.14, 0.22, 0.90)
		elif color_variant != "classic":
			tex.material = _create_fish_variant_material(color_variant)
		pad.add_child(tex)
		badge.add_child(pad)
		return badge

	var canvas := Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.draw.connect(_draw_fish_artwork.bind(canvas, sp, 1.0, as_silhouette))
	badge.add_child(canvas)
	return badge


func _draw_fish_artwork(canvas: Control, sp: FishSpecies, scale_mult: float, as_silhouette: bool) -> void:
	var c: Vector2 = canvas.size * 0.5
	var col: Color = Color(0.05, 0.13, 0.19, 0.82) if as_silhouette else sp.body_color
	var body := _icon_ellipse(c, 26.0 * scale_mult, 16.0 * scale_mult, 20)
	canvas.draw_colored_polygon(body, col)


func _draw_boss_artwork(canvas: Control, _boss_style: String, as_silhouette: bool) -> void:
	var c: Vector2 = canvas.size * 0.5
	var col: Color = Color(0.05, 0.13, 0.19, 0.82) if as_silhouette else Color(0.84, 0.24, 0.20, 1.0)
	var body := _icon_ellipse(c, 36.0, 26.0, 20)
	canvas.draw_colored_polygon(body, col)


func _build_decor_icon(item: DecorItem, highlight_gold: bool) -> PanelContainer:
	var badge: PanelContainer = _build_icon_badge(highlight_gold)
	if item.custom_texture != null:
		var pad := MarginContainer.new()
		pad.set_anchors_preset(Control.PRESET_FULL_RECT)
		pad.add_theme_constant_override("margin_left", 6)
		pad.add_theme_constant_override("margin_top", 6)
		pad.add_theme_constant_override("margin_right", 6)
		pad.add_theme_constant_override("margin_bottom", 6)
		var tex := TextureRect.new()
		tex.texture = item.custom_texture
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pad.add_child(tex)
		badge.add_child(pad)
		return badge

	var canvas := Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.draw.connect(_draw_decor_icon.bind(canvas, item))
	badge.add_child(canvas)
	return badge


func _draw_decor_icon(canvas: Control, item: DecorItem) -> void:
	var c: Vector2 = canvas.size * 0.5
	if item.decor_style == "breeding_nest":
		# Cozy coral cradle + glowing pearlescent egg icon
		var r: float = minf(c.x, c.y) * 0.72
		canvas.draw_colored_polygon(_icon_ellipse(c + Vector2(0.0, r * 0.34), r * 0.92, r * 0.42, 18), Color(0.94, 0.46, 0.64, 1.0))
		canvas.draw_colored_polygon(_icon_ellipse(c + Vector2(0.0, r * 0.24), r * 0.72, r * 0.28, 16), Color(1.0, 0.76, 0.84, 1.0))
		var egg := _icon_ellipse(c + Vector2(0.0, -r * 0.12), r * 0.42, r * 0.56, 18)
		canvas.draw_colored_polygon(egg, Color(1.0, 0.95, 0.82, 1.0))
		_draw_icon_outline(canvas, egg, Color(0.92, 0.64, 0.34, 0.95), 2.2)
		canvas.draw_circle(c + Vector2(-r * 0.14, -r * 0.28), r * 0.12, Color(1.0, 1.0, 1.0, 0.9))
		return
	canvas.draw_circle(c, minf(c.x, c.y) * 0.55, item.primary_color)
	canvas.draw_arc(c, minf(c.x, c.y) * 0.55, 0.0, TAU, 20, item.secondary_color, 3.0, true)


func _draw_icon_outline(canvas: Control, pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 3:
		return
	var loop := PackedVector2Array(pts)
	loop.append(pts[0])
	canvas.draw_polyline(loop, color, width, true)


func _icon_ellipse(center: Vector2, rx: float, ry: float, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i: int in range(segments):
		var a: float = (TAU / float(segments)) * float(i)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _spawn_ripple(pos: Vector2, color: Color, max_radius: float) -> void:
	if _ripples.size() >= 36:
		_ripples.pop_front()
	_ripples.append({
		"pos": pos,
		"radius": 10.0,
		"max_radius": max_radius,
		"alpha": 1.0,
		"color": color,
		"rot": randf_range(0.0, TAU),
		"vrot": randf_range(-0.9, 0.9),
	})


func _spawn_floating_text(pos: Vector2, text: String, color: Color, font_size: int = 34, is_big: bool = false) -> void:
	if _floating_texts.size() >= 44:
		_floating_texts.pop_front()
	_floating_texts.append({
		"pos": pos,
		"text": text,
		"color": color,
		"alpha": 1.0,
		"age": 0.0,
		"vx": randf_range(-58.0, 58.0) if not is_big else randf_range(-28.0, 28.0),
		"vy": -142.0 if is_big else -118.0,
		"size": font_size,
		"is_big": is_big,
	})


func _update_ambient_bubbles(delta: float) -> void:
	for b: Dictionary in _ambient_bubbles:
		b["y"] = float(b["y"]) - (float(b["speed"]) * delta) / maxf(1.0, _viewport_size.y)
		if float(b["y"]) * _viewport_size.y < _water_surface_y + 8.0:
			b["y"] = (_sand_floor_y - 10.0) / maxf(1.0, _viewport_size.y)
			b["x"] = randf_range(0.05, 0.95)


func _update_volcano_bubbles(delta: float) -> void:
	if not GameState.has_bubble_volcano():
		return
	for vb: Dictionary in _volcano_bubbles:
		var prog: float = float(vb["progress"]) + float(vb["speed"]) * delta
		if prog >= 1.0:
			prog = fmod(prog, 1.0)
			vb["r"] = randf_range(5.0, 13.5)
			vb["wobble_amp"] = randf_range(12.0, 34.0)
		vb["progress"] = prog


func _update_bio_motes(delta: float) -> void:
	if GameState.night_glow <= 0.05:
		return
	for m: Dictionary in _bio_motes:
		var nx: float = float(m["x"]) + float(m["vx"]) * delta
		var ny: float = float(m["y"]) + float(m["vy"]) * delta
		if nx < 0.03:
			nx = 0.97
		elif nx > 0.97:
			nx = 0.03
		if ny < 0.13:
			ny = 0.84
		elif ny > 0.85:
			ny = 0.14
		m["x"] = nx
		m["y"] = ny


func _update_fx(delta: float) -> void:
	for i: int in range(_ripples.size() - 1, -1, -1):
		var r: Dictionary = _ripples[i]
		r["radius"] = lerpf(float(r["radius"]), float(r["max_radius"]), clampf(delta * 8.0, 0.0, 1.0))
		r["alpha"] = float(r["alpha"]) - delta * 2.2
		r["rot"] = float(r.get("rot", 0.0)) + float(r.get("vrot", 0.0)) * delta
		if float(r["alpha"]) <= 0.0:
			_ripples.remove_at(i)

	for i: int in range(_floating_texts.size() - 1, -1, -1):
		var ft: Dictionary = _floating_texts[i]
		ft["age"] = float(ft.get("age", 0.0)) + delta
		var vy: float = float(ft.get("vy", -90.0)) + 205.0 * delta
		ft["vy"] = minf(vy, 28.0)
		var vx: float = float(ft.get("vx", 0.0))
		ft["vx"] = lerpf(vx, 0.0, clampf(delta * 2.8, 0.0, 1.0))
		ft["pos"] = (ft["pos"] as Vector2) + Vector2(vx, vy) * delta
		ft["alpha"] = float(ft["alpha"]) - delta * (0.88 if bool(ft.get("is_big", false)) else 1.15)
		if float(ft["alpha"]) <= 0.0:
			_floating_texts.remove_at(i)

	for i: int in range(_hit_sparks.size() - 1, -1, -1):
		var sp: Dictionary = _hit_sparks[i]
		var sv: Vector2 = sp["vel"] as Vector2
		sv = sv.lerp(Vector2(0.0, 75.0 if bool(sp["is_droplet"]) else 0.0), clampf(delta * 5.2, 0.0, 1.0))
		sp["vel"] = sv
		sp["pos"] = (sp["pos"] as Vector2) + sv * delta
		sp["life"] = float(sp["life"]) - delta
		if float(sp["life"]) <= 0.0:
			_hit_sparks.remove_at(i)

	for i: int in range(_slash_flashes.size() - 1, -1, -1):
		var sf: Dictionary = _slash_flashes[i]
		sf["life"] = float(sf["life"]) - delta
		if float(sf["life"]) <= 0.0:
			_slash_flashes.remove_at(i)

	for i: int in range(_combat_beams.size() - 1, -1, -1):
		var cb: Dictionary = _combat_beams[i]
		cb["life"] = float(cb["life"]) - delta
		if float(cb["life"]) <= 0.0:
			_combat_beams.remove_at(i)

	for i: int in range(_loot_burst_items.size() - 1, -1, -1):
		var lt: Dictionary = _loot_burst_items[i]
		var lv: Vector2 = (lt["vel"] as Vector2) + Vector2(0.0, 780.0 * delta)
		var lp: Vector2 = (lt["pos"] as Vector2) + lv * delta
		if lp.y >= _sand_floor_y - 12.0 and lv.y > 0.0:
			lp.y = _sand_floor_y - 12.0
			lv.y = -lv.y * 0.48
			lv.x *= 0.78
		lt["pos"] = lp
		lt["vel"] = lv
		lt["spin"] = float(lt["spin"]) + delta * 9.0
		lt["life"] = float(lt["life"]) - delta
		if float(lt["life"]) <= 0.0:
			_loot_burst_items.remove_at(i)


func _on_atmosphere_draw() -> void:
	var w: float = _viewport_size.x
	var h: float = _viewport_size.y
	var ng: float = GameState.night_glow
	var ss: float = _sunset_amount

	# 1. Soft sunlit / sunset / moonlit water caustics & light shafts
	var ray_col: Color = Color(0.75, 0.98, 1.0, 0.065) \
		.lerp(Color(1.0, 0.72, 0.44, 0.085), ss) \
		.lerp(Color(0.55, 0.86, 1.0, 0.055), ng)
	for i: int in range(4):
		var sway: float = sin(_time * 0.55 + float(i) * 1.4) * 42.0
		var top_x: float = w * (0.14 + float(i) * 0.24) + sway * 0.4
		var ray := PackedVector2Array([
			Vector2(top_x - 36.0, 0.0),
			Vector2(top_x + 48.0, 0.0),
			Vector2(top_x + 150.0 + sway, _sand_floor_y + 40.0),
			Vector2(top_x - 10.0 + sway, _sand_floor_y + 40.0),
		])
		_atmosphere.draw_colored_polygon(ray, ray_col)

	# 2. Gentle undulating water surface meniscus
	var surface_pts := PackedVector2Array()
	var segs: int = 24
	for i: int in range(segs + 1):
		var t: float = float(i) / float(segs)
		var sx: float = t * w
		var sy: float = _water_surface_y + sin(_time * 1.9 + t * TAU * 2.0) * 6.0
		surface_pts.append(Vector2(sx, sy))
	var meniscus_col: Color = Color(0.82, 0.99, 1.0, 0.38) \
		.lerp(Color(1.0, 0.82, 0.56, 0.48), ss) \
		.lerp(Color(0.36, 0.92, 1.0, 0.46), ng)
	_atmosphere.draw_polyline(surface_pts, meniscus_col, 4.0, true)

	# 2b. Twinkling bioluminescent ocean plankton motes at dusk & night
	if ng > 0.08:
		for m: Dictionary in _bio_motes:
			var mx: float = float(m["x"]) * w + sin(_time * 1.3 + float(m["phase"])) * 14.0
			var my: float = float(m["y"]) * h + cos(_time * 1.1 + float(m["phase"])) * 10.0
			var twinkle: float = 0.35 + 0.65 * absf(sin(_time * 2.1 + float(m["phase"])))
			var mr: float = float(m["r"])
			var mc: Color = m["color"] as Color
			_atmosphere.draw_circle(Vector2(mx, my), mr * 2.5, Color(mc.r, mc.g, mc.b, 0.16 * ng * twinkle))
			_atmosphere.draw_circle(Vector2(mx, my), mr, Color(mc.r, mc.g, mc.b, 0.72 * ng * twinkle))

	# 3. Ambient rising micro-bubbles
	for b: Dictionary in _ambient_bubbles:
		var bx: float = float(b["x"]) * w + sin(_time * 1.8 + float(b["phase"])) * 10.0
		var by: float = float(b["y"]) * h
		var br: float = float(b["r"])
		_atmosphere.draw_circle(Vector2(bx, by), br, Color(0.84, 0.98, 1.0, 0.14 + ng * 0.08))
		_atmosphere.draw_arc(Vector2(bx, by), br, 0.0, TAU, 16, Color(0.62, 0.96, 1.0, 0.3 + ng * 0.25), 1.5, true)

	# 4. Sandy seafloor dunes (themed by active Tank Theme + tinted smoothly for day/sunset/night)
	var th_draw: Dictionary = GameState.get_active_theme()
	var back_sand_col: Color = th_draw.get("back_sand", Color(0.76, 0.67, 0.51, 1.0)) as Color
	var front_sand_col: Color = th_draw.get("front_sand", Color(0.88, 0.79, 0.61, 1.0)) as Color
	var pebble_theme_tint: Color = th_draw.get("pebble_tint", Color.WHITE) as Color
	var sand_tint: Color = Color.WHITE \
		.lerp(Color(1.0, 0.82, 0.72, 1.0), ss * 0.65) \
		.lerp(Color(0.36, 0.44, 0.66, 1.0), ng * 0.78)

	if _cached_back_dune.size() >= 3:
		_atmosphere.draw_colored_polygon(_cached_back_dune, back_sand_col * sand_tint)

	# 4b. Back-reef architectural / landmark DecorItems (sorted by depth Y)
	var back_decors: Array[DecorItem] = []
	var front_decors: Array[DecorItem] = []
	for decor_id: String in GameState.owned_decor_ids:
		var d_item: DecorItem = GameState.get_decor(decor_id)
		if d_item == null:
			continue
		if d_item.decor_style in ["temple", "crystal", "lighthouse"] and _get_decor_base_pos(d_item, w).y <= _sand_floor_y - 4.0:
			back_decors.append(d_item)
		else:
			front_decors.append(d_item)
	back_decors.sort_custom(func(a: DecorItem, b: DecorItem) -> bool: return _get_decor_base_pos(a, w).y < _get_decor_base_pos(b, w).y)
	front_decors.sort_custom(func(a: DecorItem, b: DecorItem) -> bool: return _get_decor_base_pos(a, w).y < _get_decor_base_pos(b, w).y)

	for back_item: DecorItem in back_decors:
		_draw_decor_item(back_item, w)

	if _cached_front_dune.size() >= 3:
		_atmosphere.draw_colored_polygon(_cached_front_dune, front_sand_col * sand_tint)

	# 5. Smooth seafloor pebbles (pre-cached polygons)
	for p: Dictionary in _pebbles:
		var pts: PackedVector2Array = p["poly"] as PackedVector2Array
		if pts.size() >= 3:
			_atmosphere.draw_colored_polygon(pts, (p["color"] as Color) * pebble_theme_tint * sand_tint)

	# 6. Starter ambient seagrass tufts on the edges
	var plant_tint: Color = Color.WHITE.lerp(Color(0.54, 0.68, 0.88, 1.0), ng * 0.65)
	_draw_kelp_blade(Vector2(w * 0.08, _sand_floor_y + 18.0), 170.0, Color(0.18, 0.54, 0.44, 0.85) * plant_tint, 0.0)
	_draw_kelp_blade(Vector2(w * 0.12, _sand_floor_y + 24.0), 135.0, Color(0.24, 0.64, 0.5, 0.8) * plant_tint, 1.2)
	_draw_kelp_blade(Vector2(w * 0.91, _sand_floor_y + 20.0), 160.0, Color(0.18, 0.54, 0.44, 0.85) * plant_tint, 2.1)

	# 7. Foreground Purchased DecorItems (sorted by custom depth Y)
	for item: DecorItem in front_decors:
		_draw_decor_item(item, w)

	# 8. Interactive Decor Edit Mode handles & seafloor placement guides
	if _decor_edit_mode:
		_draw_decor_edit_overlay(w)


func _get_decor_tex(key: String) -> Texture2D:
	if _decor_textures.has(key):
		return _decor_textures[key] as Texture2D
	var path: String = "res://assets/sprites/decor/%s.png" % key
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_decor_textures[key] = tex
	return tex


func _draw_decor_sprite_anchored(tex: Texture2D, base_pos: Vector2, target_w: float, tint: Color = Color.WHITE, tilt_rad: float = 0.0, scale_xy: Vector2 = Vector2.ONE, y_sink: float = 14.0) -> void:
	if tex == null:
		return
	var tw: float = maxf(1.0, float(tex.get_width()))
	var th: float = maxf(1.0, float(tex.get_height()))
	var draw_w: float = target_w
	var draw_h: float = target_w * (th / tw)
	var pivot: Vector2 = base_pos + Vector2(0.0, y_sink)
	_atmosphere.draw_set_transform(pivot, tilt_rad, scale_xy)
	_atmosphere.draw_texture_rect(tex, Rect2(-draw_w * 0.5, -draw_h, draw_w, draw_h), false, tint)
	_atmosphere.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_sand_shadow(center: Vector2, rx: float, ry: float, alpha: float = 0.36) -> void:
	var shadow := PackedVector2Array()
	for i: int in range(18):
		var a: float = (TAU / 18.0) * float(i)
		shadow.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	_atmosphere.draw_colored_polygon(shadow, Color(0.06, 0.12, 0.20, alpha))


func _draw_decor_edit_overlay(w: float) -> void:
	var band_rect := Rect2(Vector2(w * 0.05, _sand_floor_y - 46.0), Vector2(w * 0.90, 206.0))
	_atmosphere.draw_rect(band_rect, Color(0.42, 0.94, 1.0, 0.08), true)
	_atmosphere.draw_rect(band_rect, Color(0.72, 0.98, 1.0, 0.45), false, 3.0)
	var pulse: float = 0.85 + 0.15 * sin(_time * 4.5)
	for decor_id: String in GameState.owned_decor_ids:
		var item: DecorItem = GameState.get_decor(decor_id)
		if item == null:
			continue
		var is_active: bool = (decor_id == _dragged_decor_id)
		var c: Vector2 = _get_decor_drag_center(item)
		var ring_r: float = (78.0 if is_active else 62.0) * pulse
		var ring_col: Color = Color(1.0, 0.90, 0.30, 0.98) if is_active else Color(0.46, 0.96, 1.0, 0.82)
		_atmosphere.draw_circle(c, ring_r, Color(ring_col.r, ring_col.g, ring_col.b, 0.22 if is_active else 0.10))
		_atmosphere.draw_arc(c, ring_r, 0.0, TAU, 32, ring_col, 4.5 if is_active else 3.0, true)
		if _default_font != null:
			var lbl_pos: Vector2 = c + Vector2(-95.0, -ring_r - 12.0)
			var short_name: String = item.display_name
			_atmosphere.draw_string(_default_font, lbl_pos + Vector2(2, 2), short_name, HORIZONTAL_ALIGNMENT_CENTER, 190.0, 20, Color(0.04, 0.10, 0.16, 0.90))
			_atmosphere.draw_string(_default_font, lbl_pos, short_name, HORIZONTAL_ALIGNMENT_CENTER, 190.0, 20, ring_col)


func _draw_decor_item(item: DecorItem, w: float) -> void:
	var base_pos: Vector2 = _get_decor_base_pos(item, w)
	var s: float = item.scale_factor
	var ng: float = GameState.night_glow
	var env_tint: Color = Color.WHITE.lerp(Color(0.68, 0.78, 0.96, 1.0), ng * 0.45)
	match item.decor_style:
		"coral":
			var coral_tex: Texture2D = _get_decor_tex("decor_coral")
			if coral_tex != null:
				if ng > 0.05:
					_atmosphere.draw_circle(base_pos + Vector2(0.0, -68.0 * s), 92.0 * s, Color(1.0, 0.58, 0.72, 0.16 * ng))
				var sway: float = sin(_time * 1.45) * 0.032
				_draw_decor_sprite_anchored(coral_tex, base_pos, 152.0 * s, env_tint, sway, Vector2.ONE, 18.0 * s)
		"kelp":
			var kelp_tex: Texture2D = _get_decor_tex("decor_kelp")
			if kelp_tex != null:
				var sway_k: float = sin(_time * 1.7 + 0.6) * 0.05
				_draw_decor_sprite_anchored(kelp_tex, base_pos, 156.0 * s, env_tint, sway_k, Vector2.ONE, 22.0 * s)
		"anemone":
			var anem_tex: Texture2D = _get_decor_tex("decor_anemone")
			if anem_tex != null:
				if ng > 0.04:
					var glow_pulse: float = 1.0 + sin(_time * 2.6) * 0.08
					_atmosphere.draw_circle(base_pos + Vector2(0.0, -56.0 * s), 104.0 * s * glow_pulse, Color(0.56, 0.78, 1.0, 0.22 * ng))
				var breathe: float = 1.0 + sin(_time * 2.4) * 0.032
				var sway_a: float = sin(_time * 1.8) * 0.028
				var anem_tint: Color = Color.WHITE.lerp(Color(0.92, 0.96, 1.0, 1.0), ng * 0.35)
				_draw_decor_sprite_anchored(anem_tex, base_pos, 152.0 * s, anem_tint, sway_a, Vector2(breathe, 1.0 / breathe), 18.0 * s)
		"shell":
			_draw_pearl_clam(base_pos, item)
		"volcano":
			_draw_bubble_volcano(base_pos, item)
		"chest":
			_draw_treasure_chest(base_pos, item)
		"breeding_nest":
			_draw_breeding_nest(base_pos, item)
		"lighthouse":
			_draw_lighthouse(base_pos, item)
		"crystal":
			_draw_crystal_arch(base_pos, item)
		"temple":
			_draw_atlantis_temple(base_pos, item)


func _draw_bubble_volcano(base_pos: Vector2, item: DecorItem) -> void:
	## Cozy seafloor Bubble Volcano with glowing magma aura and rising bubble updraft.
	var s: float = item.scale_factor
	var ng: float = GameState.night_glow
	var magma_pulse: float = 0.78 + 0.22 * sin(_time * 3.4)
	var crater_pos: Vector2 = base_pos + Vector2(0.0, -76.0 * s)

	var top_y: float = _water_surface_y + 60.0
	var rise_span: float = maxf(180.0, crater_pos.y - top_y)
	for vb: Dictionary in _volcano_bubbles:
		var prog: float = float(vb["progress"])
		var by: float = crater_pos.y - prog * rise_span
		var spread: float = lerpf(16.0, 48.0, prog)
		var bx: float = crater_pos.x + sin(_time * 2.8 + float(vb["phase"]) + prog * 6.0) * minf(spread, float(vb["wobble_amp"]))
		var br: float = float(vb["r"]) * lerpf(0.7, 1.18, prog)
		var fade: float = sin(prog * PI)
		var fill_c := Color(0.68, 0.96, 1.0, (0.22 + ng * 0.16) * fade)
		var rim_c := Color(0.88, 1.0, 1.0, (0.68 + ng * 0.25) * fade)
		if ng > 0.1:
			_atmosphere.draw_circle(Vector2(bx, by), br * 1.65, Color(0.32, 0.92, 1.0, 0.16 * ng * fade))
		_atmosphere.draw_circle(Vector2(bx, by), br, fill_c)
		_atmosphere.draw_arc(Vector2(bx, by), br, 0.0, TAU, 16, rim_c, 1.8, true)
		_atmosphere.draw_circle(Vector2(bx - br * 0.3, by - br * 0.3), maxf(1.5, br * 0.24), Color(1.0, 1.0, 1.0, 0.8 * fade))

	var glow_r: float = (48.0 + ng * 34.0) * s * (0.94 + magma_pulse * 0.08)
	_atmosphere.draw_circle(crater_pos + Vector2(0.0, 6.0 * s), glow_r, Color(1.0, 0.45, 0.18, (0.14 + ng * 0.28) * magma_pulse))

	var volc_tex: Texture2D = _get_decor_tex("decor_volcano")
	if volc_tex != null:
		var env_tint: Color = Color.WHITE.lerp(Color(0.76, 0.78, 0.96, 1.0), ng * 0.4)
		_draw_decor_sprite_anchored(volc_tex, base_pos, 178.0 * s, env_tint, 0.0, Vector2.ONE, 18.0 * s)


func _draw_pearl_clam(base_pos: Vector2, item: DecorItem) -> void:
	## Animated Giant Pearl Clam that opens its shell to release coin/pearl bubbles.
	var lv: int = GameState.clam_level
	var s: float = item.scale_factor * (1.0 + float(lv - 1) * 0.065)
	var open_t: float = _clam_open_amount
	_draw_sand_shadow(base_pos + Vector2(0.0, 10.0 * s), 62.0 * s, 14.0 * s, 0.34)

	var clam_closed_tex: Texture2D = _get_decor_tex("decor_clam_closed")
	var clam_open_tex: Texture2D = _get_decor_tex("decor_clam_open")
	if clam_closed_tex != null and clam_open_tex != null:
		var ng: float = GameState.night_glow
		var env_tint: Color = Color.WHITE.lerp(Color(0.74, 0.80, 0.96, 1.0), ng * 0.42)
		if open_t > 0.06:
			var glow_pulse: float = 0.22 + 0.12 * sin(_time * 4.5)
			_atmosphere.draw_circle(base_pos + Vector2(0.0, -56.0 * s), (54.0 + ng * 28.0) * s, Color(1.0, 0.92, 0.72, (glow_pulse + ng * 0.24) * open_t))
		var pop: float = 1.0 + sin(open_t * PI) * 0.09
		var use_tex: Texture2D = clam_open_tex if open_t >= 0.35 else clam_closed_tex
		_draw_decor_sprite_anchored(use_tex, base_pos, 146.0 * s, env_tint, 0.0, Vector2(pop, 2.0 - pop if pop > 1.0 else 1.0), 18.0 * s)
		if lv >= 2:
			var dot_count: int = lv - 1
			for d_i: int in range(dot_count):
				var t: float = 0.0 if dot_count == 1 else (float(d_i) / float(dot_count - 1)) - 0.5
				var dot_pos: Vector2 = base_pos + Vector2(t * 56.0 * s, -124.0 * s)
				_atmosphere.draw_circle(dot_pos, 5.2 * s, Color(1.0, 0.9, 0.42, 0.96))
				_atmosphere.draw_arc(dot_pos, 5.2 * s, 0.0, TAU, 12, Color(0.58, 0.36, 0.04, 0.9), 1.6, true)


func _draw_treasure_chest(base_pos: Vector2, item: DecorItem) -> void:
	## Animated seafloor Sunken Treasure Chest that opens daily with glowing coins & pearls.
	var s: float = item.scale_factor
	var ng: float = GameState.night_glow
	var open_t: float = _chest_open_amount
	var jiggle_x: float = sin(_time * 42.0) * 5.0 * _chest_jiggle
	var c: Vector2 = base_pos + Vector2(jiggle_x, 0.0)

	if open_t > 0.05:
		var pulse: float = 0.84 + 0.16 * sin(_time * 4.0)
		var glow_boost: float = 1.0 + ng * 0.45
		var aura_pos: Vector2 = c + Vector2(0.0, -44.0 * s)
		_atmosphere.draw_circle(aura_pos, (88.0 + ng * 22.0) * s * pulse, Color(1.0, 0.84, 0.24, 0.18 * open_t * glow_boost))
		_atmosphere.draw_circle(aura_pos, 56.0 * s * pulse, Color(1.0, 0.94, 0.52, 0.28 * open_t * glow_boost))
		for i: int in range(3):
			var ray_a: float = -PI * 0.66 + float(i) * (PI * 0.16) + sin(_time * 1.8 + float(i)) * 0.05
			var ray_top: Vector2 = aura_pos + Vector2(cos(ray_a) * 108.0 * s, sin(ray_a) * 108.0 * s)
			var ray := PackedVector2Array([
				c + Vector2(-22.0 * s, -32.0 * s),
				c + Vector2(22.0 * s, -32.0 * s),
				ray_top + Vector2(24.0 * s, 0.0),
				ray_top + Vector2(-24.0 * s, 0.0),
			])
			_atmosphere.draw_colored_polygon(ray, Color(1.0, 0.92, 0.46, 0.13 * open_t * pulse * glow_boost))

	var chest_closed_tex: Texture2D = _get_decor_tex("decor_chest_closed")
	var chest_open_tex: Texture2D = _get_decor_tex("decor_chest_open")
	if chest_closed_tex != null and chest_open_tex != null:
		var env_tint: Color = Color.WHITE.lerp(Color(0.74, 0.78, 0.96, 1.0), ng * 0.42)
		var is_open: bool = open_t >= 0.35
		var pop: float = 1.0 + sin(open_t * PI) * 0.08 + (_chest_jiggle * 0.06)
		var c_tex: Texture2D = chest_open_tex if is_open else chest_closed_tex
		_draw_decor_sprite_anchored(c_tex, c, 134.0 * s, env_tint, sin(_time * 42.0) * 0.04 * _chest_jiggle, Vector2(pop, pop), 18.0 * s)
		if open_t > 0.6:
			var ready_a: float = clampf((open_t - 0.6) / 0.4, 0.0, 1.0)
			for i: int in range(4):
				var t: float = fposmod(_time * 0.58 + float(i) * 0.25, 1.0)
				var sx: float = (float(i) - 1.5) * 26.0 * s + sin(_time * 2.8 + float(i) * 1.4) * 8.0
				var sy: float = -66.0 * s - t * 62.0 * s
				var sr: float = (6.5 + float(i % 2) * 3.0) * s * sin(t * PI)
				if sr > 1.2:
					var sp_col := Color(1.0, 0.98, 0.7, 0.95 * sin(t * PI) * ready_a)
					var sp_pos := c + Vector2(sx, sy)
					_atmosphere.draw_line(sp_pos + Vector2(-sr, 0.0), sp_pos + Vector2(sr, 0.0), sp_col, 2.4, true)
					_atmosphere.draw_line(sp_pos + Vector2(0.0, -sr), sp_pos + Vector2(0.0, sr), sp_col, 2.4, true)
					_atmosphere.draw_circle(sp_pos, sr * 0.28, Color(1.0, 1.0, 1.0, sp_col.a))
			if _default_font != null and not is_instance_valid(_active_boss):
				var tag_y: float = -134.0 * s + sin(_time * 3.4) * 5.0
				var tag_pos: Vector2 = c + Vector2(-80.0, tag_y)
				_atmosphere.draw_string(_default_font, tag_pos + Vector2(2.0, 2.0), "DAILY!", HORIZONTAL_ALIGNMENT_CENTER, 160.0, 24, Color(0.06, 0.14, 0.22, 0.85 * ready_a))
				_atmosphere.draw_string(_default_font, tag_pos, "DAILY!", HORIZONTAL_ALIGNMENT_CENTER, 160.0, 24, Color(1.0, 0.94, 0.48, 0.98 * ready_a))


func _draw_lighthouse(base_pos: Vector2, item: DecorItem) -> void:
	## Cozy sunken Sea-Lantern Lighthouse decor.
	var s: float = item.scale_factor
	var ng: float = GameState.night_glow
	var tint: Color = Color.WHITE.lerp(Color(0.56, 0.66, 0.88, 1.0), ng * 0.62)

	var lh_tex: Texture2D = _get_decor_tex("decor_lighthouse")
	if lh_tex != null:
		_draw_decor_sprite_anchored(lh_tex, base_pos, 152.0 * s, tint, 0.0, Vector2.ONE, 18.0 * s)


func _draw_crystal_arch(base_pos: Vector2, item: DecorItem) -> void:
	## Radiant Bioluminescent Crystal Archway with pulsing prism halo and drifting light motes.
	var s: float = item.scale_factor
	var ng: float = GameState.night_glow
	var pulse: float = 0.86 + 0.14 * sin(_time * 2.8)
	var cyan: Color = item.primary_color
	var violet: Color = item.secondary_color

	var halo_c: Vector2 = base_pos + Vector2(0.0, -86.0 * s)
	_atmosphere.draw_circle(halo_c, (118.0 + ng * 34.0) * s * pulse, Color(cyan.r, cyan.g, cyan.b, 0.10 + ng * 0.20))
	_atmosphere.draw_circle(halo_c + Vector2(0.0, -10.0 * s), 76.0 * s * pulse, Color(violet.r, violet.g, violet.b, 0.12 + ng * 0.18))

	var cry_tex: Texture2D = _get_decor_tex("decor_crystal")
	if cry_tex != null:
		_draw_decor_sprite_anchored(cry_tex, base_pos, 224.0 * s, Color.WHITE.lerp(Color(0.86, 0.94, 1.0, 1.0), ng * 0.35), 0.0, Vector2.ONE, 16.0 * s)

	for i: int in range(5):
		var t: float = fposmod(_time * 0.42 + float(i) * 0.2, 1.0)
		var mx: float = sin(_time * 1.9 + float(i) * 1.7) * 58.0 * s
		var my: float = -30.0 * s - t * 140.0 * s
		var mr: float = (4.5 + float(i % 2) * 2.5) * s * sin(t * PI)
		if mr > 1.0:
			var mc: Color = cyan if i % 2 == 0 else violet
			_atmosphere.draw_circle(base_pos + Vector2(mx, my), mr * 1.8, Color(mc.r, mc.g, mc.b, 0.25 * sin(t * PI) * (0.7 + ng * 0.6)))
			_atmosphere.draw_circle(base_pos + Vector2(mx, my), mr, Color(0.95, 1.0, 1.0, 0.85 * sin(t * PI)))


func _draw_breeding_nest(base_pos: Vector2, item: DecorItem) -> void:
	## Cozy Coral Breeding Nest on the seafloor: shows empty cradle, glowing incubating egg, or wobbling HATCH! egg.
	var s: float = item.scale_factor
	var ng: float = GameState.night_glow
	var is_active: bool = GameState.is_breeding_active()
	var is_ready: bool = GameState.is_breeding_ready()
	var pulse: float = 0.84 + 0.16 * sin(_time * (5.2 if is_ready else 2.6))
	var c: Vector2 = base_pos + Vector2(0.0, -10.0 * s)

	var nest_tex: Texture2D = _get_decor_tex("decor_breeding_nest")
	if nest_tex == null:
		_draw_sand_shadow(base_pos + Vector2(0.0, 12.0 * s), 76.0 * s, 15.0 * s, 0.36)

	# Soft warm aura behind the nest
	var aura_col: Color = Color(1.0, 0.84, 0.34, (0.28 + ng * 0.24) * pulse) if is_ready else (Color(1.0, 0.56, 0.82, (0.18 + ng * 0.24) * pulse) if is_active else Color(1.0, 0.66, 0.82, 0.10 + ng * 0.16))
	_atmosphere.draw_circle(c + Vector2(0.0, -34.0 * s), (74.0 + (18.0 if is_ready else 0.0)) * s * pulse, aura_col)

	if nest_tex != null:
		var env_tint: Color = Color.WHITE.lerp(Color(0.76, 0.80, 0.96, 1.0), ng * 0.4)
		_draw_decor_sprite_anchored(nest_tex, base_pos, 168.0 * s, env_tint, 0.0, Vector2.ONE, 14.0 * s)
	else:
		# Illustrated procedural Coral Breeding Nest cradle (back coral branches + pearl-rimmed bowl)
		var coral_dark := Color(0.84, 0.32, 0.52, 1.0).lerp(Color(0.56, 0.28, 0.52, 1.0), ng * 0.35)
		var coral_mid := Color(0.98, 0.52, 0.68, 1.0).lerp(Color(0.76, 0.44, 0.72, 1.0), ng * 0.30)
		var cushion_col := Color(1.0, 0.84, 0.88, 0.96)
		for side: float in [-1.0, 1.0]:
			var branch := PackedVector2Array([
				c + Vector2(side * 42.0 * s, -8.0 * s),
				c + Vector2(side * 66.0 * s, -48.0 * s),
				c + Vector2(side * 54.0 * s, -62.0 * s),
				c + Vector2(side * 34.0 * s, -28.0 * s),
			])
			_atmosphere.draw_colored_polygon(branch, coral_dark)
			_atmosphere.draw_circle(c + Vector2(side * 60.0 * s, -54.0 * s), 10.0 * s, coral_mid)
		# Woven pearl-coral cradle back rim & cushion
		_atmosphere.draw_colored_polygon(_icon_ellipse(c + Vector2(0.0, -18.0 * s), 64.0 * s, 26.0 * s, 24), coral_dark)
		_atmosphere.draw_colored_polygon(_icon_ellipse(c + Vector2(0.0, -24.0 * s), 54.0 * s, 18.0 * s, 22), cushion_col)

	# Glowing Reef Egg nestled inside when incubating or ready!
	if is_active:
		var wobble_x: float = sin(_time * 12.0) * (5.0 if is_ready else 0.6) * s
		var hop_y: float = (absf(sin(_time * 6.0)) * 6.0 if is_ready else 0.0) * s
		var egg_tex: Texture2D = _get_decor_tex("decor_breeding_egg")
		if egg_tex != null:
			var egg_base: Vector2 = base_pos + Vector2(wobble_x, -42.0 * s - hop_y)
			var egg_rot: float = sin(_time * 12.0) * 0.14 if is_ready else sin(_time * 2.4) * 0.03
			var egg_scale_v: Vector2 = Vector2(1.0 + sin(_time * 8.0) * 0.04, 1.0 - sin(_time * 8.0) * 0.03) if is_ready else Vector2.ONE
			var egg_tint: Color = Color(1.06, 1.02, 0.88, 1.0) if is_ready else Color.WHITE.lerp(Color(0.84, 0.88, 1.0, 1.0), ng * 0.25)
			_draw_decor_sprite_anchored(egg_tex, egg_base, 86.0 * s, egg_tint, egg_rot, egg_scale_v, 0.0)
		else:
			var egg_c: Vector2 = c + Vector2(wobble_x, -44.0 * s - hop_y)
			var egg_poly := _icon_ellipse(egg_c, 26.0 * s, 34.0 * s, 24)
			var egg_fill: Color = Color(1.0, 0.95, 0.74, 1.0) if is_ready else Color(0.98, 0.90, 0.98, 1.0)
			var egg_rim: Color = Color(1.0, 0.76, 0.20, 0.98) if is_ready else Color(0.88, 0.46, 0.76, 0.95)
			_atmosphere.draw_colored_polygon(egg_poly, egg_fill)
			_atmosphere.draw_polyline(egg_poly + PackedVector2Array([egg_poly[0]]), egg_rim, 3.0, true)
			# Cute pastel polka spots + glossy highlight on the egg
			_atmosphere.draw_circle(egg_c + Vector2(9.0 * s, 4.0 * s), 5.5 * s, Color(0.96, 0.54, 0.76, 0.55))
			_atmosphere.draw_circle(egg_c + Vector2(-8.0 * s, 10.0 * s), 4.5 * s, Color(0.46, 0.86, 0.96, 0.55))
			_atmosphere.draw_circle(egg_c + Vector2(-8.0 * s, -12.0 * s), 6.0 * s, Color(1.0, 1.0, 1.0, 0.85))

	if nest_tex == null:
		# Front coral cradle lip + pearl accents wrapping warmly around the egg
		var front_lip := PackedVector2Array()
		for i: int in range(13):
			var t: float = float(i) / 12.0
			var a: float = lerpf(0.0, PI, t)
			front_lip.append(c + Vector2(cos(a) * 64.0 * s, -18.0 * s + sin(a) * 28.0 * s))
		for i: int in range(12, -1, -1):
			var t: float = float(i) / 12.0
			var a: float = lerpf(0.0, PI, t)
			front_lip.append(c + Vector2(cos(a) * 58.0 * s, -24.0 * s + sin(a) * 14.0 * s))
		_atmosphere.draw_colored_polygon(front_lip, Color(0.98, 0.52, 0.68, 1.0))
		for px: float in [-38.0, -14.0, 14.0, 38.0]:
			_atmosphere.draw_circle(c + Vector2(px * s, -6.0 * s), 4.8 * s, Color(1.0, 0.96, 0.84, 0.95))

	# Twinkling stars + floating status tag ("HATCH!" when ready, or countdown when incubating)
	if is_ready:
		for i: int in range(4):
			var t: float = fposmod(_time * 0.7 + float(i) * 0.25, 1.0)
			var sx: float = sin(_time * 2.4 + float(i) * 1.9) * 44.0 * s
			var sy: float = -60.0 * s - t * 54.0 * s
			var sr: float = 7.0 * s * sin(t * PI)
			if sr > 1.2:
				var sp_pos := c + Vector2(sx, sy)
				var sp_col := Color(1.0, 0.94, 0.44, 0.95 * sin(t * PI))
				_atmosphere.draw_line(sp_pos + Vector2(-sr, 0.0), sp_pos + Vector2(sr, 0.0), sp_col, 2.4, true)
				_atmosphere.draw_line(sp_pos + Vector2(0.0, -sr), sp_pos + Vector2(0.0, sr), sp_col, 2.4, true)
	elif not is_active:
		# Subtle rising rosy heart bubble when empty & inviting
		var ht: float = fposmod(_time * 0.35, 1.0)
		var hp := c + Vector2(sin(_time * 1.8) * 14.0 * s, -48.0 * s - ht * 36.0 * s)
		var ha: float = sin(ht * PI) * 0.72
		var hcol := Color(1.0, 0.54, 0.74, ha)
		_atmosphere.draw_circle(hp + Vector2(-4.0, -2.5), 4.5, hcol)
		_atmosphere.draw_circle(hp + Vector2(4.0, -2.5), 4.5, hcol)
		_atmosphere.draw_colored_polygon(PackedVector2Array([hp + Vector2(-8.0, -1.0), hp + Vector2(8.0, -1.0), hp + Vector2(0.0, 7.5)]), hcol)

	if _default_font != null and is_ready and not is_instance_valid(_active_boss):
		var tag_y: float = -102.0 * s + sin(_time * 3.8) * 5.0
		var tag_pos: Vector2 = c + Vector2(-80.0, tag_y)
		_atmosphere.draw_string(_default_font, tag_pos + Vector2(2.0, 2.0), "HATCH!", HORIZONTAL_ALIGNMENT_CENTER, 160.0, 24, Color(0.06, 0.14, 0.22, 0.85))
		_atmosphere.draw_string(_default_font, tag_pos, "HATCH!", HORIZONTAL_ALIGNMENT_CENTER, 160.0, 24, Color(1.0, 0.92, 0.42, 0.98))


func _draw_atlantis_temple(base_pos: Vector2, item: DecorItem) -> void:
	## Majestic Ancient Atlantis Temple with sanctuary aura and rising golden motes.
	var s: float = item.scale_factor
	var ng: float = GameState.night_glow
	var rune_pulse: float = 0.78 + 0.22 * sin(_time * 3.1)

	_atmosphere.draw_circle(base_pos + Vector2(0.0, -94.0 * s), (112.0 + ng * 34.0) * s * rune_pulse, Color(0.28, 0.92, 0.98, 0.10 + ng * 0.20))
	_atmosphere.draw_circle(base_pos + Vector2(0.0, -148.0 * s), 52.0 * s * rune_pulse, Color(1.0, 0.86, 0.34, 0.16 + ng * 0.22))

	var tmp_tex: Texture2D = _get_decor_tex("decor_temple")
	if tmp_tex != null:
		var t_tint: Color = Color.WHITE.lerp(Color(0.68, 0.80, 0.98, 1.0), ng * 0.45)
		_draw_decor_sprite_anchored(tmp_tex, base_pos, 232.0 * s, t_tint, 0.0, Vector2.ONE, 18.0 * s)

	for i: int in range(4):
		var t: float = fposmod(_time * 0.36 + float(i) * 0.25, 1.0)
		var gx: float = (float(i) - 1.5) * 38.0 * s + sin(_time * 2.0 + float(i)) * 9.0
		var gy: float = -34.0 * s - t * 110.0 * s
		var gr: float = 3.8 * s * sin(t * PI)
		if gr > 0.8:
			_atmosphere.draw_circle(base_pos + Vector2(gx, gy), gr * 1.9, Color(1.0, 0.88, 0.36, 0.22 * sin(t * PI)))
			_atmosphere.draw_circle(base_pos + Vector2(gx, gy), gr, Color(1.0, 0.96, 0.72, 0.85 * sin(t * PI)))


func _draw_kelp_blade(base: Vector2, height: float, color: Color, phase: float) -> void:
	var pts := PackedVector2Array()
	var steps: int = 8
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var sway: float = sin(_time * 1.5 + phase + t * 2.4) * 22.0 * t
		pts.append(base + Vector2(sway, -t * height))
	_atmosphere.draw_polyline(pts, color, 14.0, true)


func _draw_fx_vfx_tex(tex: Texture2D, center: Vector2, sz: Vector2, rot: float, tint: Color, double_glow: bool = true) -> void:
	if tex == null or tint.a <= 0.01:
		return
	_fx_layer.draw_set_transform(center, rot, Vector2.ONE)
	if double_glow:
		var gs: Vector2 = sz * 1.18
		_fx_layer.draw_texture_rect(tex, Rect2(-gs * 0.5, gs), false, Color(tint.r, tint.g, tint.b, tint.a * 0.36))
	_fx_layer.draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, tint)
	_fx_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _on_fx_draw() -> void:
	# -1. AA Battle Focus Vignette & Enrage Rising Embers (Pack 3)
	if _boss_vignette_alpha > 0.01:
		var is_rage: bool = is_instance_valid(_active_boss) and _active_boss.has_method("is_enraged") and bool(_active_boss.call("is_enraged"))
		var vig_col: Color = Color(0.58, 0.06, 0.08, (0.24 + 0.10 * sin(_time * 7.5)) * _boss_vignette_alpha) if is_rage else Color(0.02, 0.08, 0.16, 0.22 * _boss_vignette_alpha)
		var vw: float = _viewport_size.x
		var vh: float = _viewport_size.y
		var band: float = 54.0
		_fx_layer.draw_rect(Rect2(0, 0, vw, band * 1.4), vig_col, true)
		_fx_layer.draw_rect(Rect2(0, vh - band * 1.6, vw, band * 1.6), vig_col, true)
		_fx_layer.draw_rect(Rect2(0, 0, band, vh), vig_col, true)
		_fx_layer.draw_rect(Rect2(vw - band, 0, band, vh), vig_col, true)
		for em: Dictionary in _battle_embers:
			var ea: float = clampf(float(em["life"]) / maxf(0.1, float(em["max_life"])), 0.0, 1.0)
			_fx_layer.draw_circle(em["pos"] as Vector2, float(em["r"]) * (0.6 + 0.4 * ea), Color(1.0, 0.44, 0.14, ea * 0.75))

	# 0. Cozy Finger-Ripple Water Play painted silky wake stream & shimmering foam trail
	if _water_trail_pts.size() >= 2:
		var ng_trail: float = GameState.night_glow
		for ti: int in range(1, _water_trail_pts.size()):
			var pt_prev: Dictionary = _water_trail_pts[ti - 1]
			var pt_cur: Dictionary = _water_trail_pts[ti]
			var p0: Vector2 = pt_prev["pos"] as Vector2
			var p1: Vector2 = pt_cur["pos"] as Vector2
			var a: float = clampf(float(pt_cur["life"]) / 0.48, 0.0, 1.0)
			var seg: Vector2 = p1 - p0
			var seg_len: float = seg.length()
			if seg_len > 2.0 and seg_len <= 185.0:
				var mid: Vector2 = (p0 + p1) * 0.5
				var ang: float = seg.angle()
				var flip_y: float = float(pt_cur.get("flip_y", 1.0))
				var st_w: float = maxf(seg_len * 1.65, 68.0)
				var st_h: float = (28.0 + 26.0 * a) * clampf(float(pt_cur.get("strength", 0.9)), 0.72, 1.25)
				var col_s: Color = Color(0.84, 0.99, 1.0, a * 0.84).lerp(Color(0.42, 0.96, 1.0, a * 0.92), ng_trail * 0.65)
				if VFX_WATER_STREAM_TEX != null:
					_fx_layer.draw_set_transform(mid, ang, Vector2(1.0, flip_y))
					_fx_layer.draw_texture_rect(VFX_WATER_STREAM_TEX, Rect2(-st_w * 0.5, -st_h * 0.5, st_w, st_h), false, col_s)
					_fx_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				else:
					_fx_layer.draw_line(p0, p1, Color(0.62, 0.98, 1.0, a * 0.55), 8.0 * a + 2.0, true)
		# Soft luminous splash ring at the leading fingertip while actively dragging
		var tip_pt: Dictionary = _water_trail_pts[_water_trail_pts.size() - 1]
		var tip_a: float = clampf(float(tip_pt["life"]) / 0.48, 0.0, 1.0)
		if tip_a > 0.25 and VFX_WATER_RIPPLE_TEX != null:
			var tip_pos: Vector2 = tip_pt["pos"] as Vector2
			var tip_sz: float = lerpf(42.0, 86.0, 1.0 - tip_a)
			_draw_fx_vfx_tex(VFX_WATER_RIPPLE_TEX, tip_pos, Vector2(tip_sz, tip_sz), _time * 1.6, Color(0.86, 1.0, 1.0, tip_a * 0.68), false)

	# 2. Synchronized Reef Rush Maelstrom Vortex & Impact Starburst (Painted VFX!)
	if _reef_rush_active_timer > 0.0:
		var vc: Vector2 = _reef_rush_center
		var elapsed: float = REEF_RUSH_TOTAL_DURATION - _reef_rush_active_timer
		if not _reef_rush_impact_done:
			var charge_t: float = clampf(elapsed / REEF_RUSH_IMPACT_DELAY, 0.0, 1.0)
			var max_r: float = lerpf(360.0, 115.0, charge_t * charge_t)
			_draw_fx_vfx_tex(VFX_VORTEX_TEX, vc, Vector2(max_r * 2.15, max_r * 1.95), elapsed * 6.8, Color(0.68, 0.98, 1.0, 0.88), true)
			_draw_fx_vfx_tex(VFX_VORTEX_TEX, vc, Vector2(max_r * 1.45, max_r * 1.32), -elapsed * 9.5, Color(1.0, 0.92, 0.42, 0.82), true)
			_draw_fx_vfx_tex(VFX_SHOCKWAVE_TEX, vc, Vector2.ONE * (max_r * 1.65), elapsed * 4.2, Color(0.42, 0.98, 1.0, 0.45 + 0.45 * charge_t), false)
		else:
			var post_t: float = clampf((elapsed - REEF_RUSH_IMPACT_DELAY) / maxf(0.1, REEF_RUSH_TOTAL_DURATION - REEF_RUSH_IMPACT_DELAY), 0.0, 1.0)
			var burst_a: float = 1.0 - post_t
			var burst_r: float = lerpf(160.0, 680.0, post_t)
			_draw_fx_vfx_tex(VFX_SHOCKWAVE_TEX, vc, Vector2.ONE * burst_r, post_t * 2.4, Color(1.0, 0.92, 0.42, burst_a), true)
			_draw_fx_vfx_tex(VFX_VORTEX_TEX, vc, Vector2.ONE * (burst_r * 0.78), -post_t * 4.8, Color(0.46, 0.98, 1.0, burst_a * 0.9), true)

	for r: Dictionary in _ripples:
		var c: Color = r["color"] as Color
		c.a *= clampf(float(r["alpha"]), 0.0, 1.0)
		var rad: float = float(r["radius"])
		var rpos: Vector2 = r["pos"] as Vector2
		if VFX_WATER_RIPPLE_TEX != null:
			var d_sz: float = rad * 2.28
			_draw_fx_vfx_tex(VFX_WATER_RIPPLE_TEX, rpos, Vector2(d_sz, d_sz), float(r.get("rot", 0.0)), c, false)
		else:
			_fx_layer.draw_arc(rpos, rad, 0.0, TAU, 32, c, 3.5, true)

	# 3. AA Role-Distinct Combat Beams & Projectiles (Pack 2)
	for cb: Dictionary in _combat_beams:
		var kind: String = str(cb["kind"])
		var from_p: Vector2 = cb["from"] as Vector2
		var to_p: Vector2 = cb["to"] as Vector2
		var col: Color = cb["color"] as Color
		var max_l: float = maxf(0.05, float(cb["max_life"]))
		var rem: float = clampf(float(cb["life"]), 0.0, max_l)
		var prog: float = 1.0 - (rem / max_l)
		var alpha: float = clampf(rem / max_l, 0.0, 1.0)
		match kind:
			"lightning_bolt":
				var diff_b: Vector2 = to_p - from_p
				var len_b: float = maxf(32.0, diff_b.length())
				_draw_fx_vfx_tex(VFX_LIGHTNING_TEX, (from_p + to_p) * 0.5, Vector2(len_b, 56.0), diff_b.angle(), Color(col.r, col.g, col.b, alpha), true)
			"venom_dart", "energy_orb":
				var head_p: Vector2 = from_p.lerp(to_p, clampf(prog * 2.1, 0.0, 1.0))
				var tail_p: Vector2 = from_p.lerp(to_p, clampf(prog * 2.1 - 0.35, 0.0, 1.0))
				_fx_layer.draw_line(tail_p, head_p, Color(col.r, col.g, col.b, alpha * 0.9), 7.5 if kind == "energy_orb" else 5.5, true)
				_fx_layer.draw_circle(head_p, 11.0 if kind == "energy_orb" else 7.0, Color(col.r, col.g, col.b, alpha))
				_fx_layer.draw_circle(head_p, 5.0, Color(1.0, 1.0, 1.0, alpha))
			"heal_beam", "shield_arc":
				var mid: Vector2 = (from_p + to_p) * 0.5 + Vector2(0.0, -48.0)
				var pts := PackedVector2Array()
				for s_i: int in range(10):
					var t: float = float(s_i) / 9.0
					var inv: float = 1.0 - t
					pts.append(inv * inv * from_p + 2.0 * inv * t * mid + t * t * to_p)
				_fx_layer.draw_polyline(pts, Color(col.r, col.g, col.b, alpha * 0.85), 6.0, true)
				_fx_layer.draw_polyline(pts, Color(1.0, 1.0, 1.0, alpha * 0.72), 2.5, true)

	# 4. AA Painted Impact Slash Smears & Shockwave Starbursts (Pack 1 + Painted VFX)
	for sf: Dictionary in _slash_flashes:
		var sp_p: Vector2 = sf["pos"] as Vector2
		var sa: float = float(sf["angle"])
		var sr: float = float(sf["radius"])
		var sc: Color = sf["color"] as Color
		var max_l: float = maxf(0.05, float(sf["max_life"]))
		var rem: float = clampf(float(sf["life"]), 0.0, max_l)
		var prog: float = 1.0 - (rem / max_l)
		var alpha: float = clampf(rem / max_l, 0.0, 1.0)
		if str(sf["kind"]) == "cross":
			var cur_r: float = sr * (0.95 + 1.15 * prog)
			_draw_fx_vfx_tex(VFX_SHOCKWAVE_TEX, sp_p, Vector2.ONE * cur_r, sa + prog * 1.4, Color(sc.r, sc.g, sc.b, alpha), true)
		else:
			var sc_sz := Vector2(sr * 2.55, sr * 1.38) * (0.72 + 0.42 * prog)
			_draw_fx_vfx_tex(VFX_CLAW_SLASH_TEX, sp_p, sc_sz, sa, Color(sc.r, sc.g, sc.b, alpha), true)

	# 5. AA Hit Sparks & Flying Water Droplets (Pack 1)
	for sp: Dictionary in _hit_sparks:
		var pos: Vector2 = sp["pos"] as Vector2
		var vel: Vector2 = sp["vel"] as Vector2
		var col: Color = sp["color"] as Color
		var a: float = clampf(float(sp["life"]) / maxf(0.05, float(sp["max_life"])), 0.0, 1.0)
		if bool(sp["is_droplet"]):
			_fx_layer.draw_circle(pos, float(sp["size"]) * a, Color(col.r, col.g, col.b, a * 0.88))
		else:
			var dir_v: Vector2 = vel.normalized() if vel.length_squared() > 1.0 else Vector2.RIGHT
			var seg_len: float = float(sp["size"]) * (0.5 + 0.7 * a)
			_fx_layer.draw_line(pos - dir_v * seg_len, pos + dir_v * seg_len, Color(col.r, col.g, col.b, a), 4.0 * a + 1.2, true)
			_fx_layer.draw_line(pos - dir_v * (seg_len * 0.5), pos + dir_v * (seg_len * 0.5), Color(1.0, 1.0, 1.0, a), 2.0, true)

	# 6. Physical Boss KO Coin/Pearl/Charm Loot Fountain (Pack 3)
	for lt: Dictionary in _loot_burst_items:
		var lp: Vector2 = lt["pos"] as Vector2
		var lr: float = float(lt["r"])
		var la: float = clampf(float(lt["life"]) / 0.45, 0.0, 1.0)
		var lkind: String = str(lt["kind"])
		var glint: float = 0.72 + 0.28 * sin(float(lt["spin"]))
		if lkind == "charm":
			_fx_layer.draw_circle(lp, lr * 1.35, Color(0.84, 0.48, 1.0, la * 0.35))
			_fx_layer.draw_circle(lp, lr, Color(0.92, 0.66, 1.0, la))
			_fx_layer.draw_circle(lp + Vector2(-3, -3), lr * 0.4, Color(1.0, 1.0, 1.0, la))
		elif lkind == "pearl":
			_fx_layer.draw_circle(lp, lr, Color(1.0, 0.84, 0.96, la))
			_fx_layer.draw_arc(lp, lr, 0.0, TAU, 16, Color(1.0, 1.0, 1.0, la * 0.85), 2.0, true)
			_fx_layer.draw_circle(lp + Vector2(-3, -3), lr * 0.38, Color(1.0, 1.0, 1.0, la))
		else:
			_fx_layer.draw_circle(lp, lr, Color(1.0, 0.84 * glint + 0.14, 0.22, la))
			_fx_layer.draw_arc(lp, lr, 0.0, TAU, 16, Color(0.76, 0.48, 0.06, la), 2.2, true)
			_fx_layer.draw_circle(lp + Vector2(-2.5, -2.5), lr * 0.32, Color(1.0, 0.98, 0.78, la))

	# 7. Radial Golden Boss KO Flash (Pack 3)
	if _ko_flash_alpha > 0.01:
		_fx_layer.draw_rect(Rect2(Vector2.ZERO, _viewport_size), Color(1.0, 0.95, 0.74, _ko_flash_alpha * 0.38), true)

	if _default_font == null:
		return

	# 8. Sleek 0.95s Diagonal Boss Intro Slash Banner (Pack 3)
	if _boss_intro_timer > 0.0:
		var prog: float = 1.0 - clampf(_boss_intro_timer / 0.95, 0.0, 1.0)
		var slide_x: float = 0.0
		var banner_a: float = 1.0
		if prog < 0.18:
			var t: float = prog / 0.18
			slide_x = lerpf(-_viewport_size.x, 0.0, 1.0 - pow(1.0 - t, 3.0))
		elif prog > 0.78:
			var t: float = (prog - 0.78) / 0.22
			slide_x = lerpf(0.0, _viewport_size.x, t * t)
			banner_a = 1.0 - t
		var cy: float = _viewport_size.y * 0.36
		var poly := PackedVector2Array([
			Vector2(slide_x - 30.0, cy - 64.0),
			Vector2(slide_x + _viewport_size.x + 30.0, cy - 92.0),
			Vector2(slide_x + _viewport_size.x + 30.0, cy + 56.0),
			Vector2(slide_x - 30.0, cy + 84.0),
		])
		_fx_layer.draw_colored_polygon(poly, Color(0.16, 0.03, 0.06, 0.88 * banner_a))
		_fx_layer.draw_line(poly[0], poly[1], Color(1.0, 0.82, 0.28, 0.96 * banner_a), 5.0, true)
		_fx_layer.draw_line(poly[3], poly[2], Color(1.0, 0.34, 0.24, 0.96 * banner_a), 5.0, true)
		_fx_layer.draw_string(_default_font, Vector2(slide_x + 40.0, cy - 16.0), _boss_intro_sub, HORIZONTAL_ALIGNMENT_CENTER, _viewport_size.x - 80.0, 26, Color(1.0, 0.86, 0.38, banner_a))
		_fx_layer.draw_string(_default_font, Vector2(slide_x + 40.0, cy + 36.0), "★ %s ★" % _boss_intro_title, HORIZONTAL_ALIGNMENT_CENTER, _viewport_size.x - 80.0, 44, Color(1.0, 0.97, 0.92, banner_a))

	# 9. Bouncing Hit Combo Counter (Pack 2 — hidden during Rhythm Strip to keep top HUD crisp)
	var rhythm_open: bool = is_instance_valid(_boss_rhythm) and bool(_boss_rhythm.call("is_active"))
	if _battle_combo >= 2 and is_instance_valid(_active_boss) and not rhythm_open:
		var c_fade: float = clampf(_battle_combo_timer / 0.65, 0.0, 1.0)
		var c_col: Color = Color(1.0, 0.42, 0.16, c_fade) if _battle_combo >= 25 else (Color(1.0, 0.90, 0.30, c_fade) if _battle_combo >= 10 else Color(0.46, 0.98, 1.0, c_fade))
		var c_size: int = int(round(40.0 * _battle_combo_scale))
		var c_pos := Vector2(_viewport_size.x - 310.0, _water_surface_y + 138.0)
		var c_txt: String = "%d HIT COMBO!" % _battle_combo
		_fx_layer.draw_string(_default_font, c_pos + Vector2(3, 3), c_txt, HORIZONTAL_ALIGNMENT_RIGHT, 280.0, c_size, Color(0.03, 0.08, 0.14, c_fade * 0.85))
		_fx_layer.draw_string(_default_font, c_pos, c_txt, HORIZONTAL_ALIGNMENT_RIGHT, 280.0, c_size, c_col)

	# 10. Elastic Pop-In Outlined Floating Damage Numbers (Pack 1)
	for ft: Dictionary in _floating_texts:
		var c: Color = ft["color"] as Color
		c.a = clampf(float(ft["alpha"]), 0.0, 1.0)
		var age: float = float(ft.get("age", 0.2))
		var pop: float = lerpf(1.48, 1.0, clampf(age / 0.14, 0.0, 1.0)) if age < 0.14 else 1.0
		var fsize: int = maxi(18, int(round(float(int(ft.get("size", 34))) * pop)))
		var outline := Color(0.03, 0.08, 0.14, c.a * 0.92)
		var pos: Vector2 = ft["pos"] as Vector2
		var txt: String = str(ft["text"])
		for off: Vector2 in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2), Vector2(2, 2)]:
			_fx_layer.draw_string(_default_font, pos + off, txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize, outline)
		_fx_layer.draw_string(_default_font, pos, txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize, c)


func _apply_hud_styles() -> void:
	var glass_pill := StyleBoxFlat.new()
	glass_pill.bg_color = Color(0.05, 0.19, 0.29, 0.78)
	glass_pill.border_color = Color(0.54, 0.9, 0.95, 0.55)
	glass_pill.set_border_width_all(2)
	glass_pill.set_corner_radius_all(24)
	glass_pill.set_content_margin_all(14)

	($HUD/SafeArea/MainVBox/TopBar/ReefInfoPill as PanelContainer).add_theme_stylebox_override("panel", glass_pill)
	($HUD/SafeArea/MainVBox/TopBar/CurrencyRow/CoinsPill as PanelContainer).add_theme_stylebox_override("panel", glass_pill)
	($HUD/SafeArea/MainVBox/TopBar/CurrencyRow/PearlsPill as PanelContainer).add_theme_stylebox_override("panel", glass_pill)

	var toast_style := glass_pill.duplicate() as StyleBoxFlat
	toast_style.bg_color = Color(0.08, 0.28, 0.38, 0.9)
	toast_style.border_color = Color(1.0, 0.88, 0.52, 0.85)
	_toast_panel.add_theme_stylebox_override("panel", toast_style)

	var drawer_style := StyleBoxFlat.new()
	drawer_style.bg_color = Color(0.05, 0.17, 0.27, 0.94)
	drawer_style.border_color = Color(0.5, 0.86, 0.92, 0.72)
	drawer_style.set_border_width_all(3)
	drawer_style.set_corner_radius_all(30)
	_shop_drawer.add_theme_stylebox_override("panel", drawer_style)

	_style_collection_button()
	_style_pill_button(_settings_btn, Color(0.18, 0.42, 0.56, 0.92), Color(0.98, 0.99, 1.0, 1.0))
	for sb_name: String in ["normal", "hover", "pressed", "disabled"]:
		var sb: StyleBoxFlat = _settings_btn.get_theme_stylebox(sb_name) as StyleBoxFlat
		if sb != null:
			sb.content_margin_left = 8
			sb.content_margin_right = 8
	_style_pill_button(_tidal_heal_btn, Color(0.14, 0.68, 0.56, 0.98), Color(0.98, 1.0, 0.99, 1.0))
	_style_pill_button(_reef_surge_btn, Color(0.92, 0.56, 0.12, 0.98), Color(1.0, 0.98, 0.92, 1.0))
	# Reef Rush Ultimate Bar + Ready Glow Button styling (transparent bg while charging so FillBar shows crisply behind text)
	_reef_rush_charging_style = StyleBoxFlat.new()
	_reef_rush_charging_style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_reef_rush_charging_style.border_color = Color(0.42, 0.94, 1.0, 0.86)
	_reef_rush_charging_style.set_border_width_all(3)
	_reef_rush_charging_style.set_corner_radius_all(22)
	_reef_rush_ready_style = StyleBoxFlat.new()
	_reef_rush_ready_style.bg_color = Color(0.96, 0.68, 0.08, 0.96)
	_reef_rush_ready_style.border_color = Color(1.0, 0.98, 0.68, 1.0)
	_reef_rush_ready_style.set_border_width_all(4)
	_reef_rush_ready_style.set_corner_radius_all(22)
	_reef_rush_btn.add_theme_color_override("font_color", Color(1.0, 0.99, 0.94, 1.0))
	_reef_rush_btn.add_theme_color_override("font_disabled_color", Color(0.92, 0.98, 1.0, 0.98))
	_reef_rush_btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.96, 1.0))
	_reef_rush_btn.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 0.96, 1.0))
	_reef_rush_btn.add_theme_stylebox_override("normal", _reef_rush_charging_style)
	_reef_rush_btn.add_theme_stylebox_override("disabled", _reef_rush_charging_style)
	var rush_bg := StyleBoxFlat.new()
	rush_bg.bg_color = Color(0.05, 0.15, 0.24, 0.90)
	rush_bg.set_corner_radius_all(22)
	var rush_fill := StyleBoxFlat.new()
	rush_fill.bg_color = Color(0.16, 0.76, 0.92, 0.86)
	rush_fill.border_color = Color(0.74, 1.0, 1.0, 0.82)
	rush_fill.set_border_width_all(2)
	rush_fill.set_corner_radius_all(22)
	_reef_rush_bar.add_theme_stylebox_override("background", rush_bg)
	_reef_rush_bar.add_theme_stylebox_override("fill", rush_fill)
	_style_pill_button(_boss_btn, Color(0.86, 0.27, 0.23, 1.0), Color(1.0, 0.97, 0.95, 1.0))
	_style_pill_button(_fish_shop_btn, Color(0.18, 0.58, 0.7, 0.96), Color(0.98, 0.99, 1.0, 1.0))
	_style_pill_button(_decor_shop_btn, Color(0.24, 0.64, 0.56, 0.96), Color(0.98, 0.99, 1.0, 1.0))
	_style_pill_button(_relics_btn, Color(0.52, 0.32, 0.74, 0.98), Color(0.99, 0.96, 1.0, 1.0))
	_style_pill_button(_edit_decor_layout_btn, Color(0.88, 0.56, 0.12, 0.98), Color(1.0, 0.99, 0.94, 1.0))
	_style_pill_button(_close_drawer_btn, Color(0.2, 0.36, 0.46, 0.92), Color(0.96, 0.98, 1.0, 1.0))
	var edit_banner_sb := StyleBoxFlat.new()
	edit_banner_sb.bg_color = Color(0.08, 0.28, 0.40, 0.94)
	edit_banner_sb.border_color = Color(1.0, 0.88, 0.38, 0.95)
	edit_banner_sb.set_border_width_all(3)
	edit_banner_sb.set_corner_radius_all(22)
	edit_banner_sb.set_content_margin_all(14)
	_decor_edit_banner.add_theme_stylebox_override("panel", edit_banner_sb)
	_style_pill_button(_reset_decor_layout_btn, Color(0.76, 0.34, 0.24, 1.0), Color(1.0, 0.98, 0.96, 1.0))
	_style_pill_button(_done_decor_layout_btn, Color(0.18, 0.66, 0.48, 1.0), Color(0.99, 1.0, 0.98, 1.0))

	_boss_banner_normal_style = StyleBoxFlat.new()
	_boss_banner_normal_style.bg_color = Color(0.24, 0.08, 0.1, 0.88)
	_boss_banner_normal_style.border_color = Color(0.96, 0.4, 0.32, 0.85)
	_boss_banner_normal_style.set_border_width_all(3)
	_boss_banner_normal_style.set_corner_radius_all(22)
	_boss_banner_normal_style.set_content_margin_all(16)
	_boss_banner.add_theme_stylebox_override("panel", _boss_banner_normal_style)

	_boss_banner_telegraph_style = StyleBoxFlat.new()
	_boss_banner_telegraph_style.bg_color = Color(0.42, 0.14, 0.06, 0.96)
	_boss_banner_telegraph_style.border_color = Color(1.0, 0.9, 0.34, 1.0)
	_boss_banner_telegraph_style.set_border_width_all(4)
	_boss_banner_telegraph_style.set_corner_radius_all(22)
	_boss_banner_telegraph_style.set_content_margin_all(16)

	var hp_bg_transparent := StyleBoxFlat.new()
	hp_bg_transparent.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	hp_bg_transparent.set_corner_radius_all(10)
	var hp_fill := StyleBoxFlat.new()
	hp_fill.bg_color = Color(0.95, 0.24, 0.20, 1.0)
	hp_fill.set_corner_radius_all(10)
	_boss_hp_bar.add_theme_stylebox_override("background", hp_bg_transparent)
	_boss_hp_bar.add_theme_stylebox_override("fill", hp_fill)

	var trail_bg := StyleBoxFlat.new()
	trail_bg.bg_color = Color(0.12, 0.05, 0.06, 0.94)
	trail_bg.set_corner_radius_all(10)
	var trail_fill := StyleBoxFlat.new()
	trail_fill.bg_color = Color(1.0, 0.90, 0.48, 0.96)
	trail_fill.set_corner_radius_all(10)
	_boss_hp_trail_bar.add_theme_stylebox_override("background", trail_bg)
	_boss_hp_trail_bar.add_theme_stylebox_override("fill", trail_fill)

	var settings_card_style := StyleBoxFlat.new()
	settings_card_style.bg_color = Color(0.97, 0.94, 0.86, 0.98)
	settings_card_style.border_color = Color(0.29, 0.72, 0.76, 1.0)
	settings_card_style.set_border_width_all(6)
	settings_card_style.set_corner_radius_all(34)
	settings_card_style.shadow_color = Color(0.03, 0.12, 0.2, 0.45)
	settings_card_style.shadow_size = 24
	settings_card_style.shadow_offset = Vector2(0, 12)
	_settings_card.add_theme_stylebox_override("panel", settings_card_style)
	_collection_card.add_theme_stylebox_override("panel", settings_card_style)
	_inspect_card.add_theme_stylebox_override("panel", settings_card_style)
	_relics_card.add_theme_stylebox_override("panel", settings_card_style)
	_boss_challenge_card.add_theme_stylebox_override("panel", settings_card_style)
	_quests_card.add_theme_stylebox_override("panel", settings_card_style)
	_merchant_card.add_theme_stylebox_override("panel", settings_card_style)
	_charm_picker_card.add_theme_stylebox_override("panel", settings_card_style)
	_style_pill_button(_close_merchant_btn, Color(0.19, 0.56, 0.66, 1.0), Color(1.0, 0.99, 0.96, 1.0))
	_style_pill_button(_close_charm_picker_btn, Color(0.19, 0.56, 0.66, 1.0), Color(1.0, 0.99, 0.96, 1.0))

	var charm_slot_style := StyleBoxFlat.new()
	charm_slot_style.bg_color = Color(0.68, 0.52, 0.96, 0.16)
	charm_slot_style.border_color = Color(0.56, 0.36, 0.84, 0.60)
	charm_slot_style.set_border_width_all(2)
	charm_slot_style.set_corner_radius_all(18)
	charm_slot_style.set_content_margin_all(12)
	_inspect_charm_panel.add_theme_stylebox_override("panel", charm_slot_style)

	var charm_icon_bg := StyleBoxFlat.new()
	charm_icon_bg.bg_color = Color(0.08, 0.22, 0.34, 0.94)
	charm_icon_bg.border_color = Color(0.76, 0.56, 0.98, 0.80)
	charm_icon_bg.set_border_width_all(2)
	charm_icon_bg.set_corner_radius_all(16)
	charm_icon_bg.set_content_margin_all(6)
	_inspect_charm_icon_frame.add_theme_stylebox_override("panel", charm_icon_bg)
	_style_pill_button(_change_charm_btn, Color(0.54, 0.32, 0.78, 1.0), Color(1.0, 0.98, 1.0, 1.0))

	var ad_bonus_style := StyleBoxFlat.new()
	ad_bonus_style.bg_color = Color(1.0, 0.93, 0.72, 0.85)
	ad_bonus_style.border_color = Color(0.92, 0.66, 0.14, 0.92)
	ad_bonus_style.set_border_width_all(3)
	ad_bonus_style.set_corner_radius_all(22)
	ad_bonus_style.set_content_margin_all(16)
	_ad_bonus_panel.add_theme_stylebox_override("panel", ad_bonus_style)
	_style_pill_button(_close_quests_btn, Color(0.19, 0.56, 0.66, 1.0), Color(1.0, 0.99, 0.96, 1.0))
	_style_pill_button(_watch_ad_bonus_btn, Color(0.90, 0.58, 0.10, 1.0), Color(1.0, 0.99, 0.94, 1.0))
	_refresh_quests_button_badge()

	var boss_box_style := StyleBoxFlat.new()
	boss_box_style.bg_color = Color(0.95, 0.90, 0.80, 0.82)
	boss_box_style.border_color = Color(0.84, 0.34, 0.26, 0.62)
	boss_box_style.set_border_width_all(3)
	boss_box_style.set_corner_radius_all(22)
	boss_box_style.set_content_margin_all(16)
	($ModalLayer/BossChallengePopup/CenterContainer/Card/Margin/VBox/BossCard as PanelContainer).add_theme_stylebox_override("panel", boss_box_style)

	var boss_art_style := StyleBoxFlat.new()
	boss_art_style.bg_color = Color(0.08, 0.24, 0.36, 0.96)
	boss_art_style.border_color = Color(0.92, 0.56, 0.32, 0.78)
	boss_art_style.set_border_width_all(2)
	boss_art_style.set_corner_radius_all(18)
	($ModalLayer/BossChallengePopup/CenterContainer/Card/Margin/VBox/BossCard/BossHBox/BossArtFrame as PanelContainer).add_theme_stylebox_override("panel", boss_art_style)

	var syn_style := StyleBoxFlat.new()
	syn_style.bg_color = Color(0.11, 0.34, 0.46, 0.12)
	syn_style.border_color = Color(0.24, 0.66, 0.58, 0.52)
	syn_style.set_border_width_all(2)
	syn_style.set_corner_radius_all(20)
	syn_style.set_content_margin_all(16)
	($ModalLayer/BossChallengePopup/CenterContainer/Card/Margin/VBox/SynergyPanel as PanelContainer).add_theme_stylebox_override("panel", syn_style)

	_style_pill_button(_close_boss_picker_btn, Color(0.19, 0.56, 0.66, 1.0), Color(1.0, 0.99, 0.96, 1.0))
	_style_pill_button(_prev_boss_btn, Color(0.24, 0.50, 0.62, 1.0), Color(0.98, 0.99, 1.0, 1.0))
	_style_pill_button(_next_boss_btn, Color(0.24, 0.50, 0.62, 1.0), Color(0.98, 0.99, 1.0, 1.0))
	_style_pill_button(_latest_boss_btn, Color(0.76, 0.52, 0.16, 1.0), Color(1.0, 0.99, 0.95, 1.0))
	_style_pill_button(_launch_boss_btn, Color(0.86, 0.24, 0.20, 1.0), Color(1.0, 0.98, 0.96, 1.0))

	var tree_frame_style := StyleBoxFlat.new()
	tree_frame_style.bg_color = Color(0.06, 0.17, 0.27, 0.96)
	tree_frame_style.border_color = Color(0.46, 0.8, 0.88, 0.65)
	tree_frame_style.set_border_width_all(3)
	tree_frame_style.set_corner_radius_all(24)
	($ModalLayer/RelicsPopup/CenterContainer/Card/Margin/VBox/TreeFrame as PanelContainer).add_theme_stylebox_override("panel", tree_frame_style)

	var detail_style := StyleBoxFlat.new()
	detail_style.bg_color = Color(0.11, 0.34, 0.46, 0.12)
	detail_style.border_color = Color(0.46, 0.34, 0.66, 0.38)
	detail_style.set_border_width_all(2)
	detail_style.set_corner_radius_all(20)
	detail_style.set_content_margin_all(18)
	($ModalLayer/RelicsPopup/CenterContainer/Card/Margin/VBox/DetailPanel as PanelContainer).add_theme_stylebox_override("panel", detail_style)
	var detail_icon_style := StyleBoxFlat.new()
	detail_icon_style.bg_color = Color(0.08, 0.22, 0.34, 0.94)
	detail_icon_style.border_color = Color(0.86, 0.70, 1.0, 0.76)
	detail_icon_style.set_border_width_all(3)
	detail_icon_style.set_corner_radius_all(20)
	detail_icon_style.set_content_margin_all(8)
	_relic_detail_icon_frame.add_theme_stylebox_override("panel", detail_icon_style)
	($ModalLayer/RelicsPopup/CenterContainer/Card/Margin/VBox/HeaderRow/PearlsBalancePill as PanelContainer).add_theme_stylebox_override("panel", glass_pill)
	_style_pill_button(_close_relics_btn, Color(0.19, 0.56, 0.66, 1.0), Color(1.0, 0.99, 0.96, 1.0))

	var stat_pill_style := StyleBoxFlat.new()
	stat_pill_style.bg_color = Color(0.11, 0.34, 0.46, 0.12)
	stat_pill_style.border_color = Color(0.29, 0.72, 0.76, 0.42)
	stat_pill_style.set_border_width_all(2)
	stat_pill_style.set_corner_radius_all(18)
	stat_pill_style.set_content_margin_all(14)
	($ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/StatsRow/HpPill as PanelContainer).add_theme_stylebox_override("panel", stat_pill_style)
	($ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/StatsRow/AtkPill as PanelContainer).add_theme_stylebox_override("panel", stat_pill_style)
	($ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/StatsRow/DefPill as PanelContainer).add_theme_stylebox_override("panel", stat_pill_style)

	var role_pill_style := StyleBoxFlat.new()
	role_pill_style.bg_color = Color(0.96, 0.88, 0.66, 0.34)
	role_pill_style.border_color = Color(0.84, 0.62, 0.2, 0.55)
	role_pill_style.set_border_width_all(2)
	role_pill_style.set_corner_radius_all(18)
	role_pill_style.set_content_margin_all(14)
	($ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/RolePill as PanelContainer).add_theme_stylebox_override("panel", role_pill_style)

	var bond_pill_style := StyleBoxFlat.new()
	bond_pill_style.bg_color = Color(1.0, 0.90, 0.95, 0.46)
	bond_pill_style.border_color = Color(0.92, 0.44, 0.68, 0.78)
	bond_pill_style.set_border_width_all(2)
	bond_pill_style.set_corner_radius_all(18)
	bond_pill_style.set_content_margin_all(12)
	($ModalLayer/FishInspectPopup/CenterContainer/Card/Margin/VBox/BondPill as PanelContainer).add_theme_stylebox_override("panel", bond_pill_style)
	var bond_bg := StyleBoxFlat.new()
	bond_bg.bg_color = Color(0.86, 0.76, 0.82, 0.65)
	bond_bg.set_corner_radius_all(8)
	var bond_fill := StyleBoxFlat.new()
	bond_fill.bg_color = Color(0.94, 0.36, 0.62, 0.96)
	bond_fill.set_corner_radius_all(8)
	_inspect_bond_bar.add_theme_stylebox_override("background", bond_bg)
	_inspect_bond_bar.add_theme_stylebox_override("fill", bond_fill)

	var train_panel_style := StyleBoxFlat.new()
	train_panel_style.bg_color = Color(1.0, 0.94, 0.72, 0.46)
	train_panel_style.border_color = Color(0.92, 0.68, 0.16, 0.88)
	train_panel_style.set_border_width_all(3)
	train_panel_style.set_corner_radius_all(20)
	train_panel_style.set_content_margin_all(14)
	_shiny_train_panel.add_theme_stylebox_override("panel", train_panel_style)
	_style_pill_button(_train_hp_btn, Color(0.18, 0.66, 0.44, 1.0), Color(0.98, 1.0, 0.98, 1.0))
	_style_pill_button(_train_atk_btn, Color(0.86, 0.32, 0.22, 1.0), Color(1.0, 0.98, 0.96, 1.0))
	_style_pill_button(_train_def_btn, Color(0.2, 0.52, 0.84, 1.0), Color(0.98, 0.99, 1.0, 1.0))

	var growth_bg := StyleBoxFlat.new()
	growth_bg.bg_color = Color(0.14, 0.28, 0.36, 0.22)
	growth_bg.set_corner_radius_all(10)
	var growth_fill := StyleBoxFlat.new()
	growth_fill.bg_color = Color(0.22, 0.72, 0.68, 1.0)
	growth_fill.set_corner_radius_all(10)
	_inspect_growth_bar.add_theme_stylebox_override("background", growth_bg)
	_inspect_growth_bar.add_theme_stylebox_override("fill", growth_fill)

	_style_pill_button(_close_settings_btn, Color(0.19, 0.56, 0.66, 1.0), Color(1.0, 0.99, 0.96, 1.0))
	_style_pill_button(_close_collection_btn, Color(0.19, 0.56, 0.66, 1.0), Color(1.0, 0.99, 0.96, 1.0))
	_style_pill_button(_close_inspect_btn, Color(0.19, 0.56, 0.66, 1.0), Color(1.0, 0.99, 0.96, 1.0))
	_style_pill_button(_release_btn, Color(0.88, 0.46, 0.24, 1.0), Color(1.0, 0.98, 0.95, 1.0))
	_style_pill_button(_release_all_btn, Color(0.76, 0.26, 0.24, 1.0), Color(1.0, 0.98, 0.96, 1.0))
	_style_pill_button(_cancel_release_btn, Color(0.32, 0.49, 0.57, 1.0), Color(1.0, 0.99, 0.97, 1.0))
	_style_pill_button(_confirm_release_btn, Color(0.82, 0.28, 0.22, 1.0), Color(1.0, 0.98, 0.96, 1.0))
	_style_pill_button(_save_name_btn, Color(0.18, 0.58, 0.68, 1.0), Color(0.98, 0.99, 1.0, 1.0))
	var input_sb := StyleBoxFlat.new()
	input_sb.bg_color = Color(1.0, 0.99, 0.96, 1.0)
	input_sb.border_color = Color(0.28, 0.66, 0.72, 0.85)
	input_sb.set_border_width_all(2)
	input_sb.set_corner_radius_all(16)
	input_sb.set_content_margin_all(10)
	_rename_input.add_theme_stylebox_override("normal", input_sb)
	_rename_input.add_theme_stylebox_override("focus", input_sb)
	_rename_input.add_theme_color_override("font_color", Color(0.10, 0.26, 0.36, 1.0))
	_rename_input.add_theme_color_override("font_placeholder_color", Color(0.46, 0.56, 0.62, 0.85))
	_refresh_sound_toggle_button()
	_refresh_music_toggle_button()
	_refresh_haptics_toggle_button()
	_refresh_theme_buttons()
	_style_pill_button(_reset_btn, Color(0.84, 0.31, 0.27, 1.0), Color(1.0, 0.98, 0.96, 1.0))
	_style_pill_button(_cancel_reset_btn, Color(0.32, 0.49, 0.57, 1.0), Color(1.0, 0.99, 0.97, 1.0))
	_style_pill_button(_confirm_reset_btn, Color(0.78, 0.2, 0.18, 1.0), Color(1.0, 0.98, 0.96, 1.0))


func _style_collection_button() -> void:
	## Styles the Collection button as a warm leather-and-gold Reef Journal icon button.
	_collection_btn.text = ""
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.49, 0.29, 0.14, 0.96)
	normal.border_color = Color(1.0, 0.84, 0.42, 0.96)
	normal.set_border_width_all(3)
	normal.set_corner_radius_all(22)
	normal.shadow_color = Color(0.04, 0.12, 0.18, 0.35)
	normal.shadow_size = 6
	normal.shadow_offset = Vector2(0, 3)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.57, 0.35, 0.17, 0.98)
	hover.border_color = Color(1.0, 0.91, 0.58, 1.0)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.39, 0.22, 0.1, 0.98)

	var disabled_sb := normal.duplicate() as StyleBoxFlat
	disabled_sb.bg_color = Color(0.34, 0.24, 0.16, 0.72)
	disabled_sb.border_color = Color(0.75, 0.65, 0.42, 0.55)

	_collection_btn.add_theme_stylebox_override("normal", normal)
	_collection_btn.add_theme_stylebox_override("hover", hover)
	_collection_btn.add_theme_stylebox_override("pressed", pressed)
	_collection_btn.add_theme_stylebox_override("disabled", disabled_sb)

	for child: Node in _collection_btn.get_children():
		child.queue_free()

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	_collection_btn.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)
	margin.add_child(vbox)

	var icon_canvas := Control.new()
	icon_canvas.custom_minimum_size = Vector2(72, 46)
	icon_canvas.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_canvas.draw.connect(_draw_collection_book_icon.bind(icon_canvas))
	vbox.add_child(icon_canvas)

	var caption := Label.new()
	caption.text = "Collection"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_size_override("font_size", 18)
	caption.add_theme_color_override("font_color", Color(1.0, 0.95, 0.8, 1.0))
	vbox.add_child(caption)


func _draw_collection_book_icon(canvas: Control) -> void:
	var c: Vector2 = canvas.size * 0.5 + Vector2(0.0, 2.0)
	var cover_col := Color(0.24, 0.13, 0.06, 1.0)
	var gold_col := Color(1.0, 0.84, 0.38, 1.0)
	var page_left := Color(0.99, 0.95, 0.84, 1.0)
	var page_right := Color(0.94, 0.89, 0.76, 1.0)
	var ink_col := Color(0.38, 0.32, 0.24, 0.65)

	# Open book back cover
	var cover := PackedVector2Array([
		c + Vector2(-28.0, -14.0),
		c + Vector2(0.0, -9.0),
		c + Vector2(28.0, -14.0),
		c + Vector2(30.0, 14.0),
		c + Vector2(0.0, 19.0),
		c + Vector2(-30.0, 14.0),
	])
	canvas.draw_colored_polygon(cover, cover_col)
	_draw_icon_outline(canvas, cover, gold_col, 2.0)

	# Left cream parchment page
	var left_pg := PackedVector2Array([
		c + Vector2(-24.0, -15.0),
		c + Vector2(-1.0, -10.0),
		c + Vector2(-1.0, 14.0),
		c + Vector2(-25.0, 10.0),
	])
	canvas.draw_colored_polygon(left_pg, page_left)

	# Right cream parchment page
	var right_pg := PackedVector2Array([
		c + Vector2(1.0, -10.0),
		c + Vector2(24.0, -15.0),
		c + Vector2(25.0, 10.0),
		c + Vector2(1.0, 14.0),
	])
	canvas.draw_colored_polygon(right_pg, page_right)

	# Center binding crease
	canvas.draw_line(c + Vector2(0.0, -10.0), c + Vector2(0.0, 15.0), cover_col, 2.2, true)

	# Tiny coral fish emblem sketched on the left page
	var fish_c := c + Vector2(-12.0, -1.0)
	canvas.draw_circle(fish_c, 4.2, Color(0.96, 0.48, 0.3, 0.95))
	var f_tail := PackedVector2Array([
		fish_c + Vector2(-3.0, 0.0),
		fish_c + Vector2(-8.0, -4.0),
		fish_c + Vector2(-8.0, 4.0),
	])
	canvas.draw_colored_polygon(f_tail, Color(1.0, 0.76, 0.3, 0.95))

	# Sketch lines on the right page
	canvas.draw_line(c + Vector2(6.0, -6.0), c + Vector2(20.0, -8.5), ink_col, 2.0, true)
	canvas.draw_line(c + Vector2(6.0, -1.0), c + Vector2(19.0, -3.0), ink_col, 2.0, true)
	canvas.draw_line(c + Vector2(6.0, 4.0), c + Vector2(16.0, 2.5), ink_col, 2.0, true)

	# Teal bookmark ribbon hanging from spine
	var ribbon := PackedVector2Array([
		c + Vector2(-2.5, 11.0),
		c + Vector2(3.5, 11.0),
		c + Vector2(3.5, 22.0),
		c + Vector2(0.5, 18.5),
		c + Vector2(-2.5, 22.0),
	])
	canvas.draw_colored_polygon(ribbon, Color(0.24, 0.78, 0.84, 1.0))


func _style_pill_button(btn: Button, bg: Color, fg: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = bg.lightened(0.32)
	normal.set_border_width_all(3)
	normal.set_corner_radius_all(24)
	normal.set_content_margin_all(14)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.16)

	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.25, 0.33, 0.38, 0.65)
	disabled.border_color = Color(0.4, 0.48, 0.52, 0.45)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", normal)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color(0.74, 0.8, 0.84, 0.75))


# ==============================================================================
# PRISMATIC MASTER FULL-SCREEN COLLECTION COMPLETION CELEBRATION
# ==============================================================================

func _build_prismatic_celebration_overlay() -> void:
	_celebration_layer = CanvasLayer.new()
	_celebration_layer.name = "PrismaticCelebrationLayer"
	_celebration_layer.layer = 30
	_celebration_layer.visible = false
	add_child(_celebration_layer)

	_celebration_canvas = Control.new()
	_celebration_canvas.name = "CelebrationBackCanvas"
	_celebration_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_celebration_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_celebration_canvas.draw.connect(_on_celebration_back_draw)
	_celebration_canvas.gui_input.connect(_on_celebration_gui_input)
	_celebration_layer.add_child(_celebration_canvas)

	_celebration_fish_rect = TextureRect.new()
	_celebration_fish_rect.name = "CelebrationHeroFish"
	_celebration_fish_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_celebration_fish_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_celebration_fish_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_celebration_fish_rect.size = Vector2(340.0, 340.0)
	_celebration_fish_rect.pivot_offset = Vector2(170.0, 170.0)
	_celebration_fish_mat = ShaderMaterial.new()
	_celebration_fish_mat.shader = CREATURE_SWIM_SHADER
	_celebration_fish_mat.set_shader_parameter("anim_mode", 0)
	_celebration_fish_mat.set_shader_parameter("rainbow_mode", 1.0)
	_celebration_fish_mat.set_shader_parameter("wave_amp", 0.036)
	_celebration_fish_rect.material = _celebration_fish_mat
	_celebration_canvas.add_child(_celebration_fish_rect)

	_celebration_fg_canvas = Control.new()
	_celebration_fg_canvas.name = "CelebrationFrontCanvas"
	_celebration_fg_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_celebration_fg_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_celebration_fg_canvas.draw.connect(_on_celebration_front_draw)
	_celebration_canvas.add_child(_celebration_fg_canvas)


func _on_species_collection_completed(species_id: String) -> void:
	if _celebration_active or _hatch_active or _suppress_mastery_during_hatch:
		if not _celebration_queue.has(species_id) and _celebration_species_id != species_id:
			_celebration_queue.append(species_id)
		return
	_trigger_species_mastery_celebration(species_id)


func _trigger_species_mastery_celebration(species_id: String) -> void:
	if _celebration_layer == null:
		_build_prismatic_celebration_overlay()
	var sp: FishSpecies = GameState.get_species(species_id)
	_celebration_species_id = species_id
	_celebration_species_name = sp.display_name if sp != null else species_id.capitalize()
	_celebration_active = true
	_celebration_elapsed = 0.0
	_celebration_duration = 4.0
	_celebration_dismissing = false
	_celebration_dismiss_elapsed = 0.0
	_celebration_orb_lock_fired = false

	_celebration_confetti.clear()
	_celebration_fireworks.clear()
	_celebration_shockwaves.clear()
	_celebration_orb_colors.clear()
	for v: Dictionary in GameState.get_all_collectible_color_variants():
		_celebration_orb_colors.append(v.get("badge_color", Color(1.0, 0.85, 0.35, 1.0)) as Color)

	if sp != null and sp.custom_texture != null:
		_celebration_fish_rect.texture = sp.custom_texture
		_celebration_fish_rect.visible = true
	else:
		_celebration_fish_rect.texture = null
		_celebration_fish_rect.visible = false

	# Initial twin prismatic shockwaves blasting out from screen center
	_celebration_shockwaves.append({"t": 0.0, "dur": 0.72, "max_r": 640.0, "hue": 0.08})
	_celebration_shockwaves.append({"t": -0.16, "dur": 0.86, "max_r": 760.0, "hue": 0.56})

	# Staggered multi-wave firework schedule across upper/side viewport
	var w: float = maxf(360.0, _viewport_size.x)
	var h: float = maxf(640.0, _viewport_size.y)
	_celebration_fw_schedule = [
		{"at": 0.06, "pos": Vector2(w * 0.50, h * 0.25), "hue": 0.12, "fired": false, "count": 24},
		{"at": 0.38, "pos": Vector2(w * 0.22, h * 0.32), "hue": 0.52, "fired": false, "count": 20},
		{"at": 0.72, "pos": Vector2(w * 0.78, h * 0.30), "hue": 0.88, "fired": false, "count": 20},
		{"at": 1.12, "pos": Vector2(w * 0.26, h * 0.58), "hue": 0.34, "fired": false, "count": 18},
		{"at": 1.54, "pos": Vector2(w * 0.74, h * 0.56), "hue": 0.74, "fired": false, "count": 22},
	]

	# Spawn 90 fluttering rainbow confetti ribbons (60 explosive fountain + 30 overhead shower)
	var center := Vector2(w * 0.5, h * 0.44)
	for i: int in range(90):
		var from_top: bool = i >= 60
		var pos: Vector2
		var vel: Vector2
		if from_top:
			pos = Vector2(randf_range(30.0, w - 30.0), randf_range(-280.0, -20.0))
			vel = Vector2(randf_range(-90.0, 90.0), randf_range(180.0, 420.0))
		else:
			var ang: float = randf_range(0.0, TAU)
			var spd: float = randf_range(260.0, 940.0)
			pos = center + Vector2(cos(ang), sin(ang)) * randf_range(12.0, 70.0)
			vel = Vector2(cos(ang) * spd, sin(ang) * spd - randf_range(220.0, 520.0))
		var hue: float = fposmod(float(i) * 0.11 + randf_range(-0.04, 0.04), 1.0)
		var col: Color = Color.from_hsv(hue, 0.88, 1.0, 1.0) if (i % 6 != 0) else Color(1.0, 0.92, 0.42, 1.0)
		_celebration_confetti.append({
			"pos": pos,
			"vel": vel,
			"w": randf_range(12.0, 22.0),
			"h": randf_range(7.0, 13.0),
			"rot": randf_range(0.0, TAU),
			"vrot": randf_range(-9.5, 9.5),
			"flip": randf_range(0.0, TAU),
			"vflip": randf_range(6.0, 13.5),
			"sway": randf_range(0.0, TAU),
			"color": col,
			"is_star": (i % 7 == 0),
		})

	_celebration_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_celebration_layer.visible = true
	_trigger_screen_shake(14.0)
	AudioManager.play_collection_mastered()
	_update_celebration_fish_layout()
	_celebration_canvas.queue_redraw()
	_celebration_fg_canvas.queue_redraw()


func _on_celebration_gui_input(event: InputEvent) -> void:
	if not _celebration_active or _celebration_dismissing:
		return
	if _is_overlay_tap(event) and _celebration_elapsed >= 1.15:
		_celebration_dismissing = true
		_celebration_dismiss_elapsed = 0.0
		AudioManager.play_ui_tap()
		get_viewport().set_input_as_handled()


func _spawn_celebration_firework(origin: Vector2, base_hue: float, count: int) -> void:
	_celebration_shockwaves.append({"t": 0.0, "dur": 0.56, "max_r": 270.0, "hue": base_hue})
	for i: int in range(count):
		var a: float = (TAU / float(maxi(1, count))) * float(i) + randf_range(-0.12, 0.12)
		var ring_mult: float = 1.0 if (i % 2 == 0) else 0.58
		var spd: float = randf_range(220.0, 480.0) * ring_mult
		var h: float = fposmod(base_hue + float(i) * 0.045, 1.0)
		_celebration_fireworks.append({
			"pos": origin,
			"prev": origin,
			"vel": Vector2(cos(a), sin(a)) * spd,
			"life": randf_range(0.68, 1.12),
			"max_life": 1.12,
			"r": randf_range(4.5, 9.0),
			"color": Color.from_hsv(h, 0.82, 1.0, 1.0),
			"twinkle": randf_range(0.0, TAU),
		})
	AudioManager.play_firework_pop()


func _get_celebration_master_alpha() -> float:
	if _celebration_dismissing:
		return clampf(1.0 - _celebration_dismiss_elapsed / 0.34, 0.0, 1.0)
	var fade_in: float = clampf(_celebration_elapsed / 0.22, 0.0, 1.0)
	var fade_out: float = clampf((_celebration_duration - _celebration_elapsed) / 0.52, 0.0, 1.0)
	return minf(fade_in, fade_out)


func _update_celebration_fish_layout() -> void:
	if _celebration_fish_rect == null:
		return
	var w: float = maxf(360.0, _viewport_size.x)
	var h: float = maxf(640.0, _viewport_size.y)
	var center := Vector2(w * 0.5, h * 0.44)
	var pop_t: float = clampf((_celebration_elapsed - 0.08) / 0.68, 0.0, 1.0)
	var sc: float = (1.0 + sin(_celebration_elapsed * 3.6) * 0.035) if pop_t >= 1.0 else _ease_out_elastic(pop_t)
	var bob_y: float = sin(_celebration_elapsed * 4.2) * 11.0
	var box_size: float = clampf(w * 0.31, 250.0, 350.0)
	_celebration_fish_rect.size = Vector2(box_size, box_size)
	_celebration_fish_rect.pivot_offset = Vector2(box_size * 0.5, box_size * 0.5)
	_celebration_fish_rect.position = center + Vector2(-box_size * 0.5, -box_size * 0.5 + bob_y)
	_celebration_fish_rect.scale = Vector2(sc, sc)
	_celebration_fish_rect.rotation = sin(_celebration_elapsed * 2.8) * 0.055
	var alpha: float = _get_celebration_master_alpha() * clampf((_celebration_elapsed - 0.06) / 0.22, 0.0, 1.0)
	_celebration_fish_rect.modulate = Color(1.0, 1.0, 1.0, alpha)
	if _celebration_fish_mat != null:
		_celebration_fish_mat.set_shader_parameter("swim_phase", _celebration_elapsed * 7.2)


func _update_prismatic_celebration(dt: float) -> void:
	if not _celebration_active:
		return
	_celebration_elapsed += dt
	if _celebration_dismissing:
		_celebration_dismiss_elapsed += dt

	# Trigger scheduled firework bursts
	for fw: Dictionary in _celebration_fw_schedule:
		if not bool(fw["fired"]) and _celebration_elapsed >= float(fw["at"]):
			fw["fired"] = true
			_spawn_celebration_firework(fw["pos"] as Vector2, float(fw["hue"]), int(fw["count"]))

	# Fire golden shockwave burst when all 9 color orbs lock into the halo at t = 0.58s
	if not _celebration_orb_lock_fired and _celebration_elapsed >= 0.58:
		_celebration_orb_lock_fired = true
		_celebration_shockwaves.append({"t": 0.0, "dur": 0.65, "max_r": 490.0, "hue": 0.14})
		_trigger_screen_shake(7.5)
		AudioManager.play_firework_pop()

	# Update shared shockwaves, firework sparks & rainbow confetti
	_update_overlay_shockwaves(_celebration_shockwaves, dt)
	_update_overlay_fw_sparks(_celebration_fireworks, dt, 0.18, 280.0)
	_update_overlay_confetti(_celebration_confetti, dt, _celebration_elapsed, _celebration_duration, 520.0, 440.0, 75.0, true)

	_update_celebration_fish_layout()
	_celebration_canvas.queue_redraw()
	_celebration_fg_canvas.queue_redraw()

	var finished: bool = (_celebration_elapsed >= _celebration_duration) or (_celebration_dismissing and _celebration_dismiss_elapsed >= 0.34)
	if finished:
		_celebration_active = false
		_celebration_dismissing = false
		_celebration_confetti.clear()
		_celebration_fireworks.clear()
		_celebration_shockwaves.clear()
		_celebration_fw_schedule.clear()
		if _celebration_canvas != null:
			_celebration_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _celebration_layer != null:
			_celebration_layer.visible = false
		if not _celebration_queue.is_empty():
			var next_sid: String = _celebration_queue.pop_front()
			_trigger_species_mastery_celebration(next_sid)


func _stop_prismatic_celebration() -> void:
	_celebration_active = false
	_celebration_dismissing = false
	_celebration_queue.clear()
	_celebration_confetti.clear()
	_celebration_fireworks.clear()
	_celebration_shockwaves.clear()
	_celebration_fw_schedule.clear()
	if _celebration_canvas != null:
		_celebration_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _celebration_layer != null:
		_celebration_layer.visible = false


func _on_celebration_back_draw() -> void:
	if not _celebration_active or _celebration_canvas == null:
		return
	var sz: Vector2 = _celebration_canvas.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		sz = _viewport_size
	var w: float = sz.x
	var h: float = sz.y
	var center := Vector2(w * 0.5, h * 0.44)
	var master_a: float = _get_celebration_master_alpha()
	if master_a <= 0.005:
		return

	# 1. Rich twilight-abyss backdrop veil so prismatic light explodes off the screen
	_celebration_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.03, 0.06, 0.14, 0.64 * master_a), true)

	# 2. Full-screen Prismatic Aurora Flash burst (0.0s..0.48s)
	if _celebration_elapsed < 0.48:
		var fp: float = clampf(_celebration_elapsed / 0.48, 0.0, 1.0)
		var fa: float = (1.0 - fp) * (1.0 - fp) * 0.72
		var aurora_c: Color = Color.from_hsv(fposmod(fp * 0.85, 1.0), 0.35, 1.0, fa)
		_celebration_canvas.draw_rect(Rect2(Vector2.ZERO, sz), aurora_c, true)

	# 3. 18 Rotating Prismatic-Gold Sunburst God-Rays radiating from hero fish center
	var ray_count: int = 18
	var ray_len: float = maxf(w, h) * 0.92
	var ray_spin: float = _celebration_elapsed * 0.42
	var ray_open: float = clampf(_celebration_elapsed / 0.36, 0.0, 1.0)
	for i: int in range(ray_count):
		var a0: float = ray_spin + (TAU / float(ray_count)) * float(i)
		var half_w: float = (TAU / float(ray_count)) * (0.24 if (i % 2 == 0) else 0.15) * ray_open
		var r_hue: float = fposmod(float(i) / float(ray_count) + _celebration_elapsed * 0.18, 1.0)
		var r_col: Color = Color(1.0, 0.92, 0.56, 0.19 * master_a) if (i % 2 == 0) else Color.from_hsv(r_hue, 0.72, 1.0, 0.16 * master_a)
		var poly := PackedVector2Array([
			center,
			center + Vector2(cos(a0 - half_w), sin(a0 - half_w)) * ray_len,
			center + Vector2(cos(a0 + half_w), sin(a0 + half_w)) * ray_len,
		])
		_celebration_canvas.draw_colored_polygon(poly, r_col)

	# 4. Counter-rotating painted VFX_VORTEX_TEX prismatic aura behind the hero fish
	if VFX_VORTEX_TEX != null:
		var pulse: float = 1.0 + sin(_celebration_elapsed * 5.2) * 0.06
		var v_scale: float = clampf(_celebration_elapsed / 0.32, 0.0, 1.0) * pulse
		var v_sz: float = 540.0 * v_scale
		var v_col1: Color = Color.from_hsv(fposmod(_celebration_elapsed * 0.32, 1.0), 0.75, 1.0, 0.46 * master_a)
		var v_col2: Color = Color.from_hsv(fposmod(_celebration_elapsed * 0.32 + 0.5, 1.0), 0.68, 1.0, 0.34 * master_a)
		_celebration_canvas.draw_set_transform(center, _celebration_elapsed * 1.15, Vector2.ONE)
		_celebration_canvas.draw_texture_rect(VFX_VORTEX_TEX, Rect2(-v_sz * 0.5, -v_sz * 0.5, v_sz, v_sz), false, v_col1)
		_celebration_canvas.draw_set_transform(center, -_celebration_elapsed * 0.85, Vector2.ONE)
		var v_sz2: float = v_sz * 0.78
		_celebration_canvas.draw_texture_rect(VFX_VORTEX_TEX, Rect2(-v_sz2 * 0.5, -v_sz2 * 0.5, v_sz2, v_sz2), false, v_col2)
		_celebration_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 5. Soft radiant golden-prismatic spotlight halo right behind the fish
	var glow_r: float = 215.0 * clampf(_celebration_elapsed / 0.28, 0.0, 1.0)
	var halo_hue: float = fposmod(_celebration_elapsed * 0.25, 1.0)
	_celebration_canvas.draw_circle(center, glow_r * 1.18, Color.from_hsv(halo_hue, 0.62, 1.0, 0.22 * master_a))
	_celebration_canvas.draw_circle(center, glow_r * 0.86, Color(1.0, 0.96, 0.78, 0.34 * master_a))
	_celebration_canvas.draw_arc(center, glow_r * 0.96, 0.0, TAU, 48, Color(1.0, 0.92, 0.50, 0.88 * master_a), 5.0, true)

	# 6. Expanding painted VFX_SHOCKWAVE_TEX rings
	_draw_overlay_shockwaves(_celebration_canvas, center, _celebration_shockwaves, master_a, _celebration_elapsed, true)


func _on_celebration_front_draw() -> void:
	if not _celebration_active or _celebration_fg_canvas == null:
		return
	var sz: Vector2 = _celebration_fg_canvas.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		sz = _viewport_size
	var w: float = sz.x
	var h: float = sz.y
	var center := Vector2(w * 0.5, h * 0.44)
	var master_a: float = _get_celebration_master_alpha()
	if master_a <= 0.005:
		return

	# 1. All 9 Color-Variant Gem Orbs spiraling inward & orbiting as a gleaming Prismatic Ring
	var orb_count: int = maxi(1, _celebration_orb_colors.size())
	var gather_p: float = clampf(_celebration_elapsed / 0.58, 0.0, 1.0)
	var gather_eased: float = 1.0 - pow(1.0 - gather_p, 3.0)
	var orbit_r: float = lerpf(560.0, 212.0, gather_eased)
	var orbit_spin: float = _celebration_elapsed * 1.35 + (1.0 - gather_eased) * 2.4
	for oi: int in range(orb_count):
		var base_a: float = orbit_spin + (TAU / float(orb_count)) * float(oi)
		var opos := center + Vector2(cos(base_a), sin(base_a)) * orbit_r
		var is_rb_orb: bool = (oi == orb_count - 1)
		var ocol: Color = Color.from_hsv(fposmod(_celebration_elapsed * 0.75, 1.0), 0.85, 1.0, 1.0) if is_rb_orb else _celebration_orb_colors[oi]
		# Luminous comet arc tail behind each orb
		var tail_a: float = base_a - (0.34 if gather_p < 1.0 else 0.22)
		var tpos := center + Vector2(cos(tail_a), sin(tail_a)) * (orbit_r + (1.0 - gather_eased) * 42.0)
		_celebration_fg_canvas.draw_line(tpos, opos, Color(ocol.r, ocol.g, ocol.b, 0.52 * master_a), 9.0, true)
		var orb_r: float = 18.0 if is_rb_orb else 14.5
		_celebration_fg_canvas.draw_circle(opos, orb_r * 1.65, Color(ocol.r, ocol.g, ocol.b, 0.28 * master_a))
		_celebration_fg_canvas.draw_circle(opos, orb_r, Color(ocol.r, ocol.g, ocol.b, 0.98 * master_a))
		_celebration_fg_canvas.draw_arc(opos, orb_r, 0.0, TAU, 20, Color(1.0, 0.98, 0.88, 0.95 * master_a), 2.8, true)
		_celebration_fg_canvas.draw_circle(opos + Vector2(-orb_r * 0.30, -orb_r * 0.30), orb_r * 0.32, Color(1.0, 1.0, 1.0, 0.85 * master_a))

	# 2. Illustrated relic_shiny.png Prismatic Master Trophy Badge crowning the top of the halo
	var crown_t: float = clampf((_celebration_elapsed - 0.18) / 0.55, 0.0, 1.0)
	if crown_t > 0.0:
		var crown_sc: float = 1.0 + pow(2.0, -9.0 * crown_t) * sin((crown_t * 10.0 - 0.75) * (TAU / 3.0)) if crown_t < 1.0 else (1.0 + sin(_celebration_elapsed * 4.5) * 0.05)
		crown_sc = maxf(0.05, crown_sc)
		var crown_pos := center + Vector2(0.0, -228.0 + sin(_celebration_elapsed * 3.8) * 5.0)
		var shiny_tex: Texture2D = _get_relic_tex("shiny")
		_celebration_fg_canvas.draw_circle(crown_pos, 58.0 * crown_sc, Color(1.0, 0.90, 0.42, 0.32 * master_a))
		if shiny_tex != null:
			var aspect: float = float(shiny_tex.get_width()) / maxf(1.0, float(shiny_tex.get_height()))
			var ih: float = 96.0 * crown_sc
			var iw: float = ih * aspect
			_celebration_fg_canvas.draw_texture_rect(shiny_tex, Rect2(crown_pos - Vector2(iw * 0.5, ih * 0.5), Vector2(iw, ih)), false, Color(1.0, 1.0, 1.0, master_a))
		else:
			_celebration_fg_canvas.draw_circle(crown_pos, 34.0 * crown_sc, Color(1.0, 0.86, 0.28, master_a))

	# 3. Firework sparks & glowing trails
	_draw_overlay_fw_sparks(_celebration_fg_canvas, _celebration_fireworks, master_a, _celebration_elapsed)

	# 4. Tumbling 3D-fluttering Rainbow Confetti Ribbons & 4-Point Diamond Sparkles
	_draw_overlay_confetti(_celebration_fg_canvas, _celebration_confetti, master_a)

	# 5. Bold Outlined Celebration Ribbon & Text Banner (Portrait-Safe Framing)
	var text_t: float = clampf((_celebration_elapsed - 0.14) / 0.36, 0.0, 1.0)
	if text_t > 0.0 and _default_font != null:
		var ta: float = text_t * master_a
		var slide_off: float = (1.0 - (1.0 - pow(1.0 - text_t, 3.0))) * 38.0
		var box_w: float = minf(w - 70.0, 820.0)
		var left_x: float = (w - box_w) * 0.5

		# Top shimmer ribbon pill: ★ PRISMATIC MASTER! ★
		var top_y: float = center.y - 318.0 - slide_off
		var pill_top := Rect2(Vector2((w - minf(w - 90.0, 620.0)) * 0.5, top_y - 46.0), Vector2(minf(w - 90.0, 620.0), 66.0))
		var shimmer_hue: float = fposmod(_celebration_elapsed * 0.45, 1.0)
		var border_rb: Color = Color.from_hsv(shimmer_hue, 0.72, 1.0, ta)
		_draw_celebration_pill(_celebration_fg_canvas, pill_top, Color(0.14, 0.07, 0.24, 0.90 * ta), border_rb, 4.0)
		_draw_celebration_text(_celebration_fg_canvas, Vector2(left_x, top_y), "★ PRISMATIC MASTER! ★", box_w, 36, Color(1.0, 0.93, 0.46, ta), Color(0.18, 0.04, 0.14, ta))

		# Species headline below hero fish halo
		var title_y: float = center.y + 300.0 + slide_off
		_draw_celebration_text(_celebration_fg_canvas, Vector2(left_x, title_y), _celebration_species_name.to_upper(), box_w, 52, Color(1.0, 0.99, 0.96, ta), Color(0.08, 0.06, 0.18, ta))

		# Glowing completion badge pill: 9 / 9 COLORS COMPLETE!
		var sub_y: float = title_y + 62.0
		var sub_w: float = minf(w - 100.0, 600.0)
		var pill_sub := Rect2(Vector2((w - sub_w) * 0.5, sub_y - 38.0), Vector2(sub_w, 56.0))
		var sub_bg := Color(0.10, 0.34, 0.44, 0.92 * ta)
		_draw_celebration_pill(_celebration_fg_canvas, pill_sub, sub_bg, Color(1.0, 0.88, 0.38, ta), 3.5)
		_draw_celebration_text(_celebration_fg_canvas, Vector2(left_x, sub_y), "★ 9 / 9 COLORS COMPLETE! ★", box_w, 28, Color(0.98, 0.98, 0.86, ta), Color(0.04, 0.14, 0.20, ta))

		# Subtle tap-to-continue cue once dismissable
		if _celebration_elapsed >= 1.15 and not _celebration_dismissing:
			var hint_a: float = clampf((_celebration_elapsed - 1.15) / 0.35, 0.0, 1.0) * master_a * (0.68 + 0.28 * sin(_celebration_elapsed * 4.0))
			_draw_celebration_text(_celebration_fg_canvas, Vector2(left_x, sub_y + 72.0), "Tap anywhere to continue", box_w, 22, Color(0.92, 0.96, 1.0, hint_a), Color(0.04, 0.08, 0.16, hint_a))


func _draw_celebration_pill(canvas: Control, rect: Rect2, fill: Color, border: Color, border_w: float) -> void:
	var r: float = rect.size.y * 0.5
	var p_left := Vector2(rect.position.x + r, rect.position.y + r)
	var p_right := Vector2(rect.position.x + rect.size.x - r, rect.position.y + r)
	var inner_rect := Rect2(Vector2(p_left.x, rect.position.y), Vector2(maxf(0.0, p_right.x - p_left.x), rect.size.y))
	canvas.draw_rect(inner_rect, fill, true)
	canvas.draw_circle(p_left, r, fill)
	canvas.draw_circle(p_right, r, fill)
	canvas.draw_line(Vector2(p_left.x, rect.position.y), Vector2(p_right.x, rect.position.y), border, border_w, true)
	canvas.draw_line(Vector2(p_left.x, rect.position.y + rect.size.y), Vector2(p_right.x, rect.position.y + rect.size.y), border, border_w, true)
	canvas.draw_arc(p_left, r, PI * 0.5, PI * 1.5, 20, border, border_w, true)
	canvas.draw_arc(p_right, r, -PI * 0.5, PI * 0.5, 20, border, border_w, true)


func _draw_celebration_text(canvas: Control, pos: Vector2, text: String, width: float, font_size: int, color: Color, outline: Color) -> void:
	if _default_font == null:
		return
	canvas.draw_string_outline(_default_font, pos + Vector2(0.0, 3.0), text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, 10, Color(0.02, 0.03, 0.08, outline.a * 0.72))
	canvas.draw_string_outline(_default_font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, 8, outline)
	canvas.draw_string(_default_font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)


func _ease_out_elastic(t: float) -> float:
	if t <= 0.0:
		return 0.04
	if t >= 1.0:
		return 1.0
	return maxf(0.04, 1.0 + pow(2.0, -9.0 * t) * sin((t * 10.0 - 0.75) * (TAU / 3.0)))


func _is_overlay_tap(event: InputEvent) -> bool:
	if event is InputEventScreenTouch and event.pressed:
		return true
	return event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT


func _update_overlay_shockwaves(arr: Array[Dictionary], dt: float) -> void:
	for si: int in range(arr.size() - 1, -1, -1):
		var sw: Dictionary = arr[si]
		var nt: float = float(sw["t"]) + dt
		if nt >= float(sw["dur"]):
			arr.remove_at(si)
		else:
			sw["t"] = nt


func _draw_overlay_shockwaves(canvas: Control, center: Vector2, arr: Array[Dictionary], master_a: float, elapsed: float, hue_mode: bool = false) -> void:
	for sw: Dictionary in arr:
		var st: float = float(sw["t"])
		if st < 0.0:
			continue
		var p: float = clampf(st / maxf(0.05, float(sw["dur"])), 0.0, 1.0)
		var rad: float = lerpf(38.0, float(sw["max_r"]), 1.0 - pow(1.0 - p, 2.4))
		var sa: float = (1.0 - p) * (1.0 - p) * 0.88 * master_a
		var scol: Color
		if hue_mode:
			scol = Color.from_hsv(fposmod(float(sw.get("hue", 0.1)) + p * 0.35, 1.0), 0.76, 1.0, sa)
		elif bool(sw.get("rainbow", false)):
			scol = Color.from_hsv(fposmod(elapsed * 0.7 + p * 0.4, 1.0), 0.80, 1.0, sa)
		else:
			var bc: Color = sw.get("color", sw.get("col", Color.WHITE)) as Color
			scol = Color(bc.r, bc.g, bc.b, sa)
		if VFX_SHOCKWAVE_TEX != null:
			canvas.draw_texture_rect(VFX_SHOCKWAVE_TEX, Rect2(center - Vector2(rad, rad), Vector2(rad * 2.0, rad * 2.0)), false, scol)
		else:
			canvas.draw_arc(center, rad, 0.0, TAU, 48, scol, 8.0 * (1.0 - p), true)


func _update_overlay_fw_sparks(arr: Array[Dictionary], dt: float, drag: float = 0.18, grav: float = 280.0) -> void:
	var drag_f: float = pow(drag, dt)
	for fi: int in range(arr.size() - 1, -1, -1):
		var spk: Dictionary = arr[fi]
		var life: float = float(spk["life"]) - dt
		if life <= 0.0:
			arr.remove_at(fi)
		else:
			spk["life"] = life
			var pos: Vector2 = spk["pos"] as Vector2
			var vel: Vector2 = spk["vel"] as Vector2
			spk["prev"] = pos
			vel *= drag_f
			vel.y += grav * dt
			spk["pos"] = pos + vel * dt
			spk["vel"] = vel


func _draw_overlay_fw_sparks(canvas: Control, arr: Array[Dictionary], master_a: float, elapsed: float) -> void:
	for spk: Dictionary in arr:
		var frac: float = clampf(float(spk["life"]) / maxf(0.1, float(spk["max_life"])), 0.0, 1.0)
		var col: Color = spk["color"] as Color
		var pa: float = frac * (0.72 + 0.28 * sin(elapsed * 26.0 + float(spk["twinkle"]))) * master_a
		var p_now: Vector2 = spk["pos"] as Vector2
		var p_prev: Vector2 = spk["prev"] as Vector2
		var r: float = float(spk["r"]) * (0.45 + 0.55 * frac)
		canvas.draw_line(p_prev, p_now, Color(col.r, col.g, col.b, pa * 0.72), r * 1.1, true)
		canvas.draw_circle(p_now, r * 1.45, Color(col.r, col.g, col.b, pa * 0.30))
		canvas.draw_circle(p_now, r * 0.76, Color(1.0, 0.99, 0.95, pa))


func _update_overlay_confetti(arr: Array[Dictionary], dt: float, elapsed: float, max_dur: float, grav: float, max_vy: float, sway_amp: float, wrap_top: bool) -> void:
	var w: float = maxf(360.0, _viewport_size.x)
	var h: float = maxf(640.0, _viewport_size.y)
	var x_drag: float = pow(0.32, dt)
	var can_wrap: bool = wrap_top and (elapsed < max_dur - 1.0)
	for c: Dictionary in arr:
		var pos: Vector2 = c["pos"] as Vector2
		var vel: Vector2 = c["vel"] as Vector2
		vel.x *= x_drag
		vel.y = minf(vel.y + grav * dt, max_vy)
		var sway: float = sin(elapsed * 4.6 + float(c.get("sway", 0.0))) * sway_amp
		pos += Vector2(vel.x + sway, vel.y) * dt
		if can_wrap and pos.y > h + 60.0:
			pos.y = randf_range(-120.0, -20.0)
			pos.x = randf_range(28.0, w - 28.0)
			vel.y = randf_range(160.0, 340.0)
		c["pos"] = pos
		c["vel"] = vel
		c["rot"] = float(c["rot"]) + float(c["vrot"]) * dt
		c["flip"] = float(c["flip"]) + float(c["vflip"]) * dt


func _draw_overlay_confetti(canvas: Control, arr: Array[Dictionary], master_a: float) -> void:
	for c: Dictionary in arr:
		var pos: Vector2 = c["pos"] as Vector2
		var col: Color = c["color"] as Color
		col.a = 0.95 * master_a
		if bool(c["is_star"]):
			var sr: float = float(c["w"]) * 0.56 * (0.75 + 0.25 * sin(float(c["flip"])))
			var st := PackedVector2Array([
				pos + Vector2(0.0, -sr), pos + Vector2(sr * 0.28, -sr * 0.28),
				pos + Vector2(sr, 0.0), pos + Vector2(sr * 0.28, sr * 0.28),
				pos + Vector2(0.0, sr), pos + Vector2(-sr * 0.28, sr * 0.28),
				pos + Vector2(-sr, 0.0), pos + Vector2(-sr * 0.28, -sr * 0.28),
			])
			canvas.draw_colored_polygon(st, col)
		else:
			var rw: float = float(c["w"]) * 0.5
			var rh: float = float(c["h"]) * 0.5 * maxf(0.18, absf(cos(float(c["flip"]))))
			var rot: float = float(c["rot"])
			var ca: float = cos(rot)
			var sa: float = sin(rot)
			var pts := PackedVector2Array([
				pos + Vector2(-rw * ca + rh * sa, -rw * sa - rh * ca),
				pos + Vector2(rw * ca + rh * sa, rw * sa - rh * ca),
				pos + Vector2(rw * ca - rh * sa, rw * sa + rh * ca),
				pos + Vector2(-rw * ca - rh * sa, -rw * sa + rh * ca),
			])
			canvas.draw_colored_polygon(pts, col)


# ==============================================================================
# EGG HATCH RARITY CELEBRATION OVERLAY (COLOR-MATCHED FLASH & EPIC REVEAL)
# ==============================================================================

func _build_egg_hatch_overlay() -> void:
	_hatch_layer = CanvasLayer.new()
	_hatch_layer.name = "EggHatchCelebrationLayer"
	_hatch_layer.layer = 31
	_hatch_layer.visible = false
	add_child(_hatch_layer)

	_hatch_canvas = Control.new()
	_hatch_canvas.name = "HatchBackCanvas"
	_hatch_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hatch_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hatch_canvas.draw.connect(_on_hatch_back_draw)
	_hatch_canvas.gui_input.connect(_on_hatch_gui_input)
	_hatch_layer.add_child(_hatch_canvas)

	_hatch_baby_rects.clear()
	_hatch_baby_mats.clear()
	for i: int in range(2):
		var rect := TextureRect.new()
		rect.name = "HatchBabyRect%d" % i
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.size = Vector2(300.0, 300.0)
		rect.pivot_offset = Vector2(150.0, 150.0)
		rect.visible = false
		var mat := ShaderMaterial.new()
		mat.shader = CREATURE_SWIM_SHADER
		mat.set_shader_parameter("anim_mode", 0)
		mat.set_shader_parameter("wave_amp", 0.036)
		rect.material = mat
		_hatch_canvas.add_child(rect)
		_hatch_baby_rects.append(rect)
		_hatch_baby_mats.append(mat)

	_hatch_fg_canvas = Control.new()
	_hatch_fg_canvas.name = "HatchFrontCanvas"
	_hatch_fg_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hatch_fg_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hatch_fg_canvas.draw.connect(_on_hatch_front_draw)
	_hatch_canvas.add_child(_hatch_fg_canvas)


func _get_variant_rarity_tier(variant_id: String, is_shiny: bool) -> int:
	if is_shiny or variant_id == "rainbow":
		return 4
	var v: Dictionary = GameState.get_fish_color_variant(variant_id)
	var r: String = str(v.get("rarity", "Common"))
	match r:
		"Epic":
			return 3
		"Rare":
			return 2
		"Uncommon":
			return 1
		_:
			return 0


func _get_variant_flash_color(variant_id: String, is_shiny: bool, t: float = 0.0) -> Color:
	if is_shiny or variant_id == "rainbow":
		return Color.from_hsv(fposmod(t * 0.72, 1.0), 0.84, 1.0, 1.0)
	var v: Dictionary = GameState.get_fish_color_variant(variant_id)
	var base: Color = v.get("badge_color", Color(0.95, 0.85, 0.50, 1.0)) as Color
	return base.lightened(0.22)


func _apply_variant_to_hatch_mat(mat: ShaderMaterial, variant_id: String, is_shiny: bool) -> void:
	if mat == null:
		return
	if is_shiny or variant_id == "rainbow":
		mat.set_shader_parameter("rainbow_mode", 1.0)
		mat.set_shader_parameter("hue_shift", 0.0)
		mat.set_shader_parameter("sat_mult", 1.0)
		mat.set_shader_parameter("val_mult", 1.0)
		mat.set_shader_parameter("accent_tint", Vector3.ONE)
	else:
		var v: Dictionary = GameState.get_fish_color_variant(variant_id)
		mat.set_shader_parameter("rainbow_mode", 0.0)
		mat.set_shader_parameter("hue_shift", float(v.get("hue_shift", 0.0)))
		mat.set_shader_parameter("sat_mult", float(v.get("sat_mult", 1.0)))
		mat.set_shader_parameter("val_mult", float(v.get("val_mult", 1.0)))
		mat.set_shader_parameter("accent_tint", v.get("accent", Vector3.ONE))


func _start_egg_hatch_celebration(babies: Array[Dictionary]) -> void:
	if babies.is_empty():
		return
	if _hatch_layer == null:
		_build_egg_hatch_overlay()

	_hatch_babies = babies.duplicate(true)
	_hatch_active = true
	_hatch_elapsed = 0.0
	_hatch_cracked = false
	_hatch_dismissing = false
	_hatch_dismiss_elapsed = 0.0
	_hatch_max_tier = 0
	_hatch_is_rainbow = false

	var best_idx: int = 0
	for i: int in range(_hatch_babies.size()):
		var b: Dictionary = _hatch_babies[i]
		var vid: String = str(b.get("color_variant", "classic"))
		var sh: bool = bool(b.get("is_shiny", false)) or vid == "rainbow"
		var tier: int = _get_variant_rarity_tier(vid, sh)
		if tier > _hatch_max_tier:
			_hatch_max_tier = tier
			best_idx = i
		if sh:
			_hatch_is_rainbow = true

	var best_b: Dictionary = _hatch_babies[best_idx]
	_hatch_primary_color = _get_variant_flash_color(str(best_b.get("color_variant", "classic")), bool(best_b.get("is_shiny", false)), 0.0)
	if _hatch_babies.size() >= 2:
		var other_b: Dictionary = _hatch_babies[1 - best_idx]
		_hatch_secondary_color = _get_variant_flash_color(str(other_b.get("color_variant", "classic")), bool(other_b.get("is_shiny", false)), 0.45)
	else:
		_hatch_secondary_color = _hatch_primary_color.lightened(0.28)

	_hatch_crack_time = 0.88 if _hatch_max_tier >= 2 else 0.62
	_hatch_duration = 4.1 if _hatch_max_tier >= 3 else (3.7 if _hatch_max_tier == 2 else 3.1)

	_hatch_shards.clear()
	_hatch_sparks.clear()
	_hatch_shockwaves.clear()
	_hatch_fw_schedule.clear()
	_hatch_fw_sparks.clear()

	# Bind hatched baby sprites & exact color variant shaders (hidden until egg shatters)
	for idx: int in range(_hatch_baby_rects.size()):
		var rect: TextureRect = _hatch_baby_rects[idx]
		var mat: ShaderMaterial = _hatch_baby_mats[idx]
		if idx < _hatch_babies.size():
			var b: Dictionary = _hatch_babies[idx]
			var sp: FishSpecies = GameState.get_species(str(b.get("species_id", "guppy")))
			var vid: String = str(b.get("color_variant", "classic"))
			var sh: bool = bool(b.get("is_shiny", false)) or vid == "rainbow"
			rect.texture = sp.custom_texture if sp != null else null
			_apply_variant_to_hatch_mat(mat, vid, sh)
			rect.visible = false
		else:
			rect.texture = null
			rect.visible = false

	_water_touch_down = false
	_water_touch_dragged = false
	_water_touch_fish = null
	_hatch_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_hatch_layer.visible = true
	AudioManager.play_egg_wobble_buildup(_hatch_max_tier)
	_hatch_canvas.queue_redraw()
	_hatch_fg_canvas.queue_redraw()


func _trigger_egg_shatter_burst() -> void:
	_hatch_cracked = true
	var w: float = maxf(360.0, _viewport_size.x)
	var h: float = maxf(640.0, _viewport_size.y)
	var center := Vector2(w * 0.5, h * 0.45)

	AudioManager.play_egg_hatch_reveal(_hatch_max_tier)
	var shake_mag: float = 16.0 if _hatch_max_tier >= 4 else (14.0 if _hatch_max_tier == 3 else (10.5 if _hatch_max_tier == 2 else (7.0 if _hatch_max_tier == 1 else 4.5)))
	_trigger_screen_shake(shake_mag)

	# 1. Painted color-matched shockwaves blasting straight out of the egg!
	var main_col: Color = _hatch_primary_color
	_hatch_shockwaves.append({"t": 0.0, "dur": 0.68, "max_r": 580.0 if _hatch_max_tier >= 2 else 390.0, "color": main_col, "rainbow": _hatch_is_rainbow})
	if _hatch_max_tier >= 2:
		_hatch_shockwaves.append({"t": -0.14, "dur": 0.82, "max_r": 720.0, "color": _hatch_secondary_color, "rainbow": _hatch_is_rainbow})

	# 2. 12 spinning eggshell fragments shattering outward
	for si: int in range(12):
		var a: float = (TAU / 12.0) * float(si) + randf_range(-0.22, 0.22)
		var spd: float = randf_range(340.0, 740.0) * (1.18 if _hatch_max_tier >= 2 else 0.92)
		var sz_s: float = randf_range(16.0, 30.0)
		_hatch_shards.append({
			"pos": center + Vector2(cos(a), sin(a)) * randf_range(12.0, 44.0),
			"vel": Vector2(cos(a) * spd, sin(a) * spd - randf_range(180.0, 390.0)),
			"rot": randf_range(0.0, TAU),
			"vrot": randf_range(-11.0, 11.0),
			"size": sz_s,
			"life": randf_range(0.95, 1.45),
			"max_life": 1.45,
			"tint": Color(1.0, 0.95, 0.86, 1.0).lerp(main_col, 0.22 if _hatch_max_tier >= 2 else 0.06),
		})

	# 3. Color-matched burst sparks & fluttering ribbons scaled by rarity tier
	var spark_count: int = 92 if _hatch_max_tier >= 4 else (76 if _hatch_max_tier == 3 else (60 if _hatch_max_tier == 2 else (40 if _hatch_max_tier == 1 else 26)))
	for i: int in range(spark_count):
		var a: float = randf_range(0.0, TAU)
		var spd: float = randf_range(220.0, 880.0 if _hatch_max_tier >= 2 else 540.0)
		var p_col: Color
		if _hatch_is_rainbow:
			p_col = Color.from_hsv(fposmod(float(i) * 0.11, 1.0), 0.86, 1.0, 1.0)
		elif i % 4 == 0:
			p_col = Color(1.0, 0.95, 0.62, 1.0)
		elif i % 3 == 0:
			p_col = _hatch_secondary_color
		else:
			p_col = main_col
		_hatch_sparks.append({
			"pos": center + Vector2(cos(a), sin(a)) * randf_range(8.0, 48.0),
			"vel": Vector2(cos(a) * spd, sin(a) * spd - randf_range(140.0, 420.0)),
			"w": randf_range(10.0, 20.0),
			"h": randf_range(6.0, 12.0),
			"rot": randf_range(0.0, TAU),
			"vrot": randf_range(-9.0, 9.0),
			"flip": randf_range(0.0, TAU),
			"vflip": randf_range(6.5, 13.0),
			"sway": randf_range(0.0, TAU),
			"color": p_col,
			"is_star": (i % 3 == 0),
		})

	# 4. Staggered color-matched fireworks for Rare (1), Epic (2), and Mythic (3)!
	if _hatch_max_tier >= 2:
		_hatch_fw_schedule.append({"at": _hatch_crack_time + 0.12, "pos": Vector2(w * 0.50, h * 0.24), "col": main_col, "fired": false, "count": 20})
	if _hatch_max_tier >= 3:
		_hatch_fw_schedule.append({"at": _hatch_crack_time + 0.48, "pos": Vector2(w * 0.22, h * 0.34), "col": _hatch_secondary_color, "fired": false, "count": 18})
	if _hatch_max_tier >= 4:
		_hatch_fw_schedule.append({"at": _hatch_crack_time + 0.82, "pos": Vector2(w * 0.78, h * 0.32), "col": main_col, "fired": false, "count": 22})

	for idx: int in range(_hatch_babies.size()):
		if idx < _hatch_baby_rects.size() and _hatch_baby_rects[idx].texture != null:
			_hatch_baby_rects[idx].visible = true
	_update_hatch_babies_layout()


func _spawn_hatch_firework(origin: Vector2, base_col: Color, count: int) -> void:
	_hatch_shockwaves.append({"t": 0.0, "dur": 0.52, "max_r": 250.0, "color": base_col, "rainbow": _hatch_is_rainbow})
	for i: int in range(count):
		var a: float = (TAU / float(maxi(1, count))) * float(i) + randf_range(-0.14, 0.14)
		var spd: float = randf_range(200.0, 440.0) * (1.0 if (i % 2 == 0) else 0.58)
		var c: Color = Color.from_hsv(fposmod(float(i) * 0.08, 1.0), 0.84, 1.0, 1.0) if _hatch_is_rainbow else base_col.lerp(Color(1.0, 0.96, 0.78, 1.0), float(i % 3) * 0.22)
		_hatch_fw_sparks.append({
			"pos": origin,
			"prev": origin,
			"vel": Vector2(cos(a), sin(a)) * spd,
			"life": randf_range(0.62, 1.04),
			"max_life": 1.04,
			"r": randf_range(4.5, 8.5),
			"color": c,
			"twinkle": randf_range(0.0, TAU),
		})
	AudioManager.play_firework_pop()


func _get_hatch_master_alpha() -> float:
	if _hatch_dismissing:
		return clampf(1.0 - _hatch_dismiss_elapsed / 0.30, 0.0, 1.0)
	var fade_in: float = clampf(_hatch_elapsed / 0.18, 0.0, 1.0)
	var fade_out: float = clampf((_hatch_duration - _hatch_elapsed) / 0.48, 0.0, 1.0)
	return minf(fade_in, fade_out)


func _on_hatch_gui_input(event: InputEvent) -> void:
	if not _hatch_active or _hatch_dismissing:
		return
	if _is_overlay_tap(event) and _hatch_cracked and (_hatch_elapsed - _hatch_crack_time) >= 0.72:
		_hatch_dismissing = true
		_hatch_dismiss_elapsed = 0.0
		AudioManager.play_ui_tap()
		get_viewport().set_input_as_handled()


func _update_hatch_babies_layout() -> void:
	if not _hatch_cracked:
		return
	var w: float = maxf(360.0, _viewport_size.x)
	var h: float = maxf(640.0, _viewport_size.y)
	var center := Vector2(w * 0.5, h * 0.45)
	var post_t: float = maxf(0.0, _hatch_elapsed - _hatch_crack_time)
	var pop_p: float = clampf(post_t / 0.58, 0.0, 1.0)
	var sc: float = 0.05
	if pop_p >= 1.0:
		sc = 1.0 + sin(post_t * 3.8) * 0.035
	elif pop_p > 0.0:
		sc = maxf(0.05, 1.0 + pow(2.0, -9.0 * pop_p) * sin((pop_p * 10.0 - 0.75) * (TAU / 3.0)))
	var master_a: float = _get_hatch_master_alpha() * clampf(post_t / 0.12, 0.0, 1.0)
	var twin: bool = _hatch_babies.size() >= 2
	var box_size: float = clampf(w * (0.24 if twin else 0.30), 210.0, 320.0)

	for idx: int in range(mini(_hatch_babies.size(), _hatch_baby_rects.size())):
		var rect: TextureRect = _hatch_baby_rects[idx]
		var mat: ShaderMaterial = _hatch_baby_mats[idx]
		var offset_x: float = 0.0
		if twin:
			var spread: float = minf(w * 0.21, 215.0) * clampf(post_t / 0.24, 0.0, 1.0)
			offset_x = -spread if idx == 0 else spread
		var bob_y: float = sin(post_t * 4.4 + float(idx) * 1.6) * 10.0
		rect.size = Vector2(box_size, box_size)
		rect.pivot_offset = Vector2(box_size * 0.5, box_size * 0.5)
		rect.position = center + Vector2(offset_x - box_size * 0.5, -box_size * 0.5 + bob_y)
		rect.scale = Vector2(sc, sc)
		rect.rotation = sin(post_t * 3.0 + float(idx) * 1.4) * 0.06
		rect.modulate = Color(1.0, 1.0, 1.0, master_a)
		if mat != null:
			mat.set_shader_parameter("swim_phase", _hatch_elapsed * 7.6 + float(idx) * 2.1)


func _update_egg_hatch_celebration(dt: float) -> void:
	if not _hatch_active:
		return
	_hatch_elapsed += dt
	if _hatch_dismissing:
		_hatch_dismiss_elapsed += dt

	if not _hatch_cracked and _hatch_elapsed >= _hatch_crack_time:
		_trigger_egg_shatter_burst()

	if _hatch_cracked:
		for fw: Dictionary in _hatch_fw_schedule:
			if not bool(fw["fired"]) and _hatch_elapsed >= float(fw["at"]):
				fw["fired"] = true
				_spawn_hatch_firework(fw["pos"] as Vector2, fw["col"] as Color, int(fw["count"]))

		_update_overlay_shockwaves(_hatch_shockwaves, dt)

		for hi: int in range(_hatch_shards.size() - 1, -1, -1):
			var sh: Dictionary = _hatch_shards[hi]
			var life: float = float(sh["life"]) - dt
			if life <= 0.0:
				_hatch_shards.remove_at(hi)
			else:
				sh["life"] = life
				var vel: Vector2 = sh["vel"] as Vector2
				vel.y += 980.0 * dt
				sh["vel"] = vel
				sh["pos"] = (sh["pos"] as Vector2) + vel * dt
				sh["rot"] = float(sh["rot"]) + float(sh["vrot"]) * dt

		_update_overlay_fw_sparks(_hatch_fw_sparks, dt, 0.20, 270.0)
		_update_overlay_confetti(_hatch_sparks, dt, _hatch_elapsed, _hatch_duration, 490.0, 410.0, 65.0, false)

		_update_hatch_babies_layout()

	_hatch_canvas.queue_redraw()
	_hatch_fg_canvas.queue_redraw()

	var finished: bool = (_hatch_elapsed >= _hatch_duration) or (_hatch_dismissing and _hatch_dismiss_elapsed >= 0.30)
	if finished:
		_stop_egg_hatch_celebration()
		if not _celebration_active and not _celebration_queue.is_empty():
			var next_sid: String = _celebration_queue.pop_front()
			_trigger_species_mastery_celebration(next_sid)


func _stop_egg_hatch_celebration() -> void:
	_hatch_active = false
	_hatch_cracked = false
	_hatch_dismissing = false
	_hatch_babies.clear()
	_hatch_shards.clear()
	_hatch_sparks.clear()
	_hatch_shockwaves.clear()
	_hatch_fw_schedule.clear()
	_hatch_fw_sparks.clear()
	for rect: TextureRect in _hatch_baby_rects:
		if is_instance_valid(rect):
			rect.visible = false
	if _hatch_canvas != null:
		_hatch_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _hatch_layer != null:
		_hatch_layer.visible = false


func _on_hatch_back_draw() -> void:
	if not _hatch_active or _hatch_canvas == null:
		return
	var sz: Vector2 = _hatch_canvas.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		sz = _viewport_size
	var w: float = sz.x
	var h: float = sz.y
	var center := Vector2(w * 0.5, h * 0.45)
	var master_a: float = _get_hatch_master_alpha()
	if master_a <= 0.005:
		return

	var flash_col: Color = Color.from_hsv(fposmod(_hatch_elapsed * 0.72, 1.0), 0.84, 1.0, 1.0) if _hatch_is_rainbow else _hatch_primary_color

	# 1. Atmospheric backdrop veil (deeper for Rare/Epic/Mythic so the skin color flash pops!)
	var veil_a: float = (0.64 if _hatch_max_tier >= 2 else 0.48) * master_a
	_hatch_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.03, 0.05, 0.12, veil_a), true)

	if not _hatch_cracked:
		# ACT 1: Wobbling Egg charging with color-matched light from inside!
		var p: float = clampf(_hatch_elapsed / maxf(0.1, _hatch_crack_time), 0.0, 1.0)
		var pulse_col: Color = flash_col
		if _hatch_babies.size() >= 2 and not _hatch_is_rainbow:
			pulse_col = _hatch_primary_color.lerp(_hatch_secondary_color, 0.5 + 0.5 * sin(_hatch_elapsed * 10.0))

		# Rising energy beams leaking out of the egg before shatter (dramatic for Rare+!)
		if _hatch_max_tier >= 1:
			var beam_count: int = 12 if _hatch_max_tier >= 3 else (8 if _hatch_max_tier == 2 else 6)
			var beam_len: float = lerpf(80.0, maxf(w, h) * (0.68 if _hatch_max_tier >= 2 else 0.36), p * p)
			var spin: float = _hatch_elapsed * (1.2 if _hatch_max_tier >= 2 else 0.5)
			for i: int in range(beam_count):
				var ba: float = spin + (TAU / float(beam_count)) * float(i)
				var bw: float = lerpf(0.03, 0.14 if _hatch_max_tier >= 2 else 0.08, p)
				var bcol: Color = Color.from_hsv(fposmod(float(i) / float(beam_count) + _hatch_elapsed * 0.6, 1.0), 0.80, 1.0, p * 0.36 * master_a) if _hatch_is_rainbow else Color(pulse_col.r, pulse_col.g, pulse_col.b, p * (0.36 if _hatch_max_tier >= 2 else 0.22) * master_a)
				var poly := PackedVector2Array([
					center,
					center + Vector2(cos(ba - bw), sin(ba - bw)) * beam_len,
					center + Vector2(cos(ba + bw), sin(ba + bw)) * beam_len,
				])
				_hatch_canvas.draw_colored_polygon(poly, bcol)

		# Glowing color-matched aura swelling right behind the egg
		var aura_r: float = lerpf(95.0, 270.0 if _hatch_max_tier >= 2 else 180.0, p * p)
		_hatch_canvas.draw_circle(center, aura_r * 1.25, Color(pulse_col.r, pulse_col.g, pulse_col.b, (0.14 + 0.34 * p) * master_a))
		_hatch_canvas.draw_circle(center, aura_r * 0.72, Color(1.0, 0.98, 0.92, (0.12 + 0.36 * p * p) * master_a))

		# Swirling inward energy motes for Rare/Epic/Mythic buildup
		if _hatch_max_tier >= 2:
			for mi: int in range(12):
				var mp: float = fposmod(p * 1.6 + float(mi) * 0.083, 1.0)
				var ma: float = float(mi) * 0.52 + _hatch_elapsed * 4.5
				var mr: float = lerpf(320.0, 26.0, mp)
				var mpos := center + Vector2(cos(ma), sin(ma)) * mr
				var mcol: Color = Color.from_hsv(fposmod(float(mi) * 0.1 + _hatch_elapsed, 1.0), 0.85, 1.0, (1.0 - mp) * 0.9 * master_a) if _hatch_is_rainbow else Color(pulse_col.r, pulse_col.g, pulse_col.b, (1.0 - mp) * 0.9 * master_a)
				_hatch_canvas.draw_circle(mpos, lerpf(9.0, 3.5, mp), mcol)

		# Big illustrated decor_breeding_egg wobbling with rising anticipation
		var freq: float = lerpf(14.0, 38.0 if _hatch_max_tier >= 2 else 26.0, p)
		var wob_rot: float = sin(_hatch_elapsed * freq) * lerpf(0.08, 0.28 if _hatch_max_tier >= 2 else 0.18, p)
		var hop_y: float = -absf(sin(_hatch_elapsed * freq * 0.5)) * lerpf(6.0, 24.0, p)
		var squash_x: float = 1.0 + sin(_hatch_elapsed * freq) * 0.06 * p + p * 0.08
		var squash_y: float = 1.0 - sin(_hatch_elapsed * freq) * 0.05 * p + p * 0.08
		var egg_pos := center + Vector2(sin(_hatch_elapsed * freq * 1.2) * 8.0 * p, hop_y)
		var egg_tex: Texture2D = _get_decor_tex("decor_breeding_egg")
		var egg_tint: Color = Color.WHITE.lerp(pulse_col.lightened(0.45), p * (0.62 if _hatch_max_tier >= 2 else 0.28))
		egg_tint.a = master_a

		_hatch_canvas.draw_set_transform(egg_pos, wob_rot, Vector2(squash_x, squash_y))
		if egg_tex != null:
			var asp: float = float(egg_tex.get_width()) / maxf(1.0, float(egg_tex.get_height()))
			var eh: float = 250.0
			var ew: float = eh * asp
			_hatch_canvas.draw_texture_rect(egg_tex, Rect2(Vector2(-ew * 0.5, -eh * 0.5), Vector2(ew, eh)), false, egg_tint)
		else:
			_hatch_canvas.draw_circle(Vector2.ZERO, 92.0, egg_tint)

		# Glowing jagged crack fissures tearing across the egg in the skin's exact color!
		if p >= 0.25:
			var cp: float = clampf((p - 0.25) / 0.75, 0.0, 1.0)
			var crack_c := Color(pulse_col.r, pulse_col.g, pulse_col.b, cp * master_a)
			var core_c := Color(1.0, 0.99, 0.94, cp * master_a)
			var pts1 := PackedVector2Array([
				Vector2(-46.0 * cp, -22.0), Vector2(-18.0 * cp, -6.0), Vector2(4.0, -24.0 * cp),
				Vector2(22.0 * cp, 4.0), Vector2(52.0 * cp, -12.0),
			])
			_hatch_canvas.draw_polyline(pts1, crack_c, 11.0 * cp + 2.0, true)
			_hatch_canvas.draw_polyline(pts1, core_c, 4.5 * cp + 1.0, true)
			if _hatch_max_tier >= 2 and p >= 0.52:
				var cp2: float = clampf((p - 0.52) / 0.48, 0.0, 1.0)
				var pts2 := PackedVector2Array([
					Vector2(-26.0 * cp2, 36.0 * cp2), Vector2(-2.0, 10.0), Vector2(28.0 * cp2, 42.0 * cp2),
				])
				_hatch_canvas.draw_polyline(pts2, crack_c, 10.0 * cp2 + 2.0, true)
				_hatch_canvas.draw_polyline(pts2, core_c, 4.0 * cp2 + 1.0, true)
		_hatch_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	# ACT 2: POST-SHATTER COLOR-MATCHED EXPLOSION & REVEAL BACKDROP!
	var post_t: float = maxf(0.0, _hatch_elapsed - _hatch_crack_time)

	# 2a. Rotating color-matched sunburst god-rays
	var ray_count: int = 18 if _hatch_max_tier >= 4 else (16 if _hatch_max_tier == 3 else (14 if _hatch_max_tier == 2 else 10))
	var ray_len: float = maxf(w, h) * (0.90 if _hatch_max_tier >= 2 else 0.58)
	var ray_open: float = clampf(post_t / 0.24, 0.0, 1.0)
	var ray_spin: float = post_t * (0.50 if _hatch_max_tier >= 2 else 0.26)
	for i: int in range(ray_count):
		var a0: float = ray_spin + (TAU / float(ray_count)) * float(i)
		var hw: float = (TAU / float(ray_count)) * (0.24 if (i % 2 == 0) else 0.14) * ray_open
		var rcol: Color
		if _hatch_is_rainbow:
			rcol = Color.from_hsv(fposmod(float(i) / float(ray_count) + post_t * 0.22, 1.0), 0.76, 1.0, 0.20 * master_a)
		else:
			var base_r: Color = flash_col if (i % 2 == 0) else _hatch_secondary_color
			rcol = Color(base_r.r, base_r.g, base_r.b, (0.22 if _hatch_max_tier >= 2 else 0.13) * master_a)
		var poly := PackedVector2Array([
			center,
			center + Vector2(cos(a0 - hw), sin(a0 - hw)) * ray_len,
			center + Vector2(cos(a0 + hw), sin(a0 + hw)) * ray_len,
		])
		_hatch_canvas.draw_colored_polygon(poly, rcol)

	# 2b. Spinning painted VFX_VORTEX_TEX aura for Rare / Epic / Mythic!
	if _hatch_max_tier >= 2 and VFX_VORTEX_TEX != null:
		var pulse: float = 1.0 + sin(post_t * 5.0) * 0.06
		var v_sz: float = (520.0 if _hatch_max_tier >= 3 else 430.0) * clampf(post_t / 0.24, 0.0, 1.0) * pulse
		var vc1: Color = Color(flash_col.r, flash_col.g, flash_col.b, (0.48 if _hatch_max_tier >= 3 else 0.36) * master_a)
		_hatch_canvas.draw_set_transform(center, post_t * 1.1, Vector2.ONE)
		_hatch_canvas.draw_texture_rect(VFX_VORTEX_TEX, Rect2(-v_sz * 0.5, -v_sz * 0.5, v_sz, v_sz), false, vc1)
		if _hatch_max_tier >= 3:
			var vc2: Color = Color(_hatch_secondary_color.r, _hatch_secondary_color.g, _hatch_secondary_color.b, 0.34 * master_a)
			_hatch_canvas.draw_set_transform(center, -post_t * 0.85, Vector2.ONE)
			_hatch_canvas.draw_texture_rect(VFX_VORTEX_TEX, Rect2(-v_sz * 0.38, -v_sz * 0.38, v_sz * 0.76, v_sz * 0.76), false, vc2)
		_hatch_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2c. Per-baby color-matched spotlight halos behind each revealed fish
	var twin: bool = _hatch_babies.size() >= 2
	for idx: int in range(mini(_hatch_babies.size(), 2)):
		var b: Dictionary = _hatch_babies[idx]
		var bcol: Color = _get_variant_flash_color(str(b.get("color_variant", "classic")), bool(b.get("is_shiny", false)), _hatch_elapsed)
		var off_x: float = 0.0
		if twin:
			var spread: float = minf(w * 0.21, 215.0) * clampf(post_t / 0.24, 0.0, 1.0)
			off_x = -spread if idx == 0 else spread
		var hc := center + Vector2(off_x, 0.0)
		var hr: float = (158.0 if twin else 205.0) * clampf(post_t / 0.22, 0.0, 1.0)
		_hatch_canvas.draw_circle(hc, hr * 1.15, Color(bcol.r, bcol.g, bcol.b, 0.28 * master_a))
		_hatch_canvas.draw_circle(hc, hr * 0.78, Color(1.0, 0.98, 0.92, 0.30 * master_a))
		_hatch_canvas.draw_arc(hc, hr * 0.94, 0.0, TAU, 44, Color(bcol.r, bcol.g, bcol.b, 0.92 * master_a), 5.0 if _hatch_max_tier >= 2 else 3.5, true)

	# 2d. Painted VFX_SHOCKWAVE_TEX rings tinted to skin color
	_draw_overlay_shockwaves(_hatch_canvas, center, _hatch_shockwaves, master_a, _hatch_elapsed, false)


func _on_hatch_front_draw() -> void:
	if not _hatch_active or not _hatch_cracked or _hatch_fg_canvas == null:
		return
	var sz: Vector2 = _hatch_fg_canvas.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		sz = _viewport_size
	var w: float = sz.x
	var h: float = sz.y
	var center := Vector2(w * 0.5, h * 0.45)
	var master_a: float = _get_hatch_master_alpha()
	if master_a <= 0.005:
		return

	var post_t: float = maxf(0.0, _hatch_elapsed - _hatch_crack_time)
	var flash_col: Color = Color.from_hsv(fposmod(_hatch_elapsed * 0.72, 1.0), 0.84, 1.0, 1.0) if _hatch_is_rainbow else _hatch_primary_color

	# 1. FULL-SCREEN COLOR-MATCHED FLASH erupting directly from the egg!
	var flash_dur: float = 0.56 if _hatch_max_tier >= 2 else 0.36
	if post_t < flash_dur:
		var fp: float = clampf(post_t / flash_dur, 0.0, 1.0)
		var peak_a: float = 0.88 if _hatch_max_tier >= 3 else (0.74 if _hatch_max_tier == 2 else (0.50 if _hatch_max_tier == 1 else 0.34))
		var fa: float = (1.0 - fp) * (1.0 - fp) * peak_a
		var fc: Color = Color.WHITE.lerp(flash_col, clampf(fp * 1.4, 0.25, 0.92))
		fc.a = fa
		_hatch_fg_canvas.draw_rect(Rect2(Vector2.ZERO, sz), fc, true)

	# 2. Shattered eggshell shards spinning outward
	for sh: Dictionary in _hatch_shards:
		var frac: float = clampf(float(sh["life"]) / maxf(0.1, float(sh["max_life"])), 0.0, 1.0)
		var pos: Vector2 = sh["pos"] as Vector2
		var rot: float = float(sh["rot"])
		var r: float = float(sh["size"])
		var tint: Color = sh["tint"] as Color
		tint.a = frac * master_a
		var ca: float = cos(rot)
		var sa: float = sin(rot)
		var tri := PackedVector2Array([
			pos + Vector2(-r * ca, -r * sa),
			pos + Vector2(r * 0.9 * ca - r * 0.55 * sa, r * 0.9 * sa + r * 0.55 * ca),
			pos + Vector2(r * 0.2 * ca + r * 0.85 * sa, r * 0.2 * sa - r * 0.85 * ca),
		])
		_hatch_fg_canvas.draw_colored_polygon(tri, tint)
		_hatch_fg_canvas.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0.55, 0.38, 0.26, frac * 0.65 * master_a), 2.2, true)

	# 3. Firework sparks for Rare / Epic / Mythic
	_draw_overlay_fw_sparks(_hatch_fg_canvas, _hatch_fw_sparks, master_a, _hatch_elapsed)

	# 4. Color-matched fluttering sparks & diamond stars
	_draw_overlay_confetti(_hatch_fg_canvas, _hatch_sparks, master_a)

	# 5. Bold Outlined Rarity Banner & Baby Reveal Titles
	var text_t: float = clampf(post_t / 0.30, 0.0, 1.0)
	if text_t > 0.0 and _default_font != null and not _hatch_babies.is_empty():
		var ta: float = text_t * master_a
		var slide_off: float = (1.0 - (1.0 - pow(1.0 - text_t, 3.0))) * 32.0
		var box_w: float = minf(w - 70.0, 820.0)
		var left_x: float = (w - box_w) * 0.5
		var twin: bool = _hatch_babies.size() >= 2

		var tier_label: String = "EGG HATCHED!"
		match _hatch_max_tier:
			4:
				tier_label = "★ MYTHIC RAINBOW HATCH! ★"
			3:
				tier_label = "★ EPIC SKIN HATCH! ★"
			2:
				tier_label = "★ RARE SKIN HATCH! ★"
			1:
				tier_label = "★ UNCOMMON HATCH! ★"
			_:
				tier_label = "★ TWIN EGG HATCHED! ★" if twin else "★ EGG HATCHED! ★"
		if twin and _hatch_max_tier >= 1:
			tier_label = tier_label.replace("HATCH!", "TWIN HATCH!")

		var top_y: float = center.y - 255.0 - slide_off
		var pill_w: float = minf(w - 86.0, 650.0)
		var pill_top := Rect2(Vector2((w - pill_w) * 0.5, top_y - 44.0), Vector2(pill_w, 64.0))
		var top_fill: Color = flash_col.darkened(0.68)
		top_fill.a = 0.92 * ta
		var top_border := Color(flash_col.r, flash_col.g, flash_col.b, ta)
		_draw_celebration_pill(_hatch_fg_canvas, pill_top, top_fill, top_border, 4.0)
		_draw_celebration_text(_hatch_fg_canvas, Vector2(left_x, top_y), tier_label, box_w, 34, Color(1.0, 0.97, 0.84, ta), Color(0.10, 0.04, 0.16, ta))

		# Species + color headline below baby(ies)
		var first_b: Dictionary = _hatch_babies[0]
		var sp: FishSpecies = GameState.get_species(str(first_b.get("species_id", "guppy")))
		var sp_name: String = sp.display_name if sp != null else "Fish"
		var color_labels: Array[String] = []
		var rarity_tags: Array[String] = []
		for b: Dictionary in _hatch_babies:
			var vid: String = str(b.get("color_variant", "classic"))
			var sh: bool = bool(b.get("is_shiny", false)) or vid == "rainbow"
			var vd: Dictionary = GameState.RAINBOW_COLOR_VARIANT if sh else GameState.get_fish_color_variant(vid)
			color_labels.append(str(vd.get("name", "Classic")))
			rarity_tags.append("%s (%s)" % [str(vd.get("name", "Classic")), str(vd.get("rarity", "Common"))])

		var title_y: float = center.y + 248.0 + slide_off
		var main_title: String = ("%s %s" % [color_labels[0], sp_name]).to_upper() if not twin else ("TWIN %s BABIES!" % sp_name).to_upper()
		_draw_celebration_text(_hatch_fg_canvas, Vector2(left_x, title_y), main_title, box_w, 42 if twin else 46, Color(1.0, 0.99, 0.96, ta), Color(0.06, 0.06, 0.16, ta))

		var sub_y: float = title_y + 56.0
		var sub_txt: String = "  •  ".join(rarity_tags) if twin else ("★ %s  •  Welcome %s! ★" % [rarity_tags[0], str(first_b.get("name", "Baby"))])
		var sub_w: float = minf(w - 86.0, 680.0)
		var pill_sub := Rect2(Vector2((w - sub_w) * 0.5, sub_y - 35.0), Vector2(sub_w, 52.0))
		var sub_bg: Color = flash_col.darkened(0.62)
		sub_bg.a = 0.90 * ta
		_draw_celebration_pill(_hatch_fg_canvas, pill_sub, sub_bg, Color(flash_col.r, flash_col.g, flash_col.b, ta), 3.0)
		_draw_celebration_text(_hatch_fg_canvas, Vector2(left_x, sub_y), sub_txt, box_w, 24, Color(0.99, 0.98, 0.90, ta), Color(0.05, 0.08, 0.14, ta))

		if post_t >= 0.72 and not _hatch_dismissing:
			var hint_a: float = clampf((post_t - 0.72) / 0.30, 0.0, 1.0) * master_a * (0.68 + 0.28 * sin(_hatch_elapsed * 4.0))
			_draw_celebration_text(_hatch_fg_canvas, Vector2(left_x, sub_y + 66.0), "Tap anywhere to continue", box_w, 22, Color(0.92, 0.96, 1.0, hint_a), Color(0.04, 0.08, 0.16, hint_a))


# ==============================================================================
# EPIC BOSS DEFEATED CELEBRATION OVERLAY
# ==============================================================================

func _build_boss_victory_overlay() -> void:
	_boss_victory_layer = CanvasLayer.new()
	_boss_victory_layer.name = "BossVictoryCelebrationLayer"
	_boss_victory_layer.layer = 32
	_boss_victory_layer.visible = false
	add_child(_boss_victory_layer)

	_boss_victory_canvas = Control.new()
	_boss_victory_canvas.name = "BossVictoryCanvas"
	_boss_victory_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_victory_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_victory_canvas.draw.connect(_on_boss_victory_draw)
	_boss_victory_canvas.gui_input.connect(_on_boss_victory_gui_input)
	_boss_victory_layer.add_child(_boss_victory_canvas)


func _queue_boss_victory_celebration(payload: Dictionary, delay_sec: float = 0.44) -> void:
	_boss_victory_pending = payload.duplicate(true)
	_boss_victory_delay = maxf(0.0, delay_sec)
	if _boss_victory_delay <= 0.0:
		_start_boss_victory_celebration(_boss_victory_pending)
		_boss_victory_pending.clear()


func _start_boss_victory_celebration(payload: Dictionary) -> void:
	if _boss_victory_layer == null:
		_build_boss_victory_overlay()
	_boss_victory_data = payload.duplicate(true)
	_boss_victory_active = true
	_boss_victory_elapsed = 0.0
	_boss_victory_duration = 4.6
	_boss_victory_dismissing = false
	_boss_victory_dismiss_elapsed = 0.0

	_boss_victory_confetti.clear()
	_boss_victory_embers.clear()
	_boss_victory_shockwaves.clear()
	_boss_victory_fw_sparks.clear()

	var w: float = maxf(360.0, _viewport_size.x)
	var h: float = maxf(640.0, _viewport_size.y)
	var center := Vector2(w * 0.5, h * 0.39)

	# Twin golden-amber painted shockwaves blasting out from victory crest
	_boss_victory_shockwaves.append({"t": 0.0, "dur": 0.72, "max_r": 660.0, "col": Color(1.0, 0.88, 0.32, 1.0)})
	_boss_victory_shockwaves.append({"t": -0.16, "dur": 0.88, "max_r": 790.0, "col": Color(1.0, 0.56, 0.20, 1.0)})

	# 6 Staggered royal victory fireworks across the sky
	_boss_victory_fw_schedule = [
		{"at": 0.08, "pos": Vector2(w * 0.50, h * 0.20), "col": Color(1.0, 0.88, 0.30, 1.0), "fired": false, "count": 24},
		{"at": 0.38, "pos": Vector2(w * 0.20, h * 0.28), "col": Color(1.0, 0.48, 0.24, 1.0), "fired": false, "count": 20},
		{"at": 0.68, "pos": Vector2(w * 0.80, h * 0.27), "col": Color(0.84, 0.48, 1.0, 1.0), "fired": false, "count": 20},
		{"at": 1.04, "pos": Vector2(w * 0.50, h * 0.17), "col": Color(1.0, 0.94, 0.46, 1.0), "fired": false, "count": 28},
		{"at": 1.44, "pos": Vector2(w * 0.24, h * 0.52), "col": Color(0.32, 0.94, 1.0, 1.0), "fired": false, "count": 18},
		{"at": 1.84, "pos": Vector2(w * 0.76, h * 0.50), "col": Color(1.0, 0.76, 0.22, 1.0), "fired": false, "count": 20},
	]

	# 95 Royal Gold / Amber / Ruby / Aqua fluttering victory confetti ribbons & diamond stars
	var palette: Array[Color] = [
		Color(1.0, 0.88, 0.28, 1.0),
		Color(1.0, 0.64, 0.18, 1.0),
		Color(1.0, 0.36, 0.34, 1.0),
		Color(0.32, 0.94, 1.0, 1.0),
		Color(0.86, 0.52, 1.0, 1.0),
		Color(1.0, 0.98, 0.78, 1.0),
	]
	for i: int in range(95):
		var from_top: bool = i >= 62
		var pos: Vector2
		var vel: Vector2
		if from_top:
			pos = Vector2(randf_range(28.0, w - 28.0), randf_range(-280.0, -20.0))
			vel = Vector2(randf_range(-90.0, 90.0), randf_range(190.0, 420.0))
		else:
			var ang: float = randf_range(0.0, TAU)
			var spd: float = randf_range(260.0, 960.0)
			pos = center + Vector2(cos(ang), sin(ang)) * randf_range(16.0, 68.0)
			vel = Vector2(cos(ang) * spd, sin(ang) * spd - randf_range(220.0, 520.0))
		_boss_victory_confetti.append({
			"pos": pos,
			"vel": vel,
			"w": randf_range(12.0, 22.0),
			"h": randf_range(7.0, 13.0),
			"rot": randf_range(0.0, TAU),
			"vrot": randf_range(-9.5, 9.5),
			"flip": randf_range(0.0, TAU),
			"vflip": randf_range(6.0, 13.5),
			"sway": randf_range(0.0, TAU),
			"color": palette[i % palette.size()],
			"is_star": (i % 5 == 0),
		})

	# 34 Glowing golden victory embers drifting upward from the bottom of the screen
	for ei: int in range(34):
		_boss_victory_embers.append({
			"pos": Vector2(randf_range(20.0, w - 20.0), randf_range(h * 0.45, h + 140.0)),
			"vy": randf_range(-260.0, -110.0),
			"r": randf_range(3.5, 8.0),
			"phase": randf_range(0.0, TAU),
			"col": Color(1.0, randf_range(0.72, 0.95), randf_range(0.24, 0.56), 1.0),
		})

	_boss_victory_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_boss_victory_layer.visible = true
	_trigger_screen_shake(15.0)
	_boss_victory_canvas.queue_redraw()


func _spawn_boss_victory_firework(origin: Vector2, base_col: Color, count: int) -> void:
	_boss_victory_shockwaves.append({"t": 0.0, "dur": 0.56, "max_r": 270.0, "col": base_col})
	for i: int in range(count):
		var a: float = (TAU / float(maxi(1, count))) * float(i) + randf_range(-0.12, 0.12)
		var spd: float = randf_range(220.0, 480.0) * (1.0 if (i % 2 == 0) else 0.58)
		var c: Color = base_col.lerp(Color(1.0, 0.96, 0.72, 1.0), float(i % 3) * 0.25)
		_boss_victory_fw_sparks.append({
			"pos": origin,
			"prev": origin,
			"vel": Vector2(cos(a), sin(a)) * spd,
			"life": randf_range(0.68, 1.12),
			"max_life": 1.12,
			"r": randf_range(4.5, 9.0),
			"color": c,
			"twinkle": randf_range(0.0, TAU),
		})
	AudioManager.play_firework_pop()


func _get_boss_victory_master_alpha() -> float:
	if _boss_victory_dismissing:
		return clampf(1.0 - _boss_victory_dismiss_elapsed / 0.32, 0.0, 1.0)
	var fade_in: float = clampf(_boss_victory_elapsed / 0.20, 0.0, 1.0)
	var fade_out: float = clampf((_boss_victory_duration - _boss_victory_elapsed) / 0.50, 0.0, 1.0)
	return minf(fade_in, fade_out)


func _on_boss_victory_gui_input(event: InputEvent) -> void:
	if not _boss_victory_active or _boss_victory_dismissing:
		return
	if _is_overlay_tap(event) and _boss_victory_elapsed >= 1.15:
		_boss_victory_dismissing = true
		_boss_victory_dismiss_elapsed = 0.0
		AudioManager.play_ui_tap()
		get_viewport().set_input_as_handled()


func _update_boss_victory_celebration(dt: float) -> void:
	if not _boss_victory_pending.is_empty():
		_boss_victory_delay -= dt
		if _boss_victory_delay <= 0.0:
			var payload: Dictionary = _boss_victory_pending.duplicate(true)
			_boss_victory_pending.clear()
			_start_boss_victory_celebration(payload)
			return
	if not _boss_victory_active:
		return

	_boss_victory_elapsed += dt
	if _boss_victory_dismissing:
		_boss_victory_dismiss_elapsed += dt

	for fw: Dictionary in _boss_victory_fw_schedule:
		if not bool(fw["fired"]) and _boss_victory_elapsed >= float(fw["at"]):
			fw["fired"] = true
			_spawn_boss_victory_firework(fw["pos"] as Vector2, fw["col"] as Color, int(fw["count"]))

	_update_overlay_shockwaves(_boss_victory_shockwaves, dt)
	_update_overlay_fw_sparks(_boss_victory_fw_sparks, dt, 0.18, 280.0)
	_update_overlay_confetti(_boss_victory_confetti, dt, _boss_victory_elapsed, _boss_victory_duration, 520.0, 430.0, 72.0, true)

	var w: float = maxf(360.0, _viewport_size.x)
	var h: float = maxf(640.0, _viewport_size.y)
	for em: Dictionary in _boss_victory_embers:
		var epos: Vector2 = em["pos"] as Vector2
		epos.y += float(em["vy"]) * dt
		epos.x += sin(_boss_victory_elapsed * 3.8 + float(em["phase"])) * 44.0 * dt
		if epos.y < -30.0:
			epos.y = h + 20.0
			epos.x = randf_range(24.0, w - 24.0)
		em["pos"] = epos

	_boss_victory_canvas.queue_redraw()

	var finished: bool = (_boss_victory_elapsed >= _boss_victory_duration) or (_boss_victory_dismissing and _boss_victory_dismiss_elapsed >= 0.32)
	if finished:
		_stop_boss_victory_celebration()
		if not _celebration_active and not _celebration_queue.is_empty():
			var next_sid: String = _celebration_queue.pop_front()
			_trigger_species_mastery_celebration(next_sid)


func _stop_boss_victory_celebration() -> void:
	_boss_victory_active = false
	_boss_victory_delay = 0.0
	_boss_victory_pending.clear()
	_boss_victory_dismissing = false
	_boss_victory_data.clear()
	_boss_victory_confetti.clear()
	_boss_victory_embers.clear()
	_boss_victory_shockwaves.clear()
	_boss_victory_fw_schedule.clear()
	_boss_victory_fw_sparks.clear()
	if _boss_victory_canvas != null:
		_boss_victory_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _boss_victory_layer != null:
		_boss_victory_layer.visible = false
	call_deferred("_try_show_pending_update_popup")


func _on_boss_victory_draw() -> void:
	if not _boss_victory_active or _boss_victory_canvas == null:
		return
	var sz: Vector2 = _boss_victory_canvas.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		sz = _viewport_size
	var w: float = sz.x
	var h: float = sz.y
	var center := Vector2(w * 0.5, h * 0.39)
	var master_a: float = _get_boss_victory_master_alpha()
	if master_a <= 0.005:
		return

	# 1. Deep royal abyss-gold backdrop veil
	_boss_victory_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.05, 0.04, 0.11, 0.66 * master_a), true)

	# 2. Opening Heroic Golden Sunburst Flash (0.0s..0.46s)
	if _boss_victory_elapsed < 0.46:
		var fp: float = clampf(_boss_victory_elapsed / 0.46, 0.0, 1.0)
		var fa: float = (1.0 - fp) * (1.0 - fp) * 0.72
		_boss_victory_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.90, 0.42, fa), true)

	# 3. 20 Rotating Royal Gold & Molten-Amber Victory God-Rays
	var ray_count: int = 20
	var ray_len: float = maxf(w, h) * 0.92
	var ray_open: float = clampf(_boss_victory_elapsed / 0.34, 0.0, 1.0)
	var ray_spin: float = _boss_victory_elapsed * 0.44
	for i: int in range(ray_count):
		var a0: float = ray_spin + (TAU / float(ray_count)) * float(i)
		var hw: float = (TAU / float(ray_count)) * (0.24 if (i % 2 == 0) else 0.14) * ray_open
		var rcol: Color = Color(1.0, 0.88, 0.36, 0.21 * master_a) if (i % 2 == 0) else Color(1.0, 0.52, 0.22, 0.15 * master_a)
		var poly := PackedVector2Array([
			center,
			center + Vector2(cos(a0 - hw), sin(a0 - hw)) * ray_len,
			center + Vector2(cos(a0 + hw), sin(a0 + hw)) * ray_len,
		])
		_boss_victory_canvas.draw_colored_polygon(poly, rcol)

	# 4. Counter-rotating painted VFX_VORTEX_TEX golden aura
	if VFX_VORTEX_TEX != null:
		var pulse: float = 1.0 + sin(_boss_victory_elapsed * 4.8) * 0.06
		var v_sz: float = 520.0 * clampf(_boss_victory_elapsed / 0.30, 0.0, 1.0) * pulse
		_boss_victory_canvas.draw_set_transform(center, _boss_victory_elapsed * 1.05, Vector2.ONE)
		_boss_victory_canvas.draw_texture_rect(VFX_VORTEX_TEX, Rect2(-v_sz * 0.5, -v_sz * 0.5, v_sz, v_sz), false, Color(1.0, 0.84, 0.26, 0.44 * master_a))
		_boss_victory_canvas.draw_set_transform(center, -_boss_victory_elapsed * 0.80, Vector2.ONE)
		var v_sz2: float = v_sz * 0.76
		_boss_victory_canvas.draw_texture_rect(VFX_VORTEX_TEX, Rect2(-v_sz2 * 0.5, -v_sz2 * 0.5, v_sz2, v_sz2), false, Color(1.0, 0.48, 0.20, 0.32 * master_a))
		_boss_victory_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 5. Expanding painted VFX_SHOCKWAVE_TEX rings
	_draw_overlay_shockwaves(_boss_victory_canvas, center, _boss_victory_shockwaves, master_a, _boss_victory_elapsed, false)

	# 6. Rising golden victory embers
	for em: Dictionary in _boss_victory_embers:
		var ep: Vector2 = em["pos"] as Vector2
		var ec: Color = em["col"] as Color
		var er: float = float(em["r"])
		var ea: float = (0.45 + 0.35 * sin(_boss_victory_elapsed * 9.0 + float(em["phase"]))) * master_a
		_boss_victory_canvas.draw_circle(ep, er * 1.9, Color(ec.r, ec.g, ec.b, ea * 0.28))
		_boss_victory_canvas.draw_circle(ep, er, Color(1.0, 0.96, 0.78, ea))

	# 7. Royal Victory Medallion framing the Defeated Boss Sprite + Golden Crown!
	var pop_t: float = clampf((_boss_victory_elapsed - 0.06) / 0.62, 0.0, 1.0)
	var med_sc: float = 0.05
	if pop_t >= 1.0:
		med_sc = 1.0 + sin(_boss_victory_elapsed * 3.4) * 0.025
	elif pop_t > 0.0:
		med_sc = maxf(0.05, 1.0 + pow(2.0, -9.0 * pop_t) * sin((pop_t * 10.0 - 0.75) * (TAU / 3.0)))

	var med_r: float = 166.0 * med_sc
	_boss_victory_canvas.draw_circle(center, med_r * 1.18, Color(1.0, 0.84, 0.24, 0.30 * master_a))
	if UI_BOSS_MEDALLION_TEX != null:
		var m_sz: float = med_r * 2.52
		_boss_victory_canvas.draw_texture_rect(UI_BOSS_MEDALLION_TEX, Rect2(center - Vector2(m_sz * 0.5, m_sz * 0.5), Vector2(m_sz, m_sz)), false, Color(1.0, 1.0, 1.0, master_a))
	else:
		_boss_victory_canvas.draw_circle(center, med_r, Color(0.14, 0.08, 0.20, 0.90 * master_a))
		_boss_victory_canvas.draw_arc(center, med_r, 0.0, TAU, 56, Color(1.0, 0.86, 0.30, 0.98 * master_a), 8.0, true)
		_boss_victory_canvas.draw_arc(center, med_r * 0.90, 0.0, TAU, 48, Color(1.0, 0.96, 0.76, 0.55 * master_a), 2.5, true)

	var b_style: String = str(_boss_victory_data.get("boss_style", "crab"))
	var b_tex: Texture2D = _get_boss_sprite_texture(b_style)
	if b_tex != null:
		var asp: float = float(b_tex.get_width()) / maxf(1.0, float(b_tex.get_height()))
		var bh: float = 228.0 * med_sc
		var bw: float = bh * asp
		if bw > 270.0 * med_sc:
			bw = 270.0 * med_sc
			bh = bw / maxf(0.25, asp)
		_boss_victory_canvas.draw_texture_rect(b_tex, Rect2(center - Vector2(bw * 0.5, bh * 0.5), Vector2(bw, bh)), false, Color(1.0, 0.95, 0.84, 0.96 * master_a))

	# Twin Heroic Golden Victory Cross-Slash burst over the boss crest (0.04s..0.52s)
	if _boss_victory_elapsed >= 0.04 and _boss_victory_elapsed < 0.52:
		var sp_p: float = clampf((_boss_victory_elapsed - 0.04) / 0.48, 0.0, 1.0)
		var slash_a: float = (1.0 - sp_p) * 0.92 * master_a
		var slash_sz: float = lerpf(160.0, 390.0, 1.0 - pow(1.0 - sp_p, 2.2))
		if VFX_CLAW_SLASH_TEX != null:
			_boss_victory_canvas.draw_set_transform(center, -0.58, Vector2.ONE)
			_boss_victory_canvas.draw_texture_rect(VFX_CLAW_SLASH_TEX, Rect2(-slash_sz * 0.5, -slash_sz * 0.5, slash_sz, slash_sz), false, Color(1.0, 0.92, 0.40, slash_a))
			_boss_victory_canvas.draw_set_transform(center, 0.58, Vector2(-1.0, 1.0))
			_boss_victory_canvas.draw_texture_rect(VFX_CLAW_SLASH_TEX, Rect2(-slash_sz * 0.5, -slash_sz * 0.5, slash_sz, slash_sz), false, Color(1.0, 0.72, 0.28, slash_a))
			_boss_victory_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Illustrated relic_crown.png Royal Crown bouncing right atop the medallion!
	var crown_t: float = clampf((_boss_victory_elapsed - 0.16) / 0.55, 0.0, 1.0)
	if crown_t > 0.0:
		var c_sc: float = maxf(0.05, 1.0 + pow(2.0, -9.0 * crown_t) * sin((crown_t * 10.0 - 0.75) * (TAU / 3.0))) if crown_t < 1.0 else (1.0 + sin(_boss_victory_elapsed * 4.2) * 0.05)
		var c_pos := center + Vector2(0.0, -184.0 + sin(_boss_victory_elapsed * 3.8) * 5.0)
		var crown_tex: Texture2D = _get_relic_tex("crown")
		_boss_victory_canvas.draw_circle(c_pos, 56.0 * c_sc, Color(1.0, 0.88, 0.34, 0.34 * master_a))
		if crown_tex != null:
			var casp: float = float(crown_tex.get_width()) / maxf(1.0, float(crown_tex.get_height()))
			var ch: float = 92.0 * c_sc
			var cw: float = ch * casp
			_boss_victory_canvas.draw_texture_rect(crown_tex, Rect2(c_pos - Vector2(cw * 0.5, ch * 0.5), Vector2(cw, ch)), false, Color(1.0, 1.0, 1.0, master_a))
		else:
			_boss_victory_canvas.draw_circle(c_pos, 32.0 * c_sc, Color(1.0, 0.84, 0.24, master_a))

	# 8. Firework sparks
	_draw_overlay_fw_sparks(_boss_victory_canvas, _boss_victory_fw_sparks, master_a, _boss_victory_elapsed)

	# 9. Fluttering royal victory confetti & star sparkles
	_draw_overlay_confetti(_boss_victory_canvas, _boss_victory_confetti, master_a)

	# 10. Heroic Victory Header & Animated Reward Showcase Pills
	var text_t: float = clampf((_boss_victory_elapsed - 0.12) / 0.34, 0.0, 1.0)
	if text_t > 0.0 and _default_font != null:
		var ta: float = text_t * master_a
		var slide_off: float = (1.0 - (1.0 - pow(1.0 - text_t, 3.0))) * 34.0
		var box_w: float = minf(w - 70.0, 840.0)
		var left_x: float = (w - box_w) * 0.5

		var unlocked_name: String = str(_boss_victory_data.get("unlocked_fish_name", ""))
		var top_title: String = "★ FIRST VICTORY! ★" if unlocked_name != "" else "★ BOSS DEFEATED! ★"
		var top_y: float = center.y - 266.0 - slide_off
		var top_w: float = minf(w - 90.0, 610.0)
		var pill_top := Rect2(Vector2((w - top_w) * 0.5, top_y - 46.0), Vector2(top_w, 66.0))
		_draw_celebration_pill(_boss_victory_canvas, pill_top, Color(0.24, 0.06, 0.10, 0.94 * ta), Color(1.0, 0.86, 0.30, ta), 4.0)
		_draw_celebration_text(_boss_victory_canvas, Vector2(left_x, top_y), top_title, box_w, 36, Color(1.0, 0.93, 0.44, ta), Color(0.18, 0.04, 0.06, ta))

		# Boss Name Headline
		var bname: String = str(_boss_victory_data.get("boss_name", "Reef Boss")).to_upper()
		var name_y: float = center.y + 232.0 + slide_off
		_draw_celebration_text(_boss_victory_canvas, Vector2(left_x, name_y), bname, box_w, 46, Color(1.0, 0.98, 0.94, ta), Color(0.10, 0.04, 0.12, ta))

		# Reward Pills Row 1: +Coins & +Pearls side-by-side
		var rew_t: float = clampf((_boss_victory_elapsed - 0.28) / 0.32, 0.0, 1.0)
		if rew_t > 0.0:
			var ra: float = rew_t * master_a
			var r_y: float = name_y + 66.0 + (1.0 - rew_t) * 20.0
			var reward_c: int = int(_boss_victory_data.get("reward_coins", 0))
			var reward_p: int = int(_boss_victory_data.get("reward_pearls", 0))
			var pair_gap: float = 20.0
			var half_w: float = minf((w - 110.0 - pair_gap) * 0.5, 310.0)
			var start_x: float = (w - (half_w * 2.0 + pair_gap)) * 0.5

			var coin_rect := Rect2(Vector2(start_x, r_y - 38.0), Vector2(half_w, 56.0))
			_draw_celebration_pill(_boss_victory_canvas, coin_rect, Color(0.26, 0.18, 0.05, 0.92 * ra), Color(1.0, 0.86, 0.30, ra), 3.2)
			_draw_celebration_text(_boss_victory_canvas, Vector2(start_x, r_y), "+%s Coins" % GameState.format_coins(reward_c), half_w, 27, Color(1.0, 0.93, 0.44, ra), Color(0.16, 0.08, 0.02, ra))

			var pearl_x: float = start_x + half_w + pair_gap
			var pearl_rect := Rect2(Vector2(pearl_x, r_y - 38.0), Vector2(half_w, 56.0))
			_draw_celebration_pill(_boss_victory_canvas, pearl_rect, Color(0.20, 0.08, 0.28, 0.92 * ra), Color(0.92, 0.64, 1.0, ra), 3.2)
			_draw_celebration_text(_boss_victory_canvas, Vector2(pearl_x, r_y), "+%d Pearls" % reward_p, half_w, 27, Color(0.98, 0.84, 1.0, ra), Color(0.12, 0.04, 0.18, ra))

			var next_y: float = r_y + 68.0

			# End-of-Fight Rhythm Grade Stamp & Accuracy Bonus Showcase!
			var r_rep: Dictionary = _boss_victory_data.get("rhythm_report", {}) as Dictionary
			var r_grade: String = str(r_rep.get("grade", ""))
			if r_grade != "":
				var g_col: Color
				var g_bg: Color
				match r_grade:
					"S":
						g_col = Color(1.0, 0.92, 0.28, 1.0)
						g_bg = Color(0.28, 0.16, 0.03, 0.95)
					"A":
						g_col = Color(0.38, 0.98, 1.0, 1.0)
						g_bg = Color(0.05, 0.24, 0.30, 0.95)
					"B":
						g_col = Color(0.76, 0.88, 1.0, 1.0)
						g_bg = Color(0.10, 0.18, 0.28, 0.94)
					_:
						g_col = Color(1.0, 0.62, 0.44, 1.0)
						g_bg = Color(0.24, 0.10, 0.10, 0.94)

				# Elastic slam-in Rhythm Grade Medallion right beside the Boss Victory Crest!
				var stamp_t: float = clampf((_boss_victory_elapsed - 0.38) / 0.44, 0.0, 1.0)
				if stamp_t > 0.0:
					var s_sc: float = maxf(0.05, 1.0 + pow(2.0, -9.0 * stamp_t) * sin((stamp_t * 10.0 - 0.75) * (TAU / 3.0))) if stamp_t < 1.0 else (1.0 + sin(_boss_victory_elapsed * 4.5) * 0.035)
					var g_center := center + Vector2(182.0, -98.0)
					var g_r: float = 58.0 * s_sc
					var ga: float = clampf(stamp_t * 2.2, 0.0, 1.0) * master_a
					_boss_victory_canvas.draw_circle(g_center, g_r * 1.25, Color(g_col.r, g_col.g, g_col.b, 0.26 * ga))
					_boss_victory_canvas.draw_circle(g_center, g_r, Color(g_bg.r, g_bg.g, g_bg.b, 0.96 * ga))
					_boss_victory_canvas.draw_arc(g_center, g_r, 0.0, TAU, 40, Color(g_col.r, g_col.g, g_col.b, ga), 6.0, true)
					_boss_victory_canvas.draw_arc(g_center, g_r * 0.84, 0.0, TAU, 36, Color(1.0, 0.98, 0.86, 0.65 * ga), 2.2, true)
					_draw_celebration_text(_boss_victory_canvas, g_center + Vector2(-70.0, 18.0 * s_sc), r_grade, 140.0, int(62.0 * s_sc), Color(g_col.r, g_col.g, g_col.b, ga), Color(0.08, 0.03, 0.06, ga))
					_draw_celebration_text(_boss_victory_canvas, g_center + Vector2(-80.0, g_r + 22.0), "RHYTHM", 160.0, 18, Color(1.0, 0.96, 0.84, ga), Color(0.06, 0.03, 0.08, ga))

				var rg_w: float = minf(w - 86.0, 720.0)
				var rg_x: float = (w - rg_w) * 0.5
				var rg_rect := Rect2(Vector2(rg_x, next_y - 38.0), Vector2(rg_w, 56.0))
				_draw_celebration_pill(_boss_victory_canvas, rg_rect, Color(g_bg.r, g_bg.g, g_bg.b, 0.94 * ra), Color(g_col.r, g_col.g, g_col.b, ra), 3.4)
				var acc_p: int = int(r_rep.get("accuracy_pct", 0))
				var max_st: int = int(r_rep.get("max_streak", 0))
				var b_pct: int = int(r_rep.get("bonus_pct", 0))
				var b_c: int = int(r_rep.get("bonus_coins", 0))
				var b_p: int = int(r_rep.get("bonus_pearls", 0))
				var is_blitz: bool = bool(r_rep.get("is_blitz", false))
				var r_line: String
				if b_pct > 0:
					var b_parts: PackedStringArray = []
					if b_c > 0:
						b_parts.append("+%s C" % GameState.format_coins(b_c))
					if b_p > 0:
						b_parts.append("+%d P" % b_p)
					if is_blitz:
						r_line = "★ S-RANK (BLITZ KO!)  •  +%d%% (%s)" % [b_pct, ", ".join(b_parts)]
					else:
						r_line = "♪ %s-RANK (%d%% • Streak %d)  •  +%d%% (%s)" % [r_grade, acc_p, max_st, b_pct, ", ".join(b_parts)]
				else:
					r_line = "♪ %s-RANK RHYTHM (%d%% • Max Streak %d)" % [r_grade, acc_p, max_st]
				_draw_celebration_text(_boss_victory_canvas, Vector2(rg_x, next_y), r_line, rg_w, 23, Color(g_col.r, g_col.g, g_col.b, ra), Color(0.08, 0.04, 0.06, ra))
				next_y += 68.0

			# Optional Row 2: Illustrated Boss Charm Loot Drop!
			var charm: Dictionary = _boss_victory_data.get("charm_drop", {}) as Dictionary
			if not charm.is_empty():
				var c_w: float = minf(w - 90.0, 660.0)
				var c_x: float = (w - c_w) * 0.5
				var charm_rect := Rect2(Vector2(c_x, next_y - 40.0), Vector2(c_w, 60.0))
				_draw_celebration_pill(_boss_victory_canvas, charm_rect, Color(0.22, 0.10, 0.34, 0.94 * ra), Color(1.0, 0.84, 0.38, ra), 3.5)
				var c_tex: Texture2D = _get_charm_tex(str(charm.get("style", "")))
				if c_tex != null:
					var ic_c := Vector2(c_x + 42.0, next_y - 10.0)
					_boss_victory_canvas.draw_circle(ic_c, 26.0, Color(1.0, 0.88, 0.44, 0.28 * ra))
					_boss_victory_canvas.draw_texture_rect(c_tex, Rect2(ic_c - Vector2(24.0, 24.0), Vector2(48.0, 48.0)), false, Color(1.0, 1.0, 1.0, ra))
				var cname: String = str(charm.get("name", "Reef Charm"))
				_draw_celebration_text(_boss_victory_canvas, Vector2(c_x + 36.0, next_y), "★ LOOT: %s! ★" % cname, c_w - 50.0, 25, Color(1.0, 0.92, 0.58, ra), Color(0.14, 0.04, 0.22, ra))
				next_y += 72.0

			# Optional Row 3: Newly Unlocked Species & Income Multiplier!
			if unlocked_name != "":
				var u_w: float = minf(w - 86.0, 700.0)
				var u_x: float = (w - u_w) * 0.5
				var u_rect := Rect2(Vector2(u_x, next_y - 38.0), Vector2(u_w, 56.0))
				_draw_celebration_pill(_boss_victory_canvas, u_rect, Color(0.08, 0.30, 0.38, 0.94 * ra), Color(0.46, 0.96, 0.98, ra), 3.5)
				var cmult: float = float(_boss_victory_data.get("coin_mult", 1.0))
				_draw_celebration_text(_boss_victory_canvas, Vector2(u_x, next_y), "★ UNLOCKED: %s  •  Coin Gen %.1fx ★" % [unlocked_name, cmult], u_w, 24, Color(0.84, 1.0, 0.96, ra), Color(0.03, 0.12, 0.16, ra))
				next_y += 66.0

			# Squad Bond XP & Tap-to-continue footer
			_draw_celebration_text(_boss_victory_canvas, Vector2(left_x, next_y), "♥ Squad Bond +6 XP", box_w, 22, Color(1.0, 0.78, 0.88, ra * 0.95), Color(0.16, 0.04, 0.10, ra))
			if _boss_victory_elapsed >= 1.15 and not _boss_victory_dismissing:
				var hint_a: float = clampf((_boss_victory_elapsed - 1.15) / 0.35, 0.0, 1.0) * master_a * (0.68 + 0.28 * sin(_boss_victory_elapsed * 4.0))
				_draw_celebration_text(_boss_victory_canvas, Vector2(left_x, next_y + 42.0), "Tap anywhere to continue", box_w, 22, Color(0.92, 0.96, 1.0, hint_a), Color(0.04, 0.08, 0.16, hint_a))
