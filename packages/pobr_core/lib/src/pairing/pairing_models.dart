import '../crypto/der.dart';

/// Pairing handshake stages, reported to the UI so it can explain progress.
enum PairingStage {
  /// Requesting the host certificate; the host may block here until its
  /// operator approves the PIN we are showing.
  requestCertificate,
  clientChallenge,
  serverChallengeResponse,
  clientPairingSecret,
  finalize,
  completed,
}

/// Pairing failure with a message that can be shown to the user.
class PairingException implements Exception {
  PairingException(this.message, {this.stage, this.statusCode, this.pinMismatch = false, this.cause});

  final String message;
  final PairingStage? stage;
  final int? statusCode;

  /// True when the host rejected our PIN, so the user should retry with a
  /// freshly displayed PIN.
  final bool pinMismatch;
  final Object? cause;

  @override
  String toString() {
    final stageText = stage == null ? '' : ' [' + stage!.name + ']';
    return 'PairingException' + stageText + ': ' + message;
  }
}

/// The host certificate received in the first pairing step.
class ServerCertificate {
  ServerCertificate(this.pem, this.info);

  final String pem;
  final CertificateInfo info;
}

/// Successful pairing outcome.
class PairingResult {
  PairingResult({
    required this.server,
    required this.uniqueId,
    required this.deviceName,
    required this.pin,
  });

  final ServerCertificate server;
  final String uniqueId;
  final String deviceName;
  final String pin;
}
