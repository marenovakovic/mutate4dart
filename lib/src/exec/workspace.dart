import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

class WorkerWorkspaces {
  final String runRoot;
  final List<String> workerRoots;

  const WorkerWorkspaces(this.runRoot, this.workerRoots);

  Future<void> close() async {
    final dir = Directory(runRoot);
    if (!dir.existsSync()) return;
    // Retry on directory-not-empty (in case async fs operations are still settling).
    Object? failure;
    for (var attempt = 0; attempt < 5; attempt++) {
      try {
        dir.deleteSync(recursive: true);
        return;
      } catch (e) {
        failure = e;
        await Future.delayed(const Duration(milliseconds: 50));
      }
    }
    throw StateError('Failed deleting worker workspace: $runRoot ($failure)');
  }
}

abstract class WorkspaceManager {
  Future<WorkerWorkspaces> createWorkerWorkspaces(String moduleRoot, int workerCount);
}

class CopiedWorkspaceManager implements WorkspaceManager {
  static final _random = Random.secure();

  @override
  Future<WorkerWorkspaces> createWorkerWorkspaces(String moduleRoot, int workerCount) async {
    final workersBase = Directory(p.join(moduleRoot, '.dart_tool', 'mutate4dart', 'workers'));
    workersBase.createSync(recursive: true);
    final runRoot = Directory(p.join(workersBase.path, 'run-${_uuidLike()}'))..createSync();

    final workerRoots = <String>[];
    for (var i = 1; i <= workerCount; i++) {
      final workerRoot = p.join(runRoot.path, 'worker-$i');
      _copyModuleTree(moduleRoot, workerRoot, runRoot.path);
      workerRoots.add(workerRoot);
    }
    return WorkerWorkspaces(runRoot.path, List.unmodifiable(workerRoots));
  }

  static String _uuidLike() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static void _copyModuleTree(String moduleRoot, String workerRoot, String excludeRoot) {
    final excludedDirs = <String>{
      p.normalize(p.join(moduleRoot, '.dart_tool')),
      p.normalize(p.join(moduleRoot, 'build')),
      p.normalize(p.join(moduleRoot, 'coverage')),
      p.normalize(excludeRoot),
    };
    Directory(workerRoot).createSync(recursive: true);
    _copyRecursive(Directory(moduleRoot), workerRoot, moduleRoot, excludedDirs);
  }

  static void _copyRecursive(Directory source, String target, String moduleRoot, Set<String> excluded) {
    for (final entity in source.listSync()) {
      final normalized = p.normalize(entity.path);
      if (excluded.contains(normalized)) continue;
      final relative = p.relative(entity.path, from: moduleRoot);
      final destination = p.join(target, relative);
      if (entity is Directory) {
        Directory(destination).createSync(recursive: true);
        _copyRecursive(entity, target, moduleRoot, excluded);
      } else if (entity is File) {
        Directory(p.dirname(destination)).createSync(recursive: true);
        entity.copySync(destination);
      } else if (entity is Link) {
        // Skip links for safety.
      }
    }
  }
}
