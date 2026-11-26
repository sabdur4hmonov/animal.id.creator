import json
from pathlib import Path
from typing import Literal

from fastapi import APIRouter
from fastapi.responses import HTMLResponse

from app.api.panel import templates

router = APIRouter()
POLICY_PATH = Path(__file__).resolve().parents[3] / "privacy_policy" / "pilot-v1.json"
Lang = Literal["uz_Latn", "uz_Cyrl", "ru", "en"]


@router.get("/privacy", response_class=HTMLResponse)
def privacy_page(lang: Lang = "uz_Latn"):
    policy = json.loads(POLICY_PATH.read_text(encoding="utf-8"))
    return HTMLResponse(
        templates.get_template("privacy.html").render(
            policy=policy,
            translation=policy["languages"][lang],
            lang=lang.replace("_", "-"),
        ),
        headers={
            "X-Content-Type-Options": "nosniff",
            "Referrer-Policy": "no-referrer",
            "Content-Security-Policy": "default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; frame-ancestors 'none'",
        },
    )
