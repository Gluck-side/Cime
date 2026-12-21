import re
import uuid
from datetime import datetime
from decimal import Decimal
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, SecretStr, field_validator, model_validator

from app.models import PaymentMethod


class ProductCreate(BaseModel):
    id: uuid.UUID | None = None
    name: str = Field(min_length=1, max_length=120)
    sku: str | None = Field(default=None, max_length=60)
    category: str | None = Field(default=None, max_length=80)
    unit: str = Field(default="unité", min_length=1, max_length=32)
    purchase_price: int = Field(default=0, ge=0)
    retail_price: int = Field(ge=0)
    wholesale_price: int | None = Field(default=None, ge=0)
    stock_quantity: Decimal = Field(default=Decimal("0"), ge=0, max_digits=14, decimal_places=3)
    alert_threshold: Decimal = Field(default=Decimal("0"), ge=0, max_digits=14, decimal_places=3)


class ProductUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=120)
    sku: str | None = Field(default=None, max_length=60)
    category: str | None = Field(default=None, max_length=80)
    unit: str | None = Field(default=None, min_length=1, max_length=32)
    purchase_price: int | None = Field(default=None, ge=0)
    retail_price: int | None = Field(default=None, ge=0)
    wholesale_price: int | None = Field(default=None, ge=0)
    alert_threshold: Decimal | None = Field(default=None, ge=0, max_digits=14, decimal_places=3)
    archived: bool | None = None


class ProductRead(ProductCreate):
    id: uuid.UUID
    average_cost: int
    archived: bool
    updated_at: datetime
    model_config = ConfigDict(from_attributes=True)


class SaleLineCreate(BaseModel):
    product_id: uuid.UUID
    quantity: Decimal = Field(gt=0, max_digits=14, decimal_places=3)
    unit_price: int | None = Field(default=None, ge=0)


class SaleCreate(BaseModel):
    operation_id: uuid.UUID
    occurred_at: datetime | None = None
    items: list[SaleLineCreate] = Field(min_length=1, max_length=50)
    amount_paid: int = Field(ge=0)
    payment_method: PaymentMethod = PaymentMethod.cash
    customer_name: str | None = Field(default=None, max_length=120)
    due_date: datetime | None = None


class SaleRead(BaseModel):
    id: uuid.UUID
    operation_id: uuid.UUID
    occurred_at: datetime
    customer_name: str | None
    due_date: datetime | None
    total_amount: int
    amount_paid: int
    balance_due: int
    payment_method: PaymentMethod
    cancelled_at: datetime | None = None


class SalePaymentCreate(BaseModel):
    operation_id: uuid.UUID
    sale_id: uuid.UUID
    amount: int = Field(gt=0)
    payment_method: PaymentMethod = PaymentMethod.cash
    note: str | None = Field(default=None, max_length=240)


class SalePaymentRead(BaseModel):
    id: uuid.UUID
    operation_id: uuid.UUID
    sale_id: uuid.UUID
    amount: int
    payment_method: PaymentMethod
    paid_at: datetime
    balance_due: int


class PurchaseLineCreate(BaseModel):
    product_id: uuid.UUID
    quantity: Decimal = Field(gt=0, max_digits=14, decimal_places=3)
    unit_cost: int = Field(ge=0)


class PurchaseCreate(BaseModel):
    operation_id: uuid.UUID
    occurred_at: datetime | None = None
    items: list[PurchaseLineCreate] = Field(min_length=1, max_length=50)
    amount_paid: int = Field(ge=0)
    supplier_name: str | None = Field(default=None, max_length=120)


class PurchaseRead(BaseModel):
    id: uuid.UUID
    operation_id: uuid.UUID
    occurred_at: datetime
    supplier_name: str | None
    total_amount: int
    amount_paid: int
    balance_due: int
    cancelled_at: datetime | None = None


class SupplierOrderLineCreate(BaseModel):
    product_id: uuid.UUID
    quantity: Decimal = Field(gt=0, max_digits=14, decimal_places=3)
    unit_cost: int = Field(ge=0)


class SupplierOrderCreate(BaseModel):
    operation_id: uuid.UUID
    supplier_name: str = Field(min_length=1, max_length=120)
    expected_delivery_at: datetime | None = None
    deposit_amount: int = Field(default=0, ge=0)
    items: list[SupplierOrderLineCreate] = Field(min_length=1, max_length=50)


