import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';

import '../manifest/support.dart';
import '../model/mutation.dart';
import '../model/source_analysis.dart';
import 'scanner.dart';

class MutationCatalog {
  final ManifestSupport _manifestSupport = ManifestSupport();
  late final AstAnalyzer _analyzer = AstAnalyzer(_manifestSupport);

  Future<List<MutationSite>> discover(List<String> files) async {
    final sites = <MutationSite>[];
    for (final file in files) {
      final analysis = await analyze(file);
      sites.addAll(analysis.sites);
    }
    sites.sort((a, b) {
      final byFile = a.file.compareTo(b.file);
      return byFile != 0 ? byFile : a.start.compareTo(b.start);
    });
    return sites;
  }

  Future<SourceAnalysis> analyze(String file) async {
    final raw = await File(file).readAsString();
    final source = _manifestSupport.stripManifest(raw);
    final parsed = parseString(content: source, throwIfDiagnostics: false);
    final (sites, scopes) = _analyzer.scan(file, source, parsed.unit);
    return SourceAnalysis(
      sourceWithoutManifest: source,
      sites: sites,
      scopes: scopes,
      moduleHash: _manifestSupport.hashScopes(scopes),
    );
  }
}
