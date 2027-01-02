# Expedition Brothers · Где искать

Найди одну строку под задачу и открой только то, что в ней названо. Правила работы — [AGENTS.md](AGENTS.md).

| Задача | Точка входа |
|---|---|
| Проба Союза 0.1, F3, атлас, тесты и снимки | [Модуль и команды](godot/union/README.md) · [Галерея](docs/union-01/README.md) · [Проверки](godot/tests/union_check.gd) · [Съёмка](godot/tests/union_shoot.gd) |
| Новый чат, текущий этап | [Статус](STATUS.md), порядок — [Экономия контекста](AGENTS.md#экономия-контекста) |
| Управление, город, пергамент, камеры, караван и первые десять минут | [Путешествие](docs/design/WORLD-GAMEPLAY.md) |
| Фоновая жизнь, локальные встречи, исход чужого боя | [Симуляция](docs/design/WORLD-SIMULATION.md) · [R011](research/R011-pirates-simulation.md) |
| Инфраструктура мира, архетипы мест, услуги, типы встреч и угрозы в пути | [Места и встречи с жизнью мира](docs/design/INFRASTRUCTURE.md) |
| Условия победы и регионы беты | [Рабочая основа](docs/design/BETA.md) |
| Концепция, последствия, первая проба | [GDD, особенно §12](docs/GDD.md) · [План](docs/PLAN.md) · [Сценарий пробы](docs/design/WHITE-WING.md) |
| События, контракты, самостоятельные цели | [Архитектура приключений](docs/design/ADVENTURE-ARCHITECTURE.md) |
| Пергамент, сведения, выбор пути | [Карта капитана](docs/design/CAPTAIN-MAP.md) |
| Имя, найм, известность, места в отряде | [Свободные компании](docs/design/FREE-COMPANIES.md) |
| Как заинтересовать местом до прибытия | [Исследование Кайроса](docs/design/EXPLORATION.md) |
| Что решили и почему | [Решения](docs/DECISIONS.md) |
| Идея или открытый вопрос | [Реестр](docs/backlog/README.md), ищи по номеру или теме |
| Мир: народы, магия, история | [Библия мира](docs/WORLD-BIBLE.md), [лор](docs/LORE.md) |
| Регион или карта Кайроса | [Вики](docs/wiki/README.md) → страница региона, связи — [карта](docs/maps/README.md) |
| Концепт-арт локации | [Стандарт](docs/wiki/CONCEPT-ART.md) и страница региона |
| Разбор игр и источников | [Исследования](research/README.md) |
| Запуск, проверки и сборка Godot | [Описание проекта](godot/README.md) |
| Состояние и ограничения Godot | [Журнал](docs/GODOT-STATUS.md) |
| Изменить игру или карту | [Карта модулей](#карта-модулей) |
| Новый модуль или ревью | [Семь правил](AGENTS.md#семь-правил-архитектуры), [шаблон описания](docs/architecture/MODULE.md) |
| Правила, классы, персонажи первой концепции | [Архив](docs/ARCHIVE.md), только как источник |

## Карта модулей

Проект — [`godot/project.godot`](godot/project.godot), Godot 4.8. Пути ниже считаем от `godot/`. Две основные сцены, остальное они создают из кода: поход по главе `scenes/journey.tscn` (F5) и шоукейс перевала `scenes/main.tscn` (открой и нажми F6).

**Глава сделана по правилам первой концепции.** Карта показывает, где лежит код, и не утверждает правила новой игры.

Проверки в таблицах. Шоукейс: **данные** — `tests/region_check.gd`, **путь** — `tests/journey.gd`, **снимок** — `tests/shoot.gd`. Глава: **данные главы** — `tests/chapter_data.gd`, **сверка** с HTML-демкой — `tests/demo_trips.gd`, **случаи** — `tests/chapter_cases.gd`, **карточки** — `tests/play_cards.gd`, **поход** — `tests/chapter_walk.gd`, **снимок главы** — `tests/shoot_chapter.gd`. [Команды](godot/README.md#проверки).

### Поход по главе

Правила не знают о картинке, карта и карточки обращаются к ним через `Session`. Описания: [поход](godot/scripts/journey/README.md), [герои](godot/scripts/party/README.md), [встречи](godot/scripts/encounters/README.md), [бой](godot/scripts/battle/README.md), [карточки](godot/scripts/cards/README.md).

| Задача | Файл и функция | Связь для проверки | Минимальная проверка |
|---|---|---|---|
| Правила пути, время, ночлег, возврат на развилку | `scripts/journey/journey_state.gd` | Сигналы слушают `session.gd` и `journey.gd` | Поход, `-- rules`, сверка |
| Тексты мест, дорог и реплики, часы дорог, лавка и найм в местах | `data/journeys/chapter_one.json` | Имена мест и дорог совпадают с картой | Данные главы |
| Текст встречи, цена, награда, новая сцена | `data/encounters/chapter_one_events.json`, ищи по имени сцены | Имя сцены в `chapter_one.json` | Данные главы |
| Где и как часто случается встреча, отклики, строки итога | `data/encounters/chapter_one.json` | Отметки `flags` в сценах | Данные главы, карточки |
| Имена, подклассы, характеры, реплики героев | `data/heroes/heroes.json` | Порядок записей влияет на генератор | Данные главы, сверка |
| Состав, припасы, голод, усталость, найм, преемник | `scripts/party/party.gd`, `hero.gd` | Встречи, лагерь, бой | Случаи, сверка |
| Временный бой и оценка опасности | `scripts/battle/battle.gd`, `battle_unit.gd`, `battle_forecast.gd`, враги в `data/battle/foes.json` | Отчёт `battle_report.gd` | Сверка, случаи |
| Как бой выглядит | `scripts/battle/battle_stage.gd`, фон — [картина](godot/scripts/scenery/README.md) | Читает `Battle.events` | Снимок главы, `fight=6` |
| Рисунок встречи, привала, фон боя | `data/scenery/grounds.json`, `props.json`, `scripts/scenery/scenery.gd`, привал — `scripts/camp/camp_picture.gd` | `ground` и `props` сцены | Данные главы, снимок главы `scene=`, `camp`, `hour=22` |
| Белый Старец в походе | `scripts/journey/journey_vista.gd`, место — `vistas` в `data/regions/chapter_one.json` | Полёт `vista_show.gd`, пейзаж `vista_gaze.gd` общие с шоукейсом | `tests/chapter_vista.gd`, снимок главы `vista=gaze,17` |
| Образцы рисунков для просмотра | `scripts/samples/samples.gd` → `SHOWN` | Временная сцена, поход о ней не знает | Кнопка на заставке |
| Лечение, разговоры, сон, особые вечера | `scripts/camp/camp.gd`, `data/camp/evenings.json` | Карточки привала | Карточки, сверка |
| Летопись, отметки о решениях | `scripts/chronicle/chronicle.gd`, вид — `scripts/cards/chronicle_cards.gd` | Отметки читают встречи и лагерь | Карточки |
| Записи и загрузка | `scripts/saves/save_store.gd`, состав записи — `journey_state.gd` → `save`, `from` | Номер `FORMAT` | Поход, `-- map x1`, случаи |
| Текст и кнопки любой карточки | [Таблица карточек](godot/scripts/cards/README.md) | Проверки нажимают кнопки по подписи | Карточки, снимок главы `card=` |
| Часы, припасы, верхние кнопки, реплики на экране | `scripts/journey/journey_hud.gd` → `refresh` | Читает `Session` | Снимок главы, широкий и узкий экран |
| Выбор дороги на карте | `scripts/journey/road_signs.gd` | Касания приходят из `map_camera.gd` | Снимок главы `f:e0:pick=e1a` |
| Камера похода, следы спутников, встречный, лагерь на карте | `scripts/journey/journey.gd` → `_camera`, `behind`, `_meet`, `_sync_camp` | Место для лагеря ищет `region.gd` → `free_spot` | Поход, `-- map x1` |
| Подключить новую игровую систему | Своя папка в `scripts`, объект внутри `JourneyState`, место — дорога и доля пути, а не координаты | Состояние не знает о картинке, система сама умеет `save` и `restore` | Поход |

### Общие модули карты

Ими пользуются обе сцены. После правки запускай проверки и главы, и шоукейса.

| Задача | Файл |
|---|---|
| Кривая дороги: точка, направление, расстояние | `scripts/road_path.gd` |
| Масштаб, перетаскивание, щипок, касание | `scripts/map_camera.gd` |
| Чёткость и плотность экрана | `scripts/screen_quality.gd` |
| Цвета, шрифты и вид кнопок | `scripts/ui_look.gd` |
| Много рисунков одной сеткой: лес, тени | `scripts/quad_mesh_2d.gd` |

### Поведение карты и шоукейса

| Задача | Файл и функция | Связь для проверки | Минимальная проверка |
|---|---|---|---|
| Ход отряда, остановка, конец пути | `scripts/main.gd` → `advance`, `_advance_map`, `toggle_go` | Время суток, туман войны | Путь |
| Камера карты: масштаб, следование, края | `scripts/map_camera.gd`, цель камеры в `scripts/main.gd` → `_camera` | Нырок к отряду начинается с этой камеры | F5: приблизить, отдалить, утащить карту к краю |
| Переход с карты к раскрытию и обратно | `scripts/vista_show.gd` → `_fly`, скорость на стыке — `VistaGaze.SWAP_SPEED`, ключи камеры в данных | Общий для главы и шоукейса. Первый кадр сцены должен совпасть с последним кадром карты | `tests/vista_flight.gd`, путь, кнопка «К Белому Старцу» |
| Раскрытие взглядом вверх | `scripts/vista_gaze.gd`, ключи камеры и краски в данных: `vistas` → `elder` | Титр в `scripts/hud.gd`, тема в `scripts/sound_scape.gd` | Снимок `gaze:17` |
| Пейзаж сбоку | `scripts/vista_side.gd`, слои в данных: `vistas` → `gorge` | Туманная завеса `veil` в `scripts/main.gd` | Снимок `side:9` |
| Туман войны: дальность, скорость, что закрывает обзор | `scripts/war_fog.gd` → `look`, `_cast`, `_step_rows` | Высоты гор и `elevation` в данных | Путь, снимок `walk:900` |
| Растекание краски, пергамент, бледнеющая память | `shaders/ink.gdshaderinc` → `bleed`, `paper`, `memory` | Все шейдеры карты и раскрытия | Снимки карты и раскрытия |
| Смена суток, цвет, длина теней | `scripts/daylight.gd` → `KEYS`, `set_hour` | Общие параметры шейдеров `g_tint`, `g_haze`, `g_night`, `g_sun` | «Ещё» → ползунок времени |
| Горы, деревья, тени, облака, птицы, дым на карте | `scripts/map_view.gd` → `_build_mountains`, `_build_trees`, `_build_props`, `_build_air`, `animate` | `shaders/stand.gdshaderinc`, `map_shadow.gdshader` | Снимок `walk:900` |
| Размер и шаг героев | `scripts/map_view.gd` → `HERO_H`, `HERO_GAP`, `pose_hero` | Пейзаж сбоку берёт те же размеры | F5, «Ещё» → размер героев |
| Кнопки, часы, титры | `scripts/hud.gd` | Читает состояние `main.gd` напрямую | F5, узкое и широкое окно |
| Музыка, ветер, костёр, бой, короткие звуки | `scripts/sound_scape.gd`, файлы в `audio/`, сборка `tools/make_audio.py` и `make_sounds.py` | Режим и близость особого места из `main.gd`, `around` и `play` из `journey.gd` | На слух |

### Данные и ресурсы

[Форматы файлов](godot/data/README.md).

| Задача | Где менять | Связь для проверки | Минимальная проверка |
|---|---|---|---|
| Карта главы: дороги, реки, горы, дома, вид местности | `data/regions/chapter_one.json`, затем `python3 tools/regions/build_region.py chapter_one` | Дорога рисуется по тем же точкам, по которым идёт отряд | Команда пишет «ничего» в обеих строках «закрыто», данные главы, снимок |
| Вид дорог, рек, берегов, травы на карте главы | `shaders/map_land.gdshader` | Поля расстояний из сборщика | Снимок главы |
| Цвет земли, густота леса, малые холмы | `tools/painter/land.cpp`, `tools/regions/build_region.py` | Картинки `art/chapter_one` пересобираются | Снимок главы |
| Новые предметы главы | `tools/painter/props_chapter.cpp` | Атлас `art/chapter_one/map/atlas.webp` | Снимок главы |
| Шоукейс: передвинуть гору, дерево, надпись, туман, облако | `data/regions/region_01_pass.json` → `massifs`, `trees`, `labels`, `mist`, `clouds` | Обзор отряда, вид у места раскрытия | Данные, F5 |
| Шоукейс: изменить дорогу | `road` в том же файле **и** рисунок земли `art/region_01/map/gr.webp` | Дорога нарисована на земле, данные ведут только отряд | Данные, путь, глазами вся дорога |
| Шоукейс: добавить особое место | Новая запись в `vistas` (`side` или `gaze`) и картинки в `art/region_01/vista`. Второе раскрытие `gaze` пока требует правки `_build_ground` | Порядок мест по дороге | Данные, кнопка места |
| Как читается регион | `scripts/region.gd`. Имя шоукейса задано в `scripts/main.gd` → `_ready`, имя края главы — в файле похода | Все виды карты | Данные, путь |
| Заменить рисунок горы | Одинаковые имя и размер в `art/region_01/map` (краска) и `sketch` (чернила) | Размеры в `data/regions/region_01_art.json` | Данные, снимок |
| Нарисовать новые горы программой | `tools/painter`, упаковка `tools/pack_art.py`, исходники `tools/source` | [Пересборка картинок](godot/README.md#пересборка-картинок) | Снимок |
| Листы героев шоукейса | `tools/heroes/render.js` → `art/heroes` | 12 кадров в строке, 4 строки | Снимок |
| Фигурки подклассов, врагов и встречных в главе | `tools/heroes/looks.js` (вид — `figure.js`, `foe.js`, `folk.js`, спина — `back.js`) и `pack_looks.py` → `art/looks`, `art/backs`, `art/foes`, `art/folk` | Кадры читает `scripts/look_sheet.gd`, имя листа даёт `Hero.look()` | Данные главы, снимок главы |
| Земля, дали, повозки, шатры для картин | `tools/painter/scene_land.cpp`, `scene_props.cpp`, затем `python3 tools/painter/pack_scenes.py [имя]` → `art/scenery` | Имена в `data/scenery` | Данные главы, снимок главы |
| Сборка для браузера и Windows | `export_presets.cfg`, `web/shell.html`, `tools/build_web.py` | [Команды](godot/README.md#сборка) | Полный экспорт |

### Большие файлы

Целиком не открывай, ищи нужный раздел по ключу.

| Файл | Что учесть |
|---|---|
| `data/regions/chapter_one_scatter.json`, 280 КБ | Пишет программа, руками не править |
| `data/encounters/chapter_one_events.json`, 87 КБ | Ищи сцену по имени |
| `data/regions/region_01_pass.json`, 60 КБ | 43 КБ занимает строка `trees` |
| `data/regions/region_01_vale_trees.json`, 49 КБ | Деревья долины шоукейса |
| `tests/data/demo_trips.json` | Записи для сверки, руками не править |

`region_01` в именах файлов — условный перевал для показа. Это не регион А и не 01 «Песчаный край».

## Как поддерживать

Изменил путь, владельца данных или проверку — исправь строку здесь в том же коммите. Подробности модуля держи в README рядом с ним.
