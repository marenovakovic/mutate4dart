import 'test_run.dart';

class CoverageSite {
  final String sourcePath;
  final int lineNumber;

  const CoverageSite(this.sourcePath, this.lineNumber);

  @override
  bool operator ==(Object other) =>
      other is CoverageSite && other.sourcePath == sourcePath && other.lineNumber == lineNumber;

  @override
  int get hashCode => Object.hash(sourcePath, lineNumber);
}

class CoverageReport {
  final Set<CoverageSite> _coveredLines;
  final bool _treatAllAsCovered;

  CoverageReport(Set<CoverageSite> coveredLines)
      : _coveredLines = Set.unmodifiable(coveredLines),
        _treatAllAsCovered = false;

  CoverageReport._all()
      : _coveredLines = const {},
        _treatAllAsCovered = true;

  factory CoverageReport.allCovered() => CoverageReport._all();

  bool covers(String sourcePath, int lineNumber) =>
      _treatAllAsCovered || _coveredLines.contains(CoverageSite(sourcePath, lineNumber));
}

class CoverageRun {
  final TestRun? baseline;
  final CoverageReport report;
  final bool reused;
  final bool reportAvailable;

  const CoverageRun({
    required this.baseline,
    required this.report,
    required this.reused,
    required this.reportAvailable,
  });
}
