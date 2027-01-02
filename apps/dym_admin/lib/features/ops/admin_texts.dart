import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:flutter/material.dart';

/// Libellé d'un statut de commande.
String orderStatusLabel(DymLocalizations l10n, OrderStatus status) =>
    switch (status) {
      OrderStatus.pending => l10n.orderStatusPending,
      OrderStatus.accepted => l10n.orderStatusAccepted,
      OrderStatus.preparing => l10n.orderStatusPreparing,
      OrderStatus.ready => l10n.orderStatusReady,
      OrderStatus.outForDelivery => l10n.orderStatusOutForDelivery,
      OrderStatus.delivered => l10n.orderStatusDelivered,
      OrderStatus.refused => l10n.orderStatusRefused,
      OrderStatus.cancelled => l10n.orderStatusCancelled,
      OrderStatus.unknown => l10n.errorGeneric,
    };

/// Libellé d'un état de paiement d'achat.
String paymentStatusLabel(DymLocalizations l10n, PaymentStatus status) =>
    switch (status) {
      PaymentStatus.paid => l10n.adminPaid,
      PaymentStatus.cashOnDelivery => l10n.paymentCashOnDelivery,
      PaymentStatus.awaitingPayment => l10n.adminAwaitingPayment,
      PaymentStatus.failed => l10n.paymentFailedTitle,
      PaymentStatus.unknown => l10n.errorGeneric,
    };

/// Auteur d'une étape (cliente, vendeuse, équipe, système).
String actorLabel(DymLocalizations l10n, String role) => switch (role) {
  'client' => l10n.adminActorClient,
  'vendor' => l10n.adminActorVendor,
  'admin' => l10n.adminActorTeam,
  _ => l10n.adminActorSystem,
};

String disputeReasonLabel(DymLocalizations l10n, DisputeReason r) =>
    switch (r) {
      DisputeReason.missingItem => l10n.disputeReasonMissingItem,
      DisputeReason.wrongItem => l10n.disputeReasonWrongItem,
      DisputeReason.damaged => l10n.disputeReasonDamaged,
      DisputeReason.quality => l10n.disputeReasonQuality,
      DisputeReason.notDelivered => l10n.disputeReasonNotDelivered,
      _ => l10n.disputeReasonOther,
    };

/// Action du journal d'audit (code inconnu : affiché tel quel).
String auditActionLabel(DymLocalizations l10n, String action) =>
    switch (action) {
      'admin_signed_in' => l10n.adminAuditSignedIn,
      'order_status_forced' => l10n.adminAuditStatusForced,
      'order_cancelled' => l10n.adminAuditOrderCancelled,
      'courier_assigned' => l10n.adminAuditCourierAssigned,
      'dispute_resolved' => l10n.adminAuditDisputeResolved,
      'refund_succeeded' => l10n.adminAuditRefundSucceeded,
      'refund_failed' => l10n.adminAuditRefundFailed,
      'store_suspended' => l10n.adminAuditStoreSuspended,
      'store_reactivated' => l10n.adminAuditStoreReactivated,
      'store_updated' => l10n.adminAuditStoreUpdated,
      'country_activated' => l10n.adminAuditCountryActivated,
      'country_deactivated' => l10n.adminAuditCountryDeactivated,
      'city_created' || 'city_updated' => l10n.adminAuditCity,
      'zone_created' || 'zone_updated' => l10n.adminAuditZone,
      'payment_method_created' ||
      'payment_method_updated' => l10n.adminAuditPaymentMethod,
      'commission_set' => l10n.adminAuditCommission,
      'delivery_fee_set' => l10n.adminAuditDeliveryFee,
      'category_created' || 'category_updated' => l10n.adminAuditCategory,
      'role_granted' ||
      'role_revoked' ||
      'admin_role_set' => l10n.adminAuditRole,
      'account_deleted' => l10n.adminAuditAccountDeleted,
      'account_reviewed' => l10n.adminAuditAccountReviewed,
      'admin_invited' => l10n.adminAuditAdminInvited,
      'admin_removed' => l10n.adminAuditAdminRemoved,
      'client_viewed' => l10n.adminAuditClientViewed,
      'vendor_viewed' => l10n.adminAuditVendorViewed,
      'content_removed' => l10n.adminAuditContentRemoved,
      'content_kept' => l10n.adminAuditContentKept,
      'product_archived' => l10n.adminAuditProductArchived,
      'delivery_incident_resolved' => l10n.adminAuditIncidentResolved,
      'delivery_pricing_set' ||
      'delivery_fee_bands_set' => l10n.adminAuditDeliveryFee,
      'delivery_settings_set' ||
      'delivery_surcharges_set' ||
      'city_delivery_radius_set' => l10n.adminAuditDeliveryRules,
      'feature_flag_set' => l10n.adminAuditFeatureFlag,
      'mcp_key_created' => l10n.adminAuditMcpKeyCreated,
      'mcp_key_revoked' => l10n.adminAuditMcpKeyRevoked,
      'store_staff_invited' => l10n.adminAuditStaffInvited,
      'store_staff_removed' => l10n.adminAuditStaffRemoved,
      'store_status_changed' => l10n.adminAuditStoreStatus,
      'ticket_closed' => l10n.adminAuditTicketClosed,
      'ticket_replied' => l10n.adminAuditTicketReplied,
      _ => action,
    };

