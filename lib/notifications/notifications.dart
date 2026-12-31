import 'firebase_push_gateway.dart';
import 'push_controller.dart';

export 'notification_settings_screen.dart';

final pushNotifications = PushController(FirebasePushGateway());
