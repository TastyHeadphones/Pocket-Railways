extends RefCounted

const LOCALES := ["en", "zh_CN", "ru", "es_ES", "pt_BR", "de", "fr", "ja", "pl", "ko"]
const SOURCE := "res://i18n/railway.tsv"
var titles: Dictionary = {}

func register() -> void:
	var file := FileAccess.open(SOURCE, FileAccess.READ)
	if file == null:
		push_error("Localization catalog could not be opened.")
		return
	var header := file.get_line().split("\t")
	var translations: Array[Translation] = []
	for index in range(1, header.size()):
		var catalog := Translation.new()
		catalog.locale = header[index]
		translations.append(catalog)
	while not file.eof_reached():
		var row := file.get_line().split("\t")
		if row.size() != header.size():
			continue
		for index in translations.size():
			if not row[index+1].is_empty():
				translations[index].add_message(row[0], row[index+1])
				if row[0] == "LANG_NAME":
					titles[header[index+1]] = row[index+1]
	for catalog in translations:
		TranslationServer.add_translation(catalog)

static func resolve(requested: String) -> String:
	var locale := TranslationServer.standardize_locale(requested)
	if locale in LOCALES:
		return locale
	var language := locale.get_slice("_", 0)
	for candidate: String in LOCALES:
		if candidate.get_slice("_", 0) == language:
			return candidate
	return "en"

static func grouped(value: int) -> String:
	var separator := ","
	match TranslationServer.get_locale().get_slice("_", 0):
		"de", "es", "pt": separator = "."
		"fr", "ru", "pl": separator = " "
	var digits := str(absi(value))
	var output := ""
	for index in digits.length():
		if index > 0 and (digits.length()-index) % 3 == 0:
			output += separator
		output += digits[index]
	return ("−" if value < 0 else "") + output
