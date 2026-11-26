"""Small private SSR portal; no token in a URL or browser storage."""

import secrets
from datetime import UTC, datetime
from decimal import Decimal
from pathlib import Path
from typing import Literal
from uuid import UUID, uuid4

from fastapi import APIRouter, Depends, HTTPException, Query, Request
from fastapi.responses import FileResponse, HTMLResponse, JSONResponse
from jinja2 import Environment, FileSystemLoader, select_autoescape
from pydantic import BaseModel, ConfigDict, Field, StrictInt
from sqlalchemy import exists, or_, select

from app.api.birth import birth_history, offspring
from app.api.business import SessionDep, enabled
from app.core.auth import AdminDep, PrincipalDep
from app.core.species import Species
from app.models.business import Animal, AuditEvent
from app.models.capture import Capture
from app.models.health import HealthEvent
from app.models.muzzle_annotation import MuzzleAnnotation
from app.models.portal import FieldSummary
from app.services.browser_sessions import COOKIE, new_session, set_cookie
from app.services.idempotency import lock_request
from app.services.integrity import verify_stored_image
from app.services.login_attempts import login_attempt
from app.services.muzzle_annotations import annotated_original, validate_box
from app.services.passwords import access_audit
from app.services.registry import registry_query, render_registry, require_record

router = APIRouter()
templates = Environment(
    loader=FileSystemLoader(Path(__file__).resolve().parents[1] / "templates"),
    autoescape=select_autoescape(["html"]),
)
Lang = Literal["uz_Latn", "ru"]
TEXT = {
    "uz_Latn": {
        "title": "Chorvam — hamkorlar paneli",
        "login": "Kirish",
        "token": "Operator yoki admin API kaliti",
        "submit": "Kirish",
        "search": "ID yoki birka bo‘yicha qidirish",
        "empty": "Hali yozuv yo‘q",
        "registry": "Mollar",
        "profile": "Mol profili",
        "owner": "Egasi",
        "health": "Sog‘liq tarixi",
        "weights": "Vazn yozuvlari",
        "photos": "Suratlar",
        "audit": "Tekshiruv tarixi",
        "financial": "Moliyaviy holat",
        "lifecycle": "Hayot holati",
        "approximate": "Taxminiy, dala aniqligi tekshirilmagan",
        "offline": "Faqat serverga yuborilgan qaydlar. Telefonda qolgan ma’lumot bu yerda ko‘rinmaydi.",
        "save": "Holatni yangilash",
        "reason": "O‘zgartirish sababi",
        "version": "Versiya",
        "logout": "Chiqish",
        "next": "Keyingi",
        "previous": "Oldingi",
        "tag": "Birka / laqab",
        "actor": "Kim",
        "date": "Sana",
        "action": "Qayd",
        "details": "Tafsilot",
        "examination": "Veterinar tasdig‘i",
        "operator": "Operator yozuvi",
        "insured": "Sug‘urtalangan",
        "collateral": "Garovda",
        "open": "Ochiq",
        "active": "Faol",
        "deceased": "O‘lgan",
        "slaughtered": "So‘yilgan",
        "failed": "So‘rov bajarilmadi. Sahifani yangilang.",
        "scale": "Tarozidagi vazn (operator qaydi)",
        "slaughter": "So‘yish qaydi",
        "no_image": "Original tekshiruvi o‘tmadi",
        "annotate": "Tumshuqni belgilash",
        "draw_box": "Tumshuq atrofida ramka chizing. Suratni bosib sudrang yoki nuqtalarni kiriting.",
        "save_box": "Yangi belgilashni saqlash",
        "birth": "Tug‘ilish tarixi",
        "offspring": "Bolalari",
        "mother": "Onasi",
        "estimated": "Taxminiy sana",
        "exact": "Aniq sana",
        "breed": "Zoti",
        "female": "Urg‘ochi",
        "male": "Erkak",
        "unknown": "Noma’lum",
        "growth": "Vazn o‘zgarishi",
        "ar_weight": "AR taxmini (Trukhanovsky)",
    },
    "ru": {
        "title": "Chorvam — панель партнёров",
        "login": "Вход",
        "token": "API-ключ оператора или администратора",
        "submit": "Войти",
        "search": "Поиск по ID или бирке",
        "empty": "Записей пока нет",
        "registry": "Животные",
        "profile": "Профиль животного",
        "owner": "Владелец",
        "health": "История здоровья",
        "weights": "Записи веса",
        "photos": "Фотографии",
        "audit": "История проверок",
        "financial": "Финансовый статус",
        "lifecycle": "Состояние",
        "approximate": "Приблизительно, точность в поле не проверена",
        "offline": "Только отправленные на сервер записи. Данные, оставшиеся на телефоне, здесь не отображаются.",
        "save": "Обновить статус",
        "reason": "Причина изменения",
        "version": "Версия",
        "logout": "Выйти",
        "next": "Далее",
        "previous": "Назад",
        "tag": "Бирка / кличка",
        "actor": "Кто",
        "date": "Дата",
        "action": "Событие",
        "details": "Подробности",
        "examination": "Подтверждено ветеринаром",
        "operator": "Запись оператора",
        "insured": "Застраховано",
        "collateral": "В залоге",
        "open": "Открыто",
        "active": "Активно",
        "deceased": "Пало",
        "slaughtered": "Забито",
        "failed": "Запрос не выполнен. Обновите страницу.",
        "scale": "Вес на весах (запись оператора)",
        "slaughter": "Запись об убое",
        "no_image": "Проверка оригинала не пройдена",
        "annotate": "Разметить морду",
        "draw_box": "Обведите морду. Проведите по снимку или введите координаты рамки.",
        "save_box": "Сохранить новую разметку",
        "birth": "История рождения",
        "offspring": "Потомство",
        "mother": "Мать",
        "estimated": "Примерная дата",
        "exact": "Точная дата",
        "breed": "Порода",
        "female": "Самка",
        "male": "Самец",
        "unknown": "Неизвестно",
        "growth": "Вес по датам",
        "ar_weight": "Оценка AR (Трухановский)",
    },
}


