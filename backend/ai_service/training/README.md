# Model Packaging & Consumption

This is the packaging layer for Buddy-Up's ML models. It follows the plan's
"transfer learning + attention first, RL/JEPA in the research lane" strategy.

## Layout

```
ai_service/
├── app/                  # FastAPI serving code (engines + routers)
├── training/             # Reproducible training scripts (run on Colab/Kaggle GPUs)
│   ├── buddy_data.py     # dataset catalog + loaders (local data/ + HF hub)
│   ├── tf_utils.py       # shared TensorFlow helpers (models, ONNX export, MLflow)
│   ├── food101_labels.py # Food-101 → nutrition-key label patch (Phase A)
│   ├── process_food_data.py
│   ├── process_form_data.py
│   └── train_template.py
├── notebooks/            # One Colab/Kaggle notebook per model (TF-first)
├── model_cards/          # Model card templates (versioned alongside artifacts)
└── data/                 # Data contracts; artifacts versioned via DVC
```

## Framework

TensorFlow/Keras is the primary training framework (`tf_utils.py`). PyTorch is
reserved for the JEPA research lane. All training ends in ONNX (INT8 CPU)
artifacts that `app/ml/serving.py` consumes via `ModelRegistry`.

## Model lifecycle

1. **Train** — run the notebook/script for a model on a GPU (Colab/Kaggle).
2. **Log** — track experiments in MLflow (server added to the docker stack).
3. **Export** — produce serving artifacts: ONNX (INT8, CPU) + TFLite (edge) + `.safetensors`.
4. **Package** — upload to the `buddyup-models` bucket (MinIO in prod).
5. **Register** — create/update a Django `apps.ai.ModelMetadata` row:
   `name`, `version`, `artifact_path`, `metrics`, `is_active`.
   Flip `is_active` to roll back or run a canary.
6. **Serve** — the AI service lazy-loads the active artifact into `ModelRegistry`.

## Consumption contract

Every model is consumed through its FastAPI router. Django calls these over HTTP
(`AI_SERVICE_URL`), heavy jobs go through the Celery `ai` queue. Response schemas
are versioned and must stay backward compatible with `backend/apps/*/views.py`.

## Config (AI_ prefixed, see app/config.py)

| Env | Purpose |
|---|---|
| `AI_OPENAI_API_KEY` | Enables GPT-4o meal-plan personalisation |
| `AI_OPENAI_MODEL` | Default `gpt-4o` |
| `AI_MODEL_CACHE_DIR` | Local model artifact cache (`/models`) |
| `AI_NSFW_MODEL` | `nudenet` (default) — purpose-built NSFW detector |

## Production preparation commands

The current checked-in ONNX files are prototypes. Prepare fresh, user-disjoint
batches before promotion:

```bash
cd backend/ai_service

# All recommendation surfaces, including audio. This is plumbing data only.
python training/data_agent.py fetch --task recommendations --budget-mb 400

# Audio/video JEPA towers and the multimodal fusion batch.
python training/data_agent.py fetch --task multimodal --budget-mb 800

# Existing specialist batches.
python training/data_agent.py fetch --task recsys --budget-mb 800
python training/data_agent.py fetch --task nlp_text --budget-mb 400
python training/data_agent.py fetch --task vision --budget-mb 800
python training/data_agent.py fetch --task rl_text --budget-mb 300
python training/data_agent.py fetch --task rl_traj --budget-mb 300
```

`recommendations` creates a deterministic bootstrap set covering posts,
marketplace, community, gym, routines, and audio. It must not be used as
evidence of real preference. Replace it with a reviewed export of consented
first-party interactions using:

```bash
python training/prepare_recommendation_data.py \
  --input-jsonl /secure/reviewed/interactions.jsonl \
  --output data/recommendations/production-candidate
```

The export is validated for a fixed 16-feature schema, rejects protected
attributes, and splits by user so the same user cannot leak across train,
validation, and test. Production promotion additionally requires a consented
holdout, segment/exposure audit, rollback plan, and canary metrics. The public
datasets listed by `data_agent.py find` are suitable for offline shape and
pipeline validation, not for silently inferring BuddyUp users' preferences.

## Ethical ranker calibration and canary gate

Fit the ethical experts and generate a holdout/governance report:

```bash
PYTHONPATH=. python training/calibrate_ethical_recommenders.py \
  --data-dir data/recommendations/production-candidate \
  --output models/ethical-recommender-calibration.json
```

Set `AI_ETHICAL_CALIBRATION_PATH` to the generated file only after its input
manifest is `reviewed_consent` and `promotable` is true. Bootstrap data
deliberately produces `promotable: false` and disables canary traffic. The
canary manifest includes rollback triggers for non-acceptable reach, risk
budget violations, missing user controls, and holdout regression.
