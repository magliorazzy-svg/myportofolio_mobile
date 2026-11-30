import 'package:material_ui/material_ui.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:myportofolio_mobile/widgets/auth_guard.dart';
import 'package:provider/provider.dart';

/// Replaces the current SnackBar with [message].
void showMessage(ScaffoldMessengerState messenger, String message) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Tells the user why a write request failed.
///
/// On 401 the token is no longer valid, so the session is cleared and the login
/// screen is opened again. The raw response body is never shown.
Future<void> handleApiError(BuildContext context, ApiException error) async {
  final messenger = ScaffoldMessenger.of(context);

  if (error.statusCode == 401) {
    await context.read<AuthState>().logout();
    showMessage(messenger, 'Your session expired. Please log in again.');
    if (!context.mounted) return;
    await ensureLoggedIn(context);
    return;
  }

  final message = switch (error.statusCode) {
    400 => 'The server rejected the data (HTTP 400). Check the fields.',
    403 => 'Your account is not allowed to do this (HTTP 403).',
    404 => 'This entry no longer exists (HTTP 404).',
    _ => 'The request failed (HTTP ${error.statusCode}).',
  };
  showMessage(messenger, message);
}
