import 'dart:io';
import 'package:path/path.dart' as p;

class SourceFileFinder {
  static List<String> findAllDartFilesUnderLib(String root) {
    final lib = Directory(p.join(root, 'lib'));
    if (!lib.existsSync()) return const [];
    final result = lib
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .map((f) => p.normalize(f.path))
        .toList()
      ..sort();
    return result;
  }
}

class ChangedFileDetector {
  static Future<List<String>> changedDartFilesUnderLib(String projectRoot) async {
    final result = await Process.run(
      'git',
      ['-C', projectRoot, 'status', '--porcelain'],
      stdoutEncoding: SystemEncoding(),
    );
    if (result.exitCode != 0) {
      throw StateError('git status failed: ${result.stdout}');
    }
    final root = p.normalize(p.join(projectRoot, 'lib'));
    final files = <String>[];
    for (final line in (result.stdout as String).split(RegExp(r'\r?\n'))) {
      final path = _parseLine(projectRoot, line);
      if (path != null && p.isWithin(root, path)) {
        files.add(path);
      }
    }
    files.sort();
    return files;
  }

  static String? _parseLine(String root, String line) {
    if (line.length < 4 || line.trim().isEmpty) return null;
    final pathText = line.substring(3).trim();
    final renameMarker = pathText.indexOf(' -> ');
    final finalPath = renameMarker >= 0 ? pathText.substring(renameMarker + 4) : pathText;
    if (!finalPath.endsWith('.dart')) return null;
    return p.normalize(p.join(root, finalPath));
  }
}
