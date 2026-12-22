import 'package:material_ui/material_ui.dart';

import '../../core/saf.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';

/// Aviso em Android/data|obb sem permissão: "Permitir acesso" abre o seletor do sistema já na pasta.
class SafAccessCard extends StatelessWidget {
  const SafAccessCard({super.key, required this.path, required this.onGranted});
  final String path;
  final VoidCallback onGranted;

  Future<void> _request(BuildContext context) async {
    final l = context.l10n;
    try {
      if (await requestSafAccess(path)) return onGranted();
      // Voltou sem liberar, ou o sistema não deixou: na raiz, sugere liberar só a pasta de um app.
      if (context.mounted) showSnack(context, isSafRoot(path) ? l.safDeniedRoot : l.safDenied);
    } on Exception catch (e) {
      if (context.mounted) showSnack(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      color: scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                LineIcon(Icons.lock_rounded, color: scheme.onSecondaryContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l.safTitle,
                    style: TextStyle(fontWeight: FontWeight.w600, color: scheme.onSecondaryContainer),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(isSafRoot(path) ? l.safBodyRoot : l.safBody, style: TextStyle(color: scheme.onSecondaryContainer)),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonal(onPressed: () => _request(context), child: Text(l.safAllow)),
            ),
          ],
        ),
      ),
    );
  }
}
