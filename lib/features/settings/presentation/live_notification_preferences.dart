import 'package:flutter/material.dart';

import '../../../core/live/notification_preferences.dart';

class LiveNotificationPreferences extends StatefulWidget {
  const LiveNotificationPreferences({
    super.key,
    required this.uid,
    required this.isGuidance,
  });
  final String uid;
  final bool isGuidance;

  @override
  State<LiveNotificationPreferences> createState() =>
      _LiveNotificationPreferencesState();
}

class _LiveNotificationPreferencesState
    extends State<LiveNotificationPreferences> {
  late final _stream = NotificationPreferencesRepository.instance.watch(
    widget.uid,
  );
  final _pending = <NotificationCategory>{};
  String? _error;

  Future<void> _set(NotificationCategory category, bool value) async {
    setState(() {
      _pending.add(category);
      _error = null;
    });
    try {
      await NotificationPreferencesRepository.instance.set(
        widget.uid,
        category,
        value,
      );
    } catch (error) {
      debugPrint('Could not save notification preference: $error');
      if (mounted) {
        setState(
          () => _error = 'Could not save this preference. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _pending.remove(category));
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<NotificationPreferences>(
    stream: _stream,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const ListTile(
          title: Text('Could not load notification preferences'),
          subtitle: Text('Check your connection and reopen settings.'),
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final p = snapshot.requireData;
      Widget toggle(
        String title,
        NotificationCategory category,
        bool value, {
        String? subtitle,
      }) => SwitchListTile(
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle),
        value: value,
        onChanged: _pending.contains(category)
            ? null
            : (value) => _set(category, value),
      );
      return Column(
        children: [
          if (_error != null)
            ListTile(
              title: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          toggle(
            'All notifications',
            NotificationCategory.all,
            p.all,
            subtitle:
                'Controls noncritical updates in the live notification screen.',
          ),
          toggle(
            'Email notifications',
            NotificationCategory.email,
            p.email,
            subtitle:
                'Preference saved, but automated notification emails '
                'are not connected yet. Sign-in codes are always sent.',
          ),
          toggle(
            'Message notifications',
            NotificationCategory.message,
            p.message,
          ),
          if (!widget.isGuidance) ...[
            toggle(
              'Announcement notifications',
              NotificationCategory.announcement,
              p.announcement,
            ),
            toggle(
              'Assessment notifications',
              NotificationCategory.assessment,
              p.assessment,
            ),
          ],
          SwitchListTile(
            title: const Text('Emergency Support notifications'),
            subtitle: const Text(
              'Emergency updates are treated as critical and remain visible. Noncritical emergency alerts are not available.',
            ),
            value: true,
            onChanged: null,
          ),
          const SwitchListTile(
            title: Text('Push notifications'),
            subtitle: Text(
              'Unavailable: browser and Android push delivery is not connected.',
            ),
            value: false,
            onChanged: null,
          ),
        ],
      );
    },
  );
}
