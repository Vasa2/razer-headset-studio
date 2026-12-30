"""Device registry, filesystem layout, and preset definitions for RHS."""

import os

VID_RAZER = "00001532"
PID_24G = "00000565"
PID_USB = "0000056E"
PLUGIN_ID = "blacksharkBattery"


def _caps(
    battery=False,
    charging=False,
    hw_eq=False,
    hw_eq_min=-9,
    hw_eq_max=6,
    dongle_led=False,
    sleep_timer=False,
    dnd=False,
    hw_sidetone=False,
    bluetooth=False,
    haptics=False,
    game_chat_mix=False,
):
    return {
        "battery": battery,
        "charging": charging,
        "hw_eq": hw_eq,
        "hw_eq_min": hw_eq_min,
        "hw_eq_max": hw_eq_max,
        "dongle_led": dongle_led,
        "sleep_timer": sleep_timer,
        "dnd": dnd,
        "hw_sidetone": hw_sidetone,
        "bluetooth": bluetooth,
        "haptics": haptics,
        "game_chat_mix": game_chat_mix,
    }


DEVICE_REGISTRY = {
    ("00001532", "00000565"): {
        "id": "blackshark_v2_hs_24g",
        "series": "blackshark",
        "name": "Razer BlackShark V2 HS",
        "transport": "2.4 GHz HyperSpeed",
        "protocol": "v2_hs_hid",
        "domain": 0x80,
        "capabilities": _caps(
            battery=True,
            charging=True,
            hw_eq=True,
            dongle_led=True,
            sleep_timer=True,
            dnd=True,
            hw_sidetone=True,
            bluetooth=True,
        ),
    },
    ("00001532", "0000056E"): {
        "id": "blackshark_v2_hs_usb",
        "series": "blackshark",
        "name": "Razer BlackShark V2 HS",
        "transport": "USB-C Wired",
        "protocol": "v2_hs_hid",
        "domain": 0x00,
        "capabilities": _caps(
            battery=True,
            charging=True,
            hw_eq=True,
            dongle_led=True,
            sleep_timer=True,
            dnd=True,
            hw_sidetone=True,
            bluetooth=True,
        ),
    },
    ("00001532", "00000555"): {
        "id": "blackshark_v2_pro_2023_24g",
        "series": "blackshark",
        "name": "Razer BlackShark V2 Pro (2023)",
        "transport": "2.4 GHz HyperSpeed",
        "protocol": "v2_hs_hid",
        "domain": 0x80,
        "capabilities": _caps(
            battery=True,
            charging=True,
            hw_eq=True,
            dongle_led=True,
            sleep_timer=True,
            dnd=True,
            hw_sidetone=True,
            bluetooth=True,
        ),
    },
    ("00001532", "00000556"): {
        "id": "blackshark_v2_pro_2023_usb",
        "series": "blackshark",
        "name": "Razer BlackShark V2 Pro (2023)",
        "transport": "USB-C Wired",
        "protocol": "v2_hs_hid",
        "domain": 0x00,
        "capabilities": _caps(
            battery=True,
            charging=True,
            hw_eq=True,
            dongle_led=True,
            sleep_timer=True,
            dnd=True,
            hw_sidetone=True,
            bluetooth=True,
        ),
    },
    ("00001532", "00001014"): {
        "id": "blackshark_v2_pro_ps",
        "series": "blackshark",
        "name": "Razer BlackShark V2 Pro (PlayStation)",
        "transport": "2.4 GHz HyperSpeed",
        "protocol": "v2_hs_hid",
        "domain": 0x80,
        "capabilities": _caps(
            battery=True,
            charging=True,
            hw_eq=True,
            dongle_led=True,
            sleep_timer=True,
            dnd=True,
            hw_sidetone=True,
            bluetooth=True,
        ),
    },
    ("00001532", "00000528"): {
        "id": "blackshark_v2_pro_2020",
        "series": "blackshark",
        "name": "Razer BlackShark V2 Pro (2020)",
        "transport": "2.4 GHz Wireless",
        "protocol": "audio_only",
        "domain": 0x00,
        "capabilities": _caps(),
    },
    ("00001532", "00000529"): {
        "id": "blackshark_v2_usb_card",
        "series": "blackshark",
        "name": "Razer BlackShark V2 (USB Sound Card)",
        "transport": "USB Sound Card",
        "protocol": "audio_only",
        "domain": 0x00,
        "capabilities": _caps(),
    },
    ("00001532", "00000510"): {
        "id": "kraken_71_v2",
        "series": "kraken",
        "name": "Razer Kraken 7.1 V2",
        "transport": "USB Audio",
        "protocol": "audio_only",
        "domain": 0x00,
        "capabilities": _caps(),
    },
    ("00001532", "00000520"): {
        "id": "kraken_tournament_edition",
        "series": "kraken",
        "name": "Razer Kraken Tournament Edition",
        "transport": "USB Audio DAC",
        "protocol": "audio_only",
        "domain": 0x00,
        "capabilities": _caps(game_chat_mix=True),
    },
    ("00001532", "00000527"): {
        "id": "kraken_ultimate",
        "series": "kraken",
        "name": "Razer Kraken Ultimate",
        "transport": "USB Audio",
        "protocol": "audio_only",
        "domain": 0x00,
        "capabilities": _caps(),
    },
    ("00001532", "00000537"): {
        "id": "kraken_v3_x",
        "series": "kraken",
        "name": "Razer Kraken V3 X",
        "transport": "USB Audio",
        "protocol": "audio_only",
        "domain": 0x00,
        "capabilities": _caps(),
    },
}

