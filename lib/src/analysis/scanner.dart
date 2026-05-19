import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/ast/token.dart';

import '../manifest/support.dart';
import '../model/mutation.dart';
import 'line_table.dart';
import 'operators.dart';

class _ScopeFrame {
  final String id;
  final String kind;
  final int startLine;
  final int endLine;
  final String semanticHash;

  _ScopeFrame(this.id, this.kind, this.startLine, this.endLine, this.semanticHash);

  MutationScope toScope() => MutationScope(
        id: id,
        kind: kind,
        startLine: startLine,
        endLine: endLine,
        semanticHash: semanticHash,
      );

  ScopeRef toRef() => ScopeRef(id: id, kind: kind, startLine: startLine, endLine: endLine);
}

class _ScopeTracker {
  final String file;
  final String source;
  final LineNumberTable lines;
  final ManifestSupport manifestSupport;
  final List<MutationScope> _scopes = [];
  final List<_ScopeFrame> _stack = [];
  final List<String> _typeNames = [];

  _ScopeTracker(this.file, this.source, this.lines, this.manifestSupport);

  List<MutationScope> get scopes {
    final seen = <String>{};
    final result = <MutationScope>[];
    for (final s in _scopes) {
      if (seen.add(s.id)) result.add(s);
    }
    result.sort((a, b) => a.id.compareTo(b.id));
    return List.unmodifiable(result);
  }

  ScopeRef get current {
    if (_stack.isEmpty) {
      return ScopeRef(
        id: 'file:${file.split(RegExp(r'[\\/]')).last}',
        kind: 'file',
        startLine: 1,
        endLine: lines.lineNumber(source.length),
      );
    }
    return _stack.last.toRef();
  }

  void enterClass(String name, int start, int end) {
    _typeNames.add(name);
    _push(_makeFrame('class', name, start, end));
  }

  void exitClass() {
    _typeNames.removeLast();
    _pop();
  }

  void enterMethod(String name, int paramCount, int start, int end) {
    _push(_makeFrame('method', '$name($paramCount)', start, end));
  }

  void exitMethod() => _pop();

  void enterFunction(String name, int paramCount, int start, int end) {
    _push(_makeFrame('function', '$name($paramCount)', start, end));
  }

  void exitFunction() => _pop();

  void addField(String name, int start, int end) {
    _scopes.add(_makeFrame('field', name, start, end).toScope());
  }

  _ScopeFrame _makeFrame(String kind, String detail, int start, int end) {
    final prefix = _typeNames.join('.');
    final id = '$kind:${prefix.isEmpty ? '' : '$prefix#'}$detail:${lines.lineNumber(start < 0 ? 0 : start)}';
    final startLine = lines.lineNumber(start < 0 ? 0 : start);
    final endLine = lines.lineNumber(end <= start ? source.length - 1 : end - 1);
    final body = start < 0 || end <= start ? source : source.substring(start, end);
    return _ScopeFrame(id, kind, startLine, endLine, manifestSupport.hash(body));
  }

  void _push(_ScopeFrame frame) {
    _scopes.add(frame.toScope());
    _stack.add(frame);
  }

  void _pop() {
    if (_stack.isNotEmpty) _stack.removeLast();
  }
}

class _MutationScanner extends RecursiveAstVisitor<void> {
  final String file;
  final String source;
  final LineNumberTable lines;
  final _ScopeTracker scopes;
  final List<MutationSite> sites = [];

