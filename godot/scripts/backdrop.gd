class_name Backdrop
extends Node2D
## The living background behind a level or the main menu: the painting seen
## through moving water, sun rays that sway, specks of "sea snow" and faint
## distant bubbles. It also shifts a little against the player's moves,
## which gives the picture some depth.
##
## Local coordinates are those of the 16:9 play field (Entity.SCREEN); `fit()`
## tells it how much of the screen around the field it has to cover.

const UNDERWATER := preload("res://shaders/underwater.gdshader")
const LIGHT_RAYS := preload("res://shaders/light_rays.gdshader")
const BUBBLE := preload("res://assets/images/bubble_small.png")

## How much bigger than needed the painting is drawn, to have room to shift.
const ZOOM := 1.03
## Furthest the painting moves away from the center, in pixels.
const PARALLAX := Vector2(12, 9)
## How quickly the painting catches up with the player, per second.
const PARALLAX_SPEED := 1.5

## Look of a level when it does not set its own. The keys can be given in a
## level's definition in game.gd to change them for that level.
const DEFAULT_MOOD := {
	# Tint of the whole painting.
	"tint": Color.WHITE,
	# Color of the sunlight: the rays and the caustics.
	"light": Color(0.7, 0.95, 1.0),
	"rays": 0.2,
	"caustics": 0.12,
	# Where the sun is, as a fraction of the field's width.
	"sun_x": 0.5,
	# The paintings are 4:3, so a wide field cuts off some of their height:
	# 0 keeps the top of the painting, 1 the bottom.
	"crop_y": 0.5,
	"snow": Color(0.8, 0.95, 1.0, 0.45),
}

var _painting: Sprite2D
var _rays: ColorRect
var _snow: CPUParticles2D
var _bubbles: CPUParticles2D
## The part of the screen to cover, in local coordinates.
var _view := Rect2(Vector2.ZERO, Entity.SCREEN)
## Size of the area, centered on the field, that the painting has to fill.
var _cover_size := Entity.SCREEN
var _crop_y := 0.5
## Point in the field the painting leans away from, and its smoothed shift.
var _focus := Entity.SCREEN / 2
var _shift := Vector2.ZERO


func _init() -> void:
	_painting = Sprite2D.new()
	_painting.centered = false
	_painting.region_enabled = true
	_painting.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	# The 4K painting is shrunk a lot in a small window: mipmaps keep it smooth.
	_painting.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_painting.material = ShaderMaterial.new()
	(_painting.material as ShaderMaterial).shader = UNDERWATER
	add_child(_painting)

	_bubbles = _make_bubbles()
	add_child(_bubbles)

	_rays = ColorRect.new()
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rays.material = ShaderMaterial.new()
	(_rays.material as ShaderMaterial).shader = LIGHT_RAYS
	add_child(_rays)

	_snow = _make_snow()
	add_child(_snow)

	set_mood(null, {})


func _process(delta: float) -> void:
	var lean := ((_focus - Entity.SCREEN / 2) / (Entity.SCREEN / 2)).clamp(-Vector2.ONE, Vector2.ONE)
	var target := -lean * PARALLAX
	_shift = _shift.lerp(target, minf(1.0, PARALLAX_SPEED * delta))
	_place_painting()


## Shows `texture` with the look given by `mood` (see DEFAULT_MOOD).
func set_mood(texture: Texture2D, mood: Dictionary) -> void:
	var look := DEFAULT_MOOD.merged(mood, true)
	if texture != null:
		_painting.texture = texture
	_painting.modulate = look["tint"]
	var water := _painting.material as ShaderMaterial
	water.set_shader_parameter("caustics", look["caustics"])
	water.set_shader_parameter("light_color", look["light"])

	var rays := _rays.material as ShaderMaterial
	rays.set_shader_parameter("color", look["light"])
	rays.set_shader_parameter("strength", look["rays"])
	_rays.set_meta("sun_x", look["sun_x"])
	_snow.color = look["snow"]
	_crop_y = look["crop_y"]
	_place_painting()
	_place_rays()


