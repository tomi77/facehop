class_name AboutPanel
extends Control
## Okno „O grze”: krótki opis, link do kodu i wymagane informacje o licencji Godota.

const SOURCE_URL := "https://github.com/tomi77/facehop"

var _text := Label.new()
var _scroll := ScrollContainer.new()


func _init() -> void:
	visible = false
	# Zatrzymuje dotyk, żeby pod oknem nie dało się grać.
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 620)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)

	var title := Label.new()
	title.text = "Facehop %s" % ProjectSettings.get_setting("application/config/version", "")
	title.add_theme_font_size_override("font_size", 30)
	box.add_child(title)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.mouse_filter = Control.MOUSE_FILTER_PASS
	_text.add_theme_font_size_override("font_size", 18)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.add_child(_text)
	box.add_child(_scroll)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	box.add_child(buttons)
	_add_button(buttons, "Kod źródłowy", func() -> void: OS.shell_open(SOURCE_URL))
	_add_button(buttons, "Zamknij", hide)


func open() -> void:
	if _text.text == "":
		_text.text = about_text()
	_scroll.scroll_vertical = 0
	show()


## Licencja MIT wymaga pokazania swojej treści, a składniki Godota podania autorów.
static func about_text() -> String:
	var lines: Array[String] = [
		"Gra logiczna o patrzeniu z boku: to, co leży obok siebie na ekranie, naprawdę jest obok.",
		"",
		"Gra sama niczego nie wysyła. Postęp zapisuje się tylko na tym urządzeniu.",
		"",
		"Zrobiona w Godot Engine (godotengine.org), udostępnianym na licencji MIT:",
		"",
		Engine.get_license_text().strip_edges(),
		"",
		"Godot zawiera składniki innych autorów. Pełne treści ich licencji: godotengine.org/license",
		"",
	]
	for component: Dictionary in Engine.get_copyright_info():
		for part: Dictionary in component.parts:
			lines.append("%s (%s): %s" % [component.name, part.license, ", ".join(part.copyright)])
	return "\n".join(lines)


func _add_button(parent: Control, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 68)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 22)
	button.pressed.connect(action)
	parent.add_child(button)
