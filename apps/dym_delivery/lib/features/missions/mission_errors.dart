part of 'missions_views.dart';

/// Refus affichés à l'écran.
enum MissionError {
  taken,
  tooMany,
  suspended,
  pending,
  invalidPhone,
  invalidZones,
  codeLocked,
  offline,
  generic,
}

MissionError missionErrorOf(Failure failure) => switch (failure) {
  NetworkFailure() => MissionError.offline,
  _ when failure.message == 'mission_taken' => MissionError.taken,
  _ when failure.message == 'too_many_missions' => MissionError.tooMany,
  _ when failure.message == 'courier_suspended' => MissionError.suspended,
  _ when failure.message == 'courier_pending' => MissionError.pending,
  _ when failure.message == 'invalid_phone' => MissionError.invalidPhone,
  _ when failure.message == 'invalid_zones' => MissionError.invalidZones,
  _ when failure.message == 'code_locked' => MissionError.codeLocked,
  _ => MissionError.generic,
};

String missionErrorText(DymLocalizations l10n, MissionError error) =>
    switch (error) {
      MissionError.taken => l10n.missionTaken,
      MissionError.tooMany => l10n.missionTooMany,
      MissionError.suspended => l10n.courierSuspended,
      MissionError.pending => l10n.courierPending,
      MissionError.invalidPhone => l10n.courierInvalidPhone,
      MissionError.invalidZones => l10n.courierInvalidZones,
      MissionError.codeLocked => l10n.handoverLocked,
      MissionError.offline => l10n.errorOffline,
      MissionError.generic => l10n.errorGeneric,
    };

String vehicleLabel(DymLocalizations l10n, CourierVehicle v) => switch (v) {
  CourierVehicle.foot => l10n.courierVehicleFoot,
  CourierVehicle.bike => l10n.courierVehicleBike,
  CourierVehicle.moto => l10n.courierVehicleMoto,
  CourierVehicle.car => l10n.courierVehicleCar,
};
