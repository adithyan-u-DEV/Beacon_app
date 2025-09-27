import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_animate/flutter_animate.dart';

// --- HELPER SERVICES (Merged into one file for simplicity) ---

class LocationService {
  Future<Position> getCurrentLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return Future.error('Location services are disabled.');
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return Future.error('Location permissions are denied');
    }
    if (permission == LocationPermission.deniedForever) return Future.error('Location permissions are permanently denied.');
    return await Geolocator.getCurrentPosition();
  }
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    const AndroidInitializationSettings settingsAndroid = AndroidInitializationSettings('@mipmap/ic_launcher');
    const InitializationSettings settings = InitializationSettings(android: settingsAndroid);
    await _plugin.initialize(settings);
  }

  Future<void> showNotification(String title, String body) async {
    const NotificationDetails details = NotificationDetails(
      android: AndroidNotificationDetails(
        'beacon_channel_id', 'Beacon Alerts',
        channelDescription: 'Channel for Beacon emergency alerts',
        importance: Importance.max, priority: Priority.high, showWhen: false,
      ),
    );
    await _plugin.show(0, title, body, details);
  }
}

// --- MAIN APP ---
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService().init();
  runApp(const BeaconApp());
}

class BeaconApp extends StatelessWidget {
  const BeaconApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Beacon',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0A0A0A),
        fontFamily: 'CourierPrime',
        useMaterial3: true,
      ),
      initialRoute: '/',
      routes: {
        '/': (context) => const SplashScreen(),
        '/home': (context) => const HomeScreen(),
      },
    );
  }
}

// --- SCREENS ---

// Screen 1: Splash Screen
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  _SplashScreenState createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Timer(const Duration(seconds: 4), () {
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/home');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            colors: [const Color(0xFF003B46), Colors.black],
            center: Alignment.center,
            radius: 1.0,
          ),
        ),
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset('assets/logo.png', width: 150),
                  const SizedBox(height: 12),
                  const Text('A Signal of Hope', style: TextStyle(fontSize: 20, color: Colors.cyanAccent)),
                ],
              ),
            ),
            Positioned(
              bottom: 40,
              left: 0,
              right: 0,
              child: Text(
                'Powered by Team : Water Beacons',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: Colors.grey[600]),
              ),
            ),
          ],
        ),
      ).animate().fadeIn(duration: 2000.ms),
    );
  }
}