CONFIG_DIR = os.path.expanduser("~/.config/blackshark")
AUDIO_TARGET_FILE = os.path.join(CONFIG_DIR, "audio_target.json")
PROFILES_FILE = os.path.join(CONFIG_DIR, "eq_profiles.json")
ACTIVE_PRESET_FILE = os.path.join(CONFIG_DIR, "active_preset.txt")
EQ_MODE_FILE = os.path.join(CONFIG_DIR, "eq_mode.json")
SW_PROFILES_FILE = os.path.join(CONFIG_DIR, "software_eq_profiles.json")
BASS_BOOST_FILE = os.path.join(CONFIG_DIR, "bass_boost.json")
VOICE_CLARITY_FILE = os.path.join(CONFIG_DIR, "voice_clarity.json")
SOUND_NORM_FILE = os.path.join(CONFIG_DIR, "sound_normalization.json")
AIR_CLARITY_FILE = os.path.join(CONFIG_DIR, "air_clarity.json")
CROSSFEED_FILE = os.path.join(CONFIG_DIR, "crossfeed.json")
DSP_QUALITY_FILE = os.path.join(CONFIG_DIR, "dsp_quality.json")
PRE_LIMITER_BOOST_FILE = os.path.join(CONFIG_DIR, "pre_limiter_boost.json")
SIDETONE_FILE = os.path.join(CONFIG_DIR, "sidetone.json")
MIC_SETTINGS_FILE = os.path.join(CONFIG_DIR, "mic_settings.json")
MIC_PROFILES_FILE = os.path.join(CONFIG_DIR, "mic_eq_profiles.json")
LANGUAGE_FILE = os.path.join(CONFIG_DIR, "language.txt")

SPATIAL_FILE = os.path.join(CONFIG_DIR, "spatial.json")
SPATIAL_SERVICE = "blackshark-spatial.service"
SPATIAL_SINK_NAME = "blackshark_spatial_sink"
SPATIAL_OUT_NAME = "blackshark_spatial_out"
HRIR_DIR = os.path.join(CONFIG_DIR, "hrir")
ACTIVE_HRIR = os.path.join(HRIR_DIR, "active.wav")
CHANNEL_TEST_WAV = os.path.join(CONFIG_DIR, "channel_test_71.wav")

PLUGIN_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.realpath(__file__))))
PLUGIN_ASSETS_DIR = os.path.join(PLUGIN_ROOT, "assets")
CTL_BIN = os.path.join(PLUGIN_ROOT, "bin", "blackshark-ctl")
HID_LOCK_FILE = os.path.join(CONFIG_DIR, ".hid.lock")

VALID_LANGUAGES = frozenset({
    "auto", "en", "ru", "zh_CN", "de", "es", "pt_BR", "pl", "fr", "uk", "ja", "ko", "tr",
})

