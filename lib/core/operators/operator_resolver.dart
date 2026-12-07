import 'package:sagahelper/models/operator.dart';

/// Resuelve un id exacto o un nombre/alias case-insensitive de la lista.
Operator? resolveOperator(List<Operator> operators, String wanted) {
  for (final Operator operator in operators) {
    if (operator.id == wanted) return operator;
  }
  final String needle = wanted.toLowerCase();
  for (final Operator operator in operators) {
    for (final String name in operator.names) {
      if (name.toLowerCase() == needle) return operator;
    }
  }
  return null;
}
