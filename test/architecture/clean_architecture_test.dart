import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final libRoot = Directory('lib');

  List<File> collectDartFiles(bool Function(String normalizedPath) predicate) {
    final files = <File>[];
    for (final entity in libRoot.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final normalized = entity.path.replaceAll('\\', '/');
      if (predicate(normalized)) {
        files.add(entity);
      }
    }
    return files;
  }

  List<String> extractImports(File file) {
    final lines = file.readAsLinesSync();
    return lines
        .map((l) => l.trim())
        .where((l) => l.startsWith('import '))
        .toList();
  }

  group('Clean Architecture Dependency Rules', () {
    test('Domain layer không import Flutter UI, Data, Presentation hoặc hạ tầng ngoài', () {
      final domainFiles = collectDartFiles((p) => p.contains('/domain/'));
      expect(domainFiles, isNotEmpty);

      final forbiddenPatterns = [
        RegExp(r'package:flutter/'),
        RegExp(r'/data/'),
        RegExp(r'/presentation/'),
        RegExp(r'cloud_firestore'),
        RegExp(r'firebase_auth'),
        RegExp(r'package:dio/'),
        RegExp(r'package:sqflite/'),
      ];

      final violations = <String>[];
      for (final file in domainFiles) {
        for (final imp in extractImports(file)) {
          if (forbiddenPatterns.any((rx) => rx.hasMatch(imp))) {
            violations.add('${file.path} -> $imp');
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason: 'Phát hiện vi phạm Clean Architecture trong Domain:\n${violations.join('\n')}',
      );
    });

    test('Presentation layer không import trực tiếp Data layer, Firestore hoặc FirebaseAuth', () {
      final presFiles = collectDartFiles((p) => p.contains('/presentation/'));
      expect(presFiles, isNotEmpty);

      final forbiddenPatterns = [
        RegExp(r'/data/'),
        RegExp(r'cloud_firestore'),
        RegExp(r'firebase_auth'),
      ];

      final violations = <String>[];
      for (final file in presFiles) {
        for (final imp in extractImports(file)) {
          if (forbiddenPatterns.any((rx) => rx.hasMatch(imp))) {
            violations.add('${file.path} -> $imp');
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason: 'Phát hiện vi phạm Clean Architecture trong Presentation:\n${violations.join('\n')}',
      );
    });
  });
}
