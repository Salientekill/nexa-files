import 'file_kinds.dart';

/// De um dia a outro, os dois incluídos.
typedef DayRange = ({DateTime from, DateTime to});

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

enum DayPreset { today, yesterday, week, lastMonth, lastYear }

/// Os dias de [p] vistos de [now]. [firstWeekday]: 0 = domingo, como no MaterialLocalizations.
DayRange presetDays(DayPreset p, DateTime now, {int firstWeekday = 0}) {
  final today = dayOf(now);
  // Pelo calendário, não por 24 horas: no dia em que o relógio muda elas não batem.
  DateTime back(int days) => DateTime(today.year, today.month, today.day - days);
  return switch (p) {
    DayPreset.today => (from: today, to: today),
    DayPreset.yesterday => (from: back(1), to: back(1)),
    DayPreset.week => (from: back((today.weekday - firstWeekday) % 7), to: today),
    DayPreset.lastMonth => (from: DateTime(now.year, now.month - 1), to: DateTime(now.year, now.month, 0)),
    DayPreset.lastYear => (from: DateTime(now.year - 1), to: DateTime(now.year - 1, 12, 31)),
  };
}

/// Filtros opcionais da busca por nome. Imutável e enviável ao isolate da varredura.
class SearchFilter {
  const SearchFilter({this.kind, this.minBytes, this.maxBytes, this.days, this.tag, this.tagged});

  final FileKind? kind;
  final int? minBytes;
  final int? maxBytes;
  final DayRange? days; // quando foi modificado
  final int? tag;

  /// Os caminhos que [tag] marca, preenchidos na hora de buscar: o isolate da varredura não tem as etiquetas.
  final Set<String>? tagged;

  /// Tipo ou tamanho só fazem sentido para arquivos: com eles ativos, pastas ficam de fora.
  bool get filesOnly => kind != null || minBytes != null || maxBytes != null;
  bool get isEmpty => !filesOnly && days == null && tag == null;

  SearchFilter copyWith({
    FileKind? Function()? kind,
    int? Function()? minBytes,
    int? Function()? maxBytes,
    DayRange? Function()? days,
    int? Function()? tag,
    Set<String>? tagged,
  }) => SearchFilter(
    kind: kind == null ? this.kind : kind(),
    minBytes: minBytes == null ? this.minBytes : minBytes(),
    maxBytes: maxBytes == null ? this.maxBytes : maxBytes(),
    days: days == null ? this.days : days(),
    tag: tag == null ? this.tag : tag(),
    tagged: tagged ?? (tag == null ? this.tagged : null),
  );

  bool matches({required String path, required bool isDir, required int size, required DateTime modified}) {
    if (tagged != null && !tagged!.contains(path)) return false;
    if (isDir && filesOnly) return false;
    if (kind != null && FileKind.of(path) != kind) return false;
    if (minBytes != null && size < minBytes!) return false;
    if (maxBytes != null && size > maxBytes!) return false;
    final d = days;
    if (d == null) return true;
    return !modified.isBefore(d.from) && modified.isBefore(DateTime(d.to.year, d.to.month, d.to.day + 1));
  }
}

/// Quantos dias para trás os "Recentes" precisam olhar: sem data escolhida, [fallbackDays].
int recentWindowDays(SearchFilter f, int fallbackDays, {DateTime? now}) =>
    f.days == null ? fallbackDays : (now ?? DateTime.now()).difference(f.days!.from).inDays + 1;