  _MutationScanner(this.file, this.source, this.lines, this.scopes);

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    scopes.enterClass(node.namePart.typeName.lexeme, node.offset, node.end);
    try {
      super.visitClassDeclaration(node);
    } finally {
      scopes.exitClass();
    }
  }

  @override
  void visitMixinDeclaration(MixinDeclaration node) {
    scopes.enterClass(node.name.lexeme, node.offset, node.end);
    try {
      super.visitMixinDeclaration(node);
    } finally {
      scopes.exitClass();
    }
  }

  @override
  void visitEnumDeclaration(EnumDeclaration node) {
    scopes.enterClass(node.namePart.typeName.lexeme, node.offset, node.end);
    try {
      super.visitEnumDeclaration(node);
    } finally {
      scopes.exitClass();
    }
  }

  @override
  void visitExtensionDeclaration(ExtensionDeclaration node) {
    final name = node.name?.lexeme ?? '_extension';
    scopes.enterClass(name, node.offset, node.end);
    try {
      super.visitExtensionDeclaration(node);
    } finally {
      scopes.exitClass();
    }
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final name = node.name.lexeme;
    final params = node.parameters?.parameters.length ?? 0;
    scopes.enterMethod(name, params, node.offset, node.end);
    try {
      super.visitMethodDeclaration(node);
    } finally {
      scopes.exitMethod();
    }
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    final name = node.name?.lexeme ?? 'ctor';
    final params = node.parameters.parameters.length;
    scopes.enterMethod(name, params, node.offset, node.end);
    try {
      super.visitConstructorDeclaration(node);
    } finally {
      scopes.exitMethod();
    }
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    final name = node.name.lexeme;
    final params = node.functionExpression.parameters?.parameters.length ?? 0;
    scopes.enterFunction(name, params, node.offset, node.end);
    try {
      super.visitFunctionDeclaration(node);
    } finally {
      scopes.exitFunction();
    }
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    for (final v in node.fields.variables) {
      scopes.addField(v.name.lexeme, node.offset, node.end);
    }
    super.visitFieldDeclaration(node);
  }

  @override
  void visitTopLevelVariableDeclaration(TopLevelVariableDeclaration node) {
    for (final v in node.variables.variables) {
      scopes.addField(v.name.lexeme, node.offset, node.end);
    }
    super.visitTopLevelVariableDeclaration(node);
  }

  @override
  void visitBooleanLiteral(BooleanLiteral node) {
    final original = node.value ? 'true' : 'false';
    final replacement = node.value ? 'false' : 'true';
    _addSite(node.offset, node.end, original, replacement);
    super.visitBooleanLiteral(node);
  }

  @override
  void visitIntegerLiteral(IntegerLiteral node) {
    final value = node.value;
    if (value == 0 || value == 1) {
      final original = value.toString();
      final replacement = value == 0 ? '1' : '0';
      if (source.substring(node.offset, node.end) == original) {
        _addSite(node.offset, node.end, original, replacement);
      }
    }
    super.visitIntegerLiteral(node);
  }

  @override
  void visitBinaryExpression(BinaryExpression node) {
    final op = BinaryMutationOperator.forLexeme(node.operator.lexeme);
    if (op != null) {
      final leftEnd = node.leftOperand.end;
      final rightStart = node.rightOperand.offset;
      if (leftEnd >= 0 && rightStart >= leftEnd && rightStart <= source.length) {
        final between = source.substring(leftEnd, rightStart);
        final offset = between.indexOf(op.original);
        if (offset >= 0) {
          final start = leftEnd + offset;
          _addSite(start, start + op.original.length, op.original, op.replacement);
        }
      }
    }
    super.visitBinaryExpression(node);
  }

  @override
  void visitPrefixExpression(PrefixExpression node) {
    final op = node.operator.type;
    if (op == TokenType.BANG) {
      _addRemovablePrefix(node, '!');
    } else if (op == TokenType.MINUS) {
      _addRemovablePrefix(node, '-');
    }
    super.visitPrefixExpression(node);
  }

  @override
  void visitReturnStatement(ReturnStatement node) {
    _addNullReplacement(node.expression);
    super.visitReturnStatement(node);
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    _addNullReplacement(node.initializer);
    super.visitVariableDeclaration(node);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    _addNullReplacement(node.rightHandSide);
    super.visitAssignmentExpression(node);
  }

  void _addRemovablePrefix(PrefixExpression node, String operator) {
    final start = node.offset;
    if (start < 0) return;
    final opStart = lines.skipWhitespace(start);
    if (opStart + operator.length > source.length) return;
    if (source.substring(opStart, opStart + operator.length) != operator) return;
    _addSiteWithDescription(opStart, opStart + operator.length, operator, '',
        'replace $operator with removed $operator');
  }

  void _addNullReplacement(Expression? expression) {
    if (expression == null) return;
    if (!_isReferenceCandidate(expression)) return;
    final start = expression.offset;
    final end = expression.end;
    if (start < 0 || end <= start) return;
    final original = source.substring(start, end);
    if (original == 'null') return;
    _addSite(start, end, original, 'null');
  }

  bool _isReferenceCandidate(Expression expression) {
    if (expression is NullLiteral) return false;
    if (expression is BooleanLiteral) return false;
    if (expression is IntegerLiteral) return false;
    if (expression is DoubleLiteral) return false;
    if (expression is StringLiteral) return true;
    if (expression is ListLiteral) return true;
    if (expression is SetOrMapLiteral) return true;
    if (expression is InstanceCreationExpression) return true;
    if (expression is MethodInvocation) return true;
    if (expression is SimpleIdentifier) return true;
    if (expression is PrefixedIdentifier) return true;
    if (expression is PropertyAccess) return true;
    if (expression is IndexExpression) return true;
    if (expression is AwaitExpression) return true;
    return false;
  }

  void _addSite(int start, int end, String original, String replacement) {
    _addSiteWithDescription(
      start,
      end,
      original,
      replacement,
      'replace $original with $replacement',
    );
  }

  void _addSiteWithDescription(int start, int end, String original, String replacement, String description) {
    final scope = scopes.current;
    sites.add(MutationSite(
      file: file,
      lineNumber: lines.lineNumber(start),
      start: start,
      end: end,
      originalText: original,
      replacementText: replacement,
      description: description,
      scopeId: scope.id,
      scopeKind: scope.kind,
      scopeStartLine: scope.startLine,
      scopeEndLine: scope.endLine,
    ));
  }
}

class AstAnalyzer {
  final ManifestSupport _manifestSupport;
  AstAnalyzer(this._manifestSupport);

  (List<MutationSite>, List<MutationScope>) scan(String file, String source, CompilationUnit unit) {
    final lines = LineNumberTable(source);
    final scopes = _ScopeTracker(file, source, lines, _manifestSupport);
    final scanner = _MutationScanner(file, source, lines, scopes);
    unit.accept(scanner);
    scanner.sites.sort((a, b) => a.start.compareTo(b.start));
    return (List.unmodifiable(scanner.sites), scopes.scopes);
  }
}
