import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart' as crypto;

import '../model/mutation.dart';
import '../model/source_analysis.dart';

const String manifestStart = '/* mutate4dart-manifest\n';
const String manifestEnd = '*/';

class ManifestSupport {
  Future<DifferentialManifest?> read(String sourceFile) async {
    final raw = await File(sourceFile).readAsString();
    final start = _startIndex(raw);
    if (start < 0) return null;
    final end = raw.indexOf(manifestEnd, start);
    if (end < 0) return null;
    final body = raw.substring(start + manifestStart.length, end).trim();
    return _parse(body);
  }

  String stripManifest(String rawSource) {
    final start = _startIndex(rawSource);
    if (start < 0) return rawSource;
    return '${rawSource.substring(0, start).trimRight()}\n';
  }

  Future<void> write(
      String sourceFile, String sourceWithoutManifest, DifferentialManifest manifest) async {
    final updated = '${sourceWithoutManifest.trimRight()}\n\n${_serialize(manifest)}';
    await File(sourceFile).writeAsString(updated);
  }

  String hashScopes(List<MutationScope> scopes) {
    final sorted = [...scopes]..sort((a, b) => a.id.compareTo(b.id));
    final buf = StringBuffer();
    for (final scope in sorted) {
      buf
        ..write(scope.id)
        ..write('|')
        ..write(scope.semanticHash)
        ..write('\n');
    }
    return hash(buf.toString());
  }

  String hash(String text) {
    final digest = crypto.sha256.convert(utf8.encode(text));
    return digest.toString();
  }

  int _startIndex(String raw) {
    final start = raw.lastIndexOf(manifestStart);
    if (start < 0) return -1;
    final tail = raw.substring(start).trim();
    return tail.endsWith(manifestEnd) ? start : -1;
  }

  DifferentialManifest _parse(String body) {
    final scopeData = <int, Map<String, String>>{};
    var version = 1;
    var moduleHash = '';
    for (final line in body.split('\n')) {
      if (line.trim().isEmpty) continue;
      _readScopeLine(scopeData, line);
      if (line.startsWith('version=')) {
        version = int.parse(line.substring('version='.length));
      } else if (line.startsWith('moduleHash=')) {
        moduleHash = line.substring('moduleHash='.length);
      }
    }
    final indices = scopeData.keys.toList()..sort();
    final scopes = indices.map((i) => _toScope(scopeData[i]!)).toList(growable: false);
    return DifferentialManifest(version: version, moduleHash: moduleHash, scopes: scopes);
  }

  void _readScopeLine(Map<int, Map<String, String>> scopes, String line) {
    final separator = line.indexOf('=');
    if (separator < 0) return;
    final key = line.substring(0, separator);
    if (!key.startsWith('scope.')) return;
    final parts = key.split('.');
    if (parts.length != 3) return;
    final index = int.tryParse(parts[1]);
    if (index == null) return;
    scopes.putIfAbsent(index, () => <String, String>{})[parts[2]] = line.substring(separator + 1);
  }

  MutationScope _toScope(Map<String, String> values) => MutationScope(
        id: _decode(values['id']!),
        kind: values['kind']!,
        startLine: int.parse(values['startLine']!),
        endLine: int.parse(values['endLine']!),
        semanticHash: values['semanticHash']!,
      );

  String _serialize(DifferentialManifest manifest) {
    final out = StringBuffer()
      ..write(manifestStart)
      ..write('version=')
      ..write(manifest.version)
      ..write('\n')
      ..write('moduleHash=')
      ..write(manifest.moduleHash)
      ..write('\n');
    for (var i = 0; i < manifest.scopes.length; i++) {
      final s = manifest.scopes[i];
      out
        ..write('scope.$i.id=')
        ..write(_encode(s.id))
        ..write('\n')
        ..write('scope.$i.kind=')
        ..write(s.kind)
        ..write('\n')
        ..write('scope.$i.startLine=')
        ..write(s.startLine)
        ..write('\n')
        ..write('scope.$i.endLine=')
        ..write(s.endLine)
        ..write('\n')
        ..write('scope.$i.semanticHash=')
        ..write(s.semanticHash)
        ..write('\n');
    }
    out
      ..write(manifestEnd)
      ..write('\n');
    return out.toString();
  }

  static String _encode(String value) =>
      base64UrlEncode(utf8.encode(value)).replaceAll('=', '');

  static String _decode(String value) {
    final padded = value + '=' * ((4 - value.length % 4) % 4);
    return utf8.decode(base64Url.decode(padded));
  }
}

class ManifestWriter {
  final ManifestSupport support;
  ManifestWriter(this.support);

  Future<void> write(String sourceFile, SourceAnalysis analysis) async {
    await support.write(
      sourceFile,
      analysis.sourceWithoutManifest,
      DifferentialManifest(version: 1, moduleHash: analysis.moduleHash, scopes: analysis.scopes),
    );
  }
}
