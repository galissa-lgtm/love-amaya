import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:url_launcher/url_launcher.dart';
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
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFFFFF6EC))
      ..addJavaScriptChannel('Tts',
          onMessageReceived: (m) => _onTts(m.message))
      ..setNavigationDelegate(
        NavigationDelegate(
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
