"""Provider boundary for VIGIE.

The shipped implementation is local and rule-based. Future model integrations
must implement this contract and return the same validated proposal shape;
they are not selected or contacted by this module today.
"""
from typing import Protocol, Sequence

from app.assistant import parse_operation
from app.models import Product
from app.schemas import AssistantProposal


class VigieProvider(Protocol):
    provider_id: str
    external: bool

    def propose(self, text: str, products: Sequence[Product]) -> AssistantProposal:
        """Suggest an operation only; never persist or execute it."""


class LocalRulesProvider:
    provider_id = "local_rules"
    external = False

    def propose(self, text: str, products: Sequence[Product]) -> AssistantProposal:
        return AssistantProposal.model_validate(parse_operation(text, list(products)))


_current_provider = LocalRulesProvider()


def get_vigie_provider() -> VigieProvider:
    """Dependency seam for a future reviewed provider; local rules stay default."""
    return _current_provider