class SupplierOrderUpdate(BaseModel):
    supplier_name: str | None = Field(default=None, min_length=1, max_length=120)
    expected_delivery_at: datetime | None = None
    deposit_amount: int | None = Field(default=None, ge=0)
    items: list[SupplierOrderLineCreate] | None = Field(default=None, min_length=1, max_length=50)

    @model_validator(mode="after")
    def require_changes(self):
        if not self.model_fields_set:
            raise ValueError("Aucune modification de commande à enregistrer.")
        return self


class CustomerOrderCreate(BaseModel):
    operation_id: uuid.UUID
    customer_name: str = Field(min_length=1, max_length=120)
    expected_delivery_at: datetime | None = None
    due_date: datetime | None = None
    deposit_amount: int = Field(default=0, ge=0)
    deposit_method: PaymentMethod = PaymentMethod.cash
    items: list[SaleLineCreate] = Field(min_length=1, max_length=50)


class CustomerOrderPaymentCreate(BaseModel):
    operation_id: uuid.UUID
    amount: int = Field(gt=0)
    payment_method: PaymentMethod = PaymentMethod.cash
    note: str | None = Field(default=None, max_length=240)


class CustomerOrderUpdate(BaseModel):
    customer_name: str | None = Field(default=None, min_length=1, max_length=120)
    expected_delivery_at: datetime | None = None
    due_date: datetime | None = None

    @model_validator(mode="after")
    def require_changes(self):
        if not self.model_fields_set:
            raise ValueError("Aucune modification de commande client à enregistrer.")
        return self


class PushDeviceRegister(BaseModel):
    token: str = Field(min_length=20, max_length=4096)
    platform: Literal["android", "ios"]


class OperationCancellationCreate(BaseModel):
    reason: str = Field(min_length=3, max_length=500)
    refund_amount: int = Field(default=0, ge=0)
    refund_method: PaymentMethod | None = None
    refund_note: str | None = Field(default=None, max_length=240)


class CancellationWindowUpdate(BaseModel):
    hours: int = Field(ge=1, le=72)
    justification: str = Field(min_length=8, max_length=500)


class ExpenseCreate(BaseModel):
    operation_id: uuid.UUID
    occurred_at: datetime | None = None
    label: str = Field(min_length=1, max_length=120)
    category: str = Field(default="autre", max_length=60)
    amount: int = Field(gt=0)
    occurred_at: datetime | None = None
    note: str | None = Field(default=None, max_length=1000)


class ExpenseUpdate(BaseModel):
    label: str | None = Field(default=None, min_length=1, max_length=120)
    category: str | None = Field(default=None, max_length=60)
    amount: int | None = Field(default=None, gt=0)
    note: str | None = Field(default=None, max_length=1000)

    @model_validator(mode="after")
    def require_changes(self):
        if not self.model_fields_set:
            raise ValueError("Aucune modification à enregistrer.")
        return self


class ExpenseRead(BaseModel):
    id: uuid.UUID
    operation_id: uuid.UUID
    label: str
    category: str
    amount: int
    occurred_at: datetime
    note: str | None
    model_config = ConfigDict(from_attributes=True)


class StockAdjustment(BaseModel):
    operation_id: uuid.UUID
    quantity_delta: Decimal = Field(max_digits=14, decimal_places=3)
    note: str = Field(min_length=3, max_length=240)

    @model_validator(mode="after")
    def nonzero_delta(self):
        if self.quantity_delta == 0:
            raise ValueError("La variation de stock ne peut pas être nulle.")
        return self


class SummaryRead(BaseModel):
    date_local: str
    currency: str = "XOF"
    revenue: int
    cash_received: int
    receivables_created: int
    purchases_paid: int
    operating_expenses: int
    gross_profit_estimate: int
    estimated_profit: int
    cash_net_flow_day: int
    sales_count: int


class PlanRead(BaseModel):
    code: str
    label: str
    description: str = ""
    monthly_price: int
    billing_period: str = "monthly"
    period_months: int = 1
    sort_order: int = 100
    promo_price: int | None = None
    promo_starts_at: datetime | None = None
    promo_ends_at: datetime | None = None
    archived: bool = False
    max_products: int
    max_operations_month: int
    max_open_credits: int
    history_days: int
    voice_minutes: int
    max_members: int | None = None
    owner_counts_toward_member_limit: bool | None = None
    features: dict[str, bool]
    vigie_quotas: dict[str, int] = Field(default_factory=dict)
    active: bool = True


