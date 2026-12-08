"""Production readiness checks for the AI service."""
from __future__ import annotations

from pathlib import Path
import json

from .config import settings
from .ml.serving import artifact_path


# These are the artifacts used by the deployed routers.  A model can still be
# loaded lazily, but the artifact pack must be present before traffic starts.
REQUIRED_ARTIFACTS = (
    'banded_nlp_best', 'banded_vision_best', 'multimodal_fuse',
    'recsys_item_emb', 'rl_nlp_policy', 'rl_jepa_policy', 'feed_ranker',
    'toxicity_classifier', 'nsfw_classifier', 'food_calorie_regressor',
    'form_analyzer', 'matching_embeddings', 'workout_forecast',
)


def model_readiness() -> dict:
    models_dir = Path(settings.model_cache_dir or '')
    artifacts = {name: str(artifact_path(name) or '') for name in REQUIRED_ARTIFACTS}
    missing = [name for name, path in artifacts.items() if not path]
    calibration = settings.ethical_calibration_path
    calibration_file = Path(calibration) if calibration else None
    calibration_ok = not calibration or calibration_file.is_file()
    calibration_promotable = False
    if calibration_ok and calibration_file:
        try:
            payload = json.loads(calibration_file.read_text(encoding='utf-8'))
            calibration_promotable = (
                payload.get('promotable') is True and
                payload.get('source_status') == 'reviewed_consent'
            )
        except (OSError, ValueError, TypeError):
            calibration_promotable = False
    if settings.environment.lower() == 'production' and calibration and not calibration_promotable:
        missing.append('ethical_calibration_promotable')
    if not calibration_ok:
        missing.append('ethical_calibration')
    return {
        'environment': settings.environment,
        'models_dir': str(models_dir),
        'required': list(REQUIRED_ARTIFACTS),
        'artifacts': artifacts,
        'calibration_path': calibration or None,
        'calibration_present': calibration_ok,
        'calibration_promotable': calibration_promotable if calibration else None,
        'missing': missing,
        'ready': not missing,
    }
