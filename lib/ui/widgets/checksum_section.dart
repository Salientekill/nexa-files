import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/checksum.dart';
import '../../core/jobs.dart';
import '../../l10n/l10n.dart';
import 'common.dart';
import 'error_text.dart';
import 'line_icon.dart';

Job<Map<String, String>> _checksumJob(String path) => Job.start((_) => fileChecksums(path));

/// Bloco "Verificar integridade" nos detalhes do arquivo: calcula hashes e confere com um colado.
class ChecksumSection extends StatefulWidget {
  const ChecksumSection({super.key, required this.path});
  final String path;

  @override
  State<ChecksumSection> createState() => _ChecksumSectionState();
}

class _ChecksumSectionState extends State<ChecksumSection> {
  Job<Map<String, String>>? _job;
  Map<String, String>? _sums;
  String? _error;

  @override
  void dispose() {
    _job?.cancel(); // fechou a folha antes de terminar: para o cálculo
    super.dispose();
  }

  Future<void> _compute() async {
    final job = _checksumJob(widget.path);
    setState(() => _job = job);
    try {
      final sums = await job.result;
      if (mounted) setState(() => _sums = sums);
    } on JobCancelled {
      return;
    } on Object catch (e) {
      if (mounted) setState(() => _error = context.l10n.commonChecksumReadFailed(describeError(e)));
    }
  }

  Future<void> _compare() async {
    final clip = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    if (!mounted) return;
    final pasted = await promptText(
      context,
      context.l10n.commonChecksumCompareTitle,
      initial: clip.trim(),
      label: context.l10n.commonChecksumCompareLabel,
    );
    if (pasted == null || !mounted) return;
    final which = matchChecksum(_sums!, pasted);
    showSnack(context, which != null ? context.l10n.commonChecksumMatch(which) : context.l10n.commonChecksumMismatch);
  }

  @override
  Widget build(BuildContext context) {
    final sums = _sums;
    if (_error != null) return Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error));
    if (sums == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: _job == null
            ? OutlinedButton.icon(
                onPressed: _compute,
                icon: const LineIcon(Icons.verified_rounded),
                label: Text(context.l10n.commonChecksumVerify),
              )
            : Row(
                children: [
                  const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: 12),
                  Text(context.l10n.commonChecksumComputing),
                ],
              ),
      );
    }
    final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final e in sums.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(width: 80, child: Text(e.key, style: muted)),
                Expanded(
                  child: SelectableText(e.value, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                ),
                IconButton(
                  tooltip: context.l10n.copy,
                  icon: const LineIcon(Icons.copy_rounded, size: 18),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: e.value));
                    showSnack(context, context.l10n.commonChecksumCopied(e.key));
                  },
                ),
              ],
            ),
          ),
        TextButton.icon(
          onPressed: _compare,
          icon: const LineIcon(Icons.compare_arrows_rounded),
          label: Text(context.l10n.commonChecksumCompareButton),
        ),
      ],
    );
  }
}
