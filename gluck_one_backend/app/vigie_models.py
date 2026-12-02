"""Supported default model selection for Cloudflare-backed VIGIE."""

DEFAULT_VIGIE_MODEL = "@cf/qwen/qwen3.8-27b"
DEFAULT_VIGIE_VISION_MODEL = DEFAULT_VIGIE_MODEL

# Resolve old persisted settings to the supported replacement without writing
# to any database. Cloudflare retired this model in November 2026.
RETIRED_VIGIE_MODELS = {
    "@cf/meta/llama-3.1-8b-instruct-fp8": DEFAULT_VIGIE_MODEL,
}


def effective_vigie_model(model: str | None) -> str:
    normalized = (model or "").strip()
    if not normalized:
        return DEFAULT_VIGIE_MODEL
    return RETIRED_VIGIE_MODELS.get(normalized, normalized)
