import 'mutation.dart';
import 'test_run.dart';

class SourceAnalysis {
  final String sourceWithoutManifest;
  final List<MutationSite> sites;
  final List<MutationScope> scopes;
  final String moduleHash;

  const SourceAnalysis({
    required this.sourceWithoutManifest,
    required this.sites,
    required this.scopes,
    required this.moduleHash,
  });
}

class DifferentialManifest {
  final int version;
  final String moduleHash;
  final List<MutationScope> scopes;

  const DifferentialManifest({
    required this.version,
    required this.moduleHash,
    required this.scopes,
  });
}

class DifferentialSelection {
  final List<MutationSite> selected;
  final bool unchangedModule;
  final bool manifestExists;
  final bool moduleHashChanged;
  final int totalMutationSites;
  final int changedMutationSites;
  final int differentialSurfaceArea;
  final int manifestViolatingSurfaceArea;

  const DifferentialSelection({
    required this.selected,
    required this.unchangedModule,
    required this.manifestExists,
    required this.moduleHashChanged,
    required this.totalMutationSites,
    required this.changedMutationSites,
    required this.differentialSurfaceArea,
    required this.manifestViolatingSurfaceArea,
  });
}

class MutantResultSummary {
  final String sourceFile;
  final TestRun baseline;
  final String extra;
  final List<MutationSite> uncovered;
  final List<MutationResult> results;

  const MutantResultSummary({
    required this.sourceFile,
    required this.baseline,
    required this.extra,
    required this.uncovered,
    required this.results,
  });
}
