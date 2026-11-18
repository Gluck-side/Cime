String buildSupportMessage({
  required String workspaceName,
  required String topic,
  required String message,
}) {
  return 'Bonjour, je suis utilisateur de CIME. J’ai besoin d’assistance concernant l’application.\n\n'
      'Entreprise : ${workspaceName.trim().isEmpty ? 'Non précisée' : workspaceName.trim()}\n'
      'Objet : ${topic.trim()}\n'
      'Mon message :\n${message.trim()}';
}

Uri whatsappClickToChatUri({
  required String phoneNumber,
  required String message,
}) {
  final normalized = phoneNumber.replaceAll(RegExp(r'[\s().-]'), '');
  if (!RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(normalized)) {
    throw const FormatException(
      'Le numéro WhatsApp doit être au format international E.164.',
    );
  }
  return Uri.https('wa.me', '/${normalized.substring(1)}', {'text': message});
}
