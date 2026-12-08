import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

// ===== CONFIG: Android Emulator -> localhost = 10.0.2.2 =====
const baseUrl = 'http://10.0.2.2/shelby_api';

// ===== Peaky-style palette =====
const kCoal = Color(0xFF14110F);
const kPanel = Color(0xFF211C18);
const kBrass = Color(0xFFC9A24B);
const kBlood = Color(0xFF8B1A1A);
const kSmoke = Color(0xFFE8DCC4);

final notif = FlutterLocalNotificationsPlugin();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await notif.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher')));
  await notif
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.requestNotificationsPermission();
  runApp(const ShelbyApp());
}

// ===== API client =====
class Api {
  static String token = '';
  static Map<String, String> get _h => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };
  static Future<dynamic> get(String p) async =>
      jsonDecode((await http.get(Uri.parse('$baseUrl/$p'), headers: _h)).body);
  static Future<dynamic> send(String m, String p, [Map? body]) async {
    final r = http.Request(m, Uri.parse('$baseUrl/$p'))..headers.addAll(_h);
    if (body != null) r.body = jsonEncode(body);
    return jsonDecode(await (await r.send()).stream.bytesToString());
  }
}

class ShelbyApp extends StatelessWidget {
  const ShelbyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: "Shelby's Legendary Shawarma",
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: kCoal,
          fontFamily: 'serif',
          colorScheme: const ColorScheme.dark(primary: kBrass, secondary: kBlood),
          appBarTheme: const AppBarTheme(
              backgroundColor: kCoal,
              foregroundColor: kBrass,
              centerTitle: true,
              titleTextStyle: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 20,
                  letterSpacing: 2,
                  fontWeight: FontWeight.bold,
                  color: kBrass)),
          inputDecorationTheme: const InputDecorationTheme(
              filled: true,
              fillColor: kPanel,
              border: OutlineInputBorder(borderSide: BorderSide(color: kBrass))),
          elevatedButtonTheme: ElevatedButtonThemeData(
              style: ElevatedButton.styleFrom(
                  backgroundColor: kBlood,
                  foregroundColor: kSmoke,
                  shape: const RoundedRectangleBorder(
                      side: BorderSide(color: kBrass)))),
        ),
        home: const LoginPage(),
      );
}

// ===== 1. Authentication =====
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final u = TextEditingController(text: 'tommy');
  final p = TextEditingController(text: 'tommy123');
  bool busy = false;

  Future<void> login() async {
    setState(() => busy = true);
    try {
      final r = await Api.send('POST', 'login.php',
          {'username': u.text.trim(), 'password': p.text});
      if (r['token'] != null) {
        Api.token = r['token'];
        if (!mounted) return;
        Navigator.pushReplacement(context,
            MaterialPageRoute(builder: (_) => HomePage(name: r['name'])));
      } else {
        snack(r['error'] ?? 'Login failed');
      }
    } catch (e) {
      snack('เชื่อมต่อ API ไม่ได้: $e');
    }
    if (mounted) setState(() => busy = false);
  }

  void snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(children: [
              const Icon(Icons.local_fire_department, size: 72, color: kBrass),
              const SizedBox(height: 8),
              const Text("SHELBY'S",
                  style: TextStyle(
                      fontSize: 34,
                      letterSpacing: 6,
                      color: kBrass,
                      fontWeight: FontWeight.bold)),
              const Text('LEGENDARY SHAWARMA',
                  style: TextStyle(letterSpacing: 4, color: kSmoke)),
              const Text('— By Order of the Peaky Blinders —',
                  style: TextStyle(fontStyle: FontStyle.italic, color: kBlood)),
              const SizedBox(height: 32),
              TextField(controller: u, decoration: const InputDecoration(labelText: 'Username')),
              const SizedBox(height: 12),
              TextField(
                  controller: p,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password')),
              const SizedBox(height: 20),
              SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                      onPressed: busy ? null : login,
                      child: busy
                          ? const CircularProgressIndicator()
                          : const Text('ENTER THE GARRISON'))),
            ]),
          ),
        ),
      );
}

class HomePage extends StatefulWidget {
  final String name;
  const HomePage({super.key, required this.name});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0;
  final key = GlobalKey<_OrdersTabState>();

  // ===== 4. Notification (promo campaign) =====
  Future<void> promo() async {
    await notif.show(
        1,
        '🔥 Happy Hour at Shelby Co.!',
        'สั่ง Legendary Shawarma ตอนนี้ ลด 20% เฉพาะคืนนี้ — by order of the Peaky Blinders',
        const NotificationDetails(
            android: AndroidNotificationDetails('promo', 'Promotions',
                importance: Importance.max, priority: Priority.high)));
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      MenuTab(onOrdered: () => key.currentState?.load()),
      OrdersTab(key: key),
      const BranchTab(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text('WELCOME, ${widget.name.toUpperCase()}'),
        actions: [
          IconButton(
              tooltip: 'Send promo',
              icon: const Icon(Icons.notifications_active),
              onPressed: promo)
        ],
      ),
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: NavigationBar(
        backgroundColor: kPanel,
        indicatorColor: kBlood,
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.restaurant_menu), label: 'Menu'),
          NavigationDestination(icon: Icon(Icons.receipt_long), label: 'Orders'),
          NavigationDestination(icon: Icon(Icons.map), label: 'Branches'),
        ],
      ),
    );
  }
}

// ===== 2. CRUD: Read menu + Create order =====
class MenuTab extends StatefulWidget {
  final VoidCallback onOrdered;
  const MenuTab({super.key, required this.onOrdered});
  @override
  State<MenuTab> createState() => _MenuTabState();
}

