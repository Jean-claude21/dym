part of 'feed_view.dart';

/// Commentaires d'un contenu (spec 037).
class CommentsSheet extends StatefulWidget {
  const new({
    required this.service,
    required this.content,
    required this.onCount,
    super.key,
  });

  final ContentService service;
  final ContentItem content;
  final ValueChanged<int> onCount;

  @override
  State<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<CommentsSheet> {
  final _text = TextEditingController();
  List<ContentComment>? _comments;
  bool _sending = false;
  String? _key;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final result = await widget.service.comments(widget.content);
    if (!mounted) return;
    setState(() => _comments = result.valueOrNull ?? const []);
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    final key = _key ??= Uuid.v4();
    final result = await widget.service.addComment(
      widget.content,
      body,
      idempotencyKey: key,
    );
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (result case Ok(:final value)) {
        _comments = value;
        _text.clear();
        _key = null;
        widget.onCount(value.length);
      }
    });
  }

  Future<void> _delete(ContentComment comment) async {
    if (await widget.service.deleteComment(comment.id) case Ok()) {
      final list = [
        for (final c in _comments ?? const <ContentComment>[])
          if (c.id != comment.id) c,
      ];
      if (!mounted) return;
      setState(() => _comments = list);
      widget.onCount(list.length);
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final t = context.dym.text;
    final c = context.dym.colors;
    final comments = _comments;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.6,
          child: Column(
            children: [
              Text(l10n.feedComments, style: t.title),
              Expanded(
                child: comments == null
                    ? const Center(child: CircularProgressIndicator())
                    : comments.isEmpty
                    ? Center(
                        child: Text(
                          l10n.feedNoComment,
                          style: t.body.copyWith(color: c.textSecondary),
                        ),
                      )
                    : ListView(
                        children: [
                          for (final k in comments)
                            ListTile(
                              title: Text(k.authorName, style: t.label),
                              subtitle: Text(k.body, style: t.body),
                              trailing: k.mine
                                  ? IconButton(
                                      tooltip: l10n.feedDeleteComment,
                                      onPressed: () => _delete(k),
                                      icon: const Icon(Icons.delete_rounded),
                                    )
                                  : null,
                            ),
                        ],
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(DymTokenSpace.s2),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _text,
                        maxLength: 300,
                        onChanged: (_) => _key = null,
                        decoration: InputDecoration(
                          hintText: l10n.feedCommentHint,
                          counterText: '',
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.chatSend,
                      onPressed: _sending ? null : _send,
                      icon: Icon(Icons.send_rounded, color: c.brand),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// « J'ai fait la recette » : un petit mot facultatif (spec 101).
Future<void> _cooked(
  BuildContext context,
  FeedViewModel vm,
  ContentItem content,
) async {
  final l10n = DymLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final note = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(l10n.feedCookedTitle),
      content: TextField(
        controller: note,
        maxLength: 280,
        decoration: InputDecoration(labelText: l10n.feedCookedNote),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d, false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(d, true),
          child: Text(l10n.feedCooked),
        ),
      ],
    ),
  );
  final text = note.text.trim();
  note.dispose();
  if (ok != true) return;
  await vm.markCooked(content, note: text.isEmpty ? null : text);
  messenger?.showSnackBar(SnackBar(content: Text(l10n.feedCookedThanks)));
}
