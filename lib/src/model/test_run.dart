class TestRun {
  final int exitCode;
  final String output;
  final int durationMillis;
  final bool timedOut;

  const TestRun({
    required this.exitCode,
    required this.output,
    required this.durationMillis,
    required this.timedOut,
  });

  bool get passed => exitCode == 0 && !timedOut;
}

class CommandResult {
  final int exitCode;
  final String output;
  final int durationMillis;
  final bool timedOut;

  const CommandResult({
    required this.exitCode,
    required this.output,
    required this.durationMillis,
    required this.timedOut,
  });
}
