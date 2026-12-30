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
  const new({
    required this.onAsk,
    required this.onForget,
    super.key,
    this.recent = const [],
  });

  final Future<void> Function(String) onAsk;

  /// Dernières demandes de la personne (spec 116) : elles passent avant les
  /// exemples, qui s'effacent quand elle a déjà ses habitudes.
  final List<String> recent;
  final Future<void> Function() onForget;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: DymTokenSpace.s3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (recent.isNotEmpty) ...[
            _AskList(
              title: l10n.copilotRecentTitle,
              asks: recent,
              onAsk: onAsk,
              onForget: onForget,
            ),
            const SizedBox(height: DymTokenSpace.s4),
          ],
          if (recent.length < 3)
            _AskList(
              title: l10n.copilotExamplesTitle,
              // Un exemple déjà demandé est en tête : pas deux fois.
              asks: [
                for (final example in [
                  l10n.copilotExample1,
                  l10n.copilotExample2,
                  l10n.copilotExample3,
                ])
                  if (!recent.contains(example)) example,
              ],
              onAsk: onAsk,
            ),
        ],
      ),
    );
  }
}

/// Demandes à toucher, séparées par un filet.
class _AskList extends StatelessWidget {
  const new({
    required this.title,
    required this.asks,
    required this.onAsk,
    this.onForget,
  });

  final String title;
  final List<String> asks;
  final Future<void> Function(String) onAsk;
  final Future<void> Function()? onForget;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: t.label.copyWith(color: c.textSecondary),
              ),
            ),
            if (onForget case final forget?)
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.only(left: DymTokenSpace.s3),
                  minimumSize: const Size(48, 48),
                ),
                onPressed: () => unawaited(forget()),
                child: Text(l10n.copilotRecentClear),
              ),
          ],
        ),
        if (onForget == null) const SizedBox(height: 4),
        for (final (i, ask) in asks.indexed) ...[
          if (i > 0) Divider(height: 1, color: c.hairline),
          Semantics(
            button: true,
            child: InkWell(
              onTap: () => unawaited(onAsk(ask)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        ask,
                        style: t.body,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: DymTokenSpace.s2),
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
    );
  }
}
