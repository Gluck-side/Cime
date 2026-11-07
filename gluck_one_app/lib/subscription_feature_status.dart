String subscriptionFeatureStatusLabel({
  required bool entitled,
  required String technicalStatus,
}) {
  if (!entitled) return 'Non incluse';

  switch (technicalStatus) {
    case 'available':
      return 'Disponible · incluse';
    case 'partial':
      return 'Partiellement disponible';
    default:
      return 'Prévue au forfait · pas encore disponible';
  }
}
