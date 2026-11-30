import 'package:material_ui/material_ui.dart';
import 'package:myportofolio_mobile/models/achievement.dart';
import 'package:myportofolio_mobile/screens/achievement_form.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:myportofolio_mobile/widgets/api_error.dart';
import 'package:myportofolio_mobile/widgets/auth_guard.dart';
import 'package:provider/provider.dart';

/// Shows every field of one achievement, with edit and delete actions.
/// Pops with `true` when the entry was changed or deleted.
class AchievementDetailScreen extends StatelessWidget {
  const AchievementDetailScreen({required this.achievement, super.key});

  final Achievement achievement;

  Future<void> _edit(BuildContext context) async {
    if (!await ensureLoggedIn(context) || !context.mounted) return;
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => AchievementFormPage(initial: achievement),
      ),
    );
    if (changed == true && context.mounted) Navigator.pop(context, true);
  }

  Future<void> _delete(BuildContext context) async {
    if (!await ensureLoggedIn(context) || !context.mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this achievement?'),
        content: Text(achievement.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<ApiClient>().deleteAchievement(
        achievement.id!,
        token: context.read<AuthState>().token!,
      );
      showMessage(messenger, 'Achievement deleted.');
      if (context.mounted) Navigator.pop(context, true);
    } on ApiException catch (error) {
      if (context.mounted) await handleApiError(context, error);
    } on Exception {
      showMessage(messenger, 'Could not reach the server.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Achievement Detail'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit),
            onPressed: () => _edit(context),
          ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete),
            onPressed: () => _delete(context),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              achievement.title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text('Event: ${achievement.event}'),
            Text('Category: ${achievement.categoryDisplay}'),
            Text('Year: ${achievement.year}'),
            Text('Stars: ${achievement.starCount}'),
            const SizedBox(height: 16),
            Text(achievement.description),
          ],
        ),
      ),
    );
  }
}
