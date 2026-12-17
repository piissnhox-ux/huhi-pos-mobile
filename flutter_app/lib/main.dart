import 'dart:async';
import 'dart:math';
import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'menu_data.dart';

const List<String> kStaffEmails = [
  'ducduy4398@gmail.com',
  'thanhtrucnguyenthi2208@gmail.com',
];

final FlutterLocalNotificationsPlugin kNotif = FlutterLocalNotificationsPlugin();

FirebaseOptions get _firebaseOptions {
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    return const FirebaseOptions(
      apiKey: 'AIzaSyCd1pKOcmnUoMqJ65TM1Jonsaj9cnBHKUE',
      appId: '1:1062932761853:ios:2a078c9bd1e482b07c0294',
      messagingSenderId: '1062932761853',
      projectId: 'huhi-pos',
      storageBucket: 'huhi-pos.firebasestorage.app',
      iosClientId: '1062932761853-aeitdlqkhvdgnbgisg1f1oimhi67r56c.apps.googleusercontent.com',
      iosBundleId: 'com.huhi.bep',
    );
  }
  return const FirebaseOptions(
    apiKey: 'AIzaSyC1saOMKeksXZ4_2nQKIoU65JgrGPfIIeY',
    appId: '1:1062932761853:android:9f170e882a2025d37c0294',
    messagingSenderId: '1062932761853',
    projectId: 'huhi-pos',
    storageBucket: 'huhi-pos.firebasestorage.app',
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? initError;
  try {
    await Firebase.initializeApp(options: _firebaseOptions);
  } catch (e) {
    initError = 'Lỗi khởi tạo Firebase: $e';
  }

  try {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestSoundPermission: true,
      requestBadgePermission: true,
    );
    await kNotif.initialize(const InitializationSettings(android: androidInit, iOS: iosInit));
    await kNotif
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  } catch (_) {}

  runApp(HuhiBepApp(initError: initError));
}

String fmtVnd(num amount) => '${NumberFormat('#,###', 'vi_VN').format(amount)} đ';

String vnDayKey() {
  final vnNow = DateTime.now().toUtc().add(const Duration(hours: 7));
  return '${vnNow.year.toString().padLeft(4, '0')}-${vnNow.month.toString().padLeft(2, '0')}-${vnNow.day.toString().padLeft(2, '0')}';
}

String makeOrderCode() {
  final vn = DateTime.now().toUtc().add(const Duration(hours: 7));
  final r = 10 + Random().nextInt(90);
  return 'HH${vn.hour.toString().padLeft(2, '0')}${vn.minute.toString().padLeft(2, '0')}$r';
}

String vietQrUrl(int amount, String orderCode) {
  final info = Uri.encodeComponent('HUHI $orderCode');
  final name = Uri.encodeComponent('HO KINH DOANH HUHI');
  return 'https://img.vietqr.io/image/MB-9917653391-qr_only.png?amount=$amount&addInfo=$info&accountName=$name';
}

class HuhiBepApp extends StatelessWidget {
  final String? initError;
  const HuhiBepApp({super.key, this.initError});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HUHI Bếp',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0F766E)),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF1F5F9),
      ),
      home: initError != null
          ? Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(initError!, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                ),
              ),
            )
          : StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          final user = snap.data;
          if (user == null || !kStaffEmails.contains(user.email)) {
            return LoginPage(
              unauthorizedEmail: (user != null && !kStaffEmails.contains(user.email)) ? user.email : null,
            );
          }
          return HomePage(user: user);
        },
      ),
    );
  }
}

