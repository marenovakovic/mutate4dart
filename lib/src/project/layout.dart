import 'dart:io';
import 'package:path/path.dart' as p;

class ProjectLayout {
  final String workspaceRoot;

  ProjectLayout(String workspaceRoot) : workspaceRoot = p.normalize(p.absolute(workspaceRoot));

  String explicitFile(String arg) {
    final path = p.normalize(p.join(workspaceRoot, arg));
    if (FileSystemEntity.isDirectorySync(path)) {
      throw ArgumentError('mutate4dart target must be a .dart file');
    }
    return path;
  }

  String moduleRootFor(List<String> files) {
    final root = _findPackageRoot(files.first);
    return root ?? workspaceRoot;
  }

  String? _findPackageRoot(String file) {
    var current = FileSystemEntity.isDirectorySync(file) ? file : p.dirname(file);
    while (current.length >= workspaceRoot.length) {
      if (File(p.join(current, 'pubspec.yaml')).existsSync()) {
        return current;
      }
      final parent = p.dirname(current);
      if (parent == current) break;
      current = parent;
    }
    return null;
  }

  String sourceSuffix(String moduleRoot, String file) {
    var relative = p.relative(file, from: moduleRoot).replaceAll('\\', '/');
    if (relative.startsWith('lib/')) return relative.substring('lib/'.length);
    if (relative.startsWith('bin/')) return relative.substring('bin/'.length);
    if (relative.startsWith('test/')) return relative.substring('test/'.length);
    return relative;
  }
}
