import 'dart:io';

import 'package:mutate4dart/mutate4dart.dart';
import 'package:test/test.dart';

void main() {
  group('CliArgumentsParser', () {
    final parser = CliArgumentsParser();

    test('parses a single file argument', () {
      final args = parser.parse(['lib/foo.dart']);
      expect(args.mode, CliMode.explicitFiles);
      expect(args.fileArgs, ['lib/foo.dart']);
      expect(args.timeoutFactor, CliDefaults.timeoutFactor);
      expect(args.mutationWarning, CliDefaults.mutationWarning);
    });

    test('rejects zero files', () {
      expect(() => parser.parse(const []), throwsA(isA<CliArgumentParseException>()));
    });

    test('rejects non-dart targets', () {
      expect(() => parser.parse(['foo.txt']), throwsA(isA<CliArgumentParseException>()));
    });

    test('rejects unknown flags', () {
      expect(() => parser.parse(['lib/foo.dart', '--bogus']),
          throwsA(isA<CliArgumentParseException>()));
    });

    test('--help produces help mode', () {
      final args = parser.parse(['--help']);
      expect(args.mode, CliMode.help);
    });

    test('--lines parses comma-separated', () {
      final args = parser.parse(['lib/foo.dart', '--lines', '3,12,18']);
      expect(args.lines, {3, 12, 18});
    });

    test('rejects --scan with --since-last-run', () {
      expect(
        () => parser.parse(['lib/foo.dart', '--scan', '--since-last-run']),
        throwsA(isA<CliArgumentParseException>()),
      );
    });

    test('rejects --update-manifest with --reuse-coverage', () {
      expect(
        () => parser.parse(['lib/foo.dart', '--update-manifest', '--reuse-coverage']),
        throwsA(isA<CliArgumentParseException>()),
      );
    });

    test('--test-command sets value', () {
      final args = parser.parse(['lib/foo.dart', '--test-command', 'dart test --concurrency=1']);
      expect(args.testCommand, 'dart test --concurrency=1');
    });
  });

  group('MutationCatalog', () {
    test('discovers boolean and binary mutations', () async {
      final dir = await Directory.systemTemp.createTemp('mutate4dart_test_');
      addTearDown(() async => dir.delete(recursive: true));
      final file = '${dir.path}/sample.dart';
      await File(file).writeAsString('''
bool feature() {
  return true;
}

int sum(int a, int b) => a + b;
bool same(int a, int b) => a == b;
''');
      final catalog = MutationCatalog();
      final analysis = await catalog.analyze(file);
      final descriptions = analysis.sites.map((s) => s.description).toList();
      expect(descriptions, contains('replace true with false'));
      expect(descriptions, contains('replace + with -'));
      expect(descriptions, contains('replace == with !='));
    });

    test('skips operators inside string literals', () async {
      final dir = await Directory.systemTemp.createTemp('mutate4dart_test_');
      addTearDown(() async => dir.delete(recursive: true));
      final file = '${dir.path}/strings.dart';
      await File(file).writeAsString('''
String greet() => 'a == b';
''');
      final catalog = MutationCatalog();
      final analysis = await catalog.analyze(file);
      expect(analysis.sites.where((s) => s.description.contains('==')), isEmpty);
    });
  });

  group('ManifestSupport', () {
    test('strips embedded manifest', () {
      final support = ManifestSupport();
      const raw = '''
final answer = 42;

/* mutate4dart-manifest
version=1
moduleHash=abc
*/
''';
      final stripped = support.stripManifest(raw);
      expect(stripped.trim(), 'final answer = 42;');
    });

    test('write + read round-trips a manifest', () async {
      final dir = await Directory.systemTemp.createTemp('mutate4dart_test_');
      addTearDown(() async => dir.delete(recursive: true));
      final file = '${dir.path}/r.dart';
      await File(file).writeAsString('final answer = 42;\n');

      final support = ManifestSupport();
      final manifest = DifferentialManifest(
        version: 1,
        moduleHash: 'modhash',
        scopes: const [
          MutationScope(
              id: 'method:Foo#bar(0):3', kind: 'method', startLine: 3, endLine: 5, semanticHash: 'sh1'),
        ],
      );
      await support.write(file, 'final answer = 42;\n', manifest);
      final read = await support.read(file);
      expect(read, isNotNull);
      expect(read!.moduleHash, 'modhash');
      expect(read.scopes.single.id, 'method:Foo#bar(0):3');
      expect(read.scopes.single.semanticHash, 'sh1');
    });
  });

  group('LineFilter', () {
    test('returns all sites when no lines requested', () {
      final filter = LineFilter();
      final sites = [
        const MutationSite(
          file: 'lib/x.dart',
          lineNumber: 5,
          start: 0,
          end: 1,
          originalText: 'true',
          replacementText: 'false',
          description: 'replace true with false',
        ),
      ];
      expect(filter.filter(sites, const <int>{}), sites);
    });

    test('filters by line number', () {
      final filter = LineFilter();
      const a = MutationSite(
        file: 'x.dart',
        lineNumber: 3,
        start: 0,
        end: 1,
        originalText: 'true',
        replacementText: 'false',
        description: 'replace true with false',
      );
      const b = MutationSite(
        file: 'x.dart',
        lineNumber: 12,
        start: 2,
        end: 3,
        originalText: 'true',
        replacementText: 'false',
        description: 'replace true with false',
      );
      expect(filter.filter([a, b], {12}), [b]);
    });
  });
}
