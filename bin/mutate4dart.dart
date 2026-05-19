import 'dart:io';

import 'package:mutate4dart/mutate4dart.dart';
import 'package:path/path.dart' as p;

Future<void> main(List<String> args) async {
  final app = CliApplication(
    workspaceRoot: p.normalize(Directory.current.absolute.path),
    out: stdout,
    err: stderr,
  );
  final exit = await app.execute(args);
  if (exit != 0) exitCode = exit;
}
