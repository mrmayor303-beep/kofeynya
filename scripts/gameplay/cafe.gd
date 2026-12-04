extends Node2D
## Сцена кофейни: фон, музыка по времени суток, звуки, тряска экрана.
## Логика очереди — в CustomerManager, чашка — в BrewStation, свет — в DayNight.

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const EXTS := ["ogg", "mp3", "wav"]

@onready var _manager: CustomerManager = $CustomerManager
@onready var _barista: Barista = $Barista
@onready var _layer: Node2D = $CustomerLayer

const SFX_NAMES := ["click", "pour", "coin", "wrong", "customer_left", "bell", "camera", "rustle"]
const MAX_SFX := 10

var _music: Array[AudioStreamPlayer] = []
var _active := 0
var _track := ""
var _sfx_cache := {}
var _sfx_playing := 0
var _trauma := 0.0   # сила тряски экрана, плавно затухает
var _shake_t := 0.0

func _ready() -> void:
	_manager.layer = _layer
	_manager.barista = _barista
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = -80.0
		p.process_mode = Node.PROCESS_MODE_ALWAYS   # музыка играет и в меню
		add_child(p)
		_music.append(p)
	SignalBus.sfx_requested.connect(_play_sfx)
	SignalBus.order_failed.connect(_shake_screen)
	SignalBus.phase_changed.connect(_on_phase)
	SignalBus.rush_changed.connect(_on_rush)
	# звуки загружаем заранее — иначе первый тап может «подвиснуть» на чтении файла
	for n in SFX_NAMES:
		_sfx(n)
	_on_phase(GameManager.phase)

func _process(delta: float) -> void:
	if _trauma <= 0.0:
		return
	_trauma = maxf(0.0, _trauma - delta * 2.4)
	_shake_t += delta
	var k := _trauma * _trauma  # квадрат — сильный толчок и мягкое затухание
	position = Vector2(sin(_shake_t * 61.0) + 0.5 * sin(_shake_t * 23.0), 0.6 * cos(_shake_t * 53.0)) * 9.0 * k
	if _trauma <= 0.0:
		position = Vector2.ZERO

# ---------- звуки ----------
func _sfx(sfx_name: String) -> AudioStream:
	if _sfx_cache.has(sfx_name):
		return _sfx_cache[sfx_name]
	var path := SFX_DIR + sfx_name + ".wav"
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		stream = load(path)
	_sfx_cache[sfx_name] = stream
	return stream

## Имя звука может содержать высоту через двоеточие: "click:1.2".
## Без заданной высоты тон чуть меняется, чтобы повторы не надоедали.
func _play_sfx(sfx_name: String) -> void:
	if _sfx_playing >= MAX_SFX:
		return
	var parts := sfx_name.split(":")
	var stream := _sfx(parts[0])
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = "SFX"
	p.process_mode = Node.PROCESS_MODE_ALWAYS   # щелчки в меню звучат и на паузе
	p.pitch_scale = parts[1].to_float() if parts.size() > 1 else randf_range(0.95, 1.05)
	add_child(p)
	_sfx_playing += 1
	p.finished.connect(_on_sfx_done.bind(p))
	p.play()

func _on_sfx_done(p: AudioStreamPlayer) -> void:
	_sfx_playing -= 1
	p.queue_free()

# ---------- музыка ----------
## Ищет файл музыки: cafe_morning / cafe_day / cafe_evening / cafe_night,
## иначе общий cafe_theme (ogg, mp3 или wav).
func _find_stream(base: String) -> String:
	for ext in EXTS:
		var path: String = MUSIC_DIR + base + "." + ext
		if ResourceLoader.exists(path):
			return path
	return ""

func _on_phase(phase: String) -> void:
	var path := _find_stream("cafe_" + phase)
	if path == "":
		path = _find_stream("cafe_theme")
	if path == "" or path == _track:
		return
	_track = path
	var stream = load(path)
	if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
		stream.loop = true
	var old := _music[_active]
	_active = 1 - _active
	var fresh := _music[_active]
	fresh.stream = stream
	fresh.volume_db = -80.0
	fresh.play()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(fresh, "volume_db", 0.0, 2.5)
	tw.tween_property(old, "volume_db", -80.0, 2.5)
	tw.chain().tween_callback(old.stop)

## В час пик музыка чуть ускоряется.
func _on_rush(left: float) -> void:
	for p in _music:
		p.pitch_scale = 1.05 if left > 0.0 else 1.0

# ---------- тряска экрана при ошибке ----------
func _shake_screen() -> void:
	if not GameManager.shake:
		return
	_trauma = minf(1.0, _trauma + 0.75)
	_shake_t = randf() * 10.0
