import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import 'line_icon.dart';

/// Um trabalho demorado (mandar para a lixeira, restaurar, apagar) que anda sem travar o app.
class Work extends ChangeNotifier {
  Work(this.title, this._onCancel);
  final String title;
  final VoidCallback _onCancel;

  String text = '';
  double? fraction; // null: não dá para saber quanto falta
  bool cancelling = false;

  void update(String text, double? fraction) {
    this.text = text;
    this.fraction = fraction;
    notifyListeners();
  }

  void cancel() {
    if (cancelling) return;
    cancelling = true;
    notifyListeners();
    _onCancel();
  }
}

/// Os trabalhos em andamento, mostrados por [WorkCards] em cima de qualquer tela.
class Works extends ChangeNotifier {
  Works._();
  static final instance = Works._();

  final _all = <Work>[];
  List<Work> get all => List.unmodifiable(_all);

  void add(Work w) {
    _all.add(w);
    notifyListeners();
  }

  void remove(Work w) {
    if (_all.remove(w)) notifyListeners();
  }
}

/// Os cartões flutuantes. Dá para arrastar para cima e para baixo, ou encolher num botão redondo no canto. Fica fora do
/// navegador: nada de `tooltip` aqui, que precisa de um Overlay.
class WorkCards extends StatefulWidget {
  const WorkCards({super.key, required this.child});
  final Widget child;

  @override
  State<WorkCards> createState() => _WorkCardsState();
}

class _WorkCardsState extends State<WorkCards> {
  static const _start = 96.0; // acima da barra de baixo e dos botões do pé das telas
  double _bottom = _start;
  bool _small = false;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      ListenableBuilder(
        listenable: Works.instance,
        builder: (context, _) {
          final all = Works.instance.all;
          final media = MediaQuery.of(context);
          // O teclado sobe os cartões junto.
          final least = media.viewInsets.bottom + media.padding.bottom + 8;
          final most = media.size.height - media.padding.top - 180;
          if (all.isEmpty) {
            _bottom = _start;
            _small = false;
            return const SizedBox.shrink();
          }
          return Positioned(
            left: 12,
            right: 12,
            bottom: (_bottom + media.padding.bottom).clamp(least, most < least ? least : most),
            child: GestureDetector(
              onVerticalDragUpdate: (d) =>
                  setState(() => _bottom = (_bottom - d.delta.dy).clamp(0, most < 0 ? 0 : most).toDouble()),
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                heightFactor: 1,
                child: _small
                    ? _Pill(all, onTap: () => setState(() => _small = false))
                    : ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 8,
                          children: [
                            for (final w in all.take(3))
                              _Card(key: ObjectKey(w), w, onShrink: () => setState(() => _small = true)),
                          ],
                        ),
                      ),
              ),
            ),
          );
        },
      ),
    ],
  );
}

class _Card extends StatelessWidget {
  const _Card(this.work, {super.key, required this.onShrink});
  final Work work;
  final VoidCallback onShrink;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme, l = context.l10n;
    return Material(
      color: scheme.brightness == Brightness.dark ? scheme.surfaceContainerHigh : scheme.surfaceContainerLowest,
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 4, 14),
        child: ListenableBuilder(
          listenable: work,
          builder: (context, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            work.cancelling ? l.workStopping : work.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          if (work.text.isNotEmpty)
                            Text(
                              work.text,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                            ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    icon: LineIcon(Icons.expand_more_rounded, semanticLabel: l.workShrink),
                    onPressed: onShrink,
                  ),
                  IconButton(
                    icon: LineIcon(Icons.close_rounded, semanticLabel: l.cancel),
                    onPressed: work.cancelling ? null : work.cancel,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: LinearProgressIndicator(
                  value: work.cancelling ? null : work.fraction,
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Encolhido: só o anel de andamento, num toque volta ao cartão.
class _Pill extends StatelessWidget {
  const _Pill(this.all, {required this.onTap});
  final List<Work> all;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHigh,
      elevation: 6,
      shape: CircleBorder(side: BorderSide(color: scheme.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Semantics(
          button: true,
          label: context.l10n.workShow,
          child: SizedBox.square(
            dimension: 56,
            child: Stack(
              alignment: Alignment.center,
              children: [
                ListenableBuilder(
                  listenable: all.first,
                  builder: (_, _) => SizedBox.square(
                    dimension: 40,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      value: all.length == 1 && !all.first.cancelling ? all.first.fraction : null,
                      backgroundColor: scheme.surfaceContainerHighest,
                    ),
                  ),
                ),
                LineIcon(Icons.delete_outline_rounded, size: 20, color: scheme.onSurface),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
