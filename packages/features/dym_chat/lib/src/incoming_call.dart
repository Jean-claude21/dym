part of 'call_views.dart';

/// Appel touché dans une notification (spec 118) : ouvre l'appel lui-même,
/// et le prend si « Décrocher » a été touché. Vrai si la notification est
/// traitée ici ; faux : l'app ouvre l'écran concerné (la conversation d'un
/// appel déjà fini, par exemple).
Future<bool> openCallFromPush(
  Map<String, String> data, {
  required CallService calls,
  required NavigatorState? navigator,
}) async {
  // Retour à l'appel en cours : son écran est déjà là.
  if (data['kind'] == 'call_ongoing') return true;
  final id = data['call_id'];
  if (id == null || !(data['kind'] ?? '').startsWith('incoming_call')) {
    return false;
  }
  // Android signale parfois deux fois le même geste : l'appel est inscrit comme
  // ouvert avant toute attente, sinon il s'ouvre et se rejoint en double.
  if (!CallViewModel.open.add(id)) return true;
  final CallSession call;
  switch (await calls.state(id)) {
    case Ok(:final value) when value.active && !value.outgoing:
      call = value;
    case _:
      CallViewModel.open.remove(id);
      await calls.device.stopRinging(id);
      return false;
  }
  if (navigator == null) {
    CallViewModel.open.remove(id);
    return false;
  }
  // L'écran vit sa vie : on n'attend pas la fin de l'appel.
  final page = navigator.push<void>(
    MaterialPageRoute(
      builder: (route) => CallView(
        service: calls,
        session: call,
        peerName: call.callerName ?? '',
        autoAnswer: data['action'] == 'answer',
        onClose: () => _closeRoute(route),
      ),
    ),
  );
  unawaited(page);
  return true;
}

/// Ferme l'écran d'appel s'il est encore affiché.
void _closeRoute(BuildContext route) {
  if (route.mounted && (ModalRoute.of(route)?.isCurrent ?? false)) {
    Navigator.of(route).pop();
  }
}

/// Surveille les appels entrants (sondage) et propose de décrocher.
class IncomingCallWatcher extends StatefulWidget {
  const new({
    required this.service,
    required this.child,
    super.key,
    this.pollEvery = const Duration(seconds: 10),
    this.navigatorKey,
  });

  final CallService service;
  final Widget child;
  final Duration pollEvery;

  /// Navigateur de l'app, quand le surveillant est monté au-dessus de lui.
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  State<IncomingCallWatcher> createState() => _IncomingCallWatcherState();
}

class _IncomingCallWatcherState extends State<IncomingCallWatcher> {
  Timer? _timer;
  CallSession? _incoming;
  final _seen = <String>{};

  @override
  void initState() {
    super.initState();
    _timer = activeTimer(widget.pollEvery, () => unawaited(_check()));
  }

  Future<void> _check() async {
    if (await widget.service.incoming() case Ok(:final value)) {
      if (!mounted) return;
      setState(() {
        // La notification sonne déjà, ou l'appel est ouvert : pas de bandeau.
        _incoming =
            value != null &&
                !_seen.contains(value.id) &&
                !callsAnnounced.contains(value.id) &&
                !CallViewModel.open.contains(value.id)
            ? value
            : null;
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _open(CallSession call) async {
    _seen.add(call.id);
    setState(() => _incoming = null);
    final navigator =
        widget.navigatorKey?.currentState ?? Navigator.of(context);
    await navigator.push<void>(
      MaterialPageRoute(
        builder: (route) => CallView(
          service: widget.service,
          session: call,
          peerName: call.callerName ?? '',
          onClose: () => _closeRoute(route),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final call = _incoming;
    return Stack(
      children: [
        widget.child,
        if (call != null)
          Positioned(
            left: 12,
            right: 12,
            top: MediaQuery.paddingOf(context).top + 8,
            child: Material(
              color: c.brandDeep,
              elevation: 6,
              borderRadius: BorderRadius.circular(DymTokenRadius.tile),
              child: ListTile(
                minTileHeight: 64,
                leading: Icon(
                  call.kind == CallKind.video
                      ? Icons.videocam_rounded
                      : Icons.call_rounded,
                  color: c.onBrand,
                ),
                title: Text(
                  l10n.callIncomingFrom(call.callerName ?? ''),
                  style: t.title.copyWith(color: c.onBrand, fontSize: 17),
                ),
                trailing: FilledButton(
                  onPressed: () => _open(call),
                  child: Text(l10n.callOpen),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