SPATIAL_PROFILES = {
    "razer_thx": {
        "id": "razer_thx",
        "name": "Razer THX Spatial (Игровой)",
        "file": "razer_thx.wav",
        "gain": 1.080,
        "desc": "Фирменный пространственный профиль Razer THX с акцентом на шаги и позиционирование в шутерах",
    },
    "gsx": {
        "id": "gsx",
        "name": "Sennheiser GSX (Киберспорт / CS2)",
        "file": "gsx.wav",
        "gain": 0.906,
        "desc": "Легендарный киберспортивный эталон: сухая акустика без реверберации, хирургическая точность шагов",
    },
    "atmos": {
        "id": "atmos",
        "name": "Dolby Atmos (Кино и музыка)",
        "file": "atmos.wav",
        "gain": 0.681,
        "desc": "Широкая кинематографическая сцена Dolby Atmos с мягким естественным окружением",
    },
    "dtshx": {
        "id": "dtshx",
        "name": "DTS Headphone:X (Пространственный)",
        "file": "dtshx.wav",
        "gain": 0.631,
        "desc": "Чёткое разделение каналов DTS:X с детализацией источников звука",
    },
    "sbx100": {
        "id": "sbx100",
        "name": "Sound BlasterX (Широкая сцена)",
        "file": "sbx100.wav",
        "gain": 1.113,
        "desc": "Максимальное расширение виртуальной комнаты Sound BlasterX Surround",
    },
    "sbx33": {
        "id": "sbx33",
        "name": "Sound BlasterX (Сбалансированный)",
        "file": "sbx33.wav",
        "gain": 1.063,
        "desc": "Чистый и сбалансированный профиль Sound BlasterX 33% с меньшими фазовыми искажениями",
    },
    "cmss": {
        "id": "cmss",
        "name": "Creative CMSS-3D (Классика)",
        "file": "cmss.wav",
        "gain": 0.468,
        "desc": "Классическое позиционирование Creative Sound Blaster X-Fi Game",
    },
    "waves": {
        "id": "waves",
        "name": "Waves Nx (Студийное 3D)",
        "file": "waves.wav",
        "gain": 0.789,
        "desc": "Студийное бинауральное моделирование комнаты от Waves Audio",
    },
    "sonic": {
        "id": "sonic",
        "name": "Windows Sonic (Сбалансированный)",
        "file": "sonic.wav",
        "gain": 0.708,
        "desc": "Сбалансированное нейтральное позиционирование Microsoft Spatial Sound",
    },
}

DEFAULT_MIC_SETTINGS = {
    "gate_enabled": False,
    "gate_threshold": 50,
    "clarity_enabled": False,
    "norm_enabled": False,
    "eq_preset": "По умолчанию (Чистый голос)",
}

DEFAULT_SIDETONE = {
    "enabled": False,
    "level": 10,
}

