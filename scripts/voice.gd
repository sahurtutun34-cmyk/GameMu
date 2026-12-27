extends RefCounted
# Реплики озвучены через Speko (Google TTS).
const LINES = {
	"Илюша... я в больнице.": "res://voice/v01.wav",
	"Полгода тишины": "res://voice/v02.wav",
	"Замок электрический": "res://voice/v03.wav",
	"Если слышишь мой голос": "res://voice/v04.wav",
	"Вы не спасатель": "res://voice/v05.wav",
	"Где моя сестра?": "res://voice/v06.wav",
	"Внизу. Под моргом.": "res://voice/v07.wav",
	"Они вырастили грибницу": "res://voice/v08.wav",
	"Объект Вера копирует": "res://voice/v09.wav",
	"Скорая разбилась": "res://voice/v10.wav",
	"Ты не он.": "res://voice/v11.wav",
	"Пациент Марков": "res://voice/v12.wav",
	"Илюша, не стреляй": "res://voice/v13.wav",
	"Ты ответил.": "res://voice/v14.wav",
	"Подожди... почему": "res://voice/v15.wav",
	"Из всех приёмников": "res://voice/v16.wav",
	"Прости, Вера.": "res://voice/v17.wav",
	"Вышка падает": "res://voice/v18.wav",
	"Я была в бункере": "res://voice/v19.wav",
	"Скорая. И за рулём": "res://voice/v20.wav",
	"Грибница запомнила": "res://voice/v21.wav",
	"Тогда эхо позовёт": "res://voice/v22.wav",
	"Рассвет.": "res://voice/v23.wav",
}

static func find(text):
	for key in LINES:
		if text.contains(key):
			return load(LINES[key])
	return null
