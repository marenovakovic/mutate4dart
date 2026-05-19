import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../model/mutation.dart';
import '../report/progress.dart';
import 'test_executor.dart';

class _IsolatedMutationWorker {
  final String workerModuleRoot;
  final TestCommandExecutor executor;
  final ProgressReporter progressReporter;
  final int workerIndex;

  _IsolatedMutationWorker(this.workerModuleRoot, this.executor, this.progressReporter, this.workerIndex);

  Future<MutationResult> run(MutationJob job) async {
    progressReporter.mutationStarting(workerIndex, job);
    final workerFile = File(p.join(workerModuleRoot, job.sourceRelativePath));
    final original = await workerFile.readAsString();
    await workerFile.writeAsString(_mutatedSource(original, job.site));
    try {
      final run = await executor.runTests(workerModuleRoot, job.timeoutMillis);
      final result = MutationResult(
        site: job.site,
        killed: !run.passed,
        durationMillis: run.durationMillis,
        timedOut: run.timedOut,
        order: job.order,
        totalJobs: job.totalJobs,
      );
      progressReporter.mutationFinished(workerIndex, result);
      return result;
    } finally {
      await workerFile.writeAsString(original);
    }
  }

  String _mutatedSource(String source, MutationSite site) =>
      source.substring(0, site.start) + site.replacementText + source.substring(site.end);
}

abstract class WorkerPool {
  Future<List<MutationResult>> runAll(List<MutationJob> jobs);
  Future<void> close();
}

class ParallelWorkerPool implements WorkerPool {
  final List<String> workerRoots;
  final TestCommandExecutor executor;
  final ProgressReporter progressReporter;

  ParallelWorkerPool(this.workerRoots, this.executor, this.progressReporter);

  @override
  Future<List<MutationResult>> runAll(List<MutationJob> jobs) async {
    progressReporter.runStarting(jobs.length, workerRoots.length);
    final queue = List<MutationJob>.from(jobs);
    final results = <MutationResult>[];
    final completers = <Future<void>>[];
    for (var i = 0; i < workerRoots.length; i++) {
      final workerIndex = i + 1;
      final workerRoot = workerRoots[i];
      completers.add(_runWorker(workerRoot, workerIndex, queue, results));
    }
    await Future.wait(completers);
    results.sort((a, b) => a.order.compareTo(b.order));
    return List.unmodifiable(results);
  }

  Future<void> _runWorker(String workerRoot, int workerIndex, List<MutationJob> queue,
      List<MutationResult> results) async {
    final worker = _IsolatedMutationWorker(workerRoot, executor, progressReporter, workerIndex);
    while (queue.isNotEmpty) {
      final job = queue.removeAt(0);
      final result = await worker.run(job);
      results.add(result);
    }
  }

  @override
  Future<void> close() async {}
}