class _MenuTabState extends State<MenuTab> {
  late Future<dynamic> f = Api.get('menu.php');

  Future<void> order(Map m) async {
    await Api.send('POST', 'orders.php', {'menu_id': m['id'], 'qty': 1});
    widget.onOrdered();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('เพิ่ม ${m['name']} ลงออเดอร์แล้ว')));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: f,
        builder: (c, s) {
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final items = s.data as List;
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: items.length,
            itemBuilder: (_, i) {
              final m = items[i];
              return Card(
                color: kPanel,
                shape: const RoundedRectangleBorder(
                    side: BorderSide(color: kBrass, width: .6)),
                child: ListTile(
                  leading: const Icon(Icons.lunch_dining, color: kBrass, size: 36),
                  title: Text(m['name'],
                      style: const TextStyle(color: kSmoke, fontWeight: FontWeight.bold)),
                  subtitle: Text(m['description'],
                      style: const TextStyle(color: Colors.white60)),
                  trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('฿${m['price']}',
                            style: const TextStyle(color: kBrass, fontSize: 16)),
                        InkWell(
                            onTap: () => order(m),
                            child: const Icon(Icons.add_circle, color: kBlood)),
                      ]),
                ),
              );
            },
          );
        },
      );
}

// ===== 2. CRUD: Read / Update / Delete orders =====
class OrdersTab extends StatefulWidget {
  const OrdersTab({super.key});
  @override
  State<OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<OrdersTab> {
  List orders = [];
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final r = await Api.get('orders.php');
    if (mounted) setState(() => orders = r);
  }

  Future<void> setQty(Map o, int q) async {
    if (q < 1) return;
    await Api.send('PUT', 'orders.php', {'id': o['id'], 'qty': q});
    load();
  }

  Future<void> del(Map o) async {
    await Api.send('DELETE', 'orders.php?id=${o['id']}');
    load();
  }

  @override
  Widget build(BuildContext context) {
    final total = orders.fold<num>(
        0, (s, o) => s + num.parse('${o['price']}') * int.parse('${o['qty']}'));
    return Column(children: [
      Expanded(
        child: orders.isEmpty
            ? const Center(
                child: Text('ยังไม่มีออเดอร์ — เลือกเมนูก่อนเลยครับ Mr. Shelby'))
            : ListView(
                children: orders
                    .map((o) => Dismissible(
                          key: ValueKey(o['id']),
                          background: Container(color: kBlood),
                          onDismissed: (_) => del(o),
                          child: ListTile(
                            title: Text(o['name'],
                                style: const TextStyle(color: kSmoke)),
                            subtitle: Text('฿${o['price']} × ${o['qty']}',
                                style: const TextStyle(color: kBrass)),
                            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                              IconButton(
                                  icon: const Icon(Icons.remove_circle_outline),
                                  onPressed: () => setQty(o, int.parse('${o['qty']}') - 1)),
                              Text('${o['qty']}'),
                              IconButton(
                                  icon: const Icon(Icons.add_circle_outline),
                                  onPressed: () => setQty(o, int.parse('${o['qty']}') + 1)),
                              IconButton(
                                  icon: const Icon(Icons.delete, color: kBlood),
                                  onPressed: () => del(o)),
                            ]),
                          ),
                        ))
                    .toList()),
      ),
      Container(
        color: kPanel,
        padding: const EdgeInsets.all(16),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('TOTAL', style: TextStyle(letterSpacing: 3, color: kBrass)),
          Text('฿$total',
              style: const TextStyle(
                  fontSize: 22, color: kBrass, fontWeight: FontWeight.bold)),
        ]),
      ),
    ]);
  }
}

// ===== 3. LBS: Google Maps + distance =====
class BranchTab extends StatefulWidget {
  const BranchTab({super.key});
  @override
  State<BranchTab> createState() => _BranchTabState();
}

class _BranchTabState extends State<BranchTab> {
  List branches = [];
  Position? me;

  @override
  void initState() {
    super.initState();
    init();
  }

  Future<void> init() async {
    final b = await Api.get('branches.php');
    Position? p;
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      p = await Geolocator.getCurrentPosition();
    } catch (_) {}
    if (mounted) setState(() { branches = b; me = p; });
  }

  double km(Map b) => me == null
      ? 0
      : Geolocator.distanceBetween(me!.latitude, me!.longitude,
              double.parse('${b['lat']}'), double.parse('${b['lng']}')) /
          1000;

  @override
  Widget build(BuildContext context) {
    if (branches.isEmpty) return const Center(child: CircularProgressIndicator());
    final first = branches.first;
    return Column(children: [
      Expanded(
        flex: 3,
        child: GoogleMap(
          initialCameraPosition: CameraPosition(
              target: LatLng(double.parse('${first['lat']}'),
                  double.parse('${first['lng']}')),
              zoom: 12),
          myLocationEnabled: me != null,
          markers: branches
              .map((b) => Marker(
                  markerId: MarkerId('${b['id']}'),
                  position: LatLng(double.parse('${b['lat']}'), double.parse('${b['lng']}')),
                  infoWindow: InfoWindow(title: b['name'], snippet: b['address'])))
              .toSet(),
        ),
      ),
      Expanded(
        flex: 2,
        child: ListView(
            children: branches
                .map((b) => ListTile(
                      leading: const Icon(Icons.place, color: kBlood),
                      title: Text(b['name'], style: const TextStyle(color: kSmoke)),
                      subtitle: Text(b['address']),
                      trailing: Text(me == null ? '—' : '${km(b).toStringAsFixed(1)} km',
                          style: const TextStyle(color: kBrass, fontSize: 16)),
                    ))
                .toList()),
      ),
    ]);
  }
}
