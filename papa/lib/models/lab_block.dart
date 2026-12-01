/// Ferramentas do Laboratório, na ordem da caixa de ferramentas.
enum LabBlockKind {
  vector('Vetor'),
  table('Tabela'),
  grid('Grade'),
  variables('Variáveis'),
  note('Anotação');

  const LabBlockKind(this.label);
  final String label;
}

/// Um bloco da área de trabalho. Os blocos são mutáveis: quem muda chama o
/// controlador para salvar e redesenhar.
sealed class LabBlock {
  final String id;
  String title;
  bool collapsed;

  LabBlock({required this.id, required this.title, this.collapsed = false});

  LabBlockKind get kind;

  /// Campos próprios do tipo, sem id, título e estado de recolhido.
  Map<String, dynamic> conteudoJson();

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'id': id,
    'title': title,
    'collapsed': collapsed,
    ...conteudoJson(),
  };

  /// Cópia independente (mesmo id).
  LabBlock copy() => LabBlock.fromJson(toJson());

  static LabBlock fromJson(Map<String, dynamic> j) {
    final id = j['id'] as String;
    final title = j['title'] as String? ?? '';
    final collapsed = j['collapsed'] as bool? ?? false;
    return switch (LabBlockKind.values.byName(j['kind'] as String)) {
      LabBlockKind.vector => VectorBlock(
        id: id,
        title: title,
        collapsed: collapsed,
        values: _textos(j['values']),
        highlighted: {
          for (final i in j['highlighted'] as List? ?? []) i as int,
        },
        pointers: {
          for (final MapEntry(:key, :value)
              in (j['pointers'] as Map? ?? {}).entries)
            key as String: value as int,
        },
      ),
      LabBlockKind.table => TableBlock(
        id: id,
        title: title,
        collapsed: collapsed,
        headers: _textos(j['headers']),
        rows: [for (final r in j['rows'] as List? ?? []) _textos(r)],
      ),
      LabBlockKind.grid => GridBlock(
        id: id,
        title: title,
        collapsed: collapsed,
        cells: [for (final r in j['cells'] as List? ?? []) _textos(r)],
        painted: {for (final p in j['painted'] as List? ?? []) p as int},
      ),
      LabBlockKind.variables => VariablesBlock(
        id: id,
        title: title,
        collapsed: collapsed,
        entries: [
          for (final e in j['entries'] as List? ?? [])
            LabVariable(e['name'] as String, e['value'] as int),
        ],
      ),
      LabBlockKind.note => NoteBlock(
        id: id,
        title: title,
        collapsed: collapsed,
        text: j['text'] as String? ?? '',
      ),
    };
  }

  /// Bloco novo do tipo [kind] com conteúdo inicial pequeno.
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

List<String> _textos(Object? lista) => [
  for (final v in lista as List? ?? []) v.toString(),
];

/// Vetor de valores com índices, células destacadas e ponteiros (i, j...).
class VectorBlock extends LabBlock {
  final List<String> values;
  final Set<int> highlighted;

  /// Nome do ponteiro → índice da célula para onde aponta.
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
  Map<String, dynamic> conteudoJson() => {
    'values': values,
    'highlighted': highlighted.toList()..sort(),
    'pointers': pointers,
  };

  void addCell([String valor = '0']) => values.add(valor);

  /// Remove a última célula; destaques e ponteiros que caem fora são ajustados.
  void removeLast() {
    if (values.isEmpty) return;
    values.removeLast();
    highlighted.remove(values.length);
    for (final nome in pointers.keys.toList()) {
      if (values.isEmpty) {
        pointers.remove(nome);
      } else if (pointers[nome]! >= values.length) {
        pointers[nome] = values.length - 1;
      }
    }
  }

  void toggleHighlight(int i) =>
      highlighted.contains(i) ? highlighted.remove(i) : highlighted.add(i);

  /// Move o ponteiro [nome] em [delta] células, sem sair do vetor.
  void movePointer(String nome, int delta) {
    final atual = pointers[nome];
    if (atual == null || values.isEmpty) return;
    pointers[nome] = (atual + delta).clamp(0, values.length - 1);
  }

  /// Mostra ou esconde o ponteiro [nome].
  void togglePointer(String nome) {
    if (pointers.remove(nome) == null && values.isNotEmpty) {
      pointers[nome] = 0;
    }
  }
}

/// Tabela com cabeçalhos e células de texto.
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
  Map<String, dynamic> conteudoJson() => {'headers': headers, 'rows': rows};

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

/// Grade 2D: valores e células pintadas (índice linha * colunas + coluna).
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
  Map<String, dynamic> conteudoJson() => {
    'cells': cells,
    'painted': painted.toList()..sort(),
  };

  bool isPainted(int r, int c) => painted.contains(r * columnCount + c);

  void togglePaint(int r, int c) {
    final k = r * columnCount + c;
    painted.contains(k) ? painted.remove(k) : painted.add(k);
  }

  /// Muda o tamanho mantendo valores e pinturas que continuam dentro.
  void resize(int linhas, int colunas) {
    if (linhas < 1 || colunas < 1) return;
    final antigas = {
      for (final k in painted) (k ~/ columnCount, k % columnCount),
    };
    final novas = [
      for (var r = 0; r < linhas; r++)
        [
          for (var c = 0; c < colunas; c++)
            r < rowCount && c < columnCount ? cells[r][c] : '',
        ],
    ];
    cells
      ..clear()
      ..addAll(novas);
    painted
      ..clear()
      ..addAll([
        for (final (r, c) in antigas)
          if (r < linhas && c < colunas) r * colunas + c,
      ]);
  }
}

/// Uma variável com nome e valor inteiro.
class LabVariable {
  String name;
  int value;

  LabVariable(this.name, this.value);
}

/// Lista de variáveis (contadores e valores) com + e −.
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
  Map<String, dynamic> conteudoJson() => {
    'entries': [
      for (final e in entries) {'name': e.name, 'value': e.value},
    ],
  };
}

/// Anotação de texto livre.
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
  Map<String, dynamic> conteudoJson() => {'text': text};
}
