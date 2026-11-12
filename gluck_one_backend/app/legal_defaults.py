"""Bundled draft legal texts used to prefill the Super Admin editor."""
import json
from pathlib import Path


DEFAULT_LEGAL_DOCUMENTS = json.loads(
    Path(__file__).with_name("legal_defaults.json").read_text(encoding="utf-8")
)
