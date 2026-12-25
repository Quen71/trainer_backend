import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';

/// The only keys the package reads, all of them public.
const Set<String> _publicKeys = <String>{
  'TEST_BASE_URL',
  'TEST_ANON_KEY',
  'PROD_BASE_URL',
  'PROD_ANON_KEY',
};

void main() {
  // `.env` is an asset: every app built with the package ships it readable.
  test('the bundled .env holds no key but the public ones', () {
    final Iterable<String> keys = const Parser()
        .parse(File('.env').readAsLinesSync())
        .keys;

    // Only names are compared: a failure never prints a value.
    expect(
      keys.toSet().difference(_publicKeys),
      isEmpty,
      reason: 'Move these keys to database.env, which is not bundled.',
    );
  });
}
