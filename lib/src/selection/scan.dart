import 'package:path/path.dart' as p;

import '../cli/arguments.dart';
import '../engine/execution_context.dart';
import '../model/mutation.dart';
import 'differential.dart';
import 'line_filter.dart';

class ScanReportFormatter {
  final String workspaceRoot;
  ScanReportFormatter(this.workspaceRoot);

  String format(String sourceFile, List<MutationSite> sites, Set<String> changedScopes) {
    final buf = StringBuffer()
      ..write('Scan: ')
      ..write(sites.length)
      ..write(' mutation sites in ')
      ..write(_relative(sourceFile))
      ..write('\n');
    for (final site in sites) {
      buf
        ..write(changedScopes.contains(site.scopeId) ? '* ' : '  ')
        ..write(_relative(site.file))
        ..write(':')
        ..write(site.lineNumber)
        ..write(' ')
        ..write(site.description)
        ..write('\n');
    }
    if (changedScopes.isNotEmpty) {
      buf.write('* indicates a scope that differs from the embedded manifest.\n');
    }
    return buf.toString();
  }

  String _relative(String file) => p.relative(file, from: workspaceRoot).replaceAll('\\', '/');
}

class ScanMode {
  final DifferentialSelector selector;
  final ScanReportFormatter formatter;
  final LineFilter lineFilter;

  ScanMode(this.selector, this.formatter, this.lineFilter);

  Future<String> render(CliArguments parsed, ExecutionContext context) async {
    final analysis = context.analysis;
    return formatter.format(
      context.sourceFile,
      lineFilter.filter(analysis.sites, parsed.lines),
      await selector.changedScopeIds(context.sourceFile, analysis),
    );
  }
}