def page(name, request, lang, **values):
    nonce = secrets.token_urlsafe(24)
    browser = getattr(request.state, "browser_session", None)
    html = templates.get_template(name + ".html").render(
        t=TEXT[lang], lang=lang, nonce=nonce, csrf=browser.csrf if browser else "", **values
    )
    return HTMLResponse(
        html,
        headers={
            "Cache-Control": "no-store",
            "Referrer-Policy": "no-referrer",
            "X-Content-Type-Options": "nosniff",
            "X-Robots-Tag": "noindex, nofollow",
            "Content-Security-Policy": f"default-src 'none'; img-src 'self'; style-src 'unsafe-inline'; script-src 'nonce-{nonce}'; connect-src 'self'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'",
        },
    )


@router.get("/panel/login")
def login(request: Request, lang: Lang = "uz_Latn"):
    return page("login", request, lang)


@router.post("/panel/session", dependencies=[Depends(login_attempt)])
def exchange(request: Request, session: SessionDep, principal: PrincipalDep):
    if not request.headers.get("Authorization", "").lower().startswith("bearer "):
        raise HTTPException(401, "An explicit bearer key is required to create a browser session")
    settings = request.app.state.settings
    token, _ = new_session(session, principal, settings)
    response = JSONResponse({"ok": True}, headers={"Cache-Control": "no-store"})
    set_cookie(response, token, settings.browser_session_seconds)
    return response


@router.post("/panel/logout")
def logout(request: Request, session: SessionDep, principal: PrincipalDep):
    browser = getattr(request.state, "browser_session", None)
    if browser:
        browser.revoked_at = datetime.now(UTC)
    access_audit(session, principal.operator_id, principal.operator_id, "logout")
    session.commit()
    response = JSONResponse({"ok": True}, headers={"Cache-Control": "no-store"})
    response.delete_cookie(COOKIE, path="/", secure=True, httponly=True, samesite="strict")
    return response


