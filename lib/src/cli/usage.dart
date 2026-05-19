String usageText() => '''
Usage:
  mutate4dart <file.dart>                      Mutate one Dart source file
  mutate4dart <file.dart> --scan              Print mutation-site scan without running tests
  mutate4dart <file.dart> --update-manifest   Write embedded manifest without running tests
  mutate4dart <file.dart> --reuse-coverage    Reuse existing coverage without refreshing it
  mutate4dart <file.dart> --lines 12,18       Restrict mutations to specific source lines
  mutate4dart <file.dart> --since-last-run    Mutate only scopes changed since embedded manifest
  mutate4dart <file.dart> --mutate-all        Ignore embedded manifest and mutate all covered sites
  mutate4dart <file.dart> --mutation-warning 50 Warn when selected mutation count exceeds threshold
  mutate4dart <file.dart> --max-workers 4     Limit parallel worker count
  mutate4dart <file.dart> --timeout-factor 15 Set mutant timeout as baseline multiplier
  mutate4dart <file.dart> --test-command CMD  Override the test command used for baseline and mutants
  mutate4dart <file.dart> --verbose           Print live worker progress
  mutate4dart --help                          Print this help message
''';
