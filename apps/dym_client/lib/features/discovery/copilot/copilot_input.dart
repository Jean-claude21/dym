import 'dart:async';

import 'package:dym_client/features/discovery/copilot/copilot_viewmodel.dart';
import 'package:dym_client/features/discovery/search/voice_search_view.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Saisie de l'intention : texte, voix et photo (si `ai_search` est actif).
class CopilotInput extends StatefulWidget {
  const new({required this.vm, this.top = false, super.key});

  final CopilotViewModel vm;

  /// En haut de « Composer » : contour vert, comme la maquette.
  final bool top;

  @override
  State<CopilotInput> createState() => _CopilotInputState();
}

class _CopilotInputState extends State<CopilotInput> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _voice() async {
    final ai = widget.vm.ai;
    if (ai == null) return;
    final chosen = await Navigator.of(context).push<(String, SearchSource)>(
      MaterialPageRoute(
        builder: (route) => VoiceSearchView(
          service: ai,
          onBack: () => Navigator.of(route).pop(),
          onSearch: (text, source) => Navigator.of(route).pop((text, source)),
        ),
      ),
    );
    if (chosen case (final text, _)) await widget.vm.ask(text);
  }

  Future<void> _photo() async {
    final l10n = DymLocalizations.of(context);
    final source = await showModalBottomSheet<PhotoSource>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              minTileHeight: 56,
              leading: const Icon(Icons.photo_camera_rounded),
              title: Text(l10n.photoTake),
              onTap: () => Navigator.of(sheet).pop(PhotoSource.camera),
            ),
            ListTile(
              minTileHeight: 56,
              leading: const Icon(Icons.photo_library_rounded),
              title: Text(l10n.photoFromGallery),
              onTap: () => Navigator.of(sheet).pop(PhotoSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source != null) await widget.vm.askPhoto(source);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final vm = widget.vm;
    void send() {
      final text = _text.text;
      _text.clear();
      unawaited(vm.ask(text));
    }

    // Une zone d'écriture, puis les façons de demander : rien ne se dispute
    // la ligne de texte.
    return Padding(
      padding: widget.top
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
        decoration: BoxDecoration(
          color: c.muted,
          borderRadius: BorderRadius.circular(DymTokenRadius.field),
        ),
        child: Column(
          children: [
            TextField(
              controller: _text,
              minLines: 1,
              maxLines: 4,
              maxLength: 300,
              textInputAction: TextInputAction.send,
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (_) => send(),
              decoration: InputDecoration(
                // « Parle » seulement si le micro est là (revue C9).
                hintText: vm.aiEnabled
                    ? l10n.copilotHint
                    : l10n.copilotHintText,
                counterText: '',
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              ),
            ),
            Row(
              children: [
                if (vm.aiEnabled) ...[
                  IconButton(
                    tooltip: l10n.voiceSearchAction,
                    onPressed: vm.thinking ? null : _voice,
                    icon: Icon(Icons.mic_none_rounded, color: c.textPrimary),
                  ),
                  IconButton(
                    tooltip: l10n.photoSearchAction,
                    onPressed: vm.thinking ? null : _photo,
                    icon: Icon(
                      Icons.photo_camera_outlined,
                      color: c.textPrimary,
                    ),
                  ),
                ],
                const Spacer(),
                IconButton(
                  tooltip: l10n.copilotSend,
                  onPressed: vm.thinking ? null : send,
                  icon: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: vm.thinking ? c.hairline : c.brand,
                      borderRadius: BorderRadius.circular(
                        DymTokenRadius.button,
                      ),
                    ),
                    child: Icon(
                      Icons.arrow_upward_rounded,
                      color: c.onBrand,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Demandes d'exemple à toucher quand rien n'est encore demandé.
class CopilotExamples extends StatelessWidget {
  const new({required this.onAsk, super.key});

  final Future<void> Function(String) onAsk;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final examples = [
      l10n.copilotExample1,
      l10n.copilotExample2,
      l10n.copilotExample3,
    ];
    return Padding(
      padding: const EdgeInsets.only(top: DymTokenSpace.s3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.copilotExamplesTitle,
            style: t.label.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: 4),
          for (final (i, example) in examples.indexed) ...[
            if (i > 0) Divider(height: 1, color: c.hairline),
            Semantics(
              button: true,
              child: InkWell(
                onTap: () => unawaited(onAsk(example)),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Row(
                    children: [
                      Expanded(child: Text(example, style: t.body)),
                      Icon(
                        Icons.north_east_rounded,
                        size: 18,
                        color: c.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
