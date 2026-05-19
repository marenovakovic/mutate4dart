import 'dart:io';

import 'package:path/path.dart' as p;

import '../cli/arguments.dart';
import '../coverage/runner.dart';
import '../exec/test_executor.dart';
import '../model/coverage.dart';
import '../model/test_run.dart';
import '../report/progress.dart';

class BaselineRunner {
  final CoverageRunner coverageRunner;
  final IOSink err;

  BaselineRunner(this.coverageRunner, this.err);

  Future<CoverageRun> run(CliArguments parsed, TestCommandExecutor executor, String moduleRoot,
      ProgressReporter progressReporter) async {
    progressReporter.baselineStarting(moduleRoot);
    CoverageRun coverageRun;
    if (parsed.testCommand == null) {
      if (parsed.reuseCoverage) {
        final baseline = await executor.runTests(moduleRoot, 0);
        final reused = await coverageRunner.generateCoverage(moduleRoot, reuseCoverage: true);
        coverageRun = CoverageRun(
          baseline: baseline,
          report: reused.report,
          reused: true,
          reportAvailable: reused.reportAvailable,
        );
        _printReuseMessage(moduleRoot, coverageRun.reportAvailable);
      } else {
        coverageRun = await coverageRunner.generateCoverage(moduleRoot);
      }
    } else {
      final baseline = await executor.runTests(moduleRoot, 0);
      coverageRun = CoverageRun(
        baseline: baseline,
        report: CoverageReport.allCovered(),
        reused: false,
        reportAvailable: false,
      );
    }
    progressReporter.baselineFinished(coverageRun.baseline!);
    return coverageRun;
  }

  int fail(TestRun baseline) {
    if (baseline.timedOut) err.writeln('Baseline tests timed out.');
    err.writeln('Baseline tests failed.');
    err.write(baseline.output);
    return 2;
  }

  void _printReuseMessage(String moduleRoot, bool reportAvailable) {
    final reportPath = p.join(moduleRoot, 'coverage', 'mutate4dart');
    if (reportAvailable) {
      err.writeln('Reusing existing coverage data from $reportPath.');
      err.writeln('Warning: coverage may be stale; covered/uncovered site classification may be inaccurate.');
      return;
    }
    err.writeln('Coverage reuse requested, but $reportPath does not exist. Continuing without coverage filtering.');
  }
}
