part of 'support.dart';

/// Commande proposée dans une demande (référence et boutique ou cliente).
typedef SupportOrderChoice = ({String id, String label});

/// Demandes d'aide de l'utilisatrice (spec 016). Remplaçable en test.
abstract interface class SupportService {
  /// `client` ou `vendor`.
  String get app;

  Future<Result<List<SupportTicket>>> tickets();

  Future<Result<SupportTicket>> open({
    required TicketSubject subject,
    required String body,
    String? orderId,
  });

  Future<Result<SupportTicket>> reply(String ticketId, String body);

  /// Commandes récentes proposées (liste vide : aucune).
  Future<List<SupportOrderChoice>> recentOrders();
}

class NeonSupportService implements SupportService {
  new({
    required this._repository,
    required this.app,
    required this._recentOrders,
  });

  final SupportRepository _repository;
  final Future<List<SupportOrderChoice>> Function() _recentOrders;

  @override
  final String app;

  @override
  Future<Result<List<SupportTicket>>> tickets() => _repository.myTickets(app);

  @override
  Future<Result<SupportTicket>> open({
    required TicketSubject subject,
    required String body,
    String? orderId,
  }) => _repository.open(
    app: app,
    subject: subject,
    body: body,
    orderId: orderId,
  );

  @override
  Future<Result<SupportTicket>> reply(String ticketId, String body) =>
      _repository.reply(ticketId, body);

  @override
  Future<List<SupportOrderChoice>> recentOrders() => _recentOrders();
}

/// Demandes en mémoire (tests, galerie). Jamais en production.
class MemorySupportService implements SupportService {
  new({
    this.app = 'client',
    List<SupportTicket> tickets = const [],
    this.orders = const [],
    DateTime? now,
  }) : _tickets = [...tickets],
       _now = now ?? DateTime.utc(2026, 10, 5, 11);

  @override
  final String app;
  final List<SupportOrderChoice> orders;
  final List<SupportTicket> _tickets;
  final DateTime _now;
  Failure? failNext;

  Result<T>? _fail<T>() {
    final f = failNext;
    if (f == null) return null;
    failNext = null;
    return Err(f);
  }

  @override
  Future<Result<List<SupportTicket>>> tickets() async =>
      _fail<List<SupportTicket>>() ?? Ok(List.of(_tickets));

  @override
  Future<Result<SupportTicket>> open({
    required TicketSubject subject,
    required String body,
    String? orderId,
  }) async {
    final failed = _fail<SupportTicket>();
    if (failed != null) return failed;
    final t = SupportTicket(
      id: 't${_tickets.length + 1}',
      app: app,
      subject: subject,
      status: TicketStatus.open,
      orderId: orderId,
      createdAt: _now,
      lastActivityAt: _now,
      messages: [
        TicketMessage(
          id: 'm0',
          authorRole: 'user',
          body: body,
          createdAt: _now,
        ),
      ],
    );
    _tickets.insert(0, t);
    return Ok(t);
  }

  @override
  Future<Result<SupportTicket>> reply(String ticketId, String body) async {
    final failed = _fail<SupportTicket>();
    if (failed != null) return failed;
    final i = _tickets.indexWhere((t) => t.id == ticketId);
    final t = _tickets[i];
    return Ok(
      _tickets[i] = SupportTicket(
        id: t.id,
        app: t.app,
        subject: t.subject,
        status: TicketStatus.open,
        orderId: t.orderId,
        orderReference: t.orderReference,
        createdAt: t.createdAt,
        lastActivityAt: _now,
        messages: [
          ...t.messages,
          TicketMessage(
            id: 'm${t.messages.length}',
            authorRole: 'user',
            body: body,
            createdAt: _now,
          ),
        ],
      ),
    );
  }

  @override
  Future<List<SupportOrderChoice>> recentOrders() async => orders;
}
