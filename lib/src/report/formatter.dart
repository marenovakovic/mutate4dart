import 'package:path/path.dart' as p;

import '../model/mutation.dart';
import '../model/test_run.dart';

class ReportFormatter {
  String format({
    required String projectRoot,
    required TestRun baseline,
    required String extra,
    required List<MutationSite> uncovered,
    required List<MutationResult> results,
  }) {
    final out = StringBuffer()
      ..write('Baseline tests passed in ')
      ..write(baseline.durationMillis)
      ..write(' ms.\n');
    if (extra.isNotEmpty) out.write(extra);
    _appendUncovered(projectRoot, uncovered, out);
    _appendResults(projectRoot, results, out);
    _appendSummary(uncovered, results, out);
    return out.toString();
  }

  void _appendUncovered(String projectRoot, List<MutationSite> uncovered, StringBuffer out) {
    for (final site in uncovered) {
      out
        ..write('UNCOVERED ')
        ..write(p.relative(site.file, from: projectRoot))
        ..write(':')
        ..write(site.lineNumber)
        ..write(' ')
        ..write(site.description)
        ..write('\n');
    }
  }

  void _appendResults(String projectRoot, List<MutationResult> results, StringBuffer out) {
    for (final result in results) {
      out
        ..write(result.killed ? 'KILLED ' : 'SURVIVED ')
        ..write(p.relative(result.site.file, from: projectRoot))
        ..write(':')
        ..write(result.site.lineNumber)
        ..write(' ')
        ..write(result.site.description)
        ..write(' (')
        ..write(result.durationMillis)
        ..write(' ms)\n');
      if (result.timedOut) out.write('  timed out\n');
    }
  }

  void _appendSummary(List<MutationSite> uncovered, List<MutationResult> results, StringBuffer out) {
    final killed = results.where((r) => r.killed).length;
    final survived = results.length - killed;
    out
      ..write('Coverage: ')
      ..write(uncovered.length)
      ..write(' uncovered sites skipped.\n')
      ..write('Summary: ')
      ..write(killed)
      ..write(' killed, ')
      ..write(survived)
      ..write(' survived, ')
      ..write(results.length)
      ..write(' total.\n');
  }
}