DEFAULT_MIC_PROFILES = {
    "По умолчанию (Чистый голос)": [-6.0, -3.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
    "Усиление микрофона (Mic Boost)": [-6.0, -2.0, 2.0, 3.0, 2.0, 3.0, 4.0, 4.0, 3.0, 0.0],
    "Вещание (Broadcast / Стрим)": [-8.0, -4.0, 3.5, 2.5, -2.0, 1.0, 3.5, 4.0, 3.0, 1.0],
    "Конференция (Conference)": [-10.0, -6.0, -3.0, -1.0, 0.0, 3.0, 4.0, 4.5, 2.0, 0.0],
}

TARGET_FREQS = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
TARGET_MIC_FREQS = [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]

DEFAULT_PROFILES = {
    "AutoEQ (Harman)": [6, 6, -4, 2, 4, 0, -5, 2, -3, 6],
    "Flat (0 dB)": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    "Music": [4, 2, 0, 0, 1, 2, 3, 4, 3, 2],
    "Game": [-2, -1, 0, 1, 2, 3, 4, 3, 1, 0],
    "Movie": [5, 4, 2, 0, 0, 1, 2, 3, 4, 4],
    "FPS (Footsteps)": [-2, -2, -1, 0, 1, 2, 4, 5, 2, -1],
}

DEFAULT_SW_PROFILES = {
    "AutoEQ (Harman Studio)": {
        "preamp": -8.4,
        "bands": [7.9, 9.6, -0.1, 2.5, 4.7, 0.1, -2.1, 2.6, -3.7, 1.8],
        "parametric_bands": [
            {"frequency": 105.0, "gain": 7.9, "q": 0.70, "type": "Low-shelf", "mode": "RLC (BT)", "slope": "x1", "mute": False, "solo": False},
            {"frequency": 67.7, "gain": 3.9, "q": 3.08, "type": "Bell", "mode": "RLC (BT)", "slope": "x1", "mute": False, "solo": False},
            {"frequency": 103.3, "gain": -3.8, "q": 0.90, "type": "Bell", "mode": "RLC (BT)", "slope": "x1", "mute": False, "solo": False},
            {"frequency": 397.0, "gain": 6.0, "q": 1.22, "type": "Bell", "mode": "RLC (BT)", "slope": "x1", "mute": False, "solo": False},
            {"frequency": 1768.1, "gain": -1.0, "q": 3.05, "type": "Bell", "mode": "RLC (BT)", "slope": "x1", "mute": False, "solo": False},
            {"frequency": 2380.3, "gain": -2.7, "q": 1.94, "type": "Bell", "mode": "RLC (BT)", "slope": "x1", "mute": False, "solo": False},
            {"frequency": 4470.2, "gain": 5.3, "q": 2.77, "type": "Bell", "mode": "RLC (BT)", "slope": "x1", "mute": False, "solo": False},
            {"frequency": 5905.9, "gain": -8.4, "q": 1.76, "type": "Bell", "mode": "RLC (BT)", "slope": "x1", "mute": False, "solo": False},
            {"frequency": 9143.3, "gain": -3.3, "q": 2.79, "type": "Bell", "mode": "RLC (BT)", "slope": "x1", "mute": False, "solo": False},
            {"frequency": 10000.0, "gain": 1.8, "q": 0.70, "type": "High-shelf", "mode": "RLC (BT)", "slope": "x1", "mute": False, "solo": False},
        ],
    },
    "Flat (0 dB)": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
    "Acoustic & Vocal": {"preamp": -5.2, "bands": [-1.0, 0.0, 1.0, 2.0, 3.0, 3.5, 2.5, 1.5, 2.0, 1.0]},
    "Bass Heavy (Electronic)": {"preamp": -8.9, "bands": [7.0, 6.0, 4.0, 1.5, 0.0, -1.0, 0.0, 1.5, 3.0, 4.0]},
    "Competitive FPS (Spatial)": {"preamp": -7.1, "bands": [-3.0, -2.0, -1.0, 1.0, 2.0, 3.5, 5.0, 4.5, 1.0, -2.0]},
    "Cinema & Immersion": {"preamp": -5.9, "bands": [4.5, 3.5, 1.5, 0.0, 0.5, 1.5, 2.5, 3.5, 4.0, 3.5]},
}


def get_canonical_mic_preset(name):
    """Map aliases or localized names to canonical mic EQ preset keys."""
    if not name:
        return "По умолчанию (Чистый голос)"
    clean = str(name).lower().strip()
    if clean in ("default", "по умолчанию", "чистый голос", "по умолчанию (чистый голос)", "default (clean voice)"):
        return "По умолчанию (Чистый голос)"
    if clean in ("boost", "mic boost", "усиление микрофона", "усиление микрофона (mic boost)"):
        return "Усиление микрофона (Mic Boost)"
    if clean in ("broadcast", "вещание", "стрим", "вещание (broadcast / стрим)", "broadcast / stream"):
        return "Вещание (Broadcast / Стрим)"
    if clean in ("conference", "конференция", "конференция (conference)"):
        return "Конференция (Conference)"
    for k in DEFAULT_MIC_PROFILES:
        if k.lower().strip() == clean:
            return k
    return str(name).strip()


def is_factory_mic_preset(name):
    if not name:
        return False
    clean = str(name).lower().strip()
    factory_names = {
        "default", "boost", "broadcast", "conference",
        "default (clean voice)", "broadcast / stream",
        "по умолчанию", "усиление микрофона", "вещание", "конференция",
        "по умолчанию (чистый голос)", "усиление микрофона (mic boost)",
        "вещание (broadcast / стрим)", "конференция (conference)",
    }
    return clean in factory_names or clean in {k.lower().strip() for k in DEFAULT_MIC_PROFILES}


def is_factory_software_preset(name):
    if not name:
        return False
    clean = str(name).lower().strip()
    return clean in {k.lower().strip() for k in DEFAULT_SW_PROFILES}


def is_factory_preset(name):
    if not name:
        return False
    lower = str(name).lower().strip()
    factory_names = {
        "autoeq (harman)", "autoeq", "autoeq (harman) 🎯",
        "flat", "flat (0 db)", "flat (0db)",
        "music", "game", "movie",
        "fps (footsteps)", "fps (шаги)", "fps",
        "voice clarity",
    }
    return lower in factory_names or lower in {k.lower() for k in DEFAULT_PROFILES}


def get_software_profile_bands(prof_data):
    if isinstance(prof_data, list) and len(prof_data) == 10:
        return [float(x) for x in prof_data]
    if isinstance(prof_data, dict):
        bands = prof_data.get("bands", [])
        if isinstance(bands, list) and len(bands) == 10:
            return [float(x) for x in bands]
    return [0.0] * 10


def get_software_profile_preamp(prof_data):
    if isinstance(prof_data, dict):
        return float(prof_data.get("preamp", 0.0))
    return 0.0


def get_software_profile_parametric(prof_data):
    if isinstance(prof_data, dict):
        return prof_data.get("parametric_bands", prof_data.get("parametricBands", [])) or []
    return []


def parse_toggle_action(action):
    act = str(action).lower().strip()
    if act in ("on", "enable", "enabled", "1", "true"):
        return True
    if act in ("off", "disable", "disabled", "0", "false"):
        return False
    return None


def split_bands_args(bands_args):
    if len(bands_args) == 1 and (
        isinstance(bands_args[0], list) or "," in str(bands_args[0]) or " " in str(bands_args[0])
    ):
        if isinstance(bands_args[0], list):
            return bands_args[0]
        return str(bands_args[0]).replace(",", " ").split()
    return bands_args
