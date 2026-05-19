import 'dart:io';

enum CliMode { explicitFiles, help }

class CliArguments {
  final CliMode mode;
  final List<String> fileArgs;
  final Set<int> lines;
  final bool scan;
  final bool updateManifest;
  final bool reuseCoverage;
  final bool sinceLastRun;
  final bool mutateAll;
  final int timeoutFactor;
  final int mutationWarning;
  final int maxWorkers;
  final String? testCommand;
  final bool verbose;

  const CliArguments({
    required this.mode,
    required this.fileArgs,
    required this.lines,
    required this.scan,
    required this.updateManifest,
    required this.reuseCoverage,
    required this.sinceLastRun,
    required this.mutateAll,
    required this.timeoutFactor,
    required this.mutationWarning,
    required this.maxWorkers,
    required this.testCommand,
    required this.verbose,
  });
}

class CliDefaults {
  static const int timeoutFactor = 10;
  static const int mutationWarning = 50;
  static int get maxWorkers {
    final cpus = Platform.numberOfProcessors;
    final half = cpus ~/ 2;
    return half < 1 ? 1 : half;
  }
}

class _ParseState {
  bool help = false;
  bool verbose = false;
  Set<int> lines = <int>{};
  bool scan = false;
  bool updateManifest = false;
  bool reuseCoverage = false;
  bool sinceLastRun = false;
  bool mutateAll = false;
  int timeoutFactor = CliDefaults.timeoutFactor;
  int mutationWarning = CliDefaults.mutationWarning;
  int maxWorkers = CliDefaults.maxWorkers;
  String? testCommand;
  final List<String> values = <String>[];

  CliArguments helpArguments() => CliArguments(
        mode: CliMode.help,
        fileArgs: const [],
        lines: const <int>{},
        scan: false,
        updateManifest: false,
        reuseCoverage: false,
        sinceLastRun: false,
        mutateAll: false,
        timeoutFactor: timeoutFactor,
        mutationWarning: mutationWarning,
        maxWorkers: maxWorkers,
        testCommand: null,
        verbose: verbose,
      );

  CliArguments toArguments() => CliArguments(
        mode: CliMode.explicitFiles,
        fileArgs: List.unmodifiable(values),
        lines: Set.unmodifiable(lines),
        scan: scan,
        updateManifest: updateManifest,
        reuseCoverage: reuseCoverage,
        sinceLastRun: sinceLastRun,
        mutateAll: mutateAll,
        timeoutFactor: timeoutFactor,
        mutationWarning: mutationWarning,
        maxWorkers: maxWorkers,
        testCommand: testCommand,
        verbose: verbose,
      );
}

class CliArgumentParseException implements Exception {
  final String message;
  CliArgumentParseException(this.message);
  @override
  String toString() => message;
}

class CliArgumentsParser {
  CliArguments parse(List<String> args) {
    final state = _ParseState();
    for (var i = 0; i < args.length; i++) {
      i = _parseSwitch(args, i, state);
    }
    if (state.help) {
      return state.helpArguments();
    }
    _validateSelectionFlags(state);
    _ensureExactlyOneDartFile(state.values);
    return state.toArguments();
  }

  int _parseSwitch(List<String> args, int index, _ParseState state) {
    final arg = args[index];
    switch (arg) {
      case '--help':
        state.help = true;
        return index;
      case '--verbose':
        state.verbose = true;
        return index;
      case '--scan':
        state.scan = true;
        return index;
      case '--update-manifest':
        state.updateManifest = true;
        return index;
      case '--reuse-coverage':
        state.reuseCoverage = true;
        return index;
      case '--since-last-run':
        state.sinceLastRun = true;
        return index;
      case '--mutate-all':
        state.mutateAll = true;
        return index;
      case '--lines':
        final value = _requireValue(args, index + 1, '--lines');
        state.lines = _parseLines(value);
        return index + 1;
      case '--timeout-factor':
        state.timeoutFactor = _parsePositiveInt(_requireValue(args, index + 1, '--timeout-factor'), '--timeout-factor');
        return index + 1;
      case '--mutation-warning':
        state.mutationWarning =
            _parsePositiveInt(_requireValue(args, index + 1, '--mutation-warning'), '--mutation-warning');
        return index + 1;
      case '--max-workers':
        state.maxWorkers = _parsePositiveInt(_requireValue(args, index + 1, '--max-workers'), '--max-workers');
        return index + 1;
      case '--test-command':
        final value = _requireValue(args, index + 1, '--test-command');
        if (value.trim().isEmpty) {
          throw CliArgumentParseException('--test-command must not be blank');
        }
        state.testCommand = value;
        return index + 1;
    }
    if (arg.startsWith('--')) {
      throw CliArgumentParseException('Unknown option: $arg');
    }
    state.values.add(arg);
    return index;
  }

  String _requireValue(List<String> args, int index, String flag) {
    if (index >= args.length || args[index].startsWith('--')) {
      throw CliArgumentParseException('$flag requires a value');
    }
    return args[index];
  }

  Set<int> _parseLines(String text) {
    final lines = <int>{};
    for (final part in text.split(',')) {
      final trimmed = part.trim();
      if (trimmed.isEmpty) continue;
      lines.add(_parsePositiveInt(trimmed, '--lines'));
    }
    if (lines.isEmpty) {
      throw CliArgumentParseException('--lines requires at least one line number');
    }
    return Set.unmodifiable(lines);
  }

  int _parsePositiveInt(String text, String flag) {
    final value = int.tryParse(text);
    if (value == null || value <= 0) {
      throw CliArgumentParseException('$flag must be a positive integer');
    }
    return value;
  }

  void _ensureExactlyOneDartFile(List<String> values) {
    if (values.isEmpty) {
      throw CliArgumentParseException('mutate4dart requires exactly one Dart file');
    }
    if (values.length != 1) {
      throw CliArgumentParseException('mutate4dart accepts exactly one Dart file');
    }
    if (!values[0].endsWith('.dart')) {
      throw CliArgumentParseException('mutate4dart target must be a .dart file');
    }
  }

  void _validateSelectionFlags(_ParseState s) {
    void reject(bool cond, String msg) {
      if (cond) throw CliArgumentParseException(msg);
    }

    reject(s.scan && s.sinceLastRun, '--scan may not be combined with --since-last-run');
    reject(s.scan && s.mutateAll, '--scan may not be combined with --mutate-all');
    reject(s.scan && s.updateManifest, '--scan may not be combined with --update-manifest');
    reject(s.scan && s.reuseCoverage, '--scan may not be combined with --reuse-coverage');
    reject(s.updateManifest && s.sinceLastRun, '--update-manifest may not be combined with --since-last-run');
    reject(s.updateManifest && s.mutateAll, '--update-manifest may not be combined with --mutate-all');
    reject(s.updateManifest && s.lines.isNotEmpty, '--update-manifest may not be combined with --lines');
    reject(s.updateManifest && s.reuseCoverage, '--update-manifest may not be combined with --reuse-coverage');
    reject(s.lines.isNotEmpty && s.sinceLastRun, '--lines may not be combined with --since-last-run');
    reject(s.lines.isNotEmpty && s.mutateAll, '--lines may not be combined with --mutate-all');
    reject(s.sinceLastRun && s.mutateAll, '--since-last-run may not be combined with --mutate-all');
  }
}