/// Type d'entité du journal.
String auditEntityLabel(DymLocalizations l10n, String? type) => switch (type) {
  'order' => l10n.adminEntityOrder,
  'dispute' => l10n.adminEntityDispute,
  'refund' => l10n.adminEntityRefund,
  'store' => l10n.adminEntityStore,
  'country' => l10n.adminEntityCountry,
  'city' => l10n.adminEntityCity,
  'zone' => l10n.adminEntityZone,
  'payment_method' => l10n.adminEntityPaymentMethod,
  'category' => l10n.adminEntityCategory,
  'user' => l10n.adminEntityUser,
  'content' => l10n.adminEntityContent,
  'product' => l10n.adminEntityProduct,
  'ticket' => l10n.adminEntityTicket,
  'incident' => l10n.adminEntityIncident,
  'feature_flag' => l10n.adminEntityFeature,
  'mcp_key' => l10n.adminEntityAccessKey,
  'email' => l10n.adminEntityEmail,
  _ => type ?? '',
};

/// Refus de la base traduit (codes `ValidationFailure.message`).
String adminFailureLabel(DymLocalizations l10n, Failure failure) =>
    switch (failure) {
      NetworkFailure() => l10n.errorOffline,
      ForbiddenFailure() => l10n.adminAccessDenied,
      ValidationFailure(:final message) => switch (message) {
        'status_changed' => l10n.orderStatusChanged,
        'order_closed' => l10n.adminOrderClosed,
        'payment_pending' => l10n.adminPaymentPendingRefusal,
        'reason_required' => l10n.adminReasonRequired,
        'courier_not_allowed' => l10n.adminCourierNotAllowed,
        'dispute_closed' => l10n.adminDisputeClosed,
        'refund_amount_invalid' => l10n.adminRefundAmountInvalid,
        'refund_not_pending' => l10n.adminRefundNotPending,
        'country_not_ready' => l10n.adminCountryNotReady,
        'provider_inactive' => l10n.adminProviderInactive,
        'store_status_unchanged' => l10n.adminStoreStatusUnchanged,
        'vendor_has_orders' => l10n.adminVendorHasOrders,
        'ticket_invalid' => l10n.adminTicketInvalid,
        _ => l10n.errorGeneric,
      },
      _ => l10n.errorGeneric,
    };

/// Durée écoulée courte (« 52 min », « 2 h 04 »).
String sinceLabel(DymLocalizations l10n, DateTime at, DateTime now) {
  final d = now.difference(at);
  if (d.inHours < 1) return l10n.adminMinutes(d.inMinutes.clamp(0, 59));
  if (d.inDays < 1) {
    return l10n.adminHoursMinutes(
      d.inHours,
      (d.inMinutes % 60).toString().padLeft(2, '0'),
    );
  }
  return l10n.timeDaysAgo(d.inDays);
}

/// « il y a 5 min », « hier »…
String agoLabel(DymLocalizations l10n, DateTime at, DateTime now) {
  final d = now.difference(at);
  if (d.inMinutes < 1) return l10n.timeJustNow;
  if (d.inMinutes < 60) return l10n.timeMinutesAgo(d.inMinutes);
  if (d.inHours < 24) return l10n.timeHoursAgo(d.inHours);
  if (d.inDays < 2) return l10n.timeYesterday;
  return l10n.timeDaysAgo(d.inDays);
}

/// Date et heure locales courtes.
String dateTimeLabel(BuildContext context, DateTime at) {
  final m = MaterialLocalizations.of(context);
  return '${m.formatShortMonthDay(at.toLocal())} · '
      '${TimeOfDay.fromDateTime(at.toLocal()).format(context)}';
}

String timeLabel(BuildContext context, DateTime at) =>
    TimeOfDay.fromDateTime(at.toLocal()).format(context);

/// Référence lisible d'un identifiant (8 premiers caractères).
String shortRef(String id) =>
    (id.length > 8 ? id.substring(0, 8) : id).toUpperCase();

/// Montant formaté dans sa devise (vide si la devise est inconnue).
String moneyLabel(Map<String, Currency> currencies, int minor, String? code) {
  final currency = currencies[code];
  return currency == null ? '' : Money(minor, currency).format();
}

/// Sujet d'une demande d'aide.
String subjectLabel(DymLocalizations l10n, TicketSubject s) => switch (s) {
  TicketSubject.order => l10n.supportSubjectOrder,
  TicketSubject.payment => l10n.supportSubjectPayment,
  TicketSubject.account => l10n.supportSubjectAccount,
  TicketSubject.store => l10n.supportSubjectStore,
  _ => l10n.supportSubjectOther,
};

/// Motif d'un signalement.
String moderationReasonLabel(DymLocalizations l10n, ReportReason r) =>
    switch (r) {
      ReportReason.misleading => l10n.reportMisleading,
      ReportReason.offensive => l10n.reportOffensive,
      ReportReason.forbidden => l10n.reportForbidden,
      ReportReason.spam => l10n.reportSpam,
      ReportReason.other => l10n.reportOther,
    };

/// Rôles d'admin connus (spec 085), du plus large au plus restreint.
const adminRoles = [
  'super_admin',
  'operations',
  'support',
  'finance',
  'content',
  'analyst',
];

/// Libellé d'un rôle d'admin ; un rôle inconnu garde son code.
String adminRoleLabel(DymLocalizations l10n, String role) => switch (role) {
  'super_admin' => l10n.adminRoleSuperAdmin,
  'operations' => l10n.adminRoleOperations,
  'support' => l10n.adminRoleSupport,
  'finance' => l10n.adminRoleFinance,
  'content' => l10n.adminRoleContent,
  'analyst' => l10n.adminRoleAnalyst,
  _ => role,
};
