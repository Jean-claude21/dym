part of 'discovery_widgets.dart';

/// Origine du design system pour un code du référentiel.
StoreOrigin? originOf(String? code) =>
    StoreOrigin.values.where((o) => o.name == code).firstOrNull;

/// Libellé d'une origine (référentiel du pays).
String originLabel(CountryConfig? config, String? code, String locale) =>
    config?.storeOrigins
        .where((o) => o.code == code)
        .firstOrNull
        ?.label
        .resolve(locale) ??
    '';

/// Montant dans la devise d'un élément.
Money? moneyOf(CountryConfig? config, int? amountMinor) =>
    config == null || amountMinor == null ? null : config.money(amountMinor);

/// Illustration de repli d'une boutique sans photo.
ImageProvider storeFallback(String? origin) =>
    DymIllustrations.origin(origin) ?? DymIllustrations.storeOpened;

/// « Tokoin · Ouvert jusqu'à 19:00 » / « Tokoin · Fermé ».
String storeMeta(BuildContext context, PublicStore store) {
  final l10n = DymLocalizations.of(context);
  final left = minutesUntil(store.closesAt);
  final status = !store.openNow
      ? l10n.storeClosedNow
      : store.closesAt == null
      ? l10n.storeOpenNow
      // Fermeture dans l'heure : le temps restant, plus parlant que l'heure.
      : left != null && left <= 60
      ? l10n.storeClosesIn(left)
      : l10n.storeOpenUntil(store.closesAt!);
  final distance = store.distanceM;
  // « 0 m » ne dit rien : la boutique est au point choisi.
  final place = distance == null || distance < 50
      ? store.zoneName
      : l10n.placeAndMeta(store.zoneName, formatDistance(context, distance));
  final meta = l10n.placeAndMeta(place, status);
  // Hors du rayon de la boutique : livraison possible, à confirmer (spec 096).
  return store.longDistance
      ? l10n.placeAndMeta(meta, l10n.storeLongDistance)
      : meta;
}

/// Minutes d'ici une heure `HH:MM` du jour ; nul si illisible ou passée.
int? minutesUntil(String? hhmm, {DateTime? now}) {
  final parts = hhmm?.split(':');
  if (parts == null || parts.length < 2) return null;
  final (h, m) = (int.tryParse(parts[0]), int.tryParse(parts[1]));
  if (h == null || m == null) return null;
  final at = now ?? DateTime.now();
  final left = h * 60 + m - (at.hour * 60 + at.minute);
  return left > 0 ? left : null;
}

/// « Arrive demain », « Arrive le 12 déc. » ; nul si pas d'arrivage à venir.
String? arrivalLabel(BuildContext context, DateTime? arrivalOn) {
  if (arrivalOn == null) return null;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(arrivalOn.year, arrivalOn.month, arrivalOn.day);
  final l10n = DymLocalizations.of(context);
  return switch (day.difference(today).inDays) {
    < 0 => null,
    0 => l10n.arrivesToday,
    1 => l10n.arrivesTomorrow,
    _ => l10n.arrivesOn(
      MaterialLocalizations.of(context).formatShortMonthDay(day),
    ),
  };
}

/// « 350 m » ou « 1,2 km », selon la langue (spec 094).
String formatDistance(BuildContext context, int meters) {
  final l10n = DymLocalizations.of(context);
  if (meters < 1000) {
    return l10n.distanceMeters('${(meters / 10).round() * 10}');
  }
  final km = meters / 1000;
  final locale = Localizations.localeOf(context).toString();
  return l10n.distanceKilometers(
    NumberFormat(km < 10 ? '0.0' : '0', locale).format(km),
  );
}