class SubscriberPlanRead(PlanRead):
    # Retain the legacy field internally for admin compatibility, but do not
    # serialize an unmeasured, non-commercial voice-minute quota to subscribers.
    voice_minutes: int = Field(exclude=True)


class PlanUpsert(BaseModel):
    label: str = Field(min_length=2, max_length=60)
    description: str = Field(default="", max_length=500)
    monthly_price: int = Field(ge=0)
    billing_period: str = Field(default="monthly", pattern="^(monthly|annual)$")
    period_months: int = Field(default=1, ge=1, le=12)
    sort_order: int = Field(default=100, ge=0, le=10000)
    promo_price: int | None = Field(default=None, gt=0)
    promo_starts_at: datetime | None = None
    promo_ends_at: datetime | None = None
    archived: bool = False
    max_products: int = Field(ge=0)
    max_operations_month: int = Field(ge=0)
    max_open_credits: int = Field(ge=0)
    history_days: int = Field(ge=0)
    voice_minutes: int = Field(ge=0)
    max_members: int | None = Field(default=None, ge=1)
    owner_counts_toward_member_limit: bool | None = None
    features: dict[str, bool]
    vigie_quotas: dict[str, int] = Field(default_factory=dict)
    active: bool = True

    @field_validator("vigie_quotas")
    @classmethod
    def validate_vigie_quotas(cls, value: dict[str, int]) -> dict[str, int]:
        allowed = {"ai_text_daily", "ai_text_monthly"}
        if set(value) - allowed:
            raise ValueError("Une clé de quota VIGIE inconnue a été fournie.")
        if any(type(limit) is not int or limit < 0 or limit > 1_000_000
               for limit in value.values()):
            raise ValueError("Les quotas VIGIE doivent être des entiers entre 0 et 1 000 000.")
        return value

    @model_validator(mode="after")
    def validate_commercial_terms(self):
        ai_daily = self.vigie_quotas.get("ai_text_daily", 0)
        ai_monthly = self.vigie_quotas.get("ai_text_monthly", 0)
        if bool(ai_daily) != bool(ai_monthly) or (ai_daily and ai_monthly < ai_daily):
            raise ValueError("Définissez les deux plafonds VIGIE et gardez le plafond mensuel au moins égal au quotidien.")
        expected_months = 12 if self.billing_period == "annual" else 1
        if self.period_months != expected_months:
            raise ValueError("La période mensuelle vaut 1 mois et la période annuelle 12 mois.")
        if self.promo_price is not None:
            if self.promo_price > self.monthly_price:
                raise ValueError("Le tarif promotionnel ne peut pas dépasser le tarif de base.")
            if self.monthly_price == 0:
                raise ValueError("Une formule gratuite ne peut pas recevoir un tarif promotionnel.")
        if self.promo_starts_at and self.promo_ends_at and self.promo_ends_at <= self.promo_starts_at:
            raise ValueError("La fin de promotion doit être postérieure à son début.")
        if ("max_members" in self.model_fields_set and self.max_members is not None
                and self.owner_counts_toward_member_limit is None):
            raise ValueError("Précisez si le propriétaire compte dans le quota de membres.")
        return self


class PlanCreate(PlanUpsert):
    code: str = Field(pattern="^[a-z0-9][a-z0-9_-]{1,23}$")


class VigieRuntimeConfigUpdate(BaseModel):
    enabled: bool = False
    provider: Literal["local_rules", "cloudflare_workers_ai"] = "local_rules"
    model: str = Field(min_length=1, max_length=120)
    global_text_daily: int = Field(ge=0, le=1_000_000)
    global_text_monthly: int = Field(ge=0, le=1_000_000)
    justification: str = Field(min_length=5, max_length=500)

    @model_validator(mode="after")
    def validate_vigie_limits(self):
        if bool(self.global_text_daily) != bool(self.global_text_monthly):
            raise ValueError("Définissez les plafonds quotidien et mensuel ensemble, ou laissez les deux à zéro.")
        if self.global_text_daily and self.global_text_monthly < self.global_text_daily:
            raise ValueError("Le plafond mensuel doit être au moins égal au plafond quotidien.")
        return self


