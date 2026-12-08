from fastapi import APIRouter

from ..model_registry import ModelRegistry
from ..readiness import model_readiness

router = APIRouter()


@router.get('/health')
async def health_check():
    return {
        'status': 'ok',
        'models_loaded': ModelRegistry.list_models(),
    }


@router.get('/ready')
async def readiness_check():
    from fastapi import HTTPException

    result = model_readiness()
    if not result['ready']:
        raise HTTPException(status_code=503, detail=result)
    return result
