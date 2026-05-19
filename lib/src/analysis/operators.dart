class BinaryMutationOperator {
  final String original;
  final String replacement;
  final bool numericOnly;

  const BinaryMutationOperator(this.original, this.replacement, this.numericOnly);

  static BinaryMutationOperator? forLexeme(String lexeme) {
    switch (lexeme) {
      case '+':
        return const BinaryMutationOperator('+', '-', true);
      case '-':
        return const BinaryMutationOperator('-', '+', false);
      case '*':
        return const BinaryMutationOperator('*', '/', false);
      case '/':
        return const BinaryMutationOperator('/', '*', false);
      case '&&':
        return const BinaryMutationOperator('&&', '||', false);
      case '||':
        return const BinaryMutationOperator('||', '&&', false);
      case '==':
        return const BinaryMutationOperator('==', '!=', false);
      case '!=':
        return const BinaryMutationOperator('!=', '==', false);
      case '>':
        return const BinaryMutationOperator('>', '>=', false);
      case '>=':
        return const BinaryMutationOperator('>=', '>', false);
      case '<':
        return const BinaryMutationOperator('<', '<=', false);
      case '<=':
        return const BinaryMutationOperator('<=', '<', false);
    }
    return null;
  }
}
