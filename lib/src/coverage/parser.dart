import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../model/coverage.dart';

class DartCoverageParser {
  static CoverageReport parseDirectory(String moduleRoot, String coverageDir) {
    final dir = Directory(coverageDir);
    if (!dir.existsSync()) {
      return CoverageReport(<CoverageSite>{});
    }
    final covered = <CoverageSite>{};
    for (final entry in dir.listSync(recursive: true).whereType<File>()) {
      if (!entry.path.endsWith('.json')) continue;
      _parseFile(moduleRoot, entry, covered);
    }
    return CoverageReport(covered);
  }

  static void _parseFile(String moduleRoot, File file, Set<CoverageSite> covered) {
    try {
      final text = file.readAsStringSync();
      final decoded = json.decode(text);
      if (decoded is! Map) return;
      final coverage = decoded['coverage'];
      if (coverage is! List) return;
      for (final entry in coverage) {
        if (entry is! Map) continue;
        final source = entry['source'] as String?;
        if (source == null || !source.startsWith('file://')) continue;
        final filePath = Uri.parse(source).toFilePath();
        if (!p.isWithin(moduleRoot, filePath) && p.normalize(filePath) != p.normalize(moduleRoot)) {
          continue;
        }
        final relative = p.relative(filePath, from: moduleRoot).replaceAll('\\', '/');
        final sourcePath = _stripRootPrefix(relative);
        final hits = entry['hits'];
        if (hits is List) {
          for (var i = 0; i + 1 < hits.length; i += 2) {
            final line = hits[i];
            final count = hits[i + 1];
            if (line is int && count is int && count > 0) {
              covered.add(CoverageSite(sourcePath, line));
            }
          }
        }
      }
    } catch (_) {
      // Skip unparsable file.
    }
  }

  static String _stripRootPrefix(String relative) {
    if (relative.startsWith('lib/')) return relative.substring('lib/'.length);
    if (relative.startsWith('bin/')) return relative.substring('bin/'.length);
    if (relative.startsWith('test/')) return relative.substring('test/'.length);
    return relative;
  }
}