@router.get("/panel")
def index(
    request: Request,
    session: SessionDep,
    principal: PrincipalDep,
    lang: Lang = "uz_Latn",
    species: Species = Species.cattle,
    q: str = Query(default="", max_length=120),
    offset: int = Query(default=0, ge=0),
):
    enabled(request, species)
    query = registry_query().where(Animal.species == species)
    if principal.role == "operator":
        query = query.where(Animal.registered_by == principal.operator_id)
    if q.strip():
        pattern = "%" + q.strip().replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_") + "%"
        tag = select(FieldSummary.id).where(
            FieldSummary.species == Animal.species,
            FieldSummary.animal_id == Animal.animal_id,
            FieldSummary.payload["tag"].as_string().ilike(pattern, escape="\\"),
        )
        query = query.where(or_(Animal.animal_id.ilike(pattern, escape="\\"), exists(tag)))
    snapshots = session.execute(
        query.order_by(Animal.created_at.desc(), Animal.animal_id).offset(offset).limit(51)
    ).all()
    return page(
        "registry",
        request,
        lang,
        principal=principal,
        records=[render_registry(*r, principal) for r in snapshots[:50]],
        q=q,
        species=species.value,
        offset=offset,
        more=len(snapshots) > 50,
    )


def weight_chart(summaries):
    series = {"scale": [], "ar_weight": []}
    for row in summaries:
        if row.payload.get("scale_kg"):
            series["scale"].append((row.observed_at, Decimal(row.payload["scale_kg"])))
        if weight := row.payload.get("weight"):
            series["ar_weight"].append((row.observed_at, Decimal(weight["trukhanovsky_kg"])))
    points = [point for line in series.values() for point in line]
    if not points:
        return {}
    start, end = min(point[0] for point in points), max(point[0] for point in points)
    low, high = min(point[1] for point in points), max(point[1] for point in points)
    span = (end - start).total_seconds()
    return {
        name: [
            {
                "x": round(12 + 296 * (date - start).total_seconds() / span, 2) if span else 160,
                "y": round(112 - 100 * float((weight - low) / (high - low)), 2) if high != low else 62,
                "date": date.date().isoformat(),
                "kg": str(weight),
            }
            for date, weight in sorted(set(line))
        ]
        for name, line in series.items()
        if line
    }


@router.get("/panel/animals/{species}/{animal_id}")
def profile(
    species: Species,
    animal_id: str,
    request: Request,
    session: SessionDep,
    principal: PrincipalDep,
    lang: Lang = "uz_Latn",
):
    enabled(request, species)
    require_record(session, species, animal_id)
    if (
        principal.role == "operator"
        and require_record(session, species, animal_id).registered_by != principal.operator_id
    ):
        raise HTTPException(403, "This panel record belongs to another operator")
    snapshot = session.execute(
        registry_query().where(Animal.species == species, Animal.animal_id == animal_id)
    ).one()
    clauses = lambda table: (table.species == species, table.animal_id == animal_id)
    captures = select(Capture).where(*clauses(Capture))
    if principal.role == "operator":
        captures = captures.where(Capture.operator_id == principal.operator_id)
    events = session.scalars(
        select(AuditEvent)
        .where(*clauses(AuditEvent))
        .order_by(AuditEvent.received_at.desc(), AuditEvent.id)
        .limit(100)
    ).all()
    summaries = session.scalars(
        select(FieldSummary)
        .where(*clauses(FieldSummary))
        .order_by(FieldSummary.observed_at.desc(), FieldSummary.id)
        .limit(100)
    ).all()
    return page(
        "profile",
        request,
        lang,
        principal=principal,
        animal=render_registry(*snapshot, principal),
        photos=session.scalars(captures.order_by(Capture.timestamp.desc()).limit(20)).all(),
        health=session.scalars(
            select(HealthEvent)
            .where(*clauses(HealthEvent))
            .order_by(HealthEvent.event_date.desc())
            .limit(100)
        ).all(),
        summaries=summaries,
        growth=weight_chart(summaries),
        births=birth_history(session, species, animal_id),
        children=offspring(session, species, animal_id, principal),
        events=events,
        can_finance=principal.role in {"admin", "bank_officer"},
    )


