extends Node
## Loc - tiny localisation hook. Content lives in data/locale.json so adding a
## language is a data edit. Keys fall back to English and then to the caller's
## supplied default, which keeps UI code readable.

var language := "en"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func set_language(lang: String) -> void:
	if DB.locale.has(lang):
		language = lang


func available_languages() -> Array:
	return DB.locale.keys()


func t(key: String, fallback: String = "") -> String:
	var table: Dictionary = DB.locale_table(language)
	if table.has(key):
		return String(table[key])
	if language != "en":
		var english: Dictionary = DB.locale_table("en")
		if english.has(key):
			return String(english[key])
	return fallback if not fallback.is_empty() else key


func localize(text: String) -> String:
	## Exact-text localisation for strings built before a key-based pass.
	if language == "en" or text.is_empty():
		return text
	var table: Dictionary = DB.locale_text_table(language)
	return String(table.get(text, text))
