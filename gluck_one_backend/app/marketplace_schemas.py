import uuid
from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator


class ListingCreate(BaseModel):
    listing_kind: str = Field(default="product", pattern="^(product|service)$")
    title: str = Field(min_length=1, max_length=120)
    description: str | None = Field(default=None, max_length=2000)
    category: str | None = Field(default=None, max_length=80)
    unit: str = Field(default="unité", min_length=1, max_length=32)
    price: int = Field(ge=0)
    currency_code: str = Field(default="XOF", pattern=r"^[A-Z]{3}$")

    @field_validator("title", "unit")
    @classmethod
    def trim_required(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("Ce champ ne peut pas être vide.")
        return value

    @field_validator("description", "category")
    @classmethod
    def trim_optional(cls, value: str | None) -> str | None:
        if value is None:
            return None
        value = value.strip()
        return value or None


class ListingUpdate(BaseModel):
    listing_kind: str | None = Field(default=None, pattern="^(product|service)$")
    title: str | None = Field(default=None, min_length=1, max_length=120)
    description: str | None = Field(default=None, max_length=2000)
    category: str | None = Field(default=None, max_length=80)
    unit: str | None = Field(default=None, min_length=1, max_length=32)
    price: int | None = Field(default=None, ge=0)
    currency_code: str | None = Field(default=None, pattern=r"^[A-Z]{3}$")
    status: str | None = Field(default=None, pattern=r"^(active|paused|removed)$")


class ListingRead(BaseModel):
    id: uuid.UUID
    title: str
    description: str | None
    category: str | None
    unit: str
    price: int
    currency_code: str
    status: str
    listing_kind: str
    seller_name: str
    created_at: datetime
    updated_at: datetime


class ConversationCreate(BaseModel):
    listing_id: uuid.UUID | None = None
    recipient_workspace_id: uuid.UUID | None = None

    @model_validator(mode="after")
    def one_target(self):
        if (self.listing_id is None) == (self.recipient_workspace_id is None):
            raise ValueError("Indiquez soit une annonce, soit une entreprise à contacter.")
        return self


class MessageCreate(BaseModel):
    body: str = Field(min_length=1, max_length=2000)

    @field_validator("body")
    @classmethod
    def trim_body(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("Le message ne peut pas être vide.")
        return value


class ConversationRead(BaseModel):
    id: uuid.UUID
    listing_id: uuid.UUID | None
    title: str
    counterpart_name: str
    updated_at: datetime


class BusinessProfileUpdate(BaseModel):
    public_name: str = Field(min_length=2, max_length=120)
    category: str | None = Field(default=None, max_length=80)
    description: str | None = Field(default=None, max_length=1000)
    accepts_service_offers: bool = False

    @field_validator("public_name")
    @classmethod
    def trim_name(cls, value: str) -> str:
        value = value.strip()
        if len(value) < 2:
            raise ValueError("Le nom public doit contenir au moins deux caractères.")
        return value

    @field_validator("category", "description")
    @classmethod
    def trim_optional(cls, value: str | None) -> str | None:
        if value is None:
            return None
        value = value.strip()
        return value or None


class BusinessProfileRead(BaseModel):
    workspace_id: uuid.UUID
    public_name: str
    category: str | None
    description: str | None
    accepts_service_offers: bool
    updated_at: datetime
    model_config = ConfigDict(from_attributes=True)


class MessageRead(BaseModel):
    id: uuid.UUID
    sender_name: str
    mine: bool
    body: str
    created_at: datetime
