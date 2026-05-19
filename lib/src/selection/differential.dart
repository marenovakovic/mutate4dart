import '../cli/arguments.dart';
import '../manifest/support.dart';
import '../model/source_analysis.dart';

class _ChangedScopes {
  final bool manifestPresent;
  final bool moduleHashChanged;
  final Set<String> unregisteredScopeIds;
  final Set<String> manifestViolationScopeIds;

  const _ChangedScopes({
    required this.manifestPresent,
    required this.moduleHashChanged,
    required this.unregisteredScopeIds,
    required this.manifestViolationScopeIds,
  });

  Set<String> get allScopeIds => {...unregisteredScopeIds, ...manifestViolationScopeIds};
}

class DifferentialSelector {
  final ManifestSupport _manifestSupport;
  DifferentialSelector(this._manifestSupport);

  Future<DifferentialSelection> select(String sourceFile, CliArguments parsed, SourceAnalysis analysis) async {
    if (parsed.mutateAll) return _notDifferential(analysis);
    if (!parsed.sinceLastRun && parsed.lines.isNotEmpty) return _notDifferential(analysis);

    final changes = await _changedScopes(sourceFile, analysis);
    if (changes.allScopeIds.isEmpty && !changes.manifestPresent) {
      return _notDifferential(analysis);
    }
    final changedMutationSites = _mutationCount(analysis, changes.allScopeIds);
    final differentialSurfaceArea = _mutationCount(analysis, changes.unregisteredScopeIds);
    final manifestViolatingSurfaceArea = _mutationCount(analysis, changes.manifestViolationScopeIds);
    if (changes.allScopeIds.isEmpty) {
      return DifferentialSelection(
        selected: const [],
        unchangedModule: true,
        manifestExists: changes.manifestPresent,
        moduleHashChanged: changes.moduleHashChanged,
        totalMutationSites: analysis.sites.length,
        changedMutationSites: changedMutationSites,
        differentialSurfaceArea: differentialSurfaceArea,
        manifestViolatingSurfaceArea: manifestViolatingSurfaceArea,
      );
    }
    final selected = analysis.sites
        .where((site) => changes.allScopeIds.contains(site.scopeId))
        .toList(growable: false);
    return DifferentialSelection(
      selected: selected,
      unchangedModule: false,
      manifestExists: changes.manifestPresent,
      moduleHashChanged: changes.moduleHashChanged,
      totalMutationSites: analysis.sites.length,
      changedMutationSites: changedMutationSites,
      differentialSurfaceArea: differentialSurfaceArea,
      manifestViolatingSurfaceArea: manifestViolatingSurfaceArea,
    );
  }

  Future<Set<String>> changedScopeIds(String sourceFile, SourceAnalysis analysis) async {
    final result = await _changedScopes(sourceFile, analysis);
    return result.allScopeIds;
  }

  Future<_ChangedScopes> _changedScopes(String sourceFile, SourceAnalysis analysis) async {
    final manifest = await _manifestSupport.read(sourceFile);
    if (manifest == null) {
      return const _ChangedScopes(
        manifestPresent: false,
        moduleHashChanged: false,
        unregisteredScopeIds: <String>{},
        manifestViolationScopeIds: <String>{},
      );
    }
    if (manifest.moduleHash == analysis.moduleHash) {
      return const _ChangedScopes(
        manifestPresent: true,
        moduleHashChanged: false,
        unregisteredScopeIds: <String>{},
        manifestViolationScopeIds: <String>{},
      );
    }
    final previousHashes = <String, String>{};
    for (final scope in manifest.scopes) {
      previousHashes[scope.id] = scope.semanticHash;
    }
    final unregistered = <String>{};
    final violations = <String>{};
    for (final scope in analysis.scopes) {
      final prev = previousHashes[scope.id];
      if (prev == null) {
        unregistered.add(scope.id);
      } else if (prev != scope.semanticHash) {
        violations.add(scope.id);
      }
    }
    return _ChangedScopes(
      manifestPresent: true,
      moduleHashChanged: true,
      unregisteredScopeIds: Set.unmodifiable(unregistered),
      manifestViolationScopeIds: Set.unmodifiable(violations),
    );
  }

  int _mutationCount(SourceAnalysis analysis, Set<String> scopeIds) =>
      analysis.sites.where((s) => scopeIds.contains(s.scopeId)).length;

  DifferentialSelection _notDifferential(SourceAnalysis analysis) => DifferentialSelection(
        selected: analysis.sites,
        unchangedModule: false,
        manifestExists: false,
        moduleHashChanged: false,
        totalMutationSites: analysis.sites.length,
        changedMutationSites: 0,
        differentialSurfaceArea: 0,
        manifestViolatingSurfaceArea: 0,
      );
}
