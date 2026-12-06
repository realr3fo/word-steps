import 'package:flutter/material.dart';

import 'deck.dart';
import 'study_screen.dart';
import 'study_store.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    required this.settings,
    required this.busy,
    required this.permissionAllowed,
    required this.reminderError,
    required this.onChanged,
    required this.level,
    required this.onLevelChanged,
    required this.version,
    required this.appearance,
    required this.onAppearanceChanged,
    this.language = StudyLanguage.swedish,
    this.onLanguageChanged,
    super.key,
  });

  final ReminderSettings settings;
  final bool busy;
  final bool permissionAllowed;
  final bool reminderError;
  final ValueChanged<ReminderSettings> onChanged;
  final StudyLevel level;
  final ValueChanged<StudyLevel> onLevelChanged;
  final String? version;
  final StudyAppearance appearance;
  final ValueChanged<StudyAppearance> onAppearanceChanged;
  final StudyLanguage language;
  final ValueChanged<StudyLanguage>? onLanguageChanged;

  @override
  Widget build(BuildContext context) {
    final time = TimeOfDay(hour: settings.hour, minute: settings.minute);
    return StudyPage(
      children: [
        const SizedBox(height: 8),
        Text('Study language', style: Theme.of(context).textTheme.titleMedium),
        DropdownButton<StudyLanguage>(
          value: language,
          isExpanded: true,
          items: [
            for (final option in StudyLanguage.values)
              DropdownMenuItem(value: option, child: Text(option.label)),
          ],
          onChanged: busy || onLanguageChanged == null
              ? null
              : (value) {
                  if (value != null && value != language) {
                    onLanguageChanged?.call(value);
                  }
                },
        ),
        const Divider(height: 28),
        if (language == StudyLanguage.swedish) ...[
          Text(
            'Vocabulary level',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          DropdownButton<StudyLevel>(
            value: level,
            isExpanded: true,
            items: [
              for (final option in StudyLevel.values)
                DropdownMenuItem(
                  value: option,
                  child: Text(
                    option == StudyLevel.advanced
                        ? 'Advanced · Gymnasial nivå 3'
                        : option.label,
                  ),
                ),
            ],
            onChanged: busy
                ? null
                : (value) {
                    if (value != null && value != level) onLevelChanged(value);
                  },
          ),
          const Divider(height: 28),
        ],
        Text('Appearance', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        SegmentedButton<StudyAppearance>(
          segments: [
            for (final option in StudyAppearance.values)
              ButtonSegment(value: option, label: Text(option.label)),
          ],
          selected: {appearance},
          showSelectedIcon: false,
          onSelectionChanged: busy
              ? null
              : (selection) => onAppearanceChanged(selection.single),
        ),
        const Divider(height: 28),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Daily reminder'),
          subtitle: const Text('Get a reminder when five new words are ready.'),
          value: settings.enabled,
          onChanged: busy
              ? null
              : (enabled) => onChanged(
                  ReminderSettings(
                    enabled: enabled,
                    hour: time.hour,
                    minute: time.minute,
                  ),
                ),
        ),
        const Divider(height: 28),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.schedule_outlined),
          title: const Text('Reminder time'),
          subtitle: Text(time.format(context)),
          trailing: const Icon(Icons.chevron_right),
          onTap: busy
              ? null
              : () async {
                  final selected = await showTimePicker(
                    context: context,
                    initialTime: time,
                  );
                  if (selected == null || !context.mounted) return;
                  onChanged(
                    ReminderSettings(
                      enabled: settings.enabled,
                      hour: selected.hour,
                      minute: selected.minute,
                    ),
                  );
                },
        ),
        if (settings.enabled && (!permissionAllowed || reminderError)) ...[
          const SizedBox(height: 14),
          Text(
            reminderError
                ? 'Could not update reminders. Try reopening the app.'
                : 'Allow notifications in device settings to receive reminders.',
          ),
        ],
        if (version != null) ...[
          const Divider(height: 32),
          Text(
            'Version $version',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}
