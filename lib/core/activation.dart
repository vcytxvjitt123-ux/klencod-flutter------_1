import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';

/// نفس الملف تماماً كما في تطبيق مِعيار - السر والمنطق متطابقان.
const String kActivationSecret = 'oFu&4pI#0jzWnb&IZjkfJmEohb3sR94xNA1s3tOY!%FVM#zU';
const String kActivationPrefix = 'MIYAR';
const String _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

String _hmacCheck(String payload12) {
  final h = Hmac(sha256, utf8.encode(kActivationSecret));
  final d = h.convert(utf8.encode(payload12)).bytes;
  final v = (d[0] << 8) | d[1];
  String out = '';
  int x = v;
  for (int i = 0; i < 4; i++) {
    out = _alphabet[x % 32] + out;
    x ~/= 32;
  }
  return out;
}

String generateActivationCode() {
  final rnd = Random.secure();
  String payload = '';
  for (int i = 0; i < 12; i++) payload += _alphabet[rnd.nextInt(32)];
  final check = _hmacCheck(payload);
  final full = payload + check;
  return '$kActivationPrefix-${full.substring(0, 4)}-${full.substring(4, 8)}-${full.substring(8, 12)}-${full.substring(12, 16)}';
}

bool verifyActivationCodeFormat(String code) {
  final clean = code.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  if (!clean.startsWith(kActivationPrefix)) return false;
  final body = clean.substring(kActivationPrefix.length);
  if (body.length != 16) return false;
  for (final c in body.split('')) {
    if (!_alphabet.contains(c)) return false;
  }
  return _hmacCheck(body.substring(0, 12)) == body.substring(12, 16);
}

String hashCodeForStorage(String code) {
  return sha256.convert(utf8.encode(code.trim().toUpperCase())).toString();
}
