/// Logic Lab workspace tools, ordered as shown in the toolbox.
enum LabBlockKind {
  vector('Vetor'),
  table('Tabela'),
  grid('Grade'),
  variables('Variáveis'),
  note('Anotação');

  const LabBlockKind(this.label);
  final String label;
}

/// A workspace block. Blocks are mutable; callers notify the controller to
/// persist changes and redraw.
sealed class LabBlock {
  final String id;
  String title;
  bool collapsed;

  LabBlock({required this.id, required this.title, this.collapsed = false});

  LabBlockKind get kind;

  /// Type-specific JSON fields, excluding id, title, and collapsed state.
  Map<String, dynamic> contentJson();

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'id': id,
    'title': title,
    'collapsed': collapsed,
    ...contentJson(),
  };

  /// Independent deep copy (with the same id).
  LabBlock copy() => LabBlock.fromJson(toJson());

  static LabBlock fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    final title = json['title'] as String? ?? '';
    final collapsed = json['collapsed'] as bool? ?? false;
    return switch (LabBlockKind.values.byName(json['kind'] as String)) {
      LabBlockKind.vector => VectorBlock(
        id: id,
        title: title,
        collapsed: collapsed,
        values: _toStrings(json['values']),
        highlighted: {
          for (final i in json['highlighted'] as List? ?? []) i as int,
        },
        pointers: {
          for (final MapEntry(:key, :value)
              in (json['pointers'] as Map? ?? {}).entries)
            key as String: value as int,
        },
      ),
      LabBlockKind.table => TableBlock(
        id: id,
        title: title,
        collapsed: collapsed,
        headers: _toStrings(json['headers']),
        rows: [for (final r in json['rows'] as List? ?? []) _toStrings(r)],
      ),
      LabBlockKind.grid => GridBlock(
        id: id,
        title: title,
        collapsed: collapsed,
        cells: [for (final r in json['cells'] as List? ?? []) _toStrings(r)],
        painted: {for (final p in json['painted'] as List? ?? []) p as int},
      ),
      LabBlockKind.variables => VariablesBlock(
        id: id,
        title: title,
        collapsed: collapsed,
        entries: [
          for (final e in json['entries'] as List? ?? [])
            LabVariable(e['name'] as String, e['value'] as int),
        ],
      ),
      LabBlockKind.note => NoteBlock(
        id: id,
        title: title,
        collapsed: collapsed,
        text: json['text'] as String? ?? '',
      ),
    };
  }

  /// Creates a new block of type [kind] with small default content.
  static LabBlock create(LabBlockKind kind, String id, String title) =>
      switch (kind) {
        LabBlockKind.vector => VectorBlock(
          id: id,
          title: title,
          values: ['0', '0', '0', '0', '0'],
          pointers: {'i': 0, 'j': 4},
        ),
        LabBlockKind.table => TableBlock(
          id: id,
          title: title,
          headers: ['A', 'B', 'C'],
          rows: [
            for (var i = 0; i < 3; i++) ['', '', ''],
          ],
        ),
        LabBlockKind.grid => GridBlock(
          id: id,
          title: title,
          cells: [
            for (var r = 0; r < 4; r++) ['', '', '', ''],
          ],
        ),
        LabBlockKind.variables => VariablesBlock(
          id: id,
          title: title,
          entries: [LabVariable('contador', 0)],
        ),
        LabBlockKind.note => NoteBlock(id: id, title: title),
      };
}

List<String> _toStrings(Object? list) => [
  for (final v in list as List? ?? []) v.toString(),
];

/// Vector of values with indices, highlighted cells, and pointers (i, j...).
class VectorBlock extends LabBlock {
  final List<String> values;
  final Set<int> highlighted;

  /// Pointer name -> target cell index.
  final Map<String, int> pointers;

  VectorBlock({
    required super.id,
    required super.title,
    super.collapsed,
    required this.values,
    Set<int>? highlighted,
    Map<String, int>? pointers,
  }) : highlighted = highlighted ?? {},
       pointers = pointers ?? {};

  @override
  LabBlockKind get kind => LabBlockKind.vector;

  @override
  Map<String, dynamic> contentJson() => {
    'values': values,
    'highlighted': highlighted.toList()..sort(),
    'pointers': pointers,
  };

  void addCell([String value = '0']) => values.add(value);

