import 'analysis.dart';
import 'fs.dart';
import 'file_kinds.dart';
import 'insights.dart' show screenshots;
import 'memories.dart' show photoDay;
import 'storage_index.dart';

/// As idades dos chips, em dias.
const printAges = [30, 182, 365];

typedef OldPrint = ({AnalysisItem item, DateTime day});

/// As capturas de tela (só imagens) com mais de [printAges].first dias, mais velhas primeiro. As de [keep] (favoritas,
/// com etiqueta) e as ocultas ficam de fora.
List<OldPrint> Function(StorageIndex) oldPrintsQuery(
  String root,
  DateTime now,
  Set<String> keep,
  List<String> hidden,
) => (idx) {
  final node = idx.nodeAt(root);
  if (node == null) return const [];
  return oldPrintsOf(screenshots(node, root), now, keep: keep, hidden: hidden);
};

List<OldPrint> oldPrintsOf(
  Iterable<AnalysisItem> all,
  DateTime now, {
  Set<String> keep = const {},
  List<String> hidden = const [],
}) {
  final limit = now.subtract(Duration(days: printAges.first));
  return [
    for (final i in all)
      if (FileKind.of(i.path) == FileKind.image &&
          i.modified != null &&
          !keep.contains(i.path) &&
          !hidden.any((h) => isWithin(h, i.path)))
        if (photoDay(i.name, i.modified!) case final day when day.isBefore(limit)) (item: i, day: day),
  ]..sort((a, b) => a.day.compareTo(b.day));
}
