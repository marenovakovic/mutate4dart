class LineNumberTable {
  final String _source;
  final List<int> _lineStarts;

  LineNumberTable(this._source) : _lineStarts = _computeLineStarts(_source);

  static List<int> _computeLineStarts(String source) {
    final result = <int>[0];
    for (var i = 0; i < source.length; i++) {
      if (source.codeUnitAt(i) == 0x0A) {
        result.add(i + 1);
      }
    }
    return result;
  }

  int lineNumber(int index) {
    if (index < 0) return 1;
    if (index >= _source.length) index = _source.length - 1;
    var lo = 0;
    var hi = _lineStarts.length - 1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (_lineStarts[mid] <= index) {
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return hi + 1;
  }

  int skipWhitespace(int index) {
    var current = index;
    while (current < _source.length) {
      final c = _source.codeUnitAt(current);
      if (c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D) {
        current++;
      } else {
        break;
      }
    }
    return current;
  }
}
