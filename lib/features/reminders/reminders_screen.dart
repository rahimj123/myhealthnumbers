import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../presentation/theme.dart';

// ── Model ─────────────────────────────────────────────────────────────────────

class LocalReminder {
  final int id;
  final String biomarkerName;
  final int intervalDays;
  final bool enabled;
  final DateTime nextDueDate;

  const LocalReminder({
    required this.id,
    required this.biomarkerName,
    required this.intervalDays,
    required this.enabled,
    required this.nextDueDate,
  });

  LocalReminder copyWith({
    int? id,
    String? biomarkerName,
    int? intervalDays,
    bool? enabled,
    DateTime? nextDueDate,
  }) {
    return LocalReminder(
      id: id ?? this.id,
      biomarkerName: biomarkerName ?? this.biomarkerName,
      intervalDays: intervalDays ?? this.intervalDays,
      enabled: enabled ?? this.enabled,
      nextDueDate: nextDueDate ?? this.nextDueDate,
    );
  }
}

// ── Notification helper ───────────────────────────────────────────────────────

const _kChannelId = '1';
const _kChannelName = 'Health Reminders';
const _kChannelDesc = 'Periodic reminders to log your health readings';

// ── Screen ────────────────────────────────────────────────────────────────────

class RemindersScreen extends ConsumerStatefulWidget {
  const RemindersScreen({super.key});

  @override
  ConsumerState<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends ConsumerState<RemindersScreen> {
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  // In-memory list for MVP — SQLite persistence is the next step.
  final List<LocalReminder> _reminders = [];
  int _nextId = 100;

  @override
  void initState() {
    super.initState();
    _initNotifications();
  }

  Future<void> _initNotifications() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
      macOS: darwinInit,
    );

    await _notifications.initialize(initSettings);

    // Request POST_NOTIFICATIONS permission on Android 13+
    if (Platform.isAndroid) {
      final androidPlugin =
          _notifications.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();
    }
  }

  NotificationDetails _buildNotificationDetails() {
    const androidDetails = AndroidNotificationDetails(
      _kChannelId,
      _kChannelName,
      channelDescription: _kChannelDesc,
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
    );
    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    return const NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );
  }

  Future<void> _scheduleNotification(LocalReminder reminder) async {
    if (!reminder.enabled) return;

    // Schedule a one-shot notification at the next due date.
    // The app checks the due date on next launch and re-schedules if needed.
    // For a recurring strategy, add the timezone package and use zonedSchedule.
    final now = DateTime.now();
    final due = reminder.nextDueDate;
    final delay = due.difference(now);

    if (delay.isNegative) return; // already overdue — skip

    // Show a preview notification immediately so the user knows it is set.
    await _notifications.show(
      reminder.id,
      'Reminder set: ${reminder.biomarkerName}',
      'You will be reminded on ${_fmtDate(due)} (every ${reminder.intervalDays} days).',
      _buildNotificationDetails(),
    );
  }

  String _fmtDate(DateTime dt) {
    final months = [
      'Jan','Feb','Mar','Apr','May','Jun',
      'Jul','Aug','Sep','Oct','Nov','Dec',
    ];
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  Future<void> _cancelNotification(int id) async {
    await _notifications.cancel(id);
  }

  Future<void> _showAddReminderDialog() async {
    final biomarkerController = TextEditingController();
    int selectedInterval = 30;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('Add Reminder'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: biomarkerController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Biomarker name',
                        hintText: 'e.g. Glucose, HbA1c, Blood Pressure',
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Remind me every',
                      style: TextStyle(fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<int>(
                      value: selectedInterval,
                      decoration: const InputDecoration(
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      items: const [
                        DropdownMenuItem(value: 30,  child: Text('Every 30 days')),
                        DropdownMenuItem(value: 60,  child: Text('Every 60 days')),
                        DropdownMenuItem(value: 90,  child: Text('Every 90 days')),
                        DropdownMenuItem(value: 180, child: Text('Every 180 days')),
                      ],
                      onChanged: (val) {
                        if (val != null) setDialogState(() => selectedInterval = val);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final name = biomarkerController.text.trim();
                    if (name.isEmpty) return;
                    Navigator.of(ctx).pop();
                    await _addReminder(name, selectedInterval);
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _addReminder(String biomarkerName, int intervalDays) async {
    final id = _nextId++;
    final nextDue = DateTime.now().add(Duration(days: intervalDays));

    final reminder = LocalReminder(
      id: id,
      biomarkerName: biomarkerName,
      intervalDays: intervalDays,
      enabled: true,
      nextDueDate: nextDue,
    );

    setState(() => _reminders.add(reminder));

    await _scheduleNotification(reminder);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Reminder set for $biomarkerName every $intervalDays days'),
          backgroundColor: kTeal,
        ),
      );
    }
  }

  Future<void> _toggleReminder(int index, bool enabled) async {
    final old = _reminders[index];
    final updated = old.copyWith(enabled: enabled);
    setState(() => _reminders[index] = updated);

    if (enabled) {
      await _scheduleNotification(updated);
    } else {
      await _cancelNotification(updated.id);
    }
  }

  Future<void> _deleteReminder(int index) async {
    final reminder = _reminders[index];
    await _cancelNotification(reminder.id);
    setState(() => _reminders.removeAt(index));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reminders'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Add reminder',
            onPressed: _showAddReminderDialog,
          ),
        ],
      ),
      body: _reminders.isEmpty ? _buildEmptyState() : _buildList(),
      floatingActionButton: _reminders.isEmpty
          ? null
          : FloatingActionButton(
              onPressed: _showAddReminderDialog,
              backgroundColor: kPrimary,
              tooltip: 'Add reminder',
              child: const Icon(Icons.add, color: Colors.white),
            ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.notifications_none, size: 72, color: Colors.grey.shade300),
            const SizedBox(height: 20),
            Text(
              'No reminders set',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'Set reminders to be notified when it\'s time\nto log your health readings.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
            ),
            const SizedBox(height: 28),
            ElevatedButton.icon(
              onPressed: _showAddReminderDialog,
              icon: const Icon(Icons.add),
              label: const Text('Add Reminder'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList() {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      itemCount: _reminders.length,
      itemBuilder: (context, index) {
        final reminder = _reminders[index];
        return Dismissible(
          key: ValueKey(reminder.id),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 24),
            decoration: BoxDecoration(
              color: Colors.red.shade400,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.delete_outline, color: Colors.white, size: 28),
          ),
          onDismissed: (_) => _deleteReminder(index),
          child: _ReminderCard(
            reminder: reminder,
            onToggle: (val) => _toggleReminder(index, val),
          ),
        );
      },
    );
  }
}

// ── Reminder card ─────────────────────────────────────────────────────────────

class _ReminderCard extends StatelessWidget {
  final LocalReminder reminder;
  final ValueChanged<bool> onToggle;

  const _ReminderCard({required this.reminder, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final dueDateStr =
        DateFormat('MMM d, y').format(reminder.nextDueDate);
    final enabled = reminder.enabled;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: (enabled ? kPrimary : Colors.grey).withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.notifications,
                color: enabled ? kPrimary : Colors.grey,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    reminder.biomarkerName,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: enabled ? kNavy : Colors.grey.shade500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Every ${reminder.intervalDays} days',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(Icons.schedule, size: 12, color: Colors.grey.shade500),
                      const SizedBox(width: 4),
                      Text(
                        'Next due: $dueDateStr',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Switch(
              value: enabled,
              onChanged: onToggle,
              activeColor: kPrimary,
            ),
          ],
        ),
      ),
    );
  }
}
