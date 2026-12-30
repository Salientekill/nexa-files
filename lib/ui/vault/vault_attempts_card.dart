import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/vault_attempts.dart';
import '../../l10n/l10n.dart';
import '../widgets/line_icon.dart';

String _day(DateTime d, AppLocalizations l, String locale) {
  final now = DateTime.now();
  final ago = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
  return switch (ago) {
    0 => l.dayToday,
    1 => l.dayYesterday,
    _ => d.year == now.year ? DateFormat.MMMd(locale).format(d) : DateFormat.yMMMd(locale).format(d),
  };
}

/// "Ontem, entre 21:14 e 21:16." [all] vem do mais velho ao mais novo.
String attemptsText(List<DateTime> all, AppLocalizations l, String locale) {
  final a = all.first, b = all.last, hour = DateFormat.Hm(locale);
  final from = hour.format(a), to = hour.format(b);
  if (!DateUtils.isSameDay(a, b)) return l.vaultTriesDays(_day(a, l, locale), _day(b, l, locale));
  return from == to ? l.vaultTriesAt(_day(a, l, locale), from) : l.vaultTriesBetween(_day(a, l, locale), from, to);
}

/// Aparece no cofre já aberto quando erraram a senha desde a última vez.
class VaultAttemptsCard extends StatefulWidget {
  const VaultAttemptsCard({super.key});

  @override
  State<VaultAttemptsCard> createState() => _VaultAttemptsCardState();
}

class _VaultAttemptsCardState extends State<VaultAttemptsCard> {
  List<DateTime> _fresh = const [], _all = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final (:fresh, :all) = await VaultAttempts.read();
    if (!mounted) return;
    setState(() {
      _fresh = fresh;
      _all = all;
    });
  }

  Future<void> _dismiss() async {
    setState(() => _fresh = const []);
    await VaultAttempts.markSeen();
  }

  Future<void> _seeAll() {
    final l = context.l10n, locale = Localizations.localeOf(context).toString();
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .7),
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                child: Text(l.vaultTriesTitle, style: Theme.of(ctx).textTheme.titleLarge),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(l.vaultTriesNote, style: TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
              ),
              for (final t in _all.reversed)
                ListTile(
                  dense: true,
                  leading: const LineIcon(Icons.schedule_rounded),
                  title: Text(_day(t, l, locale)),
                  trailing: Text(DateFormat.Hms(locale).format(t)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_fresh.isEmpty) return const SizedBox.shrink();
    final l = context.l10n, scheme = Theme.of(context).colorScheme;
    final red = scheme.error;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
      decoration: BoxDecoration(
        color: red.withValues(alpha: .2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: red.withValues(alpha: .4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          LineIcon(Icons.shield_outlined, color: red),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.vaultTries(_fresh.length), style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  attemptsText(_fresh, l, Localizations.localeOf(context).toString()),
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                Wrap(
                  spacing: 20,
                  children: [
                    for (final (label, action) in [(l.vaultTriesAll, _seeAll), (l.vaultTriesOk, _dismiss)])
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: red,
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: action,
                        child: Text(label),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
