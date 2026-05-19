import 'dart:io';

import '../coverage/runner.dart';
import '../engine/execution.dart';
import '../exec/test_executor.dart';
import '../exec/workspace.dart';
import '../project/layout.dart';
import '../report/progress.dart';
import 'arguments.dart';
import 'usage.dart';

class CliApplication {
  final ProjectLayout layout;
  final CliExecution execution;
  final IOSink out;
  final IOSink err;

  CliApplication._(this.layout, this.execution, this.out, this.err);

  factory CliApplication({
    required String workspaceRoot,
    required IOSink out,
    required IOSink err,
    TestCommandExecutor? executor,
    CoverageRunner? coverageRunner,
    WorkspaceManager? workspaceManager,
    ProgressReporter? verboseProgressReporter,
  }) {
    final layout = ProjectLayout(workspaceRoot);
    final exec = executor ?? ProcessTestCommandExecutor();
    final coverage = coverageRunner ?? CoverageRunner(ProcessCommandExecutor());
    final manager = workspaceManager ?? CopiedWorkspaceManager();
    final reporter = verboseProgressReporter ?? StreamProgressReporter(out);
    final cliExecution = CliExecution.create(
      workspaceRoot: layout.workspaceRoot,
      out: out,
      err: err,
      executor: exec,
      coverageRunner: coverage,
      workspaceManager: manager,
      verboseProgressReporter: reporter,
      layout: layout,
    );
    return CliApplication._(layout, cliExecution, out, err);
  }

  Future<int> execute(List<String> args) async {
    final parser = CliArgumentsParser();
    final CliArguments parsed;
    try {
      parsed = parser.parse(args);
    } on CliArgumentParseException catch (ex) {
      err.writeln(ex.message);
      out.write(usageText());
      return 1;
    }
    if (parsed.mode == CliMode.help) {
      out.write(usageText());
      return 0;
    }
    return execution.execute(parsed);
  }
}
