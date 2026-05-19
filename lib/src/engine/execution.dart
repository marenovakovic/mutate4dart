import 'dart:io';

import 'package:path/path.dart' as p;

import '../analysis/catalog.dart';
import '../cli/arguments.dart';
import '../coverage/runner.dart';
import '../exec/test_executor.dart';
import '../exec/workspace.dart';
import '../manifest/support.dart';
import '../project/layout.dart';
import '../report/formatter.dart';
import '../report/progress.dart';
import '../selection/coverage_filter.dart';
import '../selection/differential.dart';
import '../selection/line_filter.dart';
import '../selection/scan.dart';
import 'baseline.dart';
import 'execution_context.dart';
import 'outcome.dart';
import 'planner.dart';

class CliExecution {
  final String workspaceRoot;
  final IOSink out;
  final TestCommandExecutor testExecutor;
  final ProgressReporter verboseProgressReporter;
  final MutationCatalog catalog;
  final ProjectLayout layout;
  final BaselineRunner baselineRunner;
  final MutationRunPlanner mutationRunPlanner;
  final ScanMode scanMode;
  final ExecutionOutcomeWriter outcomeWriter;
  final ManifestWriter manifestWriter;

  CliExecution._({
    required this.workspaceRoot,
    required this.out,
    required this.testExecutor,
    required this.verboseProgressReporter,
    required this.catalog,
    required this.layout,
    required this.baselineRunner,
    required this.mutationRunPlanner,
    required this.scanMode,
    required this.outcomeWriter,
    required this.manifestWriter,
  });

  factory CliExecution.create({
    required String workspaceRoot,
    required IOSink out,
    required IOSink err,
    required TestCommandExecutor executor,
    required CoverageRunner coverageRunner,
    required WorkspaceManager workspaceManager,
    required ProgressReporter verboseProgressReporter,
    required ProjectLayout layout,
  }) {
    final manifestSupport = ManifestSupport();
    final catalog = MutationCatalog();
    final reportFormatter = ReportFormatter();
    final selector = DifferentialSelector(manifestSupport);
    final coverageFilter = MutationCoverageFilter(layout);
    final lineFilter = LineFilter();
    final mutationExecution = MutationExecution(workspaceManager);
    final manifestWriter = ManifestWriter(manifestSupport);
    final outcomeWriter = ExecutionOutcomeWriter(
      workspaceRoot: workspaceRoot,
      out: out,
      formatter: reportFormatter,
      manifestWriter: manifestWriter,
    );
    final planner = MutationRunPlanner(
      selector: selector,
      coverageFilter: coverageFilter,
      mutationExecution: mutationExecution,
      messages: ExecutionMessages(),
      lineFilter: lineFilter,
    );
    final scanMode = ScanMode(selector, ScanReportFormatter(workspaceRoot), lineFilter);
    final baselineRunner = BaselineRunner(coverageRunner, err);
    return CliExecution._(
      workspaceRoot: workspaceRoot,
      out: out,
      testExecutor: executor,
      verboseProgressReporter: verboseProgressReporter,
      catalog: catalog,
      layout: layout,
      baselineRunner: baselineRunner,
      mutationRunPlanner: planner,
      scanMode: scanMode,
      outcomeWriter: outcomeWriter,
      manifestWriter: manifestWriter,
    );
  }

  Future<int> execute(CliArguments parsed) async {
    final context = await ExecutionContext.create(parsed, testExecutor, verboseProgressReporter, layout, catalog);
    if (parsed.scan) {
      out.write(await scanMode.render(parsed, context));
      return 0;
    }
    if (parsed.updateManifest) {
      await manifestWriter.write(context.sourceFile, context.analysis);
      out.write('Updated manifest for ${p.relative(context.sourceFile, from: workspaceRoot)}\n');
      return 0;
    }

    final coverageRun =
        await baselineRunner.run(parsed, context.executor, context.moduleRoot, context.progressReporter);
    final baseline = coverageRun.baseline!;
    if (!baseline.passed) return baselineRunner.fail(baseline);

    final summary = await mutationRunPlanner.run(parsed, context, baseline, coverageRun.report);
    return outcomeWriter.write(summary, context.analysis);
  }
}
