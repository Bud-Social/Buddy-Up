from typing import Any

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, Field

from ..ethical_recommenders import RecommendationPolicy, recommend

router = APIRouter()


class RecommendationRequest(BaseModel):
    domain: str = Field(pattern=r'^(posts|marketplace|community|gym|routines)$')
    candidates: list[dict[str, Any]] = Field(min_length=1, max_length=500)
    recent_items: list[dict[str, Any]] = Field(default_factory=list, max_length=500)
    policy: dict[str, float | int] = Field(default_factory=dict)


@router.post('/rank')
async def ethical_recommendation_rank(req: RecommendationRequest):
    """Rank a surface using the four-model ethical recommendation pipeline.

    The endpoint returns scores and explanations, not hidden persuasion
    directives.  ``features`` are generated upstream from approved content,
    product, community, gym, or routine metadata; protected attributes must
    not be included in them.
    """
    try:
        allowed = set(RecommendationPolicy.__dataclass_fields__)
        values = {key: value for key, value in req.policy.items() if key in allowed}
        return recommend(
            req.domain,
            req.candidates,
            recent_items=req.recent_items,
            policy=RecommendationPolicy(**values),
        )
    except (TypeError, ValueError) as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
