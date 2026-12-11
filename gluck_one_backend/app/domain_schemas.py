"""Validated payloads for workspace-specific operational records.

These are management records, not legal, veterinary, food-safety, or customs
certifications. Domain records are always scoped to the active workspace.
"""
from datetime import date, datetime
from decimal import Decimal
from typing import Literal
import uuid

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator


class DomainPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")


class DomainRecordCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    record_type: str = Field(min_length=2, max_length=48, pattern="^[a-z][a-z0-9_]*$")
    title: str = Field(min_length=1, max_length=160)
    occurred_at: datetime | None = None
    data: dict = Field(min_length=1)
    idempotency_key: uuid.UUID | None = None

    @field_validator("title")
    @classmethod
    def normalize_title(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("Le titre ne peut pas être vide.")
        return value


class DomainRecordPatch(BaseModel):
    model_config = ConfigDict(extra="forbid")
    expected_revision: int = Field(ge=1)
    title: str | None = Field(default=None, min_length=1, max_length=160)
    occurred_at: datetime | None = None
    data: dict | None = Field(default=None, min_length=1)

    @field_validator("title")
    @classmethod
    def normalize_title(cls, value: str | None) -> str | None:
        if value is None:
            return None
        value = value.strip()
        if not value:
            raise ValueError("Le titre ne peut pas être vide.")
        return value

    @model_validator(mode="after")
    def has_changes(self):
        if not (self.model_fields_set - {"expected_revision"}):
            raise ValueError("Fournissez au moins un champ à modifier.")
        if "data" in self.model_fields_set and self.data is None:
            raise ValueError("Les données métier ne peuvent pas être nulles.")
        if "title" in self.model_fields_set and self.title is None:
            raise ValueError("Le titre ne peut pas être nul.")
        return self


class FamilyBudget(DomainPayload):
    period_start: date
    period_end: date
    category: str = Field(min_length=2, max_length=48)
    planned_amount: int = Field(ge=0)
    currency_code: str = Field(default="XOF", pattern="^[A-Z]{3}$")
    note: str | None = Field(default=None, max_length=1000)

    @model_validator(mode="after")
    def valid_period(self):
        if self.period_end < self.period_start:
            raise ValueError("La fin de période doit suivre son début.")
        return self


class FamilyTask(DomainPayload):
    category: Literal["chores", "shopping", "maintenance", "care", "other"]
    due_at: datetime | None = None
    assigned_member_id: uuid.UUID | None = None
    status: Literal["open", "in_progress", "done", "cancelled"] = "open"
    note: str | None = Field(default=None, max_length=2000)


class BusinessContact(DomainPayload):
    contact_type: Literal["customer", "supplier", "partner", "service_provider"]
    display_name: str = Field(min_length=2, max_length=160)
    company_name: str | None = Field(default=None, max_length=160)
    phone_number: str | None = Field(default=None, max_length=32)
    email: str | None = Field(default=None, max_length=320)
    notes: str | None = Field(default=None, max_length=2000)


class QuoteLine(DomainPayload):
    label: str = Field(min_length=1, max_length=160)
    quantity: Decimal = Field(gt=0, max_digits=14, decimal_places=3)
    unit_price: int = Field(ge=0)


class BusinessQuote(DomainPayload):
    customer_name: str = Field(min_length=2, max_length=160)
    valid_until: date | None = None
    currency_code: str = Field(default="XOF", pattern="^[A-Z]{3}$")
    lines: list[QuoteLine] = Field(min_length=1, max_length=100)
    notes: str | None = Field(default=None, max_length=2000)


class AgriculturePlot(DomainPayload):
    area: Decimal = Field(gt=0, max_digits=14, decimal_places=4)
    area_unit: Literal["ha", "acre", "m2"] = "ha"
    soil_type: str | None = Field(default=None, max_length=80)
    water_source: str | None = Field(default=None, max_length=80)
    status: Literal["active", "resting", "inactive"] = "active"
    notes: str | None = Field(default=None, max_length=2000)


class CropCycle(DomainPayload):
    plot_id: uuid.UUID
    crop: str = Field(min_length=2, max_length=120)
    variety: str | None = Field(default=None, max_length=120)
    sowing_date: date
    expected_harvest_date: date | None = None
    status: Literal["planned", "active", "harvested", "cancelled"] = "planned"
    seed_quantity: Decimal | None = Field(default=None, gt=0, max_digits=14, decimal_places=3)
    seed_unit: str | None = Field(default=None, max_length=24)
    notes: str | None = Field(default=None, max_length=2000)

    @model_validator(mode="after")
    def valid_dates(self):
        if self.expected_harvest_date and self.expected_harvest_date < self.sowing_date:
            raise ValueError("La récolte prévue ne peut pas précéder le semis.")
        return self


class FarmActivity(DomainPayload):
    crop_cycle_id: uuid.UUID | None = None
    activity_type: Literal[
        "land_preparation", "sowing", "watering", "weeding", "fertilizing",
        "pest_observation", "treatment_record", "harvest", "other",
    ]
    happened_at: datetime
    input_category: Literal["seed", "water", "organic", "fertilizer", "protection", "other"] | None = None
    input_name: str | None = Field(default=None, max_length=120)
    input_quantity: Decimal | None = Field(default=None, ge=0, max_digits=14, decimal_places=3)
    input_unit: str | None = Field(default=None, max_length=24)
    cost_amount: int = Field(default=0, ge=0)
    currency_code: str = Field(default="XOF", pattern="^[A-Z]{3}$")
    labor_hours: Decimal | None = Field(default=None, ge=0, max_digits=8, decimal_places=2)
    notes: str | None = Field(default=None, max_length=2000)


class Harvest(DomainPayload):
    crop_cycle_id: uuid.UUID
    harvested_at: datetime
    quantity: Decimal = Field(gt=0, max_digits=14, decimal_places=3)
    unit: str = Field(min_length=1, max_length=24)
    grade: str | None = Field(default=None, max_length=60)
    storage_location: str | None = Field(default=None, max_length=120)
    notes: str | None = Field(default=None, max_length=2000)


class LivestockAnimal(DomainPayload):
    identification: str | None = Field(default=None, max_length=80)
    species_code: str = Field(min_length=2, max_length=40, pattern="^[a-z][a-z0-9_-]*$")
    species_name: str = Field(min_length=2, max_length=100)
    breed: str | None = Field(default=None, max_length=100)
    purpose: Literal[
        "food", "meat", "dairy", "eggs", "breeding", "fiber", "work",
        "companion", "ornamental", "conservation", "other",
    ]
    sex: Literal["female", "male", "unknown"] = "unknown"
    birth_date: date | None = None
    acquired_date: date | None = None
    parent_ids: list[uuid.UUID] = Field(default_factory=list, max_length=2)
    status: Literal["active", "sold", "deceased", "transferred"] = "active"
    notes: str | None = Field(default=None, max_length=2000)


class PoultryBatch(DomainPayload):
    species_code: Literal["chicken", "duck", "turkey", "guinea_fowl", "quail", "goose", "pigeon", "other"]
    species_name: str | None = Field(default=None, max_length=100)
    breed: str | None = Field(default=None, max_length=100)
    purpose: Literal["eggs", "meat", "breeding", "ornamental", "mixed"]
    started_on: date
    initial_count: int = Field(gt=0, le=1_000_000)
    housing_system: Literal["free_range", "barn", "cage", "mixed", "other"]
    notes: str | None = Field(default=None, max_length=2000)


class LivestockGroup(DomainPayload):
    species_code: str = Field(min_length=2, max_length=40, pattern="^[a-z][a-z0-9_-]*$")
    species_name: str = Field(min_length=2, max_length=100)
    breed: str | None = Field(default=None, max_length=100)
    purpose: Literal[
        "food", "meat", "dairy", "eggs", "breeding", "fiber", "work",
        "companion", "ornamental", "conservation", "other",
    ]
    started_on: date
    initial_count: int = Field(gt=0, le=1_000_000)
    housing_system: str | None = Field(default=None, max_length=80)
    notes: str | None = Field(default=None, max_length=2000)


class HatcheryBatch(DomainPayload):
    species_code: Literal["chicken", "duck", "turkey", "guinea_fowl", "quail", "goose", "pigeon", "other"]
    species_name: str | None = Field(default=None, max_length=100)
    breed: str | None = Field(default=None, max_length=100)
    set_on: date
    expected_hatch_date: date | None = None
    eggs_set: int = Field(gt=0, le=1_000_000)
    eggs_fertile: int = Field(ge=0, le=1_000_000)
    chicks_hatched: int = Field(ge=0, le=1_000_000)
    chicks_dead_on_arrival: int = Field(default=0, ge=0, le=1_000_000)
    eggs_unhatched: int = Field(default=0, ge=0, le=1_000_000)
    incubator_reference: str | None = Field(default=None, max_length=80)
    notes: str | None = Field(default=None, max_length=2000)

    @model_validator(mode="after")
    def coherent_counts(self):
        if self.eggs_fertile > self.eggs_set:
            raise ValueError("Le nombre d’œufs fertiles ne peut pas dépasser le nombre mis en incubation.")
        if self.chicks_hatched + self.eggs_unhatched > self.eggs_fertile:
            raise ValueError("Les poussins éclos et les œufs non éclos dépassent le nombre d’œufs fertiles.")
        if self.chicks_dead_on_arrival > self.chicks_hatched:
            raise ValueError("Les poussins morts à l’arrivée ne peuvent pas dépasser les poussins éclos.")
        if self.expected_hatch_date and self.expected_hatch_date < self.set_on:
            raise ValueError("La date d’éclosion prévue ne peut pas précéder la mise en incubation.")
        return self


class AnimalTarget(DomainPayload):
    animal_id: uuid.UUID | None = None
    group_id: uuid.UUID | None = None

    @model_validator(mode="after")
    def exactly_one_target(self):
        if (self.animal_id is None) == (self.group_id is None):
            raise ValueError("Indiquez soit un animal, soit un lot, mais pas les deux.")
        return self


class LivestockHealthObservation(AnimalTarget):
    observed_at: datetime
    signs_observed: str = Field(min_length=2, max_length=2000)
    severity: Literal["low", "medium", "high", "urgent"] = "low"
    action_taken: str | None = Field(default=None, max_length=2000)
    veterinarian_contacted: bool = False
    follow_up_at: datetime | None = None

    @model_validator(mode="after")
    def urgent_observation_has_follow_up(self):
        if self.severity in {"high", "urgent"} and not (
                self.veterinarian_contacted or self.action_taken):
            raise ValueError("Une observation sérieuse nécessite une action décrite ou un contact vétérinaire.")
        return self


class LivestockWelfareCheck(AnimalTarget):
    checked_at: datetime
    clean_water_available: bool
    feed_available: bool
    shelter_condition: int = Field(ge=1, le=5)
    space_condition: int = Field(ge=1, le=5)
    distress_signs: bool = False
    intervention_needed: bool = False
    action_taken: str | None = Field(default=None, max_length=2000)

    @model_validator(mode="after")
    def ethical_follow_up(self):
        if self.distress_signs and not self.intervention_needed:
            raise ValueError("Tout signe de détresse doit déclencher une action de suivi.")
        if self.intervention_needed and not self.action_taken:
            raise ValueError("Décrivez l’action prévue ou réalisée lorsqu’une intervention est nécessaire.")
        return self


class BreedingEvent(DomainPayload):
    dam_id: uuid.UUID
    sire_id: uuid.UUID | None = None
    happened_at: date
    method: Literal["natural", "assisted", "unknown"] = "unknown"
    outcome: Literal["planned", "confirmed", "not_confirmed", "birth", "cancelled"] = "planned"
    expected_birth_date: date | None = None
    offspring_count: int | None = Field(default=None, ge=0, le=1000)
    notes: str | None = Field(default=None, max_length=2000)


class LivestockFeedLog(AnimalTarget):
    given_at: datetime
    feed_name: str = Field(min_length=2, max_length=120)
    quantity: Decimal = Field(gt=0, max_digits=14, decimal_places=3)
    unit: str = Field(min_length=1, max_length=24)
    notes: str | None = Field(default=None, max_length=1000)


class LivestockProductionLog(AnimalTarget):
    produced_at: datetime
    product_type: Literal["milk", "eggs", "wool", "weight", "honey", "other"]
    quantity: Decimal = Field(gt=0, max_digits=14, decimal_places=3)
    unit: str = Field(min_length=1, max_length=24)
    notes: str | None = Field(default=None, max_length=1000)


class RestaurantMenuItem(DomainPayload):
    category: str = Field(min_length=2, max_length=80)
    price: int = Field(ge=0)
    currency_code: str = Field(default="XOF", pattern="^[A-Z]{3}$")
    allergens: list[str] = Field(default_factory=list, max_length=30)
    available: bool = True
    notes: str | None = Field(default=None, max_length=1000)


class RecipeIngredient(DomainPayload):
    name: str = Field(min_length=1, max_length=120)
    product_id: uuid.UUID | None = None
    quantity: Decimal = Field(gt=0, max_digits=14, decimal_places=3)
    unit: str = Field(min_length=1, max_length=24)


class RestaurantRecipe(DomainPayload):
    ingredients: list[RecipeIngredient] = Field(min_length=1, max_length=100)
    yield_quantity: Decimal = Field(gt=0, max_digits=14, decimal_places=3)
    yield_unit: str = Field(min_length=1, max_length=24)
    preparation_notes: str | None = Field(default=None, max_length=4000)
    allergens: list[str] = Field(default_factory=list, max_length=30)


class RestaurantOrderLine(DomainPayload):
    label: str = Field(min_length=1, max_length=160)
    quantity: Decimal = Field(gt=0, max_digits=14, decimal_places=3)
    unit_price: int = Field(ge=0)


class RestaurantServiceOrder(DomainPayload):
    order_type: Literal["dine_in", "takeaway", "delivery"]
    status: Literal["open", "preparing", "ready", "served", "cancelled"] = "open"
    table_reference: str | None = Field(default=None, max_length=40)
    lines: list[RestaurantOrderLine] = Field(min_length=1, max_length=100)
    sale_id: uuid.UUID | None = None
    notes: str | None = Field(default=None, max_length=1000)

    @model_validator(mode="after")
    def served_order_is_linked_to_sale(self):
        if self.status == "served" and self.sale_id is None:
            raise ValueError("Enregistrez d’abord la vente puis liez-la avant de clôturer le service.")
        return self


class FoodSafetyCheck(DomainPayload):
    checked_at: datetime
    area: Literal["cold_storage", "hot_holding", "preparation", "cleaning", "delivery", "other"]
    temperature_c: Decimal | None = Field(default=None, ge=-50, le=100, max_digits=5, decimal_places=2)
    cleaning_completed: bool | None = None
    corrective_action: str | None = Field(default=None, max_length=2000)
    notes: str | None = Field(default=None, max_length=2000)


class HospitalityRoom(DomainPayload):
    room_code: str = Field(min_length=1, max_length=40)
    room_type: str = Field(min_length=2, max_length=80)
    capacity: int = Field(gt=0, le=100)
    nightly_rate: int = Field(ge=0)
    currency_code: str = Field(default="XOF", pattern="^[A-Z]{3}$")
    status: Literal["available", "out_of_service", "maintenance"] = "available"
    notes: str | None = Field(default=None, max_length=1000)


class HospitalityReservation(DomainPayload):
    room_id: uuid.UUID
    guest_name: str = Field(min_length=2, max_length=160)
    guest_contact: str | None = Field(default=None, max_length=80)
    arrival_date: date
    departure_date: date
    status: Literal["pending", "confirmed", "checked_in", "checked_out", "cancelled"] = "pending"
    quoted_total: int = Field(ge=0)
    currency_code: str = Field(default="XOF", pattern="^[A-Z]{3}$")
    notes: str | None = Field(default=None, max_length=1000)

    @model_validator(mode="after")
    def valid_stay(self):
        if self.departure_date <= self.arrival_date:
            raise ValueError("Le départ doit être postérieur à l’arrivée.")
        return self


class HospitalityMaintenance(DomainPayload):
    room_id: uuid.UUID | None = None
    priority: Literal["low", "normal", "high", "urgent"] = "normal"
    status: Literal["open", "in_progress", "resolved", "cancelled"] = "open"
    reported_at: datetime
    issue: str = Field(min_length=2, max_length=2000)
    resolution: str | None = Field(default=None, max_length=2000)


class TradeShipment(DomainPayload):
    direction: Literal["import", "export"]
    reference: str = Field(min_length=2, max_length=80)
    origin_country: str = Field(pattern="^[A-Z]{2}$")
    destination_country: str = Field(pattern="^[A-Z]{2}$")
    shipping_method: Literal["road", "air", "sea", "rail", "other"]
    incoterm: str | None = Field(default=None, pattern="^[A-Z]{3}$")
    currency_code: str = Field(default="XOF", pattern="^[A-Z]{3}$")
    declared_value: int = Field(default=0, ge=0)
    status: Literal["draft", "booked", "in_transit", "customs", "delivered", "cancelled"] = "draft"
    departure_date: date | None = None
    expected_arrival_date: date | None = None
    notes: str | None = Field(default=None, max_length=2000)

    @model_validator(mode="after")
    def valid_route_dates(self):
        if self.departure_date and self.expected_arrival_date and self.expected_arrival_date < self.departure_date:
            raise ValueError("L’arrivée prévue ne peut pas précéder le départ.")
        return self


class ShipmentCost(DomainPayload):
    shipment_id: uuid.UUID
    cost_type: Literal["freight", "insurance", "customs", "tax", "handling", "other"]
    amount: int = Field(ge=0)
    currency_code: str = Field(pattern="^[A-Z]{3}$")
    exchange_rate_to_xof: Decimal | None = Field(default=None, gt=0, max_digits=14, decimal_places=6)
    incurred_at: date
    notes: str | None = Field(default=None, max_length=1000)

    @model_validator(mode="after")
    def require_conversion_rate(self):
        if self.currency_code == "XOF" and self.exchange_rate_to_xof not in (None, Decimal("1")):
            raise ValueError("Le taux XOF/XOF doit être égal à 1.")
        if self.currency_code != "XOF" and self.exchange_rate_to_xof is None:
            raise ValueError("Un taux de conversion XOF saisi par l’utilisateur est requis.")
        return self


class TradeDocument(DomainPayload):
    shipment_id: uuid.UUID
    document_type: Literal[
        "commercial_invoice", "packing_list", "bill_of_lading", "air_waybill",
        "certificate_of_origin", "customs_declaration", "permit", "other",
    ]
    reference: str = Field(min_length=1, max_length=120)
    issued_on: date | None = None
    expires_on: date | None = None
    storage_reference: str | None = Field(default=None, max_length=500)
    notes: str | None = Field(default=None, max_length=1000)


RECORD_MODELS: dict[str, dict[str, type[DomainPayload]]] = {
    "family": {"budget": FamilyBudget, "task": FamilyTask},
    "business": {"contact": BusinessContact, "quote": BusinessQuote},
    "agriculture": {"plot": AgriculturePlot, "crop_cycle": CropCycle,
                    "activity": FarmActivity, "harvest": Harvest},
    "livestock": {"animal": LivestockAnimal, "livestock_group": LivestockGroup,
                   "poultry_batch": PoultryBatch,
                   "hatchery_batch": HatcheryBatch, "health_observation": LivestockHealthObservation,
                   "welfare_check": LivestockWelfareCheck, "breeding_event": BreedingEvent,
                   "feed_log": LivestockFeedLog, "production_log": LivestockProductionLog},
    "restaurant": {"menu_item": RestaurantMenuItem, "recipe": RestaurantRecipe,
                   "service_order": RestaurantServiceOrder, "food_safety_check": FoodSafetyCheck},
    "hospitality": {"room": HospitalityRoom, "reservation": HospitalityReservation,
                     "maintenance": HospitalityMaintenance},
    "import_export": {"shipment": TradeShipment, "shipment_cost": ShipmentCost,
                       "trade_document": TradeDocument},
}


RECORD_LABELS = {
    "family": {"budget": "Budget familial", "task": "Tâche familiale"},
    "business": {"contact": "Contact commercial", "quote": "Devis"},
    "agriculture": {"plot": "Parcelle", "crop_cycle": "Cycle de culture",
                    "activity": "Activité agricole", "harvest": "Récolte"},
    "livestock": {"animal": "Animal", "livestock_group": "Lot d’élevage (toutes espèces)",
                   "poultry_batch": "Lot de volailles",
                   "hatchery_batch": "Lot d’éclosion / poussins",
                   "health_observation": "Observation de santé", "welfare_check": "Contrôle de bien-être",
                   "breeding_event": "Reproduction", "feed_log": "Alimentation",
                   "production_log": "Production animale"},
    "restaurant": {"menu_item": "Article du menu", "recipe": "Recette",
                   "service_order": "Commande de service", "food_safety_check": "Contrôle d’hygiène"},
    "hospitality": {"room": "Chambre / unité", "reservation": "Réservation",
                     "maintenance": "Intervention de maintenance"},
    "import_export": {"shipment": "Expédition", "shipment_cost": "Coût d’expédition",
                       "trade_document": "Document commercial"},
}

DOMAIN_LABELS = {
    "family": "Famille", "business": "Entreprise", "agriculture": "Agriculture",
    "livestock": "Élevage", "restaurant": "Restauration",
    "hospitality": "Hôtellerie", "import_export": "Import-export",
}
