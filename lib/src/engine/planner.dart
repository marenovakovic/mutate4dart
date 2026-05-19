import 'dart:math';

import 'package:path/path.dart' as p;

import '../cli/arguments.dart';
import '../exec/test_executor.dart';
import '../exec/worker.dart';
import '../exec/workspace.dart';
import '../model/coverage.dart';
import '../model/mutation.dart';
import '../model/source_analysis.dart';
import '../model/test_run.dart';
import '../report/progress.dart';
import '../selection/coverage_filter.dart';
import '../selection/differential.dart';
import '../selection/line_filter.dart';
import 'execution_context.dart';

class ExecutionMessages {
  String extraText(CliArguments parsed, DifferentialSelection diff, CoverageSelection cov) {
    final extra = StringBuffer();
    extra
      ..write('Total mutation sites: ')
      ..write(diff.totalMutationSites)
      ..write('\n')
      ..write('Covered mutation sites: ')
      ..write(cov.covered.length)
      ..write('\n')
      ..write('Uncovered mutation sites: ')
      ..write(cov.uncovered.length)
      ..write('\n')
      ..write('Changed mutation sites: ')
      ..write(diff.changedMutationSites)
      ..write('\n')
      ..write('Manifest exists: ')
      ..write(diff.manifestExists)
      ..write('\n')
      ..write('Module hash changed: ')
      ..write(diff.moduleHashChanged)
      ..write('\n')
      ..write('Differential surface area: ')
      ..write(diff.differentialSurfaceArea)
      ..write('\n')
      ..write('Manifest-violating surface area: ')
      ..write(diff.manifestViolatingSurfaceArea)
      ..write('\n');
    if (diff.unchangedModule) extra.write('No mutations need testing.\n');
    if (cov.covered.length > parsed.mutationWarning) {
      extra.write('WARNING: Found ${cov.covered.length} mutations. Consider splitting this module.\n');
    }
    return extra.toString();
  }
}

class MutationExecution {
  final WorkspaceManager workspaceManager;
  MutationExecution(this.workspaceManager);

  Future<List<MutationResult>> run({
    required String moduleRoot,
    required List<MutationSite> sites,
    required int timeoutMillis,
    required int maxWorkers,
    required ProgressReporter progressReporter,
    required TestCommandExecutor testExecutor,
  }) async {
    final jobs = <MutationJob>[];
    for (var i = 0; i < sites.length; i++) {
      final site = sites[i];
      jobs.add(MutationJob(
        site: site,
        sourceRelativePath: p.relative(site.file, from: moduleRoot),
        timeoutMillis: timeoutMillis,
        order: i,
        totalJobs: sites.length,
      ));
    }
    final workerCount = max(1, min(jobs.length, maxWorkers));
    final workspaces = await workspaceManager.createWorkerWorkspaces(moduleRoot, workerCount);
    final pool = ParallelWorkerPool(workspaces.workerRoots, testExecutor, progressReporter);
    try {
      return await pool.runAll(jobs);
    } finally {
      await pool.close();
      await workspaces.close();
    }
  }

  int timeoutMillis(int baselineDurationMillis, int timeoutFactor) {
    final baseline = baselineDurationMillis < 1 ? 1 : baselineDurationMillis;
    final scaled = baseline * timeoutFactor;
    return scaled < 1000 ? 1000 : scaled;
  }
}

class MutationRunPlanner {
  final DifferentialSelector selector;
  final MutationCoverageFilter coverageFilter;
  final MutationExecution mutationExecution;
  final ExecutionMessages messages;
  final LineFilter lineFilter;

  MutationRunPlanner({
    required this.selector,
    required this.coverageFilter,
    required this.mutationExecution,
    required this.messages,
    required this.lineFilter,
  });

  Future<MutantResultSummary> run(
      CliArguments parsed, ExecutionContext context, TestRun baseline, CoverageReport coverage) async {
    final diff = await selector.select(context.sourceFile, parsed, context.analysis);
    final discovered = lineFilter.filter(diff.selected, parsed.lines);
    final cov = coverageFilter.filter(context.moduleRoot, discovered, coverage);
    final extra = messages.extraText(parsed, diff, cov);
    if (cov.covered.isEmpty) {
      return MutantResultSummary(
        sourceFile: context.sourceFile,
        baseline: baseline,
        extra: extra,
        uncovered: cov.uncovered,
        results: const [],
      );
    }
    final timeoutMs = mutationExecution.timeoutMillis(baseline.durationMillis, parsed.timeoutFactor);
    final results = await mutationExecution.run(
      moduleRoot: context.moduleRoot,
      sites: cov.covered,
      timeoutMillis: timeoutMs,
      maxWorkers: parsed.maxWorkers,
      progressReporter: context.progressReporter,
      testExecutor: context.executor,
    );
    return MutantResultSummary(
      sourceFile: context.sourceFile,
      baseline: baseline,
      extra: extra,
      uncovered: cov.uncovered,
      results: results,
    );
  }
}
