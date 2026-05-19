import 'dart:io';

import 'package:path/path.dart' as p;

import '../exec/test_executor.dart';
import '../model/coverage.dart';
import '../model/test_run.dart';
import 'parser.dart';

class CoverageRunner {
  static const int coverageTimeoutMillis = 300000;

  final ProcessCommandExecutor executor;
  CoverageRunner(this.executor);

  Future<CoverageRun> generateCoverage(String projectRoot, {bool reuseCoverage = false}) async {
    final coverageDir = p.join(projectRoot, 'coverage', 'mutate4dart');
    if (reuseCoverage) {
      if (Directory(coverageDir).existsSync()) {
        return CoverageRun(
          baseline: null,
          report: DartCoverageParser.parseDirectory(projectRoot, coverageDir),
          reused: true,
          reportAvailable: true,
        );
      }
      return CoverageRun(
        baseline: null,
        report: CoverageReport(<CoverageSite>{}),
        reused: true,
        reportAvailable: false,
      );
    }
    _deleteCoverageDir(coverageDir);
    Directory(coverageDir).createSync(recursive: true);

    final result = await executor.run(
      ['dart', 'test', '--coverage=$coverageDir', '-x', 'no-mutate'],
      projectRoot,
      timeoutMillis: coverageTimeoutMillis,
    );
    final reportAvailable = result.exitCode == 0 && Directory(coverageDir).existsSync();
    final report = reportAvailable
        ? DartCoverageParser.parseDirectory(projectRoot, coverageDir)
        : CoverageReport(<CoverageSite>{});
    return CoverageRun(
      baseline: TestRun(
        exitCode: result.exitCode,
        output: result.output,
        durationMillis: result.durationMillis,
        timedOut: result.timedOut,
      ),
      report: report,
      reused: false,
      reportAvailable: reportAvailable,
    );
  }

  void _deleteCoverageDir(String coverageDir) {
    final dir = Directory(coverageDir);
    if (dir.existsSync()) {
      dir.deleteSync(recursive: true);
    }
  }
}
