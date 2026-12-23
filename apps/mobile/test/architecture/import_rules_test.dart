import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const String _package = 'package:kaammitra_mobile/';

/// Keeps the layers in docs/planning/FLUTTER_PROJECT_STRUCTURE.md honest.
void main() {
  final Map<String, List<String>> importsByFile = <String, List<String>>{
    for (final File file
        in Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .where((File f) => f.path.endsWith('.dart')))
      file.path.replaceAll(r'\', '/').substring('lib/'.length): RegExp(
        r"^(?:import|export) '([^']+)'",
        multiLine: true,
      ).allMatches(file.readAsStringSync()).map((m) => m.group(1)!).toList(),
  };

  void check(
    String rule, {
    required bool Function(String file) appliesTo,
    required bool Function(String file, String target) forbidden,
  }) {
    test(rule, () {
      final List<String> problems = <String>[
        for (final MapEntry<String, List<String>> entry
            in importsByFile.entries)
          if (appliesTo(entry.key))
            for (final String target in entry.value)
              if (forbidden(entry.key, target)) '${entry.key} -> $target',
      ];
      expect(problems, isEmpty);
    });
  }

  String? featureOf(String path) =>
      RegExp('^features/([^/]+)/').firstMatch(path)?.group(1);
  String local(String target) =>
      target.startsWith(_package) ? target.substring(_package.length) : '';

  check(
    'domain does not use Flutter UI, Firebase, Riverpod or JSON',
    appliesTo: (String file) => file.contains('/domain/'),
    forbidden: (String file, String target) =>
        target.startsWith('package:flutter') ||
        target.startsWith('package:material_ui') ||
        target.startsWith('package:firebase') ||
        target.startsWith('package:cloud_') ||
        target == 'dart:convert',
  );

  check(
    'domain does not depend on outer layers',
    appliesTo: (String file) => file.contains('/domain/'),
    forbidden: (String file, String target) =>
        target.contains('/data/') ||
        target.contains('/application/') ||
        target.contains('/presentation/'),
  );

  check(
    'screens and controllers never import a data layer',
    appliesTo: (String file) =>
        file.contains('/presentation/') || file.contains('/application/'),
    forbidden: (String file, String target) =>
        local(target).startsWith('features/') && target.contains('/data/'),
  );

  check(
    'a feature never imports the data layer of another feature',
    appliesTo: (String file) => file.startsWith('features/'),
    forbidden: (String file, String target) =>
        target.contains('/data/') &&
        featureOf(local(target)) != null &&
        featureOf(local(target)) != featureOf(file),
  );

  check(
    'customer and worker features stay apart',
    appliesTo: (String file) =>
        file.startsWith('features/customer_') ||
        file.startsWith('features/worker_'),
    forbidden: (String file, String target) {
      final String other = file.startsWith('features/customer_')
          ? 'features/worker_'
          : 'features/customer_';
      return local(target).startsWith(other);
    },
  );

  check(
    'core never imports the app or a feature',
    appliesTo: (String file) => file.startsWith('core/'),
    forbidden: (String file, String target) =>
        local(target).startsWith('features/') ||
        local(target).startsWith('app/'),
  );

  check(
    'features do not import the app folder',
    appliesTo: (String file) => file.startsWith('features/'),
    forbidden: (String file, String target) => local(target).startsWith('app/'),
  );

  check(
    'the deprecated built-in Material library is not used',
    appliesTo: (String file) => true,
    forbidden: (String file, String target) =>
        target == 'package:flutter/material.dart' ||
        target == 'package:flutter/cupertino.dart',
  );
}