## Covers `screen` (its size in pixels) when the field's top left corner
## is at `origin` on it. With `cover` the painting itself is scaled up to
## fill the screen; otherwise it fills the field and is mirrored around it.
func fit(origin: Vector2, screen: Vector2, cover: bool = false) -> void:
	_view = Rect2(-origin, screen)
	_cover_size = screen if cover else Entity.SCREEN
	_place_painting()
	_place_rays()

	# The snow falls over all of the screen and bubbles rise from its bottom.
	_snow.position = _view.get_center()
	_snow.emission_rect_extents = _view.size / 2
	_snow.amount = clampi(roundi(_view.get_area() / 11000.0), 40, 160)
	_bubbles.position = Vector2(_view.get_center().x, _view.end.y + 20)
	_bubbles.emission_rect_extents = Vector2(_view.size.x / 2, 4)


## Sets the point (in field coordinates) the painting leans away from,
## usually the player.
func follow(point: Vector2) -> void:
	_focus = point


func _place_painting() -> void:
	if _painting.texture == null:
		return
	# The painting keeps its proportions and is cropped to the area. It can be
	# bigger than that (it is drawn in 4K): one of its pixels covers `px_scale`
	# field pixels.
	var texture_size := _painting.texture.get_size()
	var ratio := _cover_size / texture_size
	var px_scale := maxf(ratio.x, ratio.y) * ZOOM
	var painted := texture_size * px_scale
	# Where the painting's top left corner is; the shift never uncovers an edge.
	var spare := _cover_size - painted
	var corner := (spare * Vector2(0.5, _crop_y) + _shift).clamp(spare, Vector2.ZERO)
	corner += (Entity.SCREEN - _cover_size) / 2
	(_painting.material as ShaderMaterial).set_shader_parameter("field_size", painted)
	_painting.position = _view.position
	_painting.scale = Vector2(px_scale, px_scale)
	_painting.region_rect = Rect2((_view.position - corner) / px_scale, _view.size / px_scale)


func _place_rays() -> void:
	_rays.position = _view.position
	_rays.size = _view.size
	var sun_x: float = Entity.SCREEN.x * float(_rays.get_meta("sun_x", 0.5))
	var rays := _rays.material as ShaderMaterial
	rays.set_shader_parameter("source", Vector2((sun_x - _view.position.x) / _view.size.x, -0.25))
	rays.set_shader_parameter("aspect", _view.size.x / _view.size.y)


## Specks drifting slowly down through the water.
func _make_snow() -> CPUParticles2D:
	var dot := GradientTexture2D.new()
	dot.width = 8
	dot.height = 8
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	dot.gradient = Gradient.new()
	dot.gradient.set_color(0, Color.WHITE)
	dot.gradient.set_color(1, Color(1, 1, 1, 0))

	var snow := CPUParticles2D.new()
	snow.texture = dot
	snow.amount = 80
	snow.lifetime = 16.0
	snow.preprocess = 16.0
	snow.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	snow.emission_rect_extents = Entity.SCREEN / 2
	snow.position = Entity.SCREEN / 2
	snow.direction = Vector2(0.3, 1.0)
	snow.spread = 35.0
	snow.gravity = Vector2.ZERO
	snow.initial_velocity_min = 4.0
	snow.initial_velocity_max = 14.0
	snow.angular_velocity_min = 0.0
	snow.scale_amount_min = 0.25
	snow.scale_amount_max = 0.8
	# Each speck fades in and out instead of popping up.
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.2, Color.WHITE)
	fade.add_point(0.8, Color.WHITE)
	snow.color_ramp = fade
	return snow


## Small, faint bubbles far away, behind the game's own bubbles.
func _make_bubbles() -> CPUParticles2D:
	var bubbles := CPUParticles2D.new()
	bubbles.texture = BUBBLE
	bubbles.amount = 16
	bubbles.lifetime = 22.0
	bubbles.preprocess = 22.0
	bubbles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	bubbles.direction = Vector2.UP
	bubbles.spread = 4.0
	bubbles.gravity = Vector2.ZERO
	bubbles.initial_velocity_min = 25.0
	bubbles.initial_velocity_max = 55.0
	bubbles.scale_amount_min = 0.3
	bubbles.scale_amount_max = 0.7
	bubbles.color = Color(0.8, 0.95, 1.0, 0.35)
	return bubbles
