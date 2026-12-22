import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:webview_flutter/webview_flutter.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Color(0xFFFFF6EC),
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: Color(0xFFFFF6EC),
    systemNavigationBarIconBrightness: Brightness.dark,
  ));
  runApp(const LoveAmayaApp());
}

class LoveAmayaApp extends StatelessWidget {
  const LoveAmayaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Love Amaya',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF5B3FD6),
        scaffoldBackgroundColor: const Color(0xFFFFF6EC),
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final WebViewController _controller;
  final FlutterTts _tts = FlutterTts();
  final FlutterLocalNotificationsPlugin _fln = FlutterLocalNotificationsPlugin();

  AndroidNotificationDetails _adhanDetails({int? timeout}) =>
      AndroidNotificationDetails(
        'adhan_v1',
        'Adhan',
        channelDescription: 'Plays the adhan at each prayer time',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        sound: const RawResourceAndroidNotificationSound('adhan'),
        audioAttributesUsage: AudioAttributesUsage.alarm,
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,
        icon: '@mipmap/ic_launcher',
        timeoutAfter: timeout,
      );

  AndroidNotificationDetails _adhkarDetails({int? timeout}) =>
      AndroidNotificationDetails(
        'adhkar_v2',
        'Adhkar reminders',
        channelDescription: 'Morning and evening adhkar reminders',
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        sound: const RawResourceAndroidNotificationSound('adhkar'),
        icon: '@mipmap/ic_launcher',
        timeoutAfter: timeout,
      );

  AndroidNotificationDetails _planDetails() => const AndroidNotificationDetails(
        'plan_v1',
        'Plan reminders',
        channelDescription: 'Quiet reminders to write a plan',
        importance: Importance.low,
        priority: Priority.low,
        playSound: false,
        enableVibration: false,
        icon: '@mipmap/ic_launcher',
        timeoutAfter: 3600000,
      );

  void _tappedPlan() {
    try {
      _controller.runJavaScript('window.notifTap && window.notifTap()');
    } catch (_) {}
  }

  Future<void> _initNotif() async {
    try {
      await _fln.initialize(
        const InitializationSettings(
            android: AndroidInitializationSettings('@mipmap/ic_launcher')),
        onDidReceiveNotificationResponse: (r) {
          if (r.payload == 'plan') _tappedPlan();
        },
      );
      final a = _fln.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await a?.createNotificationChannel(const AndroidNotificationChannel(
        'adhan_v1',
        'Adhan',
        description: 'Plays the adhan at each prayer time',
        importance: Importance.max,
        playSound: true,
        sound: RawResourceAndroidNotificationSound('adhan'),
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ));
      await a?.createNotificationChannel(const AndroidNotificationChannel(
        'adhkar_v2',
        'Adhkar reminders',
        description: 'Morning and evening adhkar reminders',
        importance: Importance.high,
        playSound: true,
        sound: RawResourceAndroidNotificationSound('adhkar'),
      ));
      await a?.createNotificationChannel(const AndroidNotificationChannel(
        'plan_v1',
        'Plan reminders',
        description: 'Quiet reminders to write a plan',
        importance: Importance.low,
        playSound: false,
        enableVibration: false,
      ));
    } catch (_) {}
  }

  Future<void> _onNotif(String message) async {
    try {
      final data = jsonDecode(message) as Map<String, dynamic>;
      final a = _fln.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final c = data['c'];
      if (c == 'perm') {
        final ok = await a?.requestNotificationsPermission();
        _controller.runJavaScript(
            'window.notifPerm && window.notifPerm(${ok == true})');
      } else if (c == 'test') {
        final isAdhkar = data['kind'] == 'adhkar';
        final testId = isAdhkar ? 9998 : 9999;
        await _fln.show(
          testId,
          (data['title'] as String?) ?? 'Test adhan',
          (data['body'] as String?) ?? 'This is how the adhan will sound.',
          NotificationDetails(
              android: isAdhkar
                  ? _adhkarDetails(timeout: 15000)
                  : _adhanDetails(timeout: 15000)),
        );
        // Remove the test notification (and stop its sound) after 15 seconds.
        Future.delayed(const Duration(seconds: 15), () {
          _fln.cancel(testId);
        });
      } else if (c == 'testlater') {
        // Works like a real prayer time: scheduled one minute from now.
        final when = tz.TZDateTime.fromMillisecondsSinceEpoch(
            tz.UTC, DateTime.now().millisecondsSinceEpoch + 60000);
        await _fln.zonedSchedule(
          9997,
          (data['title'] as String?) ?? 'Test adhan',
          (data['body'] as String?) ?? 'Scheduled test.',
          when,
          NotificationDetails(android: _adhanDetails(timeout: 15000)),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      } else if (c == 'schedule') {
        await _fln.cancelAll();
        final items = data['items'] as List;
        for (final raw in items) {
          final it = raw as Map<String, dynamic>;
          final isAdhan = it['kind'] == 'adhan';
          final isPlan = it['kind'] == 'plan';
          final when = tz.TZDateTime.fromMillisecondsSinceEpoch(
              tz.UTC, (it['ts'] as num).toInt());
          await _fln.zonedSchedule(
            (it['id'] as num).toInt(),
            it['title'] as String,
            it['body'] as String,
            when,
            NotificationDetails(
                android: isPlan
                    ? _planDetails()
                    : isAdhan
                        ? _adhanDetails(timeout: 300000)
                        : _adhkarDetails(timeout: 1800000)),
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
            payload: isPlan ? 'plan' : null,
          );
        }
      }
    } catch (_) {}
  }

  Future<void> _initTts() async {
    try {
      await _tts.setLanguage('en-GB');
      await _tts.setSpeechRate(0.42);
      await _tts.setPitch(0.95);
      await _tts.setVolume(1.0);
      _tts.setCompletionHandler(_ttsDone);
      _tts.setCancelHandler(_ttsDone);
      _tts.setErrorHandler((msg) => _ttsDone());
    } catch (_) {}
  }

  void _ttsDone() {
    _controller.runJavaScript('window.ttsDone && window.ttsDone()');
  }

  Future<void> _onTts(String message) async {
    try {
      final data = jsonDecode(message) as Map<String, dynamic>;
      if (data['c'] == 'speak') {
        await _tts.speak(data['t'] as String);
      } else if (data['c'] == 'stop') {
        await _tts.stop();
      }
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    _initTts();
    _initNotif();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFFFFF6EC))
      ..addJavaScriptChannel('Tts',
          onMessageReceived: (m) => _onTts(m.message))
      ..addJavaScriptChannel('Notif',
          onMessageReceived: (m) => _onNotif(m.message))
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) async {
            try {
              final d = await _fln.getNotificationAppLaunchDetails();
              if (d?.didNotificationLaunchApp == true &&
                  d?.notificationResponse?.payload == 'plan') {
                _tappedPlan();
              }
            } catch (_) {}
          },
          onNavigationRequest: (request) {
            final url = request.url;
            // Links such as WhatsApp or a website open outside the app.
            if (url.startsWith('http://') ||
                url.startsWith('https://') ||
                url.startsWith('mailto:') ||
                url.startsWith('tel:')) {
              launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadFlutterAsset('assets/www/index.html');
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        // Ask the app to go back one step (tool -> Home, tab -> Home).
        // If it is already on Home, close the app as usual.
        var handled = false;
        try {
          final r = await _controller.runJavaScriptReturningResult(
              'window.appBack ? window.appBack() : false');
          handled = r.toString() == 'true';
        } catch (_) {}
        if (!handled) {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: WebViewWidget(controller: _controller),
        ),
      ),
    );
  }
}
