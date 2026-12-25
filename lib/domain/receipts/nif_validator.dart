/// Check digit of a Portuguese NIF (RF-FIN-79, 80; finance-receipt.json, `nif`).
abstract final class NifValidator {
  /// "Consumidor final": never an issuer.
  static const finalConsumer = '999999990';

  static final _shape = RegExp(r'^(?:[123568]|45|7[0124579]|9[0189])\d+$');

  static bool isValid(String nif) {
    if (nif.length != 9 || !_shape.hasMatch(nif)) return false;
    final digits = [for (final unit in nif.codeUnits) unit - 0x30];
    var sum = 0;
    for (var i = 0; i < 8; i++) {
      sum += digits[i] * (9 - i);
    }
    final rest = sum % 11;
    return digits[8] == (rest < 2 ? 0 : 11 - rest);
  }

  static bool isIssuer(String nif) => nif != finalConsumer && isValid(nif);
}
