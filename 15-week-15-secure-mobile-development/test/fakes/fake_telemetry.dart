import 'package:week14_deployment_monitoring/core/telemetry/telemetry.dart';
import 'package:week14_deployment_monitoring/core/telemetry/telemetry_event.dart';

class RecordedError {
  RecordedError(this.error, this.reason, this.fatal);
  final Object error;
  final String? reason;
  final bool fatal;
}

class FakeTelemetry extends Telemetry {
  FakeTelemetry({this.isActive = true});

  @override
  final bool isActive;

  final events = <TelemetryEvent>[];
  final errors = <RecordedError>[];
  int crashes = 0;

  @override
  String get backendName => 'fake';

  @override
  Future<void> logEvent(TelemetryEvent event) async => events.add(event);

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    bool fatal = false,
  }) async => errors.add(RecordedError(error, reason, fatal));

  @override
  void testCrash() => crashes++;
}
