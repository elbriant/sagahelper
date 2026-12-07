/// Limpia el texto de un guion antes de pintarlo: nunca se interpreta HTML
/// remoto. Se eliminan etiquetas de formato y se decodifican entidades básicas.
String sanitizeStoryText(String input) {
  String text = input.replaceAll(RegExp(r'<[^>]*>'), '');
  text = text
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'");
  return text.trim();
}
