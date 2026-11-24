"""Settings changed in the interface and kept across restarts, in data/settings.json.
They override what .env says, until the file is deleted."""
from __future__ import annotations

import json
import logging

from . import config

log = logging.getLogger("forge.settings")
PATH = config.DATA_DIR / "settings.json"


def load() -> dict:
    try:
        return json.loads(PATH.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return {}
    except (OSError, ValueError):
        log.warning("Couldn't read %s; using the defaults from .env", PATH)
        return {}


def save(**fields) -> None:
    data = {**load(), **fields}
    PATH.parent.mkdir(parents=True, exist_ok=True)
    tmp = PATH.with_suffix(".tmp")
    tmp.write_text(json.dumps(data, indent=2), encoding="utf-8")
    tmp.replace(PATH)


def apply() -> None:
    """At startup: what was chosen in Settings wins over .env."""
    fmt = load().get("format")
    if fmt in config.FORMATS:
        config.DEFAULT_FORMAT = fmt
