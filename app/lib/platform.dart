import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'model.dart';

class Pbkdf2Hasher implements PasswordHasher {
  const Pbkdf2Hasher({this.nativeAndroid = false});
  final bool nativeAndroid;
  static const _rounds = 600000;
  static const _channel = MethodChannel(
    'edu.course.personal_assistant/password',
  );

  Future<List<int>> _derive(String input, List<int> salt) async {
    if (nativeAndroid && defaultTargetPlatform == TargetPlatform.android) {
      final bytes = await _channel.invokeMethod<Uint8List>('derive', {
        'password': input,
        'salt': Uint8List.fromList(salt),
      });
      if (bytes == null || bytes.length != 32) {
        throw const RuleException('Could not protect this credential.');
      }
      return bytes;
    }
    return _deriveInDart(input, salt);
  }

  static Future<List<int>> _deriveInDart(String input, List<int> salt) =>
      Isolate.run(() async {
        final algorithm = Pbkdf2(
          macAlgorithm: Hmac.sha256(),
          iterations: _rounds,
          bits: 256,
        );
        final key = await algorithm.deriveKeyFromPassword(
          password: input,
          nonce: salt,
        );
        return key.extractBytes();
      });

  @override
  Future<String> hash(String password) async {
    final random = Random.secure();
    final salt = List<int>.generate(16, (_) => random.nextInt(256));
    final digest = await _derive(password, salt);
    return 'pbkdf2-sha256-v1:${base64Encode(salt)}:${base64Encode(digest)}';
  }

  @override
  Future<bool> matches(String password, String stored) async {
    final parts = stored.split(':');
    if (parts.length != 3 || parts[0] != 'pbkdf2-sha256-v1') return false;
    try {
      final salt = base64Decode(parts[1]);
      final expected = base64Decode(parts[2]);
      if (salt.length != 16 || expected.length != 32) return false;
      final candidate = await _derive(password, salt);
      int diff = 0;
      for (var i = 0; i < expected.length; i++) {
        diff |= candidate[i] ^ expected[i];
      }
      return diff == 0;
    } on FormatException {
      return false;
    }
  }
}

class AndroidReminders implements ReminderGateway {
  AndroidReminders(this.plugin);
  final FlutterLocalNotificationsPlugin plugin;
  bool _ready = false;

  Future<void> _initialize() async {
    if (_ready) return;
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_reminder'),
      ),
    );
    _ready = true;
  }

  @override
  Future<ReminderState> apply(
    ReminderJob job, {
    required bool askPermission,
  }) async {
    await _initialize();
    await plugin.cancel(id: job.eventId);
    final at = job.at;
    if (at == null) return ReminderState.scheduled;
    if (!at.isAfter(DateTime.now())) return ReminderState.expired;

    final android = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return ReminderState.failed;
    var allowed = await android.areNotificationsEnabled() ?? false;
    if (!allowed && askPermission) {
      allowed = await android.requestNotificationsPermission() ?? false;
    }
    if (!allowed) return ReminderState.permissionRequired;
    // Inexact delivery avoids Android's separate exact-alarm permission.
    await plugin.zonedSchedule(
      id: job.eventId,
      scheduledDate: tz.TZDateTime.from(at, tz.UTC),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'event_reminders',
          'Event reminders',
          channelDescription: 'Reminders for events on this device',
          visibility: NotificationVisibility.private,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: 'Personal Assistant',
      body: 'An event is coming up. Open the app for details.',
    );
    return ReminderState.scheduled;
  }
}