  /// Removes the last cell; highlights and pointers out of bounds are adjusted.
  void removeLast() {
    if (values.isEmpty) return;
    values.removeLast();
    highlighted.remove(values.length);
    for (final name in pointers.keys.toList()) {
      if (values.isEmpty) {
        pointers.remove(name);
      } else if (pointers[name]! >= values.length) {
        pointers[name] = values.length - 1;
      }
    }
  }

  void toggleHighlight(int i) =>
      highlighted.contains(i) ? highlighted.remove(i) : highlighted.add(i);

  /// Moves pointer [name] by [delta] cells, clamped within the vector.
  void movePointer(String name, int delta) {
    final current = pointers[name];
    if (current == null || values.isEmpty) return;
    pointers[name] = (current + delta).clamp(0, values.length - 1);
  }

  /// Shows or hides pointer [name].
  void togglePointer(String name) {
    if (pointers.remove(name) == null && values.isNotEmpty) {
      pointers[name] = 0;
    }
  }
}

/// Table with headers and text cells.
class TableBlock extends LabBlock {
  final List<String> headers;
  final List<List<String>> rows;

  TableBlock({
    required super.id,
    required super.title,
    super.collapsed,
    required this.headers,
    required this.rows,
  });

  @override
  LabBlockKind get kind => LabBlockKind.table;

  @override
  Map<String, dynamic> contentJson() => {'headers': headers, 'rows': rows};

  void addRow() => rows.add(List.filled(headers.length, '', growable: true));

  void removeRow() {
    if (rows.isNotEmpty) rows.removeLast();
  }

  void addColumn() {
    headers.add(String.fromCharCode(65 + headers.length % 26));
    for (final r in rows) {
      r.add('');
    }
  }

  void removeColumn() {
    if (headers.length <= 1) return;
    headers.removeLast();
    for (final r in rows) {
      r.removeLast();
    }
  }
}

/// 2D grid: cell text and painted cells (index = row * columns + column).
class GridBlock extends LabBlock {
  final List<List<String>> cells;
  final Set<int> painted;

  GridBlock({
    required super.id,
    required super.title,
    super.collapsed,
    required this.cells,
    Set<int>? painted,
  }) : painted = painted ?? {};

  int get rowCount => cells.length;
  int get columnCount => cells.isEmpty ? 0 : cells.first.length;

  @override
  LabBlockKind get kind => LabBlockKind.grid;

  @override
  Map<String, dynamic> contentJson() => {
    'cells': cells,
    'painted': painted.toList()..sort(),
  };

  bool isPainted(int r, int c) => painted.contains(r * columnCount + c);

  void togglePaint(int r, int c) {
    final k = r * columnCount + c;
    painted.contains(k) ? painted.remove(k) : painted.add(k);
  }

  /// Resizes the grid while preserving values and painted cells that stay in bounds.
  void resize(int rows, int columns) {
    if (rows < 1 || columns < 1) return;
    final oldPainted = {
      for (final k in painted) (k ~/ columnCount, k % columnCount),
    };
    final newCells = [
      for (var r = 0; r < rows; r++)
        [
          for (var c = 0; c < columns; c++)
            r < rowCount && c < columnCount ? cells[r][c] : '',
        ],
    ];
    cells
      ..clear()
      ..addAll(newCells);
    painted
      ..clear()
      ..addAll([
        for (final (r, c) in oldPainted)
          if (r < rows && c < columns) r * columns + c,
      ]);
  }
}

/// A named integer variable.
class LabVariable {
  String name;
  int value;

  LabVariable(this.name, this.value);
}

/// List of variables (counters and values) with + and − controls.
class VariablesBlock extends LabBlock {
  final List<LabVariable> entries;

  VariablesBlock({
    required super.id,
    required super.title,
    super.collapsed,
    required this.entries,
  });

  @override
  LabBlockKind get kind => LabBlockKind.variables;

  @override
  Map<String, dynamic> contentJson() => {
    'entries': [
      for (final e in entries) {'name': e.name, 'value': e.value},
    ],
  };
}

/// Free-form text note.
class NoteBlock extends LabBlock {
  String text;

  NoteBlock({
    required super.id,
    required super.title,
    super.collapsed,
    this.text = '',
  });

  @override
  LabBlockKind get kind => LabBlockKind.note;

  @override
  Map<String, dynamic> contentJson() => {'text': text};
}
