const defaultAuthEmailDomain = 'auth.gluck.local';

/// Resolve the Supabase email used by CIME's password login.
///
/// New accounts must use a real email because Supabase confirmation and
/// recovery links cannot be delivered to the legacy synthetic phone alias.
/// Existing phone-based accounts keep their deterministic alias for login.
String resolveAuthEmail({
  required String identifier,
  required bool creatingAccount,
  String authEmailDomain = defaultAuthEmailDomain,
}) {
  final value = identifier.trim();
  if (value.contains('@')) {
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) {
      throw const FormatException('Entrez une adresse e-mail valide.');
    }
    final normalizedEmail = value.toLowerCase();
    final legacyDomain = '@${authEmailDomain.toLowerCase()}';
    if (creatingAccount && normalizedEmail.endsWith(legacyDomain)) {
      throw const FormatException(
        'Utilisez une adresse e-mail personnelle pouvant recevoir les liens de vérification.',
      );
    }
    return normalizedEmail;
  }

  if (creatingAccount) {
    throw const FormatException(
      'Pour créer un compte récupérable, utilisez une adresse e-mail personnelle.',
    );
  }

  var digits = value.replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('00226')) digits = digits.substring(2);
  if (digits.startsWith('0') && digits.length == 9) {
    digits = '226${digits.substring(1)}';
  }
  if (!digits.startsWith('226') && digits.length == 8) digits = '226$digits';
  if (!RegExp(r'^226\d{8}$').hasMatch(digits)) {
    throw const FormatException(
      'Entrez un numéro burkinabè à 8 chiffres ou connectez-vous avec votre e-mail.',
    );
  }
  return '$digits@$authEmailDomain';
}