@router.get("/panel/animals/{species}/{animal_id}/history")
def history(
    species: Species,
    animal_id: str,
    request: Request,
    session: SessionDep,
    principal: PrincipalDep,
    lang: Lang = "uz_Latn",
    offset: int = Query(default=0, ge=0),
):
    enabled(request, species)
    record = require_record(session, species, animal_id)
    if principal.role == "operator" and record.registered_by != principal.operator_id:
        raise HTTPException(403, "This panel record belongs to another operator")
    events = session.scalars(
        select(AuditEvent)
        .where(AuditEvent.species == species, AuditEvent.animal_id == animal_id)
        .order_by(AuditEvent.received_at.desc(), AuditEvent.id)
        .offset(offset)
        .limit(101)
    ).all()
    return page(
        "history",
        request,
        lang,
        principal=principal,
        animal_id=animal_id,
        species=species.value,
        events=events[:100],
        offset=offset,
        more=len(events) > 100,
    )


@router.get("/panel/photos/{capture_id}")
def photo(capture_id: str, request: Request, session: SessionDep, principal: PrincipalDep):
    row = session.get(Capture, capture_id)
    if row is None or (principal.role == "operator" and row.operator_id != principal.operator_id):
        raise HTTPException(404, "Photo not found")
    if verify_stored_image(request.app.state.settings.storage_root, row)["status"] != "matched":
        raise HTTPException(409, "Stored original is missing or changed")
    return FileResponse(
        request.app.state.settings.storage_root / row.file_path,
        media_type="image/jpeg",
        headers={"Cache-Control": "no-store", "X-Content-Type-Options": "nosniff"},
    )


class AnnotationInput(BaseModel):
    model_config = ConfigDict(extra="forbid")
    request_id: UUID
    expected_revision: int = Field(ge=0, le=2_000_000_000)
    box: list[StrictInt] = Field(min_length=4, max_length=4)


def annotation_revision(session, capture_id):
    return session.scalar(
        select(MuzzleAnnotation)
        .where(MuzzleAnnotation.capture_id == capture_id)
        .order_by(MuzzleAnnotation.revision.desc())
        .limit(1)
    )


def annotation_capture(session, capture_id, request):
    row = session.get(Capture, capture_id)
    if row is None:
        raise HTTPException(404, "Photo not found")
    enabled(request, row.species)
    try:
        _, width, height = annotated_original(request.app.state.settings.storage_root, row)
    except (OSError, ValueError) as exc:
        raise HTTPException(409, "Stored original is unavailable") from exc
    return row, width, height


@router.get("/panel/photos/{capture_id}/annotate")
def annotate_photo(
    capture_id: str,
    request: Request,
    session: SessionDep,
    principal: AdminDep,
    lang: Lang = "uz_Latn",
):
    row, width, height = annotation_capture(session, capture_id, request)
    return page(
        "annotate",
        request,
        lang,
        principal=principal,
        photo=row,
        width=width,
        height=height,
        annotation=annotation_revision(session, capture_id),
        request_id=str(uuid4()),
    )


@router.post("/panel/photos/{capture_id}/annotate", status_code=201)
def save_annotation(
    capture_id: str,
    body: AnnotationInput,
    request: Request,
    session: SessionDep,
    principal: AdminDep,
):
    lock_request(session, "muzzle-annotation", str(body.request_id))
    lock_request(session, "muzzle-capture", capture_id)
    row, width, height = annotation_capture(session, capture_id, request)
    try:
        validate_box(body.box, width, height)
    except ValueError as exc:
        raise HTTPException(422, str(exc)) from exc
    saved = session.get(MuzzleAnnotation, str(body.request_id))
    if saved:
        if (saved.actor_id, saved.capture_id, saved.revision, saved.box) != (
            principal.operator_id,
            capture_id,
            body.expected_revision + 1,
            body.box,
        ):
            raise HTTPException(409, "Annotation request ID already used")
    else:
        previous = annotation_revision(session, capture_id)
        revision = previous.revision if previous else 0
        if revision != body.expected_revision:
            raise HTTPException(409, "Reload to review the newer annotation")
        saved = MuzzleAnnotation(
            id=str(body.request_id),
            capture_id=capture_id,
            revision=revision + 1,
            box=body.box,
            original_sha256=row.stored_sha256,
            actor_id=principal.operator_id,
            created_at=datetime.now(UTC),
        )
        session.add(saved)
        session.commit()
    return {"id": saved.id, "revision": saved.revision, "box": saved.box}