class SupportContactUpdate(BaseModel):
    whatsapp_number: str | None = Field(default=None, pattern=r"^\+[1-9][0-9]{7,14}$")
    email: str | None = Field(default=None, max_length=320)

    @field_validator("email")
    @classmethod
    def validate_support_email(cls, value: str | None) -> str | None:
        if value is None:
            return None
        value = value.strip().lower()
        if not value:
            return None
        if not re.fullmatch(r"[^\s@]+@[^\s@]+\.[^\s@]+", value):
            raise ValueError("Adresse e-mail invalide.")
        return value


class LegalDocumentUpdate(BaseModel):
    title: str = Field(min_length=3, max_length=120)
    content: str = Field(min_length=100, max_length=30000)

    @field_validator("title", "content")
    @classmethod
    def reject_blank_legal_text(cls, value: str) -> str:
        if not value.strip():
            raise ValueError("Le texte ne peut pas être vide.")
        return value.strip()


class PaymentProviderSettingUpdate(BaseModel):
    enabled: bool


class ManualPaymentMethodConfig(BaseModel):
    enabled: bool = False
    number: str = Field(default="", max_length=32)
    holder_name: str = Field(default="", max_length=120)
    instructions: str = Field(default="", max_length=1000)
    account_reference: str | None = Field(default=None, max_length=120)

    @field_validator("number", "holder_name", "instructions")
    @classmethod
    def trim_manual_payment_text(cls, value: str) -> str:
        return value.strip()

    @field_validator("account_reference")
    @classmethod
    def trim_account_reference(cls, value: str | None) -> str | None:
        return (value.strip() or None) if value is not None else None

    @model_validator(mode="after")
    def require_details_when_enabled(self):
        if self.enabled and not (self.number and self.holder_name and self.instructions):
            raise ValueError("Un moyen activé exige un numéro, un titulaire et des instructions.")
        return self


class ManualPaymentMethodsUpdate(BaseModel):
    methods: dict[str, ManualPaymentMethodConfig]
    checkout_enabled: bool = False
    justification: str = Field(min_length=5, max_length=500)

    @model_validator(mode="after")
    def validate_method_set(self):
        allowed = {"orange_money", "moov_money", "telecel_money", "wave"}
        if set(self.methods) != allowed:
            raise ValueError("La configuration doit contenir exactement les quatre opérateurs Mobile Money.")
        return self


class SupportContactRead(BaseModel):
    configured: bool
    whatsapp_number: str | None
    email: str | None = None


class TemporaryPasswordChange(BaseModel):
    new_password: SecretStr

    @field_validator("new_password")
    @classmethod
    def validate_new_password(cls, value: SecretStr) -> SecretStr:
        password = value.get_secret_value()
        if len(password) < 8 or len(password) > 128 or not password.strip():
            raise ValueError("Le nouveau mot de passe doit contenir de 8 à 128 caractères.")
        return value


class AdminAccessUpdate(BaseModel):
    role: Literal["merchant", "admin"]
    permissions: list[str] = Field(default_factory=list, max_length=16)
    justification: str = Field(min_length=5, max_length=500)


class AdminActionJustification(BaseModel):
    justification: str = Field(min_length=5, max_length=500)


class AdminActivation(BaseModel):
    user_id: uuid.UUID
    workspace_id: uuid.UUID | None = None
    plan_code: str
    months: int = Field(default=1, ge=1, le=24)
    payment_amount: int = Field(ge=0)
    payment_method: str = Field(min_length=2, max_length=32)
    reference: str = Field(min_length=4, max_length=120)
    justification: str = Field(min_length=5, max_length=500)


class SubscriptionPaymentRequest(BaseModel):
    plan_code: str = Field(pattern="^[a-z0-9][a-z0-9_-]{1,23}$")
    months: int = Field(default=1, ge=1, le=12)
    amount: int = Field(gt=0)
    payment_method: str = Field(pattern="^(orange_money|moov_money|telecel_money|wave)$")
    reference: str = Field(min_length=4, max_length=120)


class AdminPaymentDecision(BaseModel):
    justification: str = Field(min_length=5, max_length=500)


class PaymentIntentRequest(BaseModel):
    plan_code: str = Field(pattern="^[a-z0-9][a-z0-9_-]{1,23}$")
    months: int = Field(default=1, ge=1, le=12)


class SubscriptionMe(BaseModel):
    plan: SubscriberPlanRead
    status: str
    started_at: datetime | None
    expires_at: datetime | None
    grace_days: int
    available_features: list[str]
    feature_access: list[dict]
    quota_usage: dict[str, dict]


