import '../model/mutation.dart';

class LineFilter {
  List<MutationSite> filter(List<MutationSite> sites, Set<int> lines) {
    if (lines.isEmpty) return sites;
    return sites.where((s) => lines.contains(s.lineNumber)).toList(growable: false);
  }
}
