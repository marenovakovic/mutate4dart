import '../model/coverage.dart';
import '../model/mutation.dart';
import '../project/layout.dart';

class CoverageSelection {
  final List<MutationSite> covered;
  final List<MutationSite> uncovered;

  const CoverageSelection({required this.covered, required this.uncovered});
}

class MutationCoverageFilter {
  final ProjectLayout layout;
  MutationCoverageFilter(this.layout);

  CoverageSelection filter(String moduleRoot, List<MutationSite> sites, CoverageReport coverage) {
    final covered = <MutationSite>[];
    final uncovered = <MutationSite>[];
    for (final site in sites) {
      if (coverage.covers(layout.sourceSuffix(moduleRoot, site.file), site.lineNumber)) {
        covered.add(site);
      } else {
        uncovered.add(site);
      }
    }
    return CoverageSelection(
      covered: List.unmodifiable(covered),
      uncovered: List.unmodifiable(uncovered),
    );
  }
}
