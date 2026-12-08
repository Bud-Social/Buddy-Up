# AI service production runbook

The AI container is production-ready only when the artifact pack and ethical
calibration have been provisioned into `/models`. The image deliberately does
not bake large model files into the Docker layer; deploy them through the
read-only `ai_models` volume or an equivalent object-store sync job.

Required artifacts are reported by `GET /ready`:

```text
banded_nlp_best
banded_vision_best
multimodal_fuse
recsys_item_emb
rl_nlp_policy
rl_jepa_policy
feed_ranker
toxicity_classifier
nsfw_classifier
food_calorie_regressor
form_analyzer
matching_embeddings
workout_forecast
```

The service must receive:

```env
AI_ENV=production
AI_API_KEY=<long-random-shared-secret>
AI_CORS_ORIGINS=https://buddyup.app,https://www.buddyupfit.com
AI_ETHICAL_CALIBRATION_PATH=/models/ethical-recommender-calibration.json
```

The calibration file must report `promotable: true` and have
`source_status: reviewed_consent` before it is used. Bootstrap/demo
calibrations intentionally fail the canary gate. Keep the previous artifact
pack available for rollback and update `active_models.json` atomically when
promoting a version.

Validation:

```bash
docker compose -f docker-compose.prod.yml config
docker compose -f docker-compose.prod.yml up -d ai-service
curl -fsS http://127.0.0.1:8003/health
curl -fsS http://127.0.0.1:8003/ready
```

The liveness endpoint only proves that FastAPI is running. The readiness
endpoint proves that all required artifact paths resolve and the calibration
file exists. Platform routes remain protected by `X-API-Key`.
