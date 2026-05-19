import 'dart:async';
import 'dart:io';

import '../model/test_run.dart';

abstract class TestCommandExecutor {
  Future<TestRun> runTests(String projectRoot, int timeoutMillis);
  TestCommandExecutor withCommand(String command) => this;
}

class ProcessTestCommandExecutor implements TestCommandExecutor {
  static const List<String> defaultCommand = ['dart', 'test', '-x', 'no-mutate'];

  final List<String>? _command;
  final String? _shellCommand;

  ProcessTestCommandExecutor() : _command = defaultCommand, _shellCommand = null;

  ProcessTestCommandExecutor.fromList(List<String> command)
      : _command = List.unmodifiable(command),
        _shellCommand = null;

  ProcessTestCommandExecutor.fromShell(String command)
      : _command = null,
        _shellCommand = command;

  @override
  TestCommandExecutor withCommand(String command) => ProcessTestCommandExecutor.fromShell(command);

  @override
  Future<TestRun> runTests(String projectRoot, int timeoutMillis) async {
    final stopwatch = Stopwatch()..start();
    final process = await _start(projectRoot);
    return _finishProcess(process, timeoutMillis, stopwatch);
  }

  Future<Process> _start(String projectRoot) {
    if (_shellCommand != null) {
      return Process.start('/bin/sh', ['-lc', _shellCommand], workingDirectory: projectRoot, runInShell: false);
    }
    return Process.start(_command!.first, _command.sublist(1), workingDirectory: projectRoot);
  }
}

Future<TestRun> _finishProcess(Process process, int timeoutMillis, Stopwatch stopwatch) async {
  final stdoutBuffer = StringBuffer();
  final stderrBuffer = StringBuffer();
  final outFuture = process.stdout.transform(SystemEncoding().decoder).forEach(stdoutBuffer.write);
  final errFuture = process.stderr.transform(SystemEncoding().decoder).forEach(stderrBuffer.write);

  int exitCode;
  var timedOut = false;
  if (timeoutMillis <= 0) {
    exitCode = await process.exitCode;
  } else {
    try {
      exitCode = await process.exitCode.timeout(Duration(milliseconds: timeoutMillis));
    } on TimeoutException {
      process.kill(ProcessSignal.sigkill);
      timedOut = true;
      exitCode = await process.exitCode;
      exitCode = 124;
    }
  }
  await Future.wait([outFuture, errFuture]);
  stopwatch.stop();
  return TestRun(
    exitCode: exitCode,
    output: stdoutBuffer.toString() + stderrBuffer.toString(),
    durationMillis: stopwatch.elapsedMilliseconds,
    timedOut: timedOut,
  );
}

class ProcessCommandExecutor {
  Future<CommandResult> run(List<String> command, String workingDirectory, {int timeoutMillis = 0}) async {
    final stopwatch = Stopwatch()..start();
    final process = await Process.start(command.first, command.sublist(1),
        workingDirectory: workingDirectory);
    final run = await _finishProcess(process, timeoutMillis, stopwatch);
    return CommandResult(
      exitCode: run.exitCode,
      output: run.output,
      durationMillis: run.durationMillis,
      timedOut: run.timedOut,
    );
  }
}
