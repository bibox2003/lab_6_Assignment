import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'firebase_options.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint('Background message received: ${message.messageId}');
  debugPrint('Background title: ${message.notification?.title}');
  debugPrint('Background body: ${message.notification?.body}');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  runApp(const NotifyBridgeLabApp());
}

class NotifyBridgeLabApp extends StatelessWidget {
  const NotifyBridgeLabApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NotifyBridge Lab',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const NotificationHomePage(),
    );
  }
}

class NotificationItem {
  final String title;
  final String body;
  final DateTime time;

  NotificationItem({
    required this.title,
    required this.body,
    required this.time,
  });
}

class NotificationHomePage extends StatefulWidget {
  const NotificationHomePage({super.key});

  @override
  State<NotificationHomePage> createState() => _NotificationHomePageState();
}

class _NotificationHomePageState extends State<NotificationHomePage> {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  String _token = 'Fetching token...';
  String _permissionStatus = 'Checking permission...';
  final List<NotificationItem> _messages = [];

  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _messageOpenedSubscription;

  @override
  void initState() {
    super.initState();
    _initializeMessaging();
  }

  Future<void> _initializeMessaging() async {
    await _requestPermission();
    await _getToken();
    _listenToForegroundMessages();
    _listenToNotificationTap();
    await _checkInitialMessage();
  }

  Future<void> _requestPermission() async {
    NotificationSettings settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
      announcement: false,
      carPlay: false,
      criticalAlert: false,
    );

    setState(() {
      _permissionStatus = settings.authorizationStatus.toString();
    });
  }

  Future<void> _getToken() async {
    try {
      final token = await _messaging.getToken();
      setState(() {
        _token = token ?? 'No token received';
      });

      debugPrint('FCM Token: $token');

      _messaging.onTokenRefresh.listen((newToken) {
        setState(() {
          _token = newToken;
        });
        debugPrint('Refreshed FCM Token: $newToken');
      });
    } catch (e) {
      setState(() {
        _token = 'Error fetching token: $e';
      });
    }
  }

  void _listenToForegroundMessages() {
    _foregroundSubscription = FirebaseMessaging.onMessage.listen((
      RemoteMessage message,
    ) {
      final title = message.notification?.title ?? 'No Title';
      final body = message.notification?.body ?? 'No Body';

      setState(() {
        _messages.insert(
          0,
          NotificationItem(title: title, body: body, time: DateTime.now()),
        );
      });

      _showPopup(title, body);
    });
  }

  void _listenToNotificationTap() {
    _messageOpenedSubscription = FirebaseMessaging.onMessageOpenedApp.listen((
      RemoteMessage message,
    ) {
      final title = message.notification?.title ?? 'Opened Notification';
      final body = message.notification?.body ?? 'No Body';

      setState(() {
        _messages.insert(
          0,
          NotificationItem(
            title: '$title (Tapped)',
            body: body,
            time: DateTime.now(),
          ),
        );
      });
    });
  }

  Future<void> _checkInitialMessage() async {
    final initialMessage = await _messaging.getInitialMessage();

    if (initialMessage != null) {
      final title =
          initialMessage.notification?.title ?? 'Initial Notification';
      final body = initialMessage.notification?.body ?? 'No Body';

      setState(() {
        _messages.insert(
          0,
          NotificationItem(
            title: '$title (App Opened)',
            body: body,
            time: DateTime.now(),
          ),
        );
      });
    }
  }

  void _showPopup(String title, String body) {
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New Notification'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(body),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _copyToken() async {
    await Clipboard.setData(ClipboardData(text: _token));
    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Token copied')));
  }

  String _formatTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    final second = time.second.toString().padLeft(2, '0');
    return '$hour:$minute:$second';
  }

  @override
  void dispose() {
    _foregroundSubscription?.cancel();
    _messageOpenedSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('NotifyBridge Lab'), centerTitle: true),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Permission Status',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(_permissionStatus),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Device FCM Token',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      _token,
                      style: const TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _copyToken,
                          icon: const Icon(Icons.copy),
                          label: const Text('Copy Token'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _getToken,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Refresh Token'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Received Messages',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: _messages.isEmpty
                            ? const Center(
                                child: Text(
                                  'No notifications received yet.',
                                  textAlign: TextAlign.center,
                                ),
                              )
                            : ListView.separated(
                                itemCount: _messages.length,
                                separatorBuilder: (_, __) => const Divider(),
                                itemBuilder: (context, index) {
                                  final item = _messages[index];
                                  return ListTile(
                                    leading: const Icon(
                                      Icons.notifications_active,
                                    ),
                                    title: Text(item.title),
                                    subtitle: Text(item.body),
                                    trailing: Text(
                                      _formatTime(item.time),
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
