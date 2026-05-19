import '../analysis/catalog.dart';
import '../cli/arguments.dart';
import '../exec/test_executor.dart';
import '../model/source_analysis.dart';
import '../project/layout.dart';
import '../report/progress.dart';

class ExecutionContext {
  final String sourceFile;
  final String moduleRoot;
  final TestCommandExecutor executor;
  final ProgressReporter progressReporter;
  final SourceAnalysis analysis;

  const ExecutionContext({
    required this.sourceFile,
    required this.moduleRoot,
    required this.executor,
    required this.progressReporter,
    required this.analysis,
  });

  static Future<ExecutionContext> create(
    CliArguments parsed,
    TestCommandExecutor executor,
    ProgressReporter verboseProgressReporter,
    ProjectLayout layout,
    MutationCatalog catalog,
  ) async {
    final selectedExecutor = parsed.testCommand == null ? executor : executor.withCommand(parsed.testCommand!);
    final files = [layout.explicitFile(parsed.fileArgs.first)];
    final sourceFile = files.first;
    return ExecutionContext(
      sourceFile: sourceFile,
      moduleRoot: layout.moduleRootFor(files),
      executor: selectedExecutor,
      progressReporter: parsed.verbose ? verboseProgressReporter : NoOpProgressReporter(),
      analysis: await catalog.analyze(sourceFile),
    );
  }
}
