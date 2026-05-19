import 'dart:io';

import '../model/mutation.dart';
import '../model/test_run.dart';

abstract class ProgressReporter {
  void baselineStarting(String moduleRoot);
  void baselineFinished(TestRun baseline);
  void runStarting(int totalMutations, int workerCount);
  void mutationStarting(int workerIndex, MutationJob job);
  void mutationFinished(int workerIndex, MutationResult result);
}

class NoOpProgressReporter implements ProgressReporter {
  @override
  void baselineStarting(String moduleRoot) {}
  @override
  void baselineFinished(TestRun baseline) {}
  @override
  void runStarting(int totalMutations, int workerCount) {}
  @override
  void mutationStarting(int workerIndex, MutationJob job) {}
  @override
  void mutationFinished(int workerIndex, MutationResult result) {}
}

class StreamProgressReporter implements ProgressReporter {
  final IOSink _out;
  StreamProgressReporter(this._out);

  @override
  void baselineStarting(String moduleRoot) {
    _out.write('Baseline starting for $moduleRoot\n');
  }

  @override
  void baselineFinished(TestRun baseline) {
    _out.write('Baseline finished: exit=${baseline.exitCode} timedOut=${baseline.timedOut} '
        'duration=${baseline.durationMillis} ms\n');
  }

  @override
  void runStarting(int totalMutations, int workerCount) {
    _out.write('Running $totalMutations mutations with $workerCount workers.\n');
  }

  @override
  void mutationStarting(int workerIndex, MutationJob job) {
    _out.write('Worker $workerIndex starting ${job.order + 1}/${job.totalJobs}: '
        '${job.site.file}:${job.site.lineNumber} ${job.site.description}\n');
  }

  @override
  void mutationFinished(int workerIndex, MutationResult result) {
    final status = result.killed ? 'KILLED' : 'SURVIVED';
    _out.write('Worker $workerIndex finished ${result.order + 1}/${result.totalJobs}: '
        '$status ${result.site.file}:${result.site.lineNumber}\n');
  }
}
