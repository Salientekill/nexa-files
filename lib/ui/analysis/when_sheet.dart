import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart' show isPortuguese;
import '../../core/search_filter.dart';
import '../../l10n/l10n.dart';
import '../widgets/line_icon.dart';

/// "1 a 10 mar 2026", "28 fev a 3 mar 2026", "março de 2026", "2025": o mais curto que não deixa dúvida.
String daysLabel(DayRange d, AppLocalizations l, String locale) {
  final a = d.from, b = d.to;
  final wholeMonth = a.day == 1 && b == DateTime(a.year, a.month + 1, 0);
  if (a == DateTime(a.year) && b == DateTime(a.year, 12, 31)) return '${a.year}';
  if (wholeMonth) return DateFormat.yMMMM(locale).format(a);
  String day(DateTime d, {bool year = true}) => switch ((isPortuguese, year)) {
    (true, true) => DateFormat('d MMM y', locale).format(d).replaceAll('.', ''),
    (true, false) => DateFormat('d MMM', locale).format(d).replaceAll('.', ''),
    (false, true) => DateFormat.yMMMd(locale).format(d),
    (false, false) => DateFormat.MMMd(locale).format(d),
  };
  if (a == b) return day(b);
  if (a.year != b.year) return l.whenRange(day(a), day(b));
  // Em português o mês só precisa aparecer uma vez.
  return l.whenRange(isPortuguese && a.month == b.month ? '${a.day}' : day(a, year: false), day(b));
}

/// "Buscar de 1 a 10 de março".
String _searchLabel(DayRange d, AppLocalizations l, String locale) {
  final a = d.from, b = d.to, plain = a.year == b.year && b.year == DateTime.now().year;
  String day(DateTime d) => (plain ? DateFormat.MMMMd(locale) : DateFormat.yMMMMd(locale)).format(d);
  if (a == b) return l.whenSearchDay(day(b));
  final short = isPortuguese && a.month == b.month && a.year == b.year;
  return l.whenSearchRange(short ? '${a.day}' : day(a), day(b));
}

/// Escolhe os dias da busca. null: fechou sem escolher.
Future<DayRange?> pickDays(BuildContext context, DayRange? now) => showModalBottomSheet<DayRange>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) => WhenSheet(initial: now),
);

/// "Quando": um atalho pronto ou de um dia a outro no calendário.
class WhenSheet extends StatefulWidget {
  const WhenSheet({super.key, this.initial, @visibleForTesting this.today});
  final DayRange? initial;
  final DateTime? today;

  @override
  State<WhenSheet> createState() => _WhenSheetState();
}

class _WhenSheetState extends State<WhenSheet> {
  late final _today = dayOf(widget.today ?? DateTime.now());
  late DateTime? _from = widget.initial?.from, _to = widget.initial?.to;
  late DateTime _month = DateTime((_to ?? _today).year, (_to ?? _today).month);

  DayRange? get _range => _from == null ? null : (from: _from!, to: _to ?? _from!);

  void _tap(DateTime day) => setState(() {
    if (_from == null || _to != null) {
      _from = day;
      _to = null;
    } else if (day.isBefore(_from!)) {
      _to = _from;
      _from = day;
    } else {
      _to = day;
    }
  });

  void _go(int months) => setState(() => _month = DateTime(_month.year, _month.month + months));

  /// Para datas antigas: escolher o ano direto, em vez de voltar mês a mês.
  Future<void> _jump() async {
    final day = await showDatePicker(
      context: context,
      initialDate: _month,
      firstDate: DateTime(1980),
      lastDate: _today,
      initialDatePickerMode: DatePickerMode.year,
    );
    if (day != null && mounted) setState(() => _month = DateTime(day.year, day.month));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, locale = Localizations.localeOf(context).toString();
    final names = MaterialLocalizations.of(context), first = names.firstDayOfWeekIndex;
    final range = _range, muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final days = DateTime(_month.year, _month.month + 1, 0).day, blank = (_month.weekday - first) % 7;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 10),
                  child: Text(l.whenTitle, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final p in DayPreset.values)
                      if (presetDays(p, _today, firstWeekday: first) case final d)
                        ChoiceChip(
                          label: Text(switch (p) {
                            DayPreset.today => l.dayToday,
                            DayPreset.yesterday => l.dayYesterday,
                            DayPreset.week => l.whenWeek,
                            DayPreset.lastMonth => l.whenLastMonth,
                            DayPreset.lastYear => '${d.from.year}',
                          }),
                          showCheckmark: false,
                          selected: d == range,
                          onSelected: (_) => Navigator.pop(context, d),
                        ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: Theme.of(context).colorScheme.onSurface,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                          ),
                          onPressed: _jump,
                          child: Text(
                            toBeginningOfSentenceCase(DateFormat.yMMMM(locale).format(_month)),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: names.previousMonthTooltip,
                      icon: const LineIcon(Icons.chevron_left_rounded),
                      onPressed: () => _go(-1),
                    ),
                    IconButton(
                      tooltip: names.nextMonthTooltip,
                      icon: const LineIcon(Icons.chevron_right_rounded),
                      onPressed: DateTime(_month.year, _month.month + 1).isAfter(_today) ? null : () => _go(1),
                    ),
                  ],
                ),
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.5, // sete colunas não crescem mais que isso
                  child: Column(
                    children: [
                      ExcludeSemantics(
                        child: Row(
                          children: [
                            for (var i = 0; i < 7; i++)
                              Expanded(
                                child: Center(
                                  child: Text(
                                    names.narrowWeekdays[(i + first) % 7],
                                    style: TextStyle(fontSize: 12, color: muted),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Sempre seis linhas: a folha não pula ao trocar de mês.
                      for (var row = 0; row < 6; row++)
                        SizedBox(
                          height: 44,
                          child: Row(
                            children: [
                              for (var c = 0; c < 7; c++)
                                Expanded(
                                  child: switch (row * 7 + c - blank + 1) {
                                    final d when d >= 1 && d <= days => _day(
                                      DateTime(_month.year, _month.month, d),
                                      range,
                                      names,
                                    ),
                                    _ => const SizedBox.shrink(),
                                  },
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: range == null ? null : () => Navigator.pop(context, range),
                  child: Text(range == null ? l.whenPick : _searchLabel(range, l, locale), textAlign: TextAlign.center),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _day(DateTime day, DayRange? range, MaterialLocalizations names) {
    final scheme = Theme.of(context).colorScheme;
    final future = day.isAfter(_today);
    final edge = range != null && (day == range.from || day == range.to);
    final inside = range != null && !day.isBefore(range.from) && !day.isAfter(range.to);
    const round = Radius.circular(12);
    return Semantics(
      button: true,
      selected: inside,
      enabled: !future,
      label: names.formatFullDate(day),
      excludeSemantics: true,
      child: InkWell(
        borderRadius: const BorderRadius.all(round),
        onTap: future ? null : () => _tap(day),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: inside ? scheme.primaryContainer : null,
            borderRadius: BorderRadius.horizontal(
              left: day == range?.from ? round : Radius.zero,
              right: day == range?.to ? round : Radius.zero,
            ),
          ),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: edge ? scheme.primary : null,
              borderRadius: const BorderRadius.all(round),
              border: day == _today && !edge ? Border.all(color: scheme.outline) : null,
            ),
            child: Text(
              '${day.day}',
              style: TextStyle(
                fontWeight: edge ? FontWeight.w700 : FontWeight.w500,
                color: edge
                    ? scheme.onPrimary
                    : inside
                    ? scheme.onPrimaryContainer
                    : future
                    ? scheme.onSurface.withValues(alpha: .35)
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
