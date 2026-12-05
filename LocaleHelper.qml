import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common

Item {
    id: helper
    visible: false
    width: 0
    height: 0

    property string pluginId: "blacksharkBattery"
    property var pluginData: null
    property string fallbackLanguage: "auto"
    property string savedLangFromFile: ""

    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string configDir: homeDir + "/.config/blackshark"
    readonly property string pluginDir: Qt.resolvedUrl(".").toString().replace(/^file:\/\//, "").replace(/\/$/, "")
    readonly property string sysLocale: Quickshell.env("LC_ALL") || Quickshell.env("LC_MESSAGES") || Quickshell.env("LANG") || Qt.locale().name || "en"

    readonly property var _enDict: ({
        // Tabs & Sections
        "Основные": "General",
        "Звук": "Sound",
        "Микрофон": "Microphone",
        "Язык интерфейса": "Interface Language",
        "Язык плагина": "Plugin Language",
        "Авто (язык системы)": "Auto (System Language)",
        "English": "English",
        "Русский": "Русский",
        "Определён язык системы: ": "Detected system language: ",
        "Поиск языка (Русский, English, 中文, Deutsch, 日本語...)": "Search language (English, Русский, 中文, Deutsch, 日本語...)",

        // General Tab - Hardware Settings
        "Аппаратные параметры гарнитуры (Onboard DSP)": "Headset Hardware Settings (Onboard DSP)",
        "Автоотключение при простое": "Auto-Off Idle Timer",
        "Время бездействия наушников до автоматического выключения питания": "Inactivity time before the headset automatically powers off",
        "Выключено": "Off",
        "5 минут": "5 minutes",
        "10 минут": "10 minutes",
        "15 минут": "15 minutes",
        "20 минут": "20 minutes",
        "30 минут": "30 minutes",
        "45 минут": "45 minutes",
        "60 минут": "60 minutes",
        "90 минут": "90 minutes",
        "120 минут (2 часа)": "120 minutes (2 hours)",
        "Своё значение...": "Custom...",
        "Своё значение автоотключения (минут)": "Custom Auto-Off Timer (minutes)",
        "Укажите количество минут (от 1 до 255) и нажмите Enter": "Enter minutes (1 to 255) and press Enter",
        "например, 25": "e.g., 25",
        "Индикатор LED на донгле": "Dongle LED Indicator",
        "Управление индикацией на беспроводном USB-адаптере 2.4 GHz": "Control the LED indicator on the 2.4 GHz wireless USB dongle",
        "Выключен (Off)": "Off",
        "Статус подключения (Белый)": "Connection Status (White)",
        "Статус батареи (Зел / Желт / Красн)": "Battery Status (Green / Yellow / Red)",
        "Предупреждение о разряде (Мигающий)": "Low Battery Warning (Blinking)",
        "Режим «Не беспокоить» (DND)": "Do Not Disturb (DND)",
        "Блокировать звонки по Bluetooth во время игры на 2.4G": "Block Bluetooth calls while gaming on 2.4 GHz",

        // General Tab - Tray Builder
        "Конструктор меню трея (Порядок и видимость блоков)": "Tray Menu Builder (Section Order & Visibility)",
        "Настройте состав и расположение блоков в выпадающем окне меню трея. Используйте кнопки со стрелками для изменения порядка блоков сверху вниз, а кнопку «В трее / Скрыт» для включения или скрытия нужных блоков.": "Customize the sections and layout in the tray popout menu. Use the arrow buttons to reorder sections top-to-bottom, and the \"In Tray / Hidden\" button to toggle visibility.",
        "Сбросить порядок меню": "Reset Menu Order",
        "В трее": "In Tray",
        "Скрыт": "Hidden",
        "Интерфейс трея": "Tray Interface",
        "Порядок блоков меню сброшен к исходному": "Menu section order reset to default",

        // Tray Section Names & Descriptions
        "Полоса заряда аккумулятора": "Battery Level Bar",
        "Цветной прогресс-бар уровня батареи гарнитуры": "Colored progress bar of headset battery level",
        "Предупреждение о выводе звука": "Audio Output Warning",
        "Кнопка переключения, если звук направлен мимо гарнитуры": "Quick switch button when audio is routed away from the headset",
        "Громкость и микрофон": "Volume & Microphone",
        "Регулятор громкости звука и кнопка отключения микрофона": "Volume slider and microphone mute toggle",
        "Улучшения звука (Synapse)": "Audio Enhancements (Synapse)",
        "Быстрые переключатели Bass Boost, Voice Clarity и Normalization": "Quick toggles for Bass Boost, Voice Clarity, and Normalization",
        "Быстрые кнопки Bass Boost, Voice Clarity и Normalization": "Quick toggles for Bass Boost, Voice Clarity, and Normalization",
        "Самопрослушивание (Sidetone)": "Sidetone (Mic Monitoring)",
        "Быстрое переключение и громкость мониторинга микрофона": "Quick toggle and volume for microphone monitoring",
        "Аппаратный эквалайзер (DSP)": "Hardware Equalizer (DSP)",
        "Кнопки выбора пресетов и 10-полосный редактор частот": "Preset buttons and 10-band frequency editor",
        "Кнопка EasyEffects": "EasyEffects Button",
        "Кнопка быстрого запуска аудиопроцессора EasyEffects": "Quick launch button for EasyEffects audio processor",

        // General Tab - Pill, Thresholds, Calibration, Alerts
        "Строка состояния в панели задач (DankBar Pill)": "Taskbar Status Pill (DankBar)",
        "Отображать процент заряда батареи": "Show Battery Percentage",
        "Показывать числовой процент (например, 79%) в панели задач": "Display numeric percentage (e.g. 79%) in the taskbar",
        "Отображать приблизительное время работы": "Show Estimated Battery Time",
        "Показывать расчётное время (~40ч 00м) рядом с процентами в панели задач": "Display estimated remaining time (~40h 00m) next to the percentage",
        "Индикация заглушенного микрофона": "Muted Microphone Indicator",
        "Отображать красную иконку mic_off в панели, когда микрофон заглушен": "Show a red mic_off icon in the panel when the microphone is muted",
        "Пороги уведомлений заряда": "Battery Alert Thresholds",
        "Порог предупреждения (жёлтый)": "Warning Threshold (Yellow)",
        "Уровень заряда для желтой иконки в панели и отправки предупреждения": "Battery level for yellow panel icon and low battery warning",
        "Критический порог (красный)": "Critical Threshold (Red)",
        "Уровень заряда для красного цвета тревоги и критического уведомления": "Battery level for red alert color and critical notification",
        "Калибровка автономности": "Battery Life Calibration",
        "Игровой режим (2.4 GHz Ultra + микрофон)": "Gaming Mode (2.4 GHz Ultra + Mic)",
        "Расчетное время работы от 100% до 0% при максимальной нагрузке": "Estimated runtime from 100% to 0% under heavy load",
        " ч": " h",
        "Легкий режим (музыка / Bluetooth)": "Light Mode (Music / Bluetooth)",
        "Расчетное время при стандартном прослушивании звука": "Estimated runtime during standard audio playback",
        "Оповещения": "Notifications",
        "Уведомление о 100% заряде": "Full Charge (100%) Notification",
        "Отправлять уведомление, когда гарнитура на проводе полностью зарядилась": "Send a notification when the wired headset reaches 100% charge",
        "Звуковой сигнал при низком заряде": "Low Battery Sound Alert",
        "Воспроизводить системный сигнал при достижении порога разрядки": "Play a system sound when the low battery threshold is reached",

        // Sound Tab - Enhancements & Spatial
        "Улучшения звука гарнитуры (Стиль Razer Synapse)": "Headset Audio Enhancements (Razer Synapse Style)",
        "Bass Boost (Насыщение басов)": "Bass Boost",
        "Студийное насыщение суб-баса гармониками до 100 Гц без искажения средних и высоких частот": "Studio sub-bass harmonic saturation up to 100 Hz without muddying mids or highs",
        " дБ": " dB",
        "Voice Clarity (Четкость речи тиммейтов)": "Voice Clarity",
        "Студийное выделение диапазона человеческой речи (1–4 кГц) в играх и Discord": "Studio vocal presence boost (1–4 kHz) for games and Discord",
        "Sound Normalization (Нормализация звука)": "Sound Normalization",
        "Сглаживает динамический диапазон: тихие шаги отчетливее, громкие взрывы мягче": "Smooths dynamic range: quiet footsteps clearer, loud explosions softer",
        "7.1 Spatial Audio (Виртуальный объёмный звук)": "7.1 Spatial Audio (Virtual Surround)",
        "Аппаратная 8-канальная бинауральная виртуализация (HeSuVi Convolver) для позиционирования шагов в играх": "8-channel binaural virtualization (HeSuVi Convolver) for pinpoint footstep positioning",
        "Профиль пространственного звука (HRIR):": "Spatial Audio Profile (HRIR):",
        "Тест каналов 7.1": "7.1 Channel Test",
        "Razer THX Spatial (Игровой)": "Razer THX Spatial (Gaming)",
        "Sennheiser GSX (CS2/Киберспорт)": "Sennheiser GSX (CS2 / Esports)",
        "Dolby Atmos (Кино/Музыка)": "Dolby Atmos (Cinema / Music)",
        "DTS Headphone:X": "DTS Headphone:X",
        "Sound BlasterX (Сцена)": "Sound BlasterX (Wide Stage)",
        "Creative CMSS-3D": "Creative CMSS-3D",
        "Waves Nx (Студийное 3D)": "Waves Nx (Studio 3D)",
        "Windows Sonic": "Windows Sonic",

        // Sound Tab - EQ Mode & Presets
        "Управление эквалайзером (DSP & Studio EQ)": "Equalizer Control (DSP & Studio EQ)",
        "Выберите режим эквалайзера: аппаратный DSP чипа гарнитуры (0 мс задержки, 10 полос) или программный студийный 64-bit EQ в EasyEffects (Hi-Res IIR фильтры, шаг 0.5 dB). Режимы взаимно исключают друг друга во избежание фазовых искажений и клиппинга.": "Choose equalizer mode: headset onboard DSP chip (0 ms latency, 10 bands) or 64-bit Studio EQ in EasyEffects (Hi-Res IIR filters, 0.5 dB step). Modes are mutually exclusive to avoid phase distortion and clipping.",
        "Аппаратный DSP (Чип)": "Hardware DSP (Chip)",
        "АКТИВЕН": "ACTIVE",
        "ВЫКЛ": "OFF",
        "Обработка напрямую в чипе гарнитуры. Нулевая задержка (0 мс), диапазон -9..+6 dB с шагом 1 dB. Идеально для соревновательных игр (CS2, Apex) и экономии ресурсов.": "Processed directly on the headset chip. Zero latency (0 ms), -9..+6 dB range in 1 dB steps. Ideal for competitive games (CS2, Apex) and saving CPU.",
        "Студийный 64-bit EQ": "Studio 64-bit EQ",
        "64-bit IIR фильтрация в PipeWire через EasyEffects. Точная коррекция AutoEQ, диапазон -15..+15 dB с шагом 0.5 dB. Максимальное Hi-Fi качество музыки и фильмов.": "64-bit IIR filtering in PipeWire via EasyEffects. Precise AutoEQ correction, -15..+15 dB range in 0.5 dB steps. Maximum Hi-Fi quality for music and movies.",
        "Студийный режим активен: чип гарнитуры зафиксирован в Flat (0 dB) для чистейшего исходного сигнала. Вся эквализация выполняется в 64-bit float EasyEffects.": "Studio mode active: headset chip is locked to Flat (0 dB) for the purest raw signal. All equalization runs in 64-bit float EasyEffects.",
        "Аппаратный режим активен: эквалайзер в EasyEffects полностью отключён. Звук обрабатывается встроенным DSP гарнитуры с нулевой задержкой.": "Hardware mode active: EasyEffects equalizer is completely bypassed. Audio is processed by the headset's built-in DSP with zero latency.",
        "Пресеты аппаратного DSP ({count})": "Hardware DSP Presets ({count})",
        "Пресеты студийного EQ ({count})": "Studio EQ Presets ({count})",
        "Создать аппаратный пресет": "Create Hardware Preset",
        "Импорт в Аппаратный EQ (Чип)...": "Import to Hardware EQ (Chip)...",
        "Создание нового профиля аппаратного эквалайзера": "Create New Hardware Equalizer Profile",
        "Введите название (например: Рок, Вокал, CS2 Bass...)": "Enter name (e.g., Rock, Vocal, CS2 Bass...)",
        "Создать и настроить": "Create & Configure",
        "Отмена": "Cancel",
        "Заводской": "Factory",
        "Пользовательский": "Custom",
        "Активен в чипе": "Active in Chip",
        "Активен": "Active",
        "Выбрать": "Select",
        "Свернуть": "Collapse",
        "Настроить": "Configure",
        "Сохранить и применить": "Save & Apply",
        "Сбросить к заводским": "Reset to Factory",
        "Сбросить в 0 dB": "Reset to 0 dB",
        "Все в 0 dB": "All to 0 dB",
        "Создать студийный пресет": "Create Studio Preset",
        "Импорт в Студийный EQ...": "Import to Studio EQ...",
        "Открыть EasyEffects": "Open EasyEffects",
        "Открыто окно EasyEffects": "EasyEffects window opened",
        "Считать из EasyEffects": "Read from EasyEffects",
        "Создание нового профиля студийного эквалайзера (EasyEffects 64-bit)": "Create New Studio Equalizer Profile (EasyEffects 64-bit)",
        "Введите название (например: AutoEQ Harman, Jazz Master, Hi-Fi Bass...)": "Enter name (e.g., AutoEQ Harman, Jazz Master, Hi-Fi Bass...)",
        "Активен в EasyEffects": "Active in EasyEffects",
        "Авто-Preamp": "Auto-Preamp",
        "Компенсация цифрового клиппинга при усилении частот": "Digital clipping compensation when boosting frequencies",
        "Настроить в EasyEffects...": "Configure in EasyEffects...",
        "Открыто окно EasyEffects. Настройте эквалайзер и нажмите «Считать из EasyEffects».": "EasyEffects window opened. Adjust the equalizer and click \"Read from EasyEffects\".",
        "Папка профилей (~/.config/blackshark)": "Profiles Folder (~/.config/blackshark)",
        "FPS (Шаги)": "FPS (Footsteps)",

        // Mic Tab
        "Самопрослушивание (Post-DSP Sidetone)": "Sidetone (Post-DSP Monitoring)",
        "Мониторинг собственного голоса в наушниках после всех фильтров в реальном времени": "Real-time monitoring of your own voice in the headset after all filters",
        "Улучшения микрофона (Стиль Razer Synapse)": "Microphone Enhancements (Razer Synapse Style)",
        "Шумовой порог микрофона (Voice Gate)": "Microphone Noise Gate (Voice Gate)",
        "Отсекает фоновый шум, звуки дыхания и щелчки клавиш, когда вы молчите": "Cuts background noise, breathing, and keyboard clicks when you are silent",
        "Очистка голоса (AI Clear Voice / RNNoise)": "Voice Clarity (AI Clear Voice / RNNoise)",
        "Интеллектуальная фильтрация шума вентиляторов, клавиатуры и комнатного эха": "AI filtering for fan noise, keyboard clicks, and room echo",
        "Авто-нормализация речи (Mic Normalization)": "Auto Speech Normalization (Mic Normalization)",
        "Автоматическое выравнивание громкости тихой и громкой речи без искажений": "Automatically levels quiet and loud speech without distortion",
        "Профили эквалайзера микрофона (Mic EQ Profiles)": "Microphone EQ Profiles",
        "10-полосный эквалайзер микрофона (32 Hz – 16 kHz, от -12 dB до +12 dB). Создавайте свои профили под стримы, игры или общение, настраивайте частоты в реальном времени с контролем через самопрослушивание или импортируйте готовые профили из файлов.": "10-band microphone equalizer (32 Hz – 16 kHz, -12 dB to +12 dB). Create custom profiles for streaming, gaming, or calls, tune frequencies in real time via Sidetone, or import presets from files.",
        "Создать свой профиль": "Create Custom Profile",
        "Импорт из файлов EQ": "Import from EQ Files",
        "Открыт микрофонный процессор EasyEffects": "EasyEffects microphone processor opened",
        "Создание нового профиля микрофона": "Create New Microphone Profile",
        "Введите название (например: Стрим, Радио, Подкаст, Теплый голос...)": "Enter name (e.g., Stream, Radio, Podcast, Warm Voice...)",
        "Сохранить профиль": "Save Profile",
        "Открыт микрофон в EasyEffects. Настройте эквалайзер и нажмите «Считать из EasyEffects».": "EasyEffects microphone opened. Adjust the equalizer and click \"Read from EasyEffects\".",
        "Системные аудиоинструменты микрофона": "System Microphone Audio Tools",
        "Для расширенной обработки микрофона (нейросетевое шумоподавление RNNoise, параметрический эквалайзер PipeWire, VST-плагины компрессора) используйте EasyEffects или системный микшер звука.": "For advanced microphone processing (RNNoise AI suppression, PipeWire parametric EQ, VST compressor plugins), use EasyEffects or system sound settings.",
        "Открыть EasyEffects (Микрофон)": "Open EasyEffects (Microphone)",
        "Системные настройки звука": "System Sound Settings",
        "Графический (10 полос)": "Graphic (10-Band)",
        "Параметрический (IIR)": "Parametric (IIR)",
        "Добавить фильтр": "Add Filter",
        "В EasyEffects не найден эквалайзер вывода": "Output equalizer not found in EasyEffects",
        "В EasyEffects не найден эквалайзер микрофона": "Microphone equalizer not found in EasyEffects",
        "Выбор файла недоступен": "File picker unavailable",
        "Установите zenity, kdialog или PySide6 для диалога импорта": "Install zenity, kdialog, or PySide6 for the import dialog",
        "По умолчанию (Чистый голос)": "Default (Clean Voice)",
        "Усиление микрофона (Mic Boost)": "Mic Boost",
        "Вещание (Broadcast / Стрим)": "Broadcast / Stream",
        "Конференция (Conference)": "Conference",

        // Toasts & Messages (Settings.qml)
        "Студийный EQ": "Studio EQ",
        "Аппаратный EQ": "Hardware EQ",
        "Эквалайзер микрофона": "Microphone EQ",
        "Эквалайзер (DSP)": "Equalizer (DSP)",
        "Эквалайзер": "Equalizer",
        "Ошибка": "Error",
        "Считано, сохранено и применено: «{name}» ({filters} фильтров, Pre-Amp: {preamp} dB)": "Read, saved, and applied: \"{name}\" ({filters} filters, Pre-Amp: {preamp} dB)",
        "Считано, сохранено и применено: «{name}» ({filters} полос)": "Read, saved, and applied: \"{name}\" ({filters} bands)",
        "Импортирован профиль: {name}": "Imported profile: {name}",
        "Импортирован пресет: {name}": "Imported preset: {name}",
        "Пресет «{name}» сохранен в гарнитуру": "Preset \"{name}\" saved to headset",
        "Пресет «{name}» сброшен к заводским": "Preset \"{name}\" reset to factory defaults",
        "Пресет «{name}» сброшен к 0 dB": "Preset \"{name}\" reset to 0 dB",
        "Пресет «{name}» удален": "Preset \"{name}\" deleted",
        "Введите название для пресета": "Enter a name for the preset",
        "Имя «{name}» зарезервировано для заводских пресетов": "Name \"{name}\" is reserved for factory presets",
        "Пресет «{name}» уже существует": "Preset \"{name}\" already exists",
        "Создан пресет «{name}». Настройте частоты ниже.": "Created preset \"{name}\". Adjust frequencies below.",
        "Чип гарнитуры переведён в Flat (0 дБ) • 64-bit EQ активен": "Headset chip set to Flat (0 dB) • 64-bit EQ active",
        "Активирован чип гарнитуры (0 мс) • EasyEffects EQ: Обход": "Headset chip activated (0 ms) • EasyEffects EQ: Bypass",
        "Чип переведён в Flat (0 дБ) • 64-bit EQ активен": "Chip set to Flat (0 dB) • 64-bit EQ active",
        "Активирован DSP гарнитуры (0 мс) • EasyEffects EQ: Обход": "Headset DSP activated (0 ms) • EasyEffects EQ: Bypass",
        "Pre-Amp установлен: {val} dB": "Pre-Amp set: {val} dB",
        "Должен оставаться хотя бы 1 фильтр": "At least 1 filter must remain",
        "Пресет «{name}» сохранен в EasyEffects": "Preset \"{name}\" saved to EasyEffects",
        "Пресет «{name}» сброшен в 0 dB": "Preset \"{name}\" reset to 0 dB",
        "Активирован пресет «{name}»": "Preset \"{name}\" activated",
        "Активирован профиль «{name}»": "Profile \"{name}\" activated",
        "Активирован профиль: {name}": "Profile activated: {name}",
        "Профиль с таким именем уже существует": "A profile with this name already exists",
        "Профиль «{name}» сброшен": "Profile \"{name}\" reset",
        "Профиль «{name}» удален": "Profile \"{name}\" deleted",
        "Профиль «{name}» сохранен": "Profile \"{name}\" saved",
        " кГц": " kHz",
        " Гц": " Hz",

        // BlackSharkBattery.qml (Tray & Popout)
        "Аккумулятор полностью заряжен (100%). Кабель можно отключить": "Battery fully charged (100%). You can unplug the cable",
        "Низкий уровень заряда (осталось {time})": "Low battery ({time} remaining)",
        "Критический уровень! Подключите кабель питания": "Critical battery! Connect the power cable",
        "Критический заряд! Подключите кабель питания": "Critical battery! Connect the power cable",
        "Микрофон гарнитуры": "Headset Microphone",
        "Заглушен (Muted)": "Muted",
        "Активен (Включен)": "Active (Unmuted)",
        "Гарнитура не подключена": "Headset disconnected",
        "Настройки RHS (Razer Headset Studio)": "RHS Settings (Razer Headset Studio)",
        "Студия звука, 7.1 Spatial, DSP микрофона и питание для Razer BlackShark и Kraken": "Audio Studio, 7.1 Spatial, Mic DSP & Battery for Razer BlackShark & Kraken",
        "Звук идет не в гарнитуру": "Audio not routed to headset",
        "В гарнитуру": "To Headset",
        "Микрофон заглушен (Muted)": "Microphone Muted",
        "Микрофон активен (Говорите)": "Microphone Active (Speak)",
        "Вкл": "On",
        "Выкл": "Off",
        "Громкость:": "Volume:",
        "Чип (0 мс)": "Chip (0 ms)",
        "Студийный 64-bit": "Studio 64-bit",
        "Чип: 10 полос (0 мс) • EasyEffects EQ: Обход": "Chip: 10-band (0 ms) • EasyEffects EQ: Bypass",
        "Чип: Flat (0 дБ) • EasyEffects EQ активен": "Chip: Flat (0 dB) • EasyEffects EQ active",
        "Импорт EQ...": "Import EQ...",
        "Предпросмотр: Вкл": "Preview: On",
        "Предпросмотр: Выкл": "Preview: Off",
        "Сброс": "Reset",
        "Сохранить": "Save",
        "Насыщение басов включено": "Bass Boost enabled",
        "Насыщение басов выключено": "Bass Boost disabled",
        "Четкость речи включена": "Voice Clarity enabled",
        "Четкость речи выключена": "Voice Clarity disabled",
        "Нормализация звука включена": "Sound Normalization enabled",
        "Нормализация звука выключена": "Sound Normalization disabled",
        "Пространственный 7.1 звук включен": "7.1 Spatial Audio enabled",
        "Пространственный 7.1 звук выключен": "7.1 Spatial Audio disabled",
        "Самопрослушивание": "Sidetone",
        "Sidetone включен (Post-DSP)": "Sidetone enabled (Post-DSP)",
        "Sidetone выключен": "Sidetone disabled",
        "Аудио переключено": "Audio Switched",
        "Основным выводом установлена гарнитура {name}": "{name} set as default audio output",
        "Подключено": "Connected",
        "Режим: Студийный 64-bit EQ (EasyEffects)": "Mode: Studio 64-bit EQ (EasyEffects)",
        "Устройство и вывод звука": "Headset & Audio Output",
        "Устройство не обнаружено": "Device not detected",
        "Аппаратный DSP + 64-bit EQ": "Hardware DSP + 64-bit EQ",
        "Студийный 64-bit DSP (EasyEffects)": "Studio 64-bit DSP (EasyEffects)",
        "Обновить": "Refresh",
        "Целевое аудиоустройство (для 3.5 мм аналога или ручного выбора):": "Target audio device (for 3.5mm analog or manual selection):",
        "Целевой микрофон (ручной выбор входа):": "Target microphone (manual input selection):",
        "Авто (Razer)": "Auto (Razer)",
        "HyperSense (аппаратный виброконтроллер)": "HyperSense (hardware haptic controller)",
        "Game/Chat DAC (автоприоритет Game)": "Game/Chat DAC (Game priority)",
        "Активирован пресет: {name}": "Preset activated: {name}",
        "Студийный EQ сохранен": "Studio EQ saved",
        "Сброшено к исходным значениям пресета": "Reset to preset defaults",
        "Эквалайзер сохранен": "Equalizer saved",
        "Пресет «{name}» сохранен в памяти гарнитуры": "Preset \"{name}\" saved to headset memory",
        "Успешно добавлено профилей: {count}": "Successfully imported profiles: {count}",
        "Команда скопирована": "Command copied",
        "Требуется донастройка системы": "System setup required",
        "Определена система: ": "Detected OS: ",
        "Проверка системных компонентов": "System dependency check",
        "Проверить": "Re-check",
        "Не найдены компоненты: {items}": "Missing components: {items}",
        "Добавьте в NixOS configuration.nix:": "Add to NixOS configuration.nix:",
        "Установите для вашей ОС:": "Install for your OS:",
        "Копировать": "Copy",
        "Нет прав записи USB HID (/dev/hidraw*) для аппаратного DSP. Выполните:": "No USB HID write permission (/dev/hidraw*) for hardware DSP. Run:",
        "~{h}ч {m}м": "~{h}h {m}m",
        "~{h}ч": "~{h}h"
    })

    property var _locales: ({})
    FileView {
        id: localesWatcher
        path: helper.pluginDir + "/locales.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                var parsed = JSON.parse(localesWatcher.text() || "{}");
                if (parsed && typeof parsed === "object") {
                    helper._locales = parsed;
                }
            } catch (_) {}
        }
    }

    FileView {
        id: languageFileWatcher
        path: helper.configDir + "/language.txt"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            var val = (languageFileWatcher.text() || "").trim();
            if (val) {
                helper.savedLangFromFile = val;
            }
        }
    }

    function resolveLang(mode) {
        if (mode && mode !== "auto") return mode;
        var loc = (sysLocale || "en").toString().toLowerCase().replace("-", "_").trim();
        if (loc.indexOf("ru") === 0) return "ru";
        if (loc.indexOf("uk") === 0) return "uk";
        if (loc.indexOf("zh") === 0) return "zh_CN";
        if (loc.indexOf("de") === 0) return "de";
        if (loc.indexOf("es") === 0) return "es";
        if (loc.indexOf("pt") === 0) return "pt_BR";
        if (loc.indexOf("pl") === 0) return "pl";
        if (loc.indexOf("fr") === 0) return "fr";
        if (loc.indexOf("ja") === 0) return "ja";
        if (loc.indexOf("ko") === 0) return "ko";
        if (loc.indexOf("tr") === 0) return "tr";
        return "en";
    }

    function getLanguageDisplayName(langId) {
        var names = {
            "en": "English",
            "ru": "Русский",
            "zh_CN": "简体中文",
            "de": "Deutsch",
            "es": "Español",
            "pt_BR": "Português (Brasil)",
            "pl": "Polski",
            "fr": "Français",
            "uk": "Українська",
            "ja": "日本語",
            "ko": "한국어",
            "tr": "Türkçe"
        };
        return names[langId] || "English";
    }

    readonly property string languageMode: {
        if (helper.savedLangFromFile !== "") return helper.savedLangFromFile;
        if (helper.pluginData && helper.pluginData.language !== undefined) return helper.pluginData.language;
        if (SettingsData.pluginSettings && SettingsData.pluginSettings[helper.pluginId] && SettingsData.pluginSettings[helper.pluginId].language !== undefined) {
            return SettingsData.pluginSettings[helper.pluginId].language;
        }
        return helper.fallbackLanguage;
    }

    readonly property string activeLang: resolveLang(languageMode)

    function tr(key, params) {
        var txt = key;
        if (activeLang !== "ru") {
            var dict = (_locales && _locales[activeLang]) ? _locales[activeLang] : ((activeLang === "en") ? _enDict : null);
            if (dict && dict[key] !== undefined) {
                txt = dict[key];
            } else if (_enDict && _enDict[key] !== undefined) {
                txt = _enDict[key];
            }
        }
        if (params) {
            for (var k in params) {
                if (Object.prototype.hasOwnProperty.call(params, k)) {
                    txt = txt.split("{" + k + "}").join(String(params[k]));
                }
            }
        }
        return txt;
    }
}
