import 'package:flutter_test/flutter_test.dart';
import 'package:miyar_issuer/core/activation.dart';
void main() {
  test('رمز صادر من الإصدار يقبل في التحقق', () {
    final code = generateActivationCode();
    expect(verifyActivationCodeFormat(code), true);
  });
  test('رمز خاطئ يرفض', () {
    expect(verifyActivationCodeFormat('MIYAR-XXXX-XXXX-XXXX-XXXX'), false);
  });
  test('السر متطابق - فحص طول السر', () {
    expect(kActivationSecret.length, greaterThan(30));
  });
}