class LoginPage extends StatefulWidget {
  final String? unauthorizedEmail;
  const LoginPage({super.key, this.unauthorizedEmail});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _busy = false;
  String? _err;

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await FirebaseAuth.instance.signInWithProvider(GoogleAuthProvider());
    } catch (e) {
      setState(() => _err = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: Center(
        child: Card(
          margin: const EdgeInsets.all(24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset('assets/icon.png', width: 72, height: 72),
                ),
                const SizedBox(height: 12),
                const Text('HUHI Bếp POS', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                const Text(
                  'Đăng nhập Google của quán để nhận đơn thời gian thực & báo giọng nói.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black54, fontSize: 13.5),
                ),
                if (widget.unauthorizedEmail != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Tài khoản ${widget.unauthorizedEmail} không có quyền quản lý.',
                    style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                  ),
                ],
                if (_err != null) ...[
                  const SizedBox(height: 10),
                  Text(_err!, style: const TextStyle(color: Colors.red, fontSize: 12)),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: _busy ? null : _signIn,
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F766E)),
                    child: _busy
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Text('Đăng nhập với Google', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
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

class CartLine {
  final String id;
  final String name;
  int qty;
  final int unitPrice;
  final List<Map<String, dynamic>> modifiers;
  final String note;

  CartLine({
    required this.id,
    required this.name,
    required this.qty,
    required this.unitPrice,
    this.modifiers = const [],
    this.note = '',
  });
}

class HomePage extends StatefulWidget {
  final User user;
  const HomePage({super.key, required this.user});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tabIndex = 0;
  bool _soundOn = true;

  final AudioPlayer _player = AudioPlayer();
  final FlutterTts _tts = FlutterTts();

  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _bankEvents = [];
  List<Map<String, dynamic>> _allBankEvents = [];
  Map<String, Map<String, dynamic>> _menuOverrides = {};

  final Set<String> _seenOrders = {};
  final Set<String> _paidOrders = {};
  final Set<String> _seenBank = {};
  final Set<String> _dismissedBank = {};
  bool _firstOrders = true;
  bool _firstBank = true;

  StreamSubscription? _subOrders;
  StreamSubscription? _subBank;
  StreamSubscription? _subMenu;

  // Counter POS state
  String _posCatId = kBaseCategories.first.id;
  String _posSearch = '';
  final List<CartLine> _posCart = [];
  String _posPayMethod = 'cash';
  final TextEditingController _posCustCtrl = TextEditingController();

  // Menu editor filter
  String _menuFilter = '';

  @override
  void initState() {
    super.initState();
    _initTts();
    _listenFirestore();
  }

  Future<void> _initTts() async {
    await _tts.setLanguage('vi-VN');
    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(1.0);
  }

  void _listenFirestore() {
    final day = vnDayKey();
    _subOrders = FirebaseFirestore.instance
        .collection('orders')
        .where('dayKey', isEqualTo: day)
        .snapshots()
        .listen((snap) {
      final list = <Map<String, dynamic>>[];
      bool ringNew = false;
      int paidAmount = 0;
      String? newTitle;
      String? newBody;

      for (final d in snap.docs) {
        final data = {'id': d.id, ...d.data()};
        list.add(data);
        final status = data['status'] ?? '';
        if (!_firstOrders && !_seenOrders.contains(d.id) && (status == 'new' || status == 'doing')) {
          ringNew = true;
          newTitle = 'Đơn mới #${data['orderCode']} · ${fmtVnd(data['totalAmount'] ?? 0)}';
          final items = (data['items'] as List? ?? []).map((i) => '${i['qty']}× ${i['name']}').join(', ');
          newBody = '${data['customerName'] ?? 'Khách'} · $items';
        }
        if (!_firstOrders && data['paymentStatus'] == 'paid' && !_paidOrders.contains(d.id) && data['source'] == 'qr') {
          paidAmount = (data['totalAmount'] as num? ?? 0).toInt();
        }
        if (data['paymentStatus'] == 'paid') _paidOrders.add(d.id);
        _seenOrders.add(d.id);
      }
      _firstOrders = false;
      list.sort((a, b) {
        final ta = (a['createdAt'] as Timestamp?)?.seconds ?? 0;
        final tb = (b['createdAt'] as Timestamp?)?.seconds ?? 0;
        return tb.compareTo(ta);
      });
      if (mounted) setState(() => _orders = list);
      if (ringNew) {
        _playCoDon();
        if (newTitle != null) _showLocalNotif(newTitle, newBody ?? '');
      } else if (paidAmount > 0) {
        _playMoneyReceived(paidAmount);
      }
    });

    _subBank = FirebaseFirestore.instance
        .collection('bank_events')
        .where('dayKey', isEqualTo: day)
        .snapshots()
        .listen((snap) {
      final allEvs = <Map<String, dynamic>>[];
      final unreadEvs = <Map<String, dynamic>>[];
      int newAmt = 0;
      String? newContent;
      for (final d in snap.docs) {
        final data = {'id': d.id, ...d.data()};
        allEvs.add(data);
        if (data['acknowledged'] != true && !_dismissedBank.contains(d.id)) {
          unreadEvs.add(data);
          if (!_firstBank && !_seenBank.contains(d.id)) {
            newAmt = (data['amount'] as num? ?? 0).toInt();
            newContent = data['content']?.toString();
          }
        }
        _seenBank.add(d.id);
      }
      int eventTs(Map<String, dynamic> e) {
        for (final k in ['createdAt', 'receivedAt', 'timestamp', 'transactionDate']) {
          final v = e[k];
          if (v is Timestamp) return v.millisecondsSinceEpoch;
          if (v is int) return v;
        }
        return 0;
      }
      allEvs.sort((a, b) => eventTs(b).compareTo(eventTs(a)));
      unreadEvs.sort((a, b) => eventTs(b).compareTo(eventTs(a)));
      _firstBank = false;
      if (mounted) {
        setState(() {
          _allBankEvents = allEvs;
          _bankEvents = unreadEvs;
        });
      }
      if (newAmt > 0) {
        _playMoneyReceived(newAmt);
        _showLocalNotif('MB Bank +${fmtVnd(newAmt)}', newContent ?? '');
      }
    });

    _subMenu = FirebaseFirestore.instance.collection('menu_items').snapshots().listen((snap) {
      final map = <String, Map<String, dynamic>>{};
      for (final d in snap.docs) {
        map[d.id] = d.data();
      }
      if (mounted) setState(() => _menuOverrides = map);
    });
  }

  Future<void> _playCoDon() async {
    if (!_soundOn) return;
    try {
      await _player.stop();
      await _player.play(AssetSource('co-don.wav'));
    } catch (_) {}
  }

  Future<void> _playMoneyReceived(int amount) async {
    if (!_soundOn) return;
    try {
      await _tts.stop();
      await _tts.speak('Đã nhận ${NumberFormat('#,###', 'vi_VN').format(amount)} đồng');
    } catch (_) {}
  }

  Future<void> _showLocalNotif(String title, String body) async {
    const androidDetails = AndroidNotificationDetails(
      'huhi_new_order_v1',
      'Đơn mới HUHI',
      importance: Importance.max,
      priority: Priority.high,
    );
    const iosDetails = DarwinNotificationDetails(presentAlert: true, presentSound: true);
    await kNotif.show(
      DateTime.now().millisecondsSinceEpoch % 100000,
      title,
      body,
      const NotificationDetails(android: androidDetails, iOS: iosDetails),
    );
  }

  List<MenuCategoryData> _mergedCategories({bool includeHidden = false}) {
    final res = <MenuCategoryData>[];
    for (final cat in kBaseCategories) {
      final items = <MenuItemData>[];
      for (final item in cat.items) {
        final ov = _menuOverrides[item.id];
        final merged = ov == null
            ? item
            : item.copyWith(
                price: (ov['price'] as num?)?.toInt(),
                available: ov['available'] as bool?,
                name: ov['name'] as String?,
              );
        if (includeHidden || merged.available) items.add(merged);
      }
      for (final e in _menuOverrides.entries) {
        final ov = e.value;
        if (ov['isCustom'] == true && ov['categoryId'] == cat.id) {
          final avail = ov['available'] != false;
          if (includeHidden || avail) {
            items.add(MenuItemData(
              id: e.key,
              categoryId: cat.id,
              name: (ov['name'] ?? e.key).toString(),
              price: (ov['price'] as num? ?? 0).toInt(),
              available: avail,
              isCustom: true,
            ));
          }
        }
      }
      if (includeHidden || items.isNotEmpty) res.add(MenuCategoryData(cat.id, cat.name, items));
    }
    return res;
  }

  @override
  void dispose() {
    _subOrders?.cancel();
    _subBank?.cancel();
    _subMenu?.cancel();
    _player.dispose();
    _tts.stop();
    _posCustCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final newCnt = _orders.where((o) => o['status'] == 'new').length;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        title: const Row(
          children: [
            Text('HUHI ', style: TextStyle(fontWeight: FontWeight.w900)),
            Text('BẾP', style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF2DD4BF))),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Thông báo đơn & chuyển khoản',
            icon: Badge(
              label: Text('${_bankEvents.length}'),
              isLabelVisible: _bankEvents.isNotEmpty,
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: _showNotificationsSheet,
          ),
          IconButton(
            tooltip: _soundOn ? 'Đang bật âm thanh' : 'Đang tắt âm thanh',
            icon: Icon(_soundOn ? Icons.volume_up : Icons.volume_off,
                color: _soundOn ? const Color(0xFF4ADE80) : Colors.grey),
            onPressed: () => setState(() => _soundOn = !_soundOn),
          ),
          IconButton(
            tooltip: 'Đăng xuất',
            icon: const Icon(Icons.logout),
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_bankEvents.isNotEmpty) _buildBankBanner(_bankEvents.first),
          Expanded(
            child: IndexedStack(
              index: _tabIndex,
              children: [
                _buildKdsTab(),
                _buildPosTab(),
                _buildRevenueTab(),
                _buildMenuEditorTab(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: [
          NavigationDestination(
            icon: Badge(label: Text('$newCnt'), isLabelVisible: newCnt > 0, child: const Icon(Icons.kitchen)),
            label: 'Đơn Bếp',
          ),
          const NavigationDestination(icon: Icon(Icons.add_shopping_cart), label: 'Lên đơn'),
          const NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Doanh thu'),
          const NavigationDestination(icon: Icon(Icons.edit_note), label: 'Sửa Menu'),
        ],
      ),
    );
  }

  Future<void> _dismissBankEvent(String id, {String? matchedOrderId}) async {
    setState(() {
      _dismissedBank.add(id);
      _bankEvents.removeWhere((e) => e['id'] == id);
    });
    try {
      final data = <String, dynamic>{'acknowledged': true};
      if (matchedOrderId != null) data['matchedOrderId'] = matchedOrderId;
      await FirebaseFirestore.instance.collection('bank_events').doc(id).update(data);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi cập nhật: $e')));
      }
    }
  }

  Future<void> _dismissAllBankEvents() async {
    final ids = _bankEvents.map((e) => e['id'] as String).toList();
    setState(() {
      _dismissedBank.addAll(ids);
      _bankEvents.clear();
    });
    for (final id in ids) {
      try {
        await FirebaseFirestore.instance.collection('bank_events').doc(id).update({'acknowledged': true});
      } catch (_) {}
    }
  }

  Widget _buildBankBanner(Map<String, dynamic> ev) {
    final amt = (ev['amount'] as num? ?? 0).toInt();
    final candidate = _orders.cast<Map<String, dynamic>?>().firstWhere(
          (o) => o!['paymentMethod'] == 'vietqr' && o['paymentStatus'] != 'paid' && o['totalAmount'] == amt && o['status'] != 'cancelled',
          orElse: () => null,
        );
    return Container(
      width: double.infinity,
      color: const Color(0xFFDCFCE7),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '💰 MB Bank vừa nhận +${fmtVnd(amt)}',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF166534)),
              ),
              Text('ND: ${ev['content'] ?? ''}', style: const TextStyle(fontSize: 12, color: Color(0xFF14532D))),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (candidate != null)
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16A34A)),
                  onPressed: () async {
                    final evId = ev['id'] as String;
                    final ordId = candidate['id'] as String;
                    await _dismissBankEvent(evId, matchedOrderId: ordId);
                    await FirebaseFirestore.instance.collection('orders').doc(ordId).update({'paymentStatus': 'paid'});
                    await _dismissAllBankEvents();
                  },
                  child: Text('Gắn #${candidate['orderCode']}'),
                ),
              const SizedBox(width: 6),
              OutlinedButton(
                onPressed: _dismissAllBankEvents,
                child: const Text('Đã xem'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showNotificationsSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.78,
          child: DefaultTabController(
            length: 2,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Thông báo hôm nay', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                    ],
                  ),
                ),
                TabBar(
                  labelColor: const Color(0xFF0F766E),
                  indicatorColor: const Color(0xFF0F766E),
                  tabs: [
                    Tab(text: 'Đơn (${_orders.length})'),
                    Tab(text: 'Chuyển khoản (${_allBankEvents.length})'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _orders.isEmpty
                          ? const Center(child: Text('Chưa có đơn nào hôm nay.', style: TextStyle(color: Colors.black54)))
                          : ListView.separated(
                              padding: const EdgeInsets.all(12),
                              itemCount: _orders.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 8),
                              itemBuilder: (_, i) {
                                final o = _orders[i];
                                final st = o['status'] ?? '';
                                final (stLabel, stBg, stFg) = switch (st) {
                                  'new' => ('Có đơn mới', const Color(0xFFFEE2E2), const Color(0xFFB91C1C)),
                                  'doing' => ('Đang làm', const Color(0xFFDBEAFE), const Color(0xFF1D4ED8)),
                                  'done' => ('Đã xong', const Color(0xFFDCFCE7), const Color(0xFF166534)),
                                  'cancelled' => ('Đã hủy đơn', const Color(0xFFF1F5F9), const Color(0xFF475569)),
                                  _ => (st.toString(), const Color(0xFFF1F5F9), const Color(0xFF475569)),
                                };
                                final ts = o['createdAt'] as Timestamp?;
                                final timeStr = ts != null ? DateFormat('HH:mm').format(ts.toDate()) : '';
                                final itemsText = (o['items'] as List? ?? [])
                                    .map((it) => '${it['qty']}× ${it['name']}')
                                    .join(', ');
                                return Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: const Color(0xFFE2E8F0)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '#${o['orderCode']} · ${o['customerName'] ?? 'Khách'} ($timeStr)',
                                              style: const TextStyle(fontWeight: FontWeight.w800),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(color: stBg, borderRadius: BorderRadius.circular(20)),
                                            child: Text(stLabel, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: stFg)),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(itemsText, style: const TextStyle(fontSize: 12.5, color: Colors.black87)),
                                      const SizedBox(height: 4),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            o['paymentStatus'] == 'paid'
                                                ? '✓ Đã thanh toán'
                                                : (o['paymentMethod'] == 'vietqr' ? 'VietQR · Chờ tiền' : 'Tiền mặt · Chưa thu'),
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: o['paymentStatus'] == 'paid' ? const Color(0xFF16A34A) : const Color(0xFFB45309),
                                            ),
                                          ),
                                          Text(fmtVnd(o['totalAmount'] ?? 0), style: const TextStyle(fontWeight: FontWeight.w800)),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                      _allBankEvents.isEmpty
                          ? const Center(child: Text('Chưa có tin chuyển khoản nào hôm nay.', style: TextStyle(color: Colors.black54)))
                          : Column(
                              children: [
                                if (_bankEvents.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        TextButton.icon(
                                          onPressed: () async {
                                            await _dismissAllBankEvents();
                                            if (ctx.mounted) Navigator.pop(ctx);
                                          },
                                          icon: const Icon(Icons.done_all, size: 18),
                                          label: const Text('Đánh dấu đã xem tất cả'),
                                        ),
                                      ],
                                    ),
                                  ),
                                Expanded(
                                  child: ListView.separated(
                                    padding: const EdgeInsets.all(12),
                                    itemCount: _allBankEvents.length,
                                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                                    itemBuilder: (_, i) {
                                      final ev = _allBankEvents[i];
                                      final amt = (ev['amount'] as num? ?? 0).toInt();
                                      final isRead = ev['acknowledged'] == true || _dismissedBank.contains(ev['id']);
                                      final ts = ev['createdAt'] as Timestamp?;
                                      final timeStr = ts != null ? DateFormat('HH:mm').format(ts.toDate()) : '';
                                      final candidate = _orders.cast<Map<String, dynamic>?>().firstWhere(
                                            (o) => o!['paymentMethod'] == 'vietqr' && o['paymentStatus'] != 'paid' && o['totalAmount'] == amt && o['status'] != 'cancelled',
                                            orElse: () => null,
                                          );
                                      return Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: isRead ? Colors.white : const Color(0xFFF0FDF4),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: isRead ? const Color(0xFFE2E8F0) : const Color(0xFF86EFAC)),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Text(
                                                  '+${fmtVnd(amt)}${timeStr.isNotEmpty ? ' · $timeStr' : ''}',
                                                  style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF166534), fontSize: 15),
                                                ),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: isRead ? const Color(0xFFF1F5F9) : const Color(0xFFDCFCE7),
                                                    borderRadius: BorderRadius.circular(20),
                                                  ),
                                                  child: Text(
                                                    isRead ? 'Đã xem' : 'Mới',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w700,
                                                      color: isRead ? const Color(0xFF64748B) : const Color(0xFF166534),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text('ND: ${ev['content'] ?? '(không có)'}', style: const TextStyle(fontSize: 12.5, color: Colors.black87)),
                                            if (candidate != null) ...[
                                              const SizedBox(height: 6),
                                              Align(
                                                alignment: Alignment.centerRight,
                                                child: FilledButton(
                                                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16A34A)),
                                                  onPressed: () async {
                                                    final evId = ev['id'] as String;
                                                    final ordId = candidate['id'] as String;
                                                    await _dismissBankEvent(evId, matchedOrderId: ordId);
                                                    await FirebaseFirestore.instance.collection('orders').doc(ordId).update({'paymentStatus': 'paid'});
                                                    if (ctx.mounted) Navigator.pop(ctx);
                                                  },
                                                  child: Text('Gắn vào #${candidate['orderCode']}'),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildKdsTab() {
    final active = _orders.where((o) => o['status'] == 'new' || o['status'] == 'doing').toList();
    if (active.isEmpty) {
      return const Center(child: Text('Chưa có đơn đang chờ.', style: TextStyle(color: Colors.black54, fontSize: 15)));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: active.length,
      itemBuilder: (_, idx) => _OrderCard(
        order: active[idx],
        onPaid: (amt) => _playMoneyReceived(amt),
      ),
    );
  }

  Widget _buildPosTab() {
    final cats = _mergedCategories();
    final activeCat = cats.firstWhere((c) => c.id == _posCatId, orElse: () => cats.first);
    final q = _posSearch.trim().toLowerCase();
    final items = q.isNotEmpty
        ? cats.expand((c) => c.items).where((i) => i.name.toLowerCase().contains(q)).toList()
        : activeCat.items;
    final total = _posCart.fold<int>(0, (s, c) => s + c.unitPrice * c.qty);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: TextField(
            decoration: InputDecoration(
              hintText: '🔍 Tìm món nhanh...',
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
            onChanged: (v) => setState(() => _posSearch = v),
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: cats.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, i) {
              final c = cats[i];
              final sel = c.id == _posCatId && q.isEmpty;
              return ChoiceChip(
                label: Text(c.name),
                selected: sel,
                onSelected: (_) => setState(() {
                  _posSearch = '';
                  _posCatId = c.id;
                }),
              );
            },
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 2.1,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: items.length,
            itemBuilder: (_, i) {
              final item = items[i];
              return InkWell(
                onTap: () => _onTapPosItem(item),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                      const SizedBox(height: 4),
                      Text(fmtVnd(item.price), style: const TextStyle(color: Color(0xFF0F766E), fontWeight: FontWeight.w800, fontSize: 12.5)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (_posCart.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: Colors.white,
              boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, -2))],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 130),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _posCart.length,
                    itemBuilder: (_, idx) {
                      final line = _posCart[idx];
                      return Row(
                        children: [
                          Expanded(child: Text('${line.name} ${line.modifiers.isNotEmpty ? "(${line.modifiers.map((m) => m['name']).join(', ')})" : ''}', style: const TextStyle(fontSize: 12.5))),
                          IconButton(
                            icon: const Icon(Icons.remove_circle_outline, size: 20),
                            onPressed: () => setState(() {
                              line.qty -= 1;
                              if (line.qty <= 0) _posCart.removeAt(idx);
                            }),
                          ),
                          Text('${line.qty}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline, size: 20),
                            onPressed: () => setState(() => line.qty += 1),
                          ),
                          Text(fmtVnd(line.unitPrice * line.qty), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('Tiền mặt')),
                        selected: _posPayMethod == 'cash',
                        onSelected: (_) => setState(() => _posPayMethod = 'cash'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('Hiện VietQR')),
                        selected: _posPayMethod == 'vietqr',
                        onSelected: (_) => setState(() => _posPayMethod = 'vietqr'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F766E)),
                    onPressed: () => _submitPosOrder(total),
                    child: Text('Tạo đơn & Đẩy vào Bếp · ${fmtVnd(total)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  void _onTapPosItem(MenuItemData item) {
    if (item.modifierIds.isEmpty) {
      setState(() {
        final idx = _posCart.indexWhere((c) => c.id == item.id && c.modifiers.isEmpty && c.note.isEmpty);
        if (idx >= 0) _posCart[idx].qty += 1;
        else _posCart.add(CartLine(id: item.id, name: item.name, qty: 1, unitPrice: item.price));
      });
      return;
    }
    _showModifierSheet(item);
  }

  Future<void> _showModifierSheet(MenuItemData item) async {
    final selected = <String, Set<String>>{};
    for (final gid in item.modifierIds) {
      final g = kModifierGroups[gid];
      if (g == null) continue;
      selected[gid] = {};
      if (g.required && g.options.isNotEmpty) selected[gid]!.add(g.options.first.name);
    }
    int qty = 1;
    final noteCtrl = TextEditingController();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          int extra = 0;
          for (final gid in item.modifierIds) {
            final g = kModifierGroups[gid];
            if (g == null) continue;
            for (final o in g.options) {
              if (selected[gid]?.contains(o.name) == true) extra += o.price;
            }
          }
          return Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${item.name} · ${fmtVnd(item.price)}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                  const SizedBox(height: 10),
                  for (final gid in item.modifierIds)
                    if (kModifierGroups[gid] != null) ...[
                      Text(kModifierGroups[gid]!.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                      ...kModifierGroups[gid]!.options.map((opt) {
                        final g = kModifierGroups[gid]!;
                        final isOn = selected[gid]!.contains(opt.name);
                        return CheckboxListTile(
                          dense: true,
                          value: isOn,
                          title: Text(opt.name),
                          secondary: Text(opt.price > 0 ? '+${fmtVnd(opt.price)}' : '0 đ'),
                          onChanged: (_) => setS(() {
                            if (g.maxSelect == 1) {
                              selected[gid]!.clear();
                              if (!isOn || g.required) selected[gid]!.add(opt.name);
                            } else {
                              if (isOn) selected[gid]!.remove(opt.name);
                              else selected[gid]!.add(opt.name);
                            }
                          }),
                        );
                      }),
                    ],
                  TextField(controller: noteCtrl, decoration: const InputDecoration(hintText: 'Ghi chú món...')),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Số lượng', style: TextStyle(fontWeight: FontWeight.bold)),
                      Row(
                        children: [
                          IconButton(onPressed: () { if (qty > 1) setS(() => qty--); }, icon: const Icon(Icons.remove_circle_outline)),
                          Text('$qty', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          IconButton(onPressed: () => setS(() => qty++), icon: const Icon(Icons.add_circle_outline)),
                        ],
                      ),
                    ],
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F766E)),
                      onPressed: () {
                        final mods = <Map<String, dynamic>>[];
                        for (final gid in item.modifierIds) {
                          final g = kModifierGroups[gid];
                          if (g == null) continue;
                          for (final opt in g.options) {
                            if (selected[gid]!.contains(opt.name)) {
                              mods.add({'group': g.name, 'name': opt.name, 'price': opt.price, 'qty': 1});
                            }
                          }
                        }
                        setState(() {
                          _posCart.add(CartLine(
                            id: item.id,
                            name: item.name,
                            qty: qty,
                            unitPrice: item.price + extra,
                            modifiers: mods,
                            note: noteCtrl.text.trim(),
                          ));
                        });
                        Navigator.pop(ctx);
                      },
                      child: Text('Thêm · ${fmtVnd((item.price + extra) * qty)}'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _submitPosOrder(int total) async {
    final code = makeOrderCode();
    await FirebaseFirestore.instance.collection('orders').add({
      'orderCode': code,
      'source': 'pos',
      'status': 'doing',
      'paymentMethod': _posPayMethod,
      'paymentStatus': _posPayMethod == 'cash' ? 'paid' : 'unpaid',
      'deliveryType': 'pickup',
      'phone': '',
      'address': '',
      'mapLink': '',
      'shippingFee': 0,
      'distanceKm': 0,
      'items': _posCart
          .map((c) => {
                'id': c.id,
                'name': c.name,
                'qty': c.qty,
                'unitPrice': c.unitPrice,
                'modifiers': c.modifiers,
                'note': c.note,
              })
          .toList(),
      'totalAmount': total,
      'customerName': _posCustCtrl.text.trim().isEmpty ? 'Khách tại quầy' : _posCustCtrl.text.trim(),
      'note': '',
      'dayKey': vnDayKey(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    if (_posPayMethod == 'vietqr' && mounted) {
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Quét VietQR thanh toán'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 260,
                child: Stack(
                  children: [
                    Image.asset('assets/qr-meme-bg.png'),
                    Positioned(
                      left: 12,
                      top: 34,
                      width: 124,
                      height: 124,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                        child: Image.network(vietQrUrl(total, code)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text('MB Bank · 9917653391\nHO KINH DOANH HUHI\n${fmtVnd(total)} · HUHI $code', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
            ],
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Đóng'))],
        ),
      );
    }
    setState(() {
      _posCart.clear();
      _posCustCtrl.clear();
    });
  }

  Widget _buildRevenueTab() {
    final valid = _orders.where((o) => o['status'] != 'cancelled').toList();
    final total = valid.fold<int>(0, (s, o) => s + ((o['totalAmount'] as num? ?? 0).toInt()));
    final cash = valid.where((o) => o['paymentMethod'] == 'cash').fold<int>(0, (s, o) => s + ((o['totalAmount'] as num? ?? 0).toInt()));
    final qr = valid.where((o) => o['paymentMethod'] == 'vietqr').fold<int>(0, (s, o) => s + ((o['totalAmount'] as num? ?? 0).toInt()));

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Doanh thu hôm nay (${vnDayKey()})', style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(fmtVnd(total), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Color(0xFF0F766E))),
                Text('${valid.length} đơn · Tiền mặt ${fmtVnd(cash)} · CK ${fmtVnd(qr)}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        ..._orders.map((o) => Card(
              child: ListTile(
                title: Text('#${o['orderCode']} · ${o['customerName'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text((o['items'] as List? ?? []).map((i) => '${i['qty']}× ${i['name']}').join(', ')),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(fmtVnd(o['totalAmount'] ?? 0), style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text('${o['status']} · ${o['paymentStatus'] == 'paid' ? 'Đã TT' : 'Chờ'}', style: const TextStyle(fontSize: 11)),
                  ],
                ),
              ),
            )),
      ],
    );
  }

  Widget _buildMenuEditorTab() {
    final cats = _mergedCategories(includeHidden: true);
    final q = _menuFilter.trim().toLowerCase();
    final flat = [
      for (final c in cats)
        for (final i in c.items)
          if (q.isEmpty || i.name.toLowerCase().contains(q)) (c.name, i),
    ];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: InputDecoration(
                    hintText: 'Tìm món cần sửa...',
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                  onChanged: (v) => setState(() => _menuFilter = v),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F766E)),
                onPressed: _showAddMenuDialog,
                icon: const Icon(Icons.add),
                label: const Text('Thêm'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: flat.length,
            itemBuilder: (_, idx) {
              final (catName, item) = flat[idx];
              return Card(
                child: ListTile(
                  title: Text(item.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                  subtitle: Text('$catName · ${fmtVnd(item.price)}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit, color: Color(0xFF0284C7)),
                        onPressed: () => _showEditPriceDialog(item),
                      ),
                      Switch(
                        value: item.available,
                        onChanged: (val) => FirebaseFirestore.instance.collection('menu_items').doc(item.id).set({'available': val}, SetOptions(merge: true)),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _showEditPriceDialog(MenuItemData item) async {
    final ctrl = TextEditingController(text: '${item.price}');
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Đổi giá: ${item.name}'),
        content: TextField(controller: ctrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Giá mới (VNĐ)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
          FilledButton(
            onPressed: () async {
              final p = int.tryParse(ctrl.text.trim()) ?? 0;
              if (p > 0) {
                await FirebaseFirestore.instance.collection('menu_items').doc(item.id).set({'price': p}, SetOptions(merge: true));
              }
              if (mounted) Navigator.pop(context);
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddMenuDialog() async {
    String catId = kBaseCategories.first.id;
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Thêm món mới'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: catId,
                items: kBaseCategories.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))).toList(),
                onChanged: (v) { if (v != null) setS(() => catId = v); },
              ),
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Tên món')),
              TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Giá (VNĐ)')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
            FilledButton(
              onPressed: () async {
                final n = nameCtrl.text.trim();
                final p = int.tryParse(priceCtrl.text.trim()) ?? 0;
                if (n.isNotEmpty && p > 0) {
                  final id = 'custom-${DateTime.now().millisecondsSinceEpoch}';
                  await FirebaseFirestore.instance.collection('menu_items').doc(id).set({
                    'id': id,
                    'categoryId': catId,
                    'name': n,
                    'price': p,
                    'available': true,
                    'isCustom': true,
                  });
                }
                if (mounted) Navigator.pop(ctx);
              },
              child: const Text('Thêm món'),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderCard extends StatefulWidget {
  final Map<String, dynamic> order;
  final void Function(int amount) onPaid;
  const _OrderCard({required this.order, required this.onPaid});

  @override
  State<_OrderCard> createState() => _OrderCardState();
}

class _OrderCardState extends State<_OrderCard> {
  bool _cancelArmed = false;

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final status = o['status'] ?? 'new';
    final isPaid = o['paymentStatus'] == 'paid';
    final items = (o['items'] as List? ?? []);
    final total = (o['totalAmount'] as num? ?? 0).toInt();

    return Card(
      color: status == 'new' ? const Color(0xFFFFFBEB) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: status == 'new' ? const Color(0xFFF59E0B) : const Color(0xFF0284C7), width: 2),
      ),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('#${o['orderCode']} · ${o['customerName'] ?? 'Khách'}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: isPaid ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(isPaid ? '✓ Đã TT' : 'Chưa TT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: isPaid ? const Color(0xFF166534) : const Color(0xFFB91C1C))),
                ),
              ],
            ),
            if (o['deliveryType'] == 'ship') ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(8)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('🛵 Giao ship (${o['distanceKm'] ?? 0} km · ${fmtVnd(o['shippingFee'] ?? 0)})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        const Spacer(),
                        if ((o['phone'] ?? '').toString().isNotEmpty)
                          GestureDetector(
                            onTap: () => launchUrl(Uri.parse('tel:${o['phone']}')),
                            child: Text('${o['phone']}', style: const TextStyle(color: Color(0xFF1D4ED8), fontWeight: FontWeight.bold, decoration: TextDecoration.underline)),
                          ),
                      ],
                    ),
                    if ((o['address'] ?? '').toString().isNotEmpty) Text('📍 ${o['address']}', style: const TextStyle(fontSize: 12)),
                    if ((o['mapLink'] ?? '').toString().isNotEmpty)
                      GestureDetector(
                        onTap: () => launchUrl(Uri.parse(o['mapLink']), mode: LaunchMode.externalApplication),
                        child: const Text('Mở Google Maps ↗', style: TextStyle(color: Color(0xFF0F766E), fontWeight: FontWeight.bold, fontSize: 12)),
                      ),
                  ],
                ),
              ),
            ],
            const Divider(height: 14),
            ...items.map((it) {
              final mods = (it['modifiers'] as List? ?? []).map((m) => m['name']).join(', ');
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(child: Text('${it['qty']}× ${it['name']}', style: const TextStyle(fontWeight: FontWeight.w600))),
                        Text(fmtVnd((it['unitPrice'] as num? ?? 0) * (it['qty'] as num? ?? 1))),
                      ],
                    ),
                    if (mods.isNotEmpty) Text('  ↳ $mods', style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 12)),
                    if ((it['note'] ?? '').toString().isNotEmpty) Text('  ↳ ${it['note']}', style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 12)),
                  ],
                ),
              );
            }),
            const Divider(height: 14),
            Row(
              children: [
                Text(fmtVnd(total), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                const Spacer(),
                if (!isPaid)
                  TextButton(
                    onPressed: () {
                      widget.onPaid(total);
                      FirebaseFirestore.instance.collection('orders').doc(o['id']).update({'paymentStatus': 'paid'});
                    },
                    child: const Text('✓ Đã TT', style: TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.bold)),
                  ),
                if (status == 'new')
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0284C7)),
                    onPressed: () => FirebaseFirestore.instance.collection('orders').doc(o['id']).update({'status': 'doing'}),
                    child: const Text('Làm'),
                  ),
                if (status == 'doing')
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F766E)),
                    onPressed: () => FirebaseFirestore.instance.collection('orders').doc(o['id']).update({'status': 'done', 'paymentStatus': 'paid'}),
                    child: const Text('Xong'),
                  ),
                const SizedBox(width: 4),
                TextButton(
                  onPressed: () {
                    if (!_cancelArmed) {
                      setState(() => _cancelArmed = true);
                      Future.delayed(const Duration(seconds: 4), () {
                        if (mounted) setState(() => _cancelArmed = false);
                      });
                    } else {
                      FirebaseFirestore.instance.collection('orders').doc(o['id']).update({'status': 'cancelled'});
                    }
                  },
                  child: Text(_cancelArmed ? 'Chắc hủy?' : 'Hủy', style: TextStyle(color: _cancelArmed ? Colors.red : Colors.grey)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
