class MutationSite {
  final String file;
  final int lineNumber;
  final int start;
  final int end;
  final String originalText;
  final String replacementText;
  final String description;
  final String scopeId;
  final String scopeKind;
  final int scopeStartLine;
  final int scopeEndLine;

  const MutationSite({
    required this.file,
    required this.lineNumber,
    required this.start,
    required this.end,
    required this.originalText,
    required this.replacementText,
    required this.description,
    this.scopeId = 'scope:unknown',
    this.scopeKind = 'unknown',
    this.scopeStartLine = 0,
    this.scopeEndLine = 0,
  });
}

class MutationScope {
  final String id;
  final String kind;
  final int startLine;
  final int endLine;
  final String semanticHash;

  const MutationScope({
    required this.id,
    required this.kind,
    required this.startLine,
    required this.endLine,
    required this.semanticHash,
  });
}

class ScopeRef {
  final String id;
  final String kind;
  final int startLine;
  final int endLine;

  const ScopeRef({
    required this.id,
    required this.kind,
    required this.startLine,
    required this.endLine,
  });

  factory ScopeRef.fromScope(MutationScope scope) =>
      ScopeRef(id: scope.id, kind: scope.kind, startLine: scope.startLine, endLine: scope.endLine);
}

class MutationJob {
  final MutationSite site;
  final String sourceRelativePath;
  final int timeoutMillis;
  final int order;
  final int totalJobs;

  const MutationJob({
    required this.site,
    required this.sourceRelativePath,
    required this.timeoutMillis,
    required this.order,
    required this.totalJobs,
  });
}

class MutationResult {
  final MutationSite site;
  final bool killed;
  final int durationMillis;
  final bool timedOut;
  final int order;
  final int totalJobs;

  const MutationResult({
    required this.site,
    required this.killed,
    required this.durationMillis,
    required this.timedOut,
    required this.order,
    required this.totalJobs,
  });
}
