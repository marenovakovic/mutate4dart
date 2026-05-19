import 'dart:io';

import '../manifest/support.dart';
import '../model/source_analysis.dart';
import '../report/formatter.dart';

class ExecutionOutcomeWriter {
  final String workspaceRoot;
  final IOSink out;
  final ReportFormatter formatter;
  final ManifestWriter manifestWriter;

  ExecutionOutcomeWriter({
    required this.workspaceRoot,
    required this.out,
    required this.formatter,
    required this.manifestWriter,
  });

  Future<int> write(MutantResultSummary summary, SourceAnalysis analysis) async {
    if (summary.results.isEmpty) {
      await manifestWriter.write(summary.sourceFile, analysis);
      out.write(formatter.format(
        projectRoot: workspaceRoot,
        baseline: summary.baseline,
        extra: summary.extra,
        uncovered: summary.uncovered,
        results: const [],
      ));
      return 0;
    }
    final exit = summary.results.any((r) => !r.killed) ? 3 : 0;
    if (exit == 0) {
      await manifestWriter.write(summary.sourceFile, analysis);
    }
    out.write(formatter.format(
      projectRoot: workspaceRoot,
      baseline: summary.baseline,
      extra: summary.extra,
      uncovered: summary.uncovered,
      results: summary.results,
    ));
    return exit;
  }
}