// Screen 2: Home Screen (SOS Button)
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage("assets/map_background.png"),
            fit: BoxFit.cover,
            opacity: 0.2,
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              colors: [Colors.transparent, Colors.black.withOpacity(0.8)],
              radius: 1.2,
            ),
          ),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text("EMERGENCY SIGNAL", style: TextStyle(color: Colors.white70, fontSize: 18, letterSpacing: 2))
                    .animate().fadeIn(delay: 500.ms).slideY(begin: 0.5),
                const SizedBox(height: 30),
                GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    Navigator.push(context, MaterialPageRoute(builder: (context) => const DeviceListScreen()));
                  },
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) {
                      return Container(
                        width: 250,
                        height: 250,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.red.withOpacity(0.4 + _controller.value * 0.4),
                              blurRadius: 10 + _controller.value * 20,
                              spreadRadius: 5 + _controller.value * 15,
                            )
                          ],
                        ),
                        child: child,
                      );
                    },
                    child: Image.asset('assets/sos.png'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Screen 3: Device List Screen
class DeviceListScreen extends StatefulWidget {
  const DeviceListScreen({super.key});
  @override
  _DeviceListScreenState createState() => _DeviceListScreenState();
}

class _DeviceListScreenState extends State<DeviceListScreen> {
  List<ScanResult> _scanResults = [];
  bool _isScanning = false;

  @override
  void initState() {
    super.initState();
    _startScan();
  }

  @override
  void dispose() {
    FlutterBluePlus.stopScan();
    super.dispose();
  }

  void _startScan() {
    setState(() => _isScanning = true);
    FlutterBluePlus.scanResults.listen((results) {
      if (!mounted) return;
      setState(() {
        final distinctResults = <String, ScanResult>{};
        for (var r in results) {
          if (r.device.name.isNotEmpty) {
            distinctResults[r.device.id.toString()] = r;
          }
        }
        _scanResults = distinctResults.values.toList();
      });
    });
    FlutterBluePlus.startScan(timeout: const Duration(seconds: 15)).whenComplete(() {
      if (mounted) setState(() => _isScanning = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Available Devices'),
        backgroundColor: Colors.black,
        elevation: 0,
      ),
      body: Container(
        padding: const EdgeInsets.all(16.0),
        color: const Color(0xFF1E1E1E),
        child: Column(
          children: [
            if (_isScanning) const LinearProgressIndicator(color: Colors.cyanAccent),
            Expanded(
              child: _scanResults.isEmpty
                  ? Center(child: Text(
                      _isScanning ? "Scanning for nearby devices..." : "No devices found.\nMake sure the other phone's Bluetooth is on and discoverable.",
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 16),
                    ))
                  : ListView.builder(
                      itemCount: _scanResults.length,
                      itemBuilder: (context, index) {
                        final result = _scanResults[index];
                        return Card(
                          color: const Color(0xFF2A2A2A),
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          child: ListTile(
                            leading: const Icon(Icons.phone_android_rounded, color: Colors.cyanAccent),
                            title: Text(result.device.name.toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            subtitle: Text(result.device.id.toString(), style: const TextStyle(color: Colors.white54)),
                            onTap: () {
                              HapticFeedback.lightImpact();
                              Navigator.push(context, MaterialPageRoute(builder: (context) => ConnectScreen(device: result.device)));
                            },
                          ),
                        ).animate().fadeIn(delay: (100 * index).ms).slideX(begin: 0.5);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// Screen 4: Connect Screen
class ConnectScreen extends StatelessWidget {
  final BluetoothDevice device;
  const ConnectScreen({super.key, required this.device});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1E1E1E),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.bluetooth_connected, color: Colors.cyanAccent, size: 80),
            const SizedBox(height: 20),
            Text('Connect to'.toUpperCase(), style: const TextStyle(color: Colors.white70, letterSpacing: 2)),
            const SizedBox(height: 10),
            Text(device.name.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
            Text(device.id.toString(), style: const TextStyle(color: Colors.white54)),
            const SizedBox(height: 40),
            AnimatedButton(
              text: 'CONFIRM CONNECTION',
              color: Colors.cyan,
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => MessageScreen(device: device))),
            ).animate().fadeIn(delay: 500.ms).slideY(begin: 1),
            const SizedBox(height: 15),
            AnimatedButton(
              text: 'CANCEL',
              color: Colors.grey.shade800,
              onPressed: () => Navigator.pop(context),
            ).animate().fadeIn(delay: 600.ms).slideY(begin: 1),
          ],
        ),
      ),
    );
  }
}

// Screen 5: Message Screen
class MessageScreen extends StatefulWidget {
  final BluetoothDevice device;
  const MessageScreen({super.key, required this.device});
  @override
  _MessageScreenState createState() => _MessageScreenState();
}

class _MessageScreenState extends State<MessageScreen> {
  final LocationService _locationService = LocationService();
  final TextEditingController _messageController = TextEditingController(text: 'URGENT ASSISTANCE REQUIRED!');
  Position? _currentPosition;
  bool _isConnected = false;
  StreamSubscription<List<int>>? _subscription;
  BluetoothCharacteristic? _writeCharacteristic;

  @override
  void initState() {
    super.initState();
    _connectAndFetchLocation();
  }

  Future<void> _connectAndFetchLocation() async {
    try {
      _currentPosition = await _locationService.getCurrentLocation();
      if(mounted) setState(() {});
      
      await widget.device.connect(timeout: const Duration(seconds: 15));
      if (!mounted) return;

      List<BluetoothService> services = await widget.device.discoverServices();
      setState(() => _isConnected = true);

      // This is the stable, robust way to find a characteristic to send a message to.
      // It loops through all services and characteristics to find one that can "write".
      for (var service in services) {
        for (var characteristic in service.characteristics) {
          if (characteristic.properties.write) {
            _writeCharacteristic = characteristic;
          }
          if (characteristic.properties.notify) {
            await characteristic.setNotifyValue(true);
            _subscription = characteristic.value.listen((value) {
              if (value.isNotEmpty) {
                String message = utf8.decode(value);
                NotificationService().showNotification('Incoming Beacon Alert!', message);
              }
            });
          }
        }
      }
    } catch (e) {
      print("Error connecting or fetching location: $e");
      if(mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Connection Failed. Please try again.")));
        Navigator.of(context).pop();
      }
    }
  }
  
  void _sendMessage() async {
    if (_isConnected && _writeCharacteristic != null) {
      String fullMessage = '${_messageController.text} My location is: LAT: ${_currentPosition?.latitude ?? "N/A"}, LON: ${_currentPosition?.longitude ?? "N/A"}';
      List<int> bytes = utf8.encode(fullMessage);
      await _writeCharacteristic!.write(bytes, withoutResponse: true);
      
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Emergency Signal Sent!")));
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Could not send message. Not connected or characteristic not found.")));
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    widget.device.disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1E1E1E),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Card(
                color: const Color(0xFF2A2A2A),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("MESSAGE:", style: TextStyle(color: Colors.white70)),
                      TextField(
                        controller: _messageController,
                        style: const TextStyle(color: Colors.cyanAccent, fontSize: 18),
                        decoration: const InputDecoration.collapsed(hintText: '', hintStyle: TextStyle(color: Colors.cyanAccent)),
                      ),
                      const Divider(color: Colors.white24, height: 30),
                      const Text("LOCATION:", style: TextStyle(color: Colors.white70)),
                      _currentPosition == null
                          ? const Padding(padding: EdgeInsets.all(8.0), child: CircularProgressIndicator())
                          : Text(
                              'LAT: ${_currentPosition?.latitude?.toStringAsFixed(4)}\nLON: ${_currentPosition?.longitude?.toStringAsFixed(4)}',
                              style: const TextStyle(color: Colors.white, fontSize: 16),
                            ),
                    ],
                  ),
                ),
              ).animate().fadeIn(delay: 300.ms),
              const SizedBox(height: 30),
              AnimatedButton(
                text: 'TRANSMIT SIGNAL',
                color: Colors.cyan,
                onPressed: _sendMessage,
              ).animate().fadeIn(delay: 500.ms),
            ],
          ),
        ),
      ),
    );
  }
}

// --- REUSABLE WIDGETS ---

class AnimatedButton extends StatefulWidget {
  final String text;
  final Color color;
  final VoidCallback onPressed;

  const AnimatedButton({
    Key? key,
    required this.text,
    required this.color,
    required this.onPressed,
  }) : super(key: key);

  @override
  _AnimatedButtonState createState() => _AnimatedButtonState();
}

class _AnimatedButtonState extends State<AnimatedButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) {
        HapticFeedback.lightImpact();
        setState(() => _isPressed = true);
      },
      onTapUp: (_) {
        setState(() => _isPressed = false);
        widget.onPressed();
      },
      onTapCancel: () {
        setState(() => _isPressed = false);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        transform: Matrix4.identity()..scale(_isPressed ? 0.95 : 1.0),
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
        decoration: BoxDecoration(
          color: widget.color,
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
              color: widget.color.withOpacity(0.5),
              blurRadius: 10,
              offset: const Offset(0, 3),
            )
          ],
        ),
        child: Text(widget.text, style: const TextStyle(color: Colors.black, fontSize: 18, fontWeight: FontWeight.bold)),
      ),
    );
  }
}

