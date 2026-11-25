import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:soft_tennis_scoring/config/app_version.dart';

void main() {
  test('画面に出す版番号が pubspec.yaml の version と一致する', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match =
        RegExp(r'^version:\s*([^+\s]+)', multiLine: true).firstMatch(pubspec);
    expect(match, isNotNull, reason: 'pubspec.yaml に version が無い');
    expect(AppVersion.name, match!.group(1));
  });
}
