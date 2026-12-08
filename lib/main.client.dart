/// The entrypoint for the **client** app.
///
/// This file is compiled to javascript and executed on the client when loading the page.
library;

// Client-specific Jaspr import.
import 'package:jaspr/client.dart';
// Imports the [App] component.
import 'app.dart';
import 'core/data/app_prefs_sync.dart';
import 'core/presentation/flutter_host.dart';
import 'features/main/presentation/widgets/web_dialog_helper.dart';
import 'core/presentation/theme_controller.dart';
import 'features/auth/logic/auth_actions.dart';
import 'features/auth/logic/sign_up_store.dart';

void main() {
  EdumaThemeController.applySavedTheme();
  WebDialogHelper.installViewportMetrics();
  // Attaches the [App] component to the <body> of the page.
  runApp(App());
  // Boot the shared Flutter app (Canvas / Notes / AI chat) in idle time once
  // signed in, and sync user preferences + any staged sign-up profile photo.
  AuthActions.restoreSession().then((session) {
    if (session != null) {
      FlutterHost.scheduleWarmUp();
      AppPrefsSync.instance.pullRemote().ignore();
      SignUpStore.flushPendingPhoto(email: session.email).ignore();
    }
  }).ignore();
}
