import 'file_kinds.dart';
import '../l10n/l10n.dart';

/// "Modificado" da busca avançada (como no ES).
enum ModifiedWithin {
  any(0),
  today(1),
  week(7),
  month(30),
  year(365);

  const ModifiedWithin(this.days);
  final int days;
  String get label => switch (this) {
    any => currentL10n.coreModifiedAny,
    today => currentL10n.coreModifiedToday,
    week => currentL10n.coreModifiedWeek,
    month => currentL10n.coreModifiedMonth,
    year => currentL10n.coreModifiedYear,
  };
}

/// Filtros opcionais da busca por nome. Imutável e enviável ao isolate da varredura.
class SearchFilter {
  const SearchFilter({this.kind, this.minBytes, this.maxBytes, this.modified = ModifiedWithin.any});

  final FileKind? kind;
  final int? minBytes;
  final int? maxBytes;
  final ModifiedWithin modified;

  /// Tipo ou tamanho só fazem sentido para arquivos: com eles ativos, pastas ficam de fora.
  bool get filesOnly => kind != null || minBytes != null || maxBytes != null;
  bool get isEmpty => !filesOnly && modified == ModifiedWithin.any;

  SearchFilter copyWith({
    FileKind? Function()? kind,
    int? Function()? minBytes,
    int? Function()? maxBytes,
    ModifiedWithin? modified,
  }) => SearchFilter(
    kind: kind == null ? this.kind : kind(),
    minBytes: minBytes == null ? this.minBytes : minBytes(),
    maxBytes: maxBytes == null ? this.maxBytes : maxBytes(),
    modified: modified ?? this.modified,
  );

  bool matches({
    required String path,
    required bool isDir,
    required int size,
    required DateTime modified,
    DateTime? now,
  }) {
    if (isDir && filesOnly) return false;
    if (kind != null && FileKind.of(path) != kind) return false;
    if (minBytes != null && size < minBytes!) return false;
    if (maxBytes != null && size > maxBytes!) return false;
    if (this.modified == ModifiedWithin.any) return true;
    final t = now ?? DateTime.now();
    // "Hoje" = desde a meia-noite; os demais contam dias corridos para trás.
    final cutoff = this.modified == ModifiedWithin.today
        ? DateTime(t.year, t.month, t.day)
        : t.subtract(Duration(days: this.modified.days));
    return !modified.isBefore(cutoff);
  }
}

/// Janela de "Recentes" com o filtro de data: sem data escolhida, vale [fallbackDays].
int recentWindowDays(SearchFilter f, int fallbackDays) =>
    f.modified == ModifiedWithin.any ? fallbackDays : f.modified.days;
