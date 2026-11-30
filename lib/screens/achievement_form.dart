import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myportofolio_mobile/models/achievement.dart';
import 'package:myportofolio_mobile/screens/achievement_list_screen.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:myportofolio_mobile/widgets/api_error.dart';
import 'package:myportofolio_mobile/widgets/auth_guard.dart';
import 'package:myportofolio_mobile/widgets/left_drawer.dart';
import 'package:provider/provider.dart';

/// Form that adds an achievement, or edits [initial], through the API.
///
/// The fields and rules mirror the `Achievement` model of my Django portfolio:
/// title and event (text, at most 255 characters), category (academic or
/// non-academic), description (text) and year (whole number, 1900 to 2100).
class AchievementFormPage extends StatefulWidget {
  const AchievementFormPage({
    this.initial,
    this.openedFromList = false,
    super.key,
  });

  /// The entry being edited, or null when adding a new one.
  final Achievement? initial;

  /// True when the list screen is directly underneath this page.
  final bool openedFromList;

  @override
  State<AchievementFormPage> createState() => _AchievementFormPageState();
}

class _AchievementFormPageState extends State<AchievementFormPage> {
  // Rules taken from the Django model and serializer.
  static const int _maxTextLength = 255;
  static const int _minYear = 1900;
  static const int _maxYear = 2100;

  // Gives access to the form's state (validate, reset).
  final _formKey = GlobalKey<FormState>();

  // Values typed by the user, updated on every change.
  late String _title = widget.initial?.title ?? "";
  late String _event = widget.initial?.event ?? "";
  late String _category = widget.initial?.category ?? "academic";
  late String _description = widget.initial?.description ?? "";
  late String _year = widget.initial?.year.toString() ?? "";

  bool _isSubmitting = false;

  bool get _isEditing => widget.initial != null;

  // Stored value -> label shown to the user.
  final Map<String, String> _categories = {
    'academic': 'Academic',
    'non-academic': 'Non-Academic',
  };

  /// Shared rule for the text fields: required (not only spaces), at most 255
  /// characters, and no HTML tags (the Django form strips them with strip_tags).
  String? _validateText(String? value, String label) {
    final text = value?.trim() ?? "";
    if (text.isEmpty) {
      return "Enter the $label.";
    }
    if (text.length > _maxTextLength) {
      return "The $label must be at most $_maxTextLength characters.";
    }
    if (text.contains('<') || text.contains('>')) {
      return "The $label must not contain HTML tags.";
    }
    return null;
  }

  String? _validateYear(String? value) {
    final text = value?.trim() ?? "";
    if (text.isEmpty) {
      return "Enter the year.";
    }
    final year = int.tryParse(text);
    if (year == null) {
      return "The year must be a whole number.";
    }
    if (year < _minYear || year > _maxYear) {
      return "The year must be between $_minYear and $_maxYear.";
    }
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    // Protected action: ask for a login first when the user has none.
    if (!await ensureLoggedIn(context) || !mounted) return;

    final api = context.read<ApiClient>();
    final token = context.read<AuthState>().token!;
    final messenger = ScaffoldMessenger.of(context);
    final achievement = Achievement(
      title: _title.trim(),
      event: _event.trim(),
      category: _category,
      description: _description.trim(),
      year: int.parse(_year.trim()),
    );

    setState(() {
      _isSubmitting = true;
    });

    try {
      final saved = _isEditing
          ? await api.updateAchievement(
              widget.initial!.id!,
              achievement,
              token: token,
            )
          : await api.createAchievement(achievement, token: token);
      if (!mounted) return;
      if (_isEditing) {
        showMessage(messenger, 'Achievement updated.');
        Navigator.pop(context, true);
      } else {
        await _showCreated(saved);
      }
    } on ApiException catch (error) {
      if (mounted) await handleApiError(context, error);
    } on Exception {
      showMessage(messenger, 'Could not reach the server.');
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  /// Confirms the entry the server created (HTTP 201).
  Future<void> _showCreated(Achievement saved) async {
    final viewList = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Achievement added successfully!'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Title: ${saved.title}'),
              Text('Event: ${saved.event}'),
              Text('Category: ${saved.categoryDisplay}'),
              Text('Description: ${saved.description}'),
              Text('Year: ${saved.year}'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Add another'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('View list'),
          ),
        ],
      ),
    );
    if (!mounted) return;

    if (viewList != true) {
      _resetForm();
    } else if (widget.openedFromList) {
      Navigator.pop(context, true);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const AchievementListScreen()),
      );
    }
  }

  /// Clears the fields and the values stored from them.
  void _resetForm() {
    _formKey.currentState!.reset();
    setState(() {
      _title = "";
      _event = "";
      _category = "academic";
      _description = "";
      _year = "";
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Center(
          child: Text(_isEditing ? 'Edit Achievement' : 'Add Achievement Form'),
        ),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      // Editing shows a Back button instead of the drawer.
      drawer: _isEditing ? null : const LeftDrawer(),
      body: Form(
        key: _formKey,
        // Show the error next to a field as soon as the user has touched it.
        autovalidateMode: AutovalidateMode.onUserInteraction,
        // Scrolls, so every field and the Save button stay reachable on a
        // narrow screen or when the keyboard takes up space.
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          // Extra room at the bottom so Save can be scrolled above the
          // SnackBar that the action card shows when it opens this page.
          padding: const EdgeInsets.only(bottom: 80.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // === Title ===
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: TextFormField(
                  initialValue: _title,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    hintText: "Gold Medalist of Math Competition",
                    labelText: "Title",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(5.0),
                    ),
                  ),
                  onChanged: (String? value) {
                    setState(() {
                      _title = value!;
                    });
                  },
                  validator: (String? value) => _validateText(value, "title"),
                ),
              ),

              // === Event ===
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: TextFormField(
                  initialValue: _event,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    hintText: "ONSB 2025",
                    labelText: "Event",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(5.0),
                    ),
                  ),
                  onChanged: (String? value) {
                    setState(() {
                      _event = value!;
                    });
                  },
                  validator: (String? value) => _validateText(value, "event"),
                ),
              ),

              // === Category ===
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: "Category",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(5.0),
                    ),
                  ),
                  initialValue: _category,
                  items: _categories.entries
                      .map(
                        (entry) => DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                      )
                      .toList(),
                  onChanged: (String? newValue) {
                    setState(() {
                      _category = newValue!;
                    });
                  },
                ),
              ),

              // === Description ===
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: TextFormField(
                  initialValue: _description,
                  maxLines: 5,
                  keyboardType: TextInputType.multiline,
                  decoration: InputDecoration(
                    hintText: "Describe what you achieved",
                    labelText: "Description",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(5.0),
                    ),
                  ),
                  onChanged: (String? value) {
                    setState(() {
                      _description = value!;
                    });
                  },
                  validator: (String? value) =>
                      _validateText(value, "description"),
                ),
              ),

              // === Year ===
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: TextFormField(
                  initialValue: _year,
                  // The number keyboard and digitsOnly help the user, but only
                  // the validator guarantees a valid range.
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    hintText: "2025",
                    labelText: "Year",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(5.0),
                    ),
                  ),
                  onChanged: (String? value) {
                    setState(() {
                      _year = value!;
                    });
                  },
                  validator: _validateYear,
                ),
              ),

              // === Save Button ===
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ButtonStyle(
                      backgroundColor: WidgetStateProperty.all(Colors.indigo),
                    ),
                    onPressed: _isSubmitting ? null : _submit,
                    child: const Text(
                      "Save",
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