class AssistantChatMessage(BaseModel):
    role: Literal["user", "assistant"]
    content: str = Field(min_length=1, max_length=1000)


class AssistantParseRequest(BaseModel):
    text: str = Field(min_length=2, max_length=1000)
    history: list[AssistantChatMessage] = Field(default_factory=list, max_length=8)


class AssistantProposal(BaseModel):
    """Provider-neutral, validated shape returned by VIGIE before user review."""
    type: Literal["sale", "purchase", "expense", "stock_adjust", "sale_payment",
                  "customer_order", "supplier_order", "unknown"]
    product_id: str | None
    product: str | None
    quantity: str = Field(min_length=1, max_length=40)
    unit: str | None
    unit_price: int | None = Field(ge=0)
    total: int | None = Field(ge=0)
    amount_paid: int | None = Field(default=None, ge=0)
    sale_id: uuid.UUID | None = None
    customer_name: str | None = None
    supplier_name: str | None = None
    expected_delivery_at: datetime | None = None
    deposit_amount: int | None = Field(default=None, ge=0)
    clarification: str | None = Field(default=None, max_length=1000)
    balance_due: int | None = Field(default=None, ge=0)
    candidates: list[dict] = Field(default_factory=list, max_length=20)
    confidence: float = Field(ge=0, le=1)
    ambiguities: list[str]


class AssistantProviderInfo(BaseModel):
    name: Literal["VIGIE"] = "VIGIE"
    provider: str
    external: bool


class AssistantParseResponse(BaseModel):
    response_kind: Literal["action_proposal", "conversation"] = "action_proposal"
    requires_confirmation: bool = True
    proposal: AssistantProposal
    saved: Literal[False] = False
    message: str
    reply: str | None = Field(default=None, max_length=1800)
    assistant: AssistantProviderInfo


class AssistantStockAdjustment(StockAdjustment):
    product_id: uuid.UUID


class AssistantSalePayment(SalePaymentCreate):
    pass


class AssistantConfirmRequest(BaseModel):
    operation_type: str = Field(pattern="^(sale|purchase|expense|stock_adjust|sale_payment|customer_order|supplier_order)$")
    sale: SaleCreate | None = None
    sale_payment: AssistantSalePayment | None = None
    purchase: PurchaseCreate | None = None
    expense: ExpenseCreate | None = None
    stock_adjustment: AssistantStockAdjustment | None = None
    customer_order: CustomerOrderCreate | None = None
    supplier_order: SupplierOrderCreate | None = None

    @model_validator(mode="after")
    def exactly_one_operation(self):
        selected = [self.sale, self.sale_payment, self.purchase, self.expense,
                    self.stock_adjustment, self.customer_order, self.supplier_order]
        if sum(value is not None for value in selected) != 1:
            raise ValueError("Une seule opération confirmée est requise.")
        if (self.operation_type == "sale") != (self.sale is not None):
            raise ValueError("Le contenu confirmé doit correspondre au type annoncé.")
        if (self.operation_type == "purchase") != (self.purchase is not None):
            raise ValueError("Le contenu confirmé doit correspondre au type annoncé.")
        if (self.operation_type == "sale_payment") != (self.sale_payment is not None):
            raise ValueError("Le règlement confirmé doit correspondre au type annoncé.")
        if (self.operation_type == "expense") != (self.expense is not None):
            raise ValueError("Le contenu confirmé doit correspondre au type annoncé.")
        if (self.operation_type == "stock_adjust") != (self.stock_adjustment is not None):
            raise ValueError("Le contenu confirmé doit correspondre au type annoncé.")
        if (self.operation_type == "customer_order") != (self.customer_order is not None):
            raise ValueError("La commande client doit correspondre au type annoncé.")
        if (self.operation_type == "supplier_order") != (self.supplier_order is not None):
            raise ValueError("La commande fournisseur doit correspondre au type annoncé.")
        return self


class SyncOperation(BaseModel):
    operation_id: uuid.UUID
    type: str = Field(pattern="^(product.create|product.update|sale.create|purchase.create|expense.create|expense.update|stock.adjust|supplier_order.create|supplier_order.update|supplier_order.receive|customer_order.create|customer_order.update|customer_order.payment|customer_order.deliver)$")
    created_at: datetime
    payload: dict


class SyncPushRequest(BaseModel):
    operations: list[SyncOperation] = Field(min_length=1, max_length=100)

