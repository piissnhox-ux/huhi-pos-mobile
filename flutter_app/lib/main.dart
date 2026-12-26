import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpClient;
import 'dart:math';
import 'dart:ui';
import 'package:audioplayers/audioplayers.dart' hide Source;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart' show BluetoothInfo;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'menu_data.dart';
import 'printer_service.dart';

const List<String> kStaffEmails = [
  'ducduy4398@gmail.com',
  'thanhtrucnguyenthi2208@gmail.com',
];

final FlutterLocalNotificationsPlugin kNotif = FlutterLocalNotificationsPlugin();
final ValueNotifier<ThemeMode> kThemeMode = ValueNotifier<ThemeMode>(ThemeMode.system);
final ValueNotifier<double> kGlassOpacity = ValueNotifier<double>(0.04);
final ValueNotifier<double> kPopupGlassOpacity = ValueNotifier<double>(0.60);
FragmentProgram? kLiquidGlassProgram;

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
  try {
    final prefs = await SharedPreferences.getInstance();
    final savedTheme = prefs.getString('huhi_theme_mode');
    if (savedTheme == 'light') kThemeMode.value = ThemeMode.light;
    else if (savedTheme == 'dark') kThemeMode.value = ThemeMode.dark;
    else if (savedTheme == 'system') kThemeMode.value = ThemeMode.system;
    final savedOpacity = prefs.getDouble('huhi_glass_opacity');
    if (savedOpacity != null) kGlassOpacity.value = savedOpacity.clamp(0.01, 0.45);
    final savedPopupOpacity = prefs.getDouble('huhi_popup_glass_opacity');
    if (savedPopupOpacity != null) kPopupGlassOpacity.value = savedPopupOpacity.clamp(0.30, 0.70);
  } catch (_) {}
  try {
    if (ImageFilter.isShaderFilterSupported) {
      kLiquidGlassProgram = await FragmentProgram.fromAsset('shaders/liquid_glass.frag');
    }
  } catch (_) {}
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

String hashStaffPass(String username, String password) {
  final raw = 'huhi_staff:${username.trim().toLowerCase()}:$password';
  return sha256.convert(utf8.encode(raw)).toString();
}

String vnDayKey([int offsetDays = 0]) {
  final vnNow = DateTime.now().toUtc().add(Duration(hours: 7, days: offsetDays));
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

String stripDiacritics(String s) {
  const from = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴÈÉẸẺẼÊỀẾỆỂỄÌÍỊỈĨÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠÙÚỤỦŨƯỪỨỰỬỮỲÝỴỶỸĐ';
  const to = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyydAAAAAAAAAAAAAAAAAEEEEEEEEEEEIIIIIOOOOOOOOOOOOOOOOOUUUUUUUUUUUYYYYYD';
  final buf = StringBuffer();
  for (final ch in s.split('')) {
    final idx = from.indexOf(ch);
    buf.write(idx >= 0 ? to[idx] : ch);
  }
  return buf.toString();
}

class HuhiBepApp extends StatelessWidget {
  final String? initError;
  const HuhiBepApp({super.key, this.initError});

  ThemeData _buildTheme(Brightness b) {
    final isDark = b == Brightness.dark;
    final borderCol = isDark ? const Color(0xFFFDE047).withOpacity(0.18) : Colors.white.withOpacity(0.75);
    final fillCol = isDark ? const Color(0xFFFFEBAF).withOpacity(0.08) : Colors.white.withOpacity(0.55);
    final cardCol = isDark ? const Color(0xFF261E0F).withOpacity(0.52) : Colors.white.withOpacity(0.56);
    final solidModalCol = isDark ? const Color(0xFF17120A) : const Color(0xFFFFFBEB);
    return ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFD97706), brightness: b),
      useMaterial3: true,
      scaffoldBackgroundColor: isDark ? const Color(0xFF0B0906) : const Color(0xFFF7E6A8),
      cardTheme: CardThemeData(
        color: isDark ? const Color(0xFF1F1910).withOpacity(0.84) : Colors.white.withOpacity(0.72),
        surfaceTintColor: Colors.transparent,
        elevation: 18,
        shadowColor: (isDark ? Colors.black : const Color(0xFF7A5608)).withOpacity(isDark ? 0.70 : 0.30),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: isDark ? const Color(0xFFFDE047).withOpacity(0.28) : Colors.white.withOpacity(0.92), width: 1.0),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: solidModalCol,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: solidModalCol,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fillCol,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: borderCol, width: 0.5)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: borderCol, width: 0.5)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFD97706), width: 1.3)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: kThemeMode,
      builder: (_, mode, __) {
        return MaterialApp(
          title: 'HUHI POS',
          debugShowCheckedModeBanner: false,
          themeMode: mode,
          theme: _buildTheme(Brightness.light),
          darkTheme: _buildTheme(Brightness.dark),
          builder: (context, child) => GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
            child: child,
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
                    if (user != null && user.isAnonymous) {
                      return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                        stream: FirebaseFirestore.instance.collection('staff_sessions').doc(user.uid).snapshots(),
                        builder: (context, sSnap) {
                          if (sSnap.connectionState == ConnectionState.waiting) {
                            return const Scaffold(body: Center(child: CircularProgressIndicator()));
                          }
                          if (sSnap.hasData && sSnap.data!.exists) {
                            final uname = sSnap.data!.data()?['username']?.toString();
                            return HomePage(user: user, staffUsername: uname);
                          }
                          return const LoginPage();
                        },
                      );
                    }
                    if (user == null || !kStaffEmails.contains(user.email)) {
                      return LoginPage(
                        unauthorizedEmail: (user != null && !kStaffEmails.contains(user.email)) ? user.email : null,
                      );
                    }
                    return HomePage(user: user);
                  },
                ),
        );
      },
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
  bool _showEmailForm = false;
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _signInWithStaff() async {
    final uname = _emailCtrl.text.trim().toLowerCase();
    final pass = _passCtrl.text;
    if (uname.isEmpty || pass.isEmpty) {
      setState(() => _err = 'Vui lòng nhập đầy đủ Tên đăng nhập và Mật khẩu.');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final passHash = hashStaffPass(uname, pass);
      final cred = await FirebaseAuth.instance.signInAnonymously();
      final uid = cred.user?.uid;
      if (uid == null) throw Exception('Không tạo được phiên đăng nhập.');
      await FirebaseFirestore.instance.collection('staff_sessions').doc(uid).set({
        'username': uname,
        'passHash': passHash,
        'displayName': uname,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      await FirebaseAuth.instance.signOut().catchError((_) {});
      if (mounted) {
        setState(() => _err = 'Sai tên đăng nhập hoặc mật khẩu (hoặc tài khoản đã bị khóa).');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        GoogleSignInAccount? account;
        try {
          final gs = GoogleSignIn(
            serverClientId: '1062932761853-3k9vpqdlhs4ginvdafq6k92hc1ebgm28.apps.googleusercontent.com',
          );
          await gs.signOut().catchError((_) => null);
          account = await gs.signIn();
        } catch (_) {
          // Fallback for Huawei MicroG where serverClientId causes error 12500
          final gsNoServer = GoogleSignIn();
          await gsNoServer.signOut().catchError((_) => null);
          account = await gsNoServer.signIn();
        }
        if (account == null) {
          if (mounted) setState(() => _busy = false);
          return;
        }
        final gAuth = await account.authentication;
        final cred = GoogleAuthProvider.credential(
          accessToken: gAuth.accessToken,
          idToken: gAuth.idToken,
        );
        await FirebaseAuth.instance.signInWithCredential(cred);
      } else {
        final provider = GoogleAuthProvider();
        provider.setCustomParameters({'prompt': 'select_account'});
        await FirebaseAuth.instance.signInWithProvider(provider);
      }
    } catch (e) {
      setState(() {
        _err = 'Đăng nhập Google thất bại ($e). Nếu dùng Huawei / MicroG hãy đăng nhập bằng tài khoản nhân viên bên dưới.';
        _showEmailForm = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final warn = widget.unauthorizedEmail != null
        ? 'Tài khoản ${widget.unauthorizedEmail} không có quyền vào Bếp HUHI.'
        : null;
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Card(
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.asset('assets/icon.png', width: 74, height: 74),
                  ),
                  const SizedBox(height: 12),
                  const Text('HUHI POS · Bếp & Bán hàng', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  const Text(
                    'Đăng nhập bằng Google để nhận đơn real-time, nghe đọc tiền & quản lý menu.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFD97706),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: _busy ? null : _signIn,
                      child: _busy
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Text('Đăng nhập với Google', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _busy ? null : () => setState(() => _showEmailForm = !_showEmailForm),
                    child: Text(_showEmailForm ? 'Ẩn đăng nhập nhân viên' : 'Đăng nhập nhân viên (Huawei / MicroG)', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ),
                  if (_showEmailForm) ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: _emailCtrl,
                      decoration: const InputDecoration(labelText: 'Tên đăng nhập (VD: bep1)'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _passCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'Mật khẩu'),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonal(
                        onPressed: _busy ? null : _signInWithStaff,
                        child: const Text('Đăng nhập nhân viên', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                  if (_err != null || warn != null) ...[
                    const SizedBox(height: 12),
                    Text(_err ?? warn!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.red, fontSize: 12.5, fontWeight: FontWeight.bold)),
                  ],
                ],
              ),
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
    required this.modifiers,
    required this.note,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'qty': qty,
        'unitPrice': unitPrice,
        'modifiers': modifiers,
        'note': note,
      };
}

class _PosCommand {
  final String type; // set_ship, sub_ship, add_disc, custom_item
  final int val;
  final String? name;
  final String label;
  const _PosCommand(this.type, this.val, this.label, {this.name});
}

class HomePage extends StatefulWidget {
  final User user;
  final String? staffUsername;
  const HomePage({super.key, required this.user, this.staffUsername});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final GlobalKey _dockKey = GlobalKey();
  Rect? _dockRectPx;
  final GlobalKey _bankPopupKey = GlobalKey();
  Rect? _bankPopupRectPx;
  int _tabIndex = 1; // Default to Đơn hàng (KDS)
  bool _soundOn = true;
  bool _orderNotifOn = true;
  bool _bankNotifOn = true;
  Map<String, dynamic>? _popupBankEvent;
  Timer? _bankPopupTimer;
  static const _deepLinkChannel = MethodChannel('com.huhi.bep/deeplink');
  final ScrollController _kdsScrollCtrl = ScrollController();
  String? _focusedOrderCode;
  String? _focusedOrderType;
  Timer? _focusTimer;

  final AudioPlayer _player = AudioPlayer();
  final FlutterTts _tts = FlutterTts();

  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _rangeOrders = [];
  List<Map<String, dynamic>> _revRangeOrders = [];
  String _kdsPeriod = 'today'; // today | yesterday | 7days | all
  String _kdsPayFilter = 'all'; // all | active | unpaid | paid | cancelled
  String _kdsSourceFilter = 'all'; // all | qr | pos
  String _revPeriod = 'today'; // today | yesterday | 7days | month | prev_month | quarter | year | custom | all
  DateTimeRange? _revCustomRange;

  List<Map<String, dynamic>> _bankEvents = [];
  List<Map<String, dynamic>> _allBankEvents = [];
  List<String> _rawBankIds = [];
  Map<String, Map<String, dynamic>> _menuOverrides = {};
  Map<String, Map<String, dynamic>> _modOverrides = {};
  Map<String, dynamic> _shopHours = {'enabled': true, 'openTime': '17:00', 'closeTime': '22:00'};
  Map<String, dynamic> _shopGift = {'enabled': false, 'minAmount': 100000, 'giftName': '1 móc khóa HUHI'};

  final Set<String> _seenOrders = {};
  final Map<String, String> _orderSignatures = {};
  final Map<String, String> _orderStatuses = {};
  final Set<String> _paidOrders = {};
  final Set<String> _seenBank = {};
  final Set<String> _dismissedBank = {};
  final Set<String> _printedGrabIds = {};
  String _channelFilter = 'all'; // all | non_grab | grab
  bool _firstOrders = true;
  bool _firstBank = true;

  StreamSubscription? _subOrders;
  StreamSubscription? _subBank;
  StreamSubscription? _subMenu;
  StreamSubscription? _subMods;
  StreamSubscription? _subHours;
  StreamSubscription? _subGift;
  StreamSubscription? _subTables;
  StreamSubscription? _subReceiptTpls;
  StreamSubscription? _subStaff;
  Timer? _syncTimer;
  List<String> _shopTables = [];
  List<Map<String, dynamic>> _staffAccounts = [];
  bool get _isAdmin => !widget.user.isAnonymous && kStaffEmails.contains(widget.user.email);

  // POS / Edit order state
  Map<String, dynamic>? _editingOrder;
  int _posDateOffset = 0; // 0 = Hôm nay, -1 = Hôm qua, -2 = Hôm kia
  String _posCatId = '__best__';
  String _posSearch = '';
  String _geminiApiKey = '';
  bool _posAiBusy = false;
  Map<String, String> _smartMemory = {};
  final TextEditingController _posSearchCtrl = TextEditingController();
  final List<CartLine> _posCart = [];
  String _posPayMethod = 'cash';
  String _posTableName = '';
  int _posShippingFee = 0;
  int _posDiscount = 0;
  String _posOrderNote = '';
  final TextEditingController _posCustCtrl = TextEditingController();

  // Menu editor (Grab style)
  String _menuSubTab = 'items'; // items | groups
  String _menuFilter = '';
  final TextEditingController _menuSearchCtrl = TextEditingController();
  final TextEditingController _giftMinCtrl = TextEditingController(text: '100000');
  final TextEditingController _giftNameCtrl = TextEditingController(text: '1 móc khóa HUHI');
  final Set<String> _openCats = {kBaseCategories.first.id};
  final Set<String> _openModGroups = {};

  @override
  void initState() {
    super.initState();
    _initTts();
    _startAndroidKeepAlive();
    _initPushNotifications();
    _initDeepLinkHandler();
    _loadNotifPrefs().then((_) {
      if (mounted) _listenFirestore();
    });
  }

  Future<void> _loadNotifPrefs() async {
    await HuhiPrinterService.instance.load();
    HuhiPrinterService.instance.startAutoReconnectLoop();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _orderNotifOn = prefs.getBool('huhi_order_notif') ?? true;
        _bankNotifOn = prefs.getBool('huhi_bank_notif') ?? true;
        _geminiApiKey = prefs.getString('huhi_gemini_key') ?? '';
        _printedGrabIds.addAll(prefs.getStringList('huhi_printed_grab_ids') ?? const []);
        final memStr = prefs.getString('huhi_smart_memory');
        if (memStr != null && memStr.isNotEmpty) {
          try {
            final dec = jsonDecode(memStr) as Map<String, dynamic>;
            _smartMemory = dec.map((k, v) => MapEntry(k, v.toString()));
          } catch (_) {}
        }
      });
    } catch (_) {}
  }

  Future<void> _setOrderNotif(bool v) async {
    setState(() => _orderNotifOn = v);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('huhi_order_notif', v);
    } catch (_) {}
  }

  Future<void> _setBankNotif(bool v) async {
    setState(() {
      _bankNotifOn = v;
      if (!v) {
        _bankPopupTimer?.cancel();
        _popupBankEvent = null;
      }
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('huhi_bank_notif', v);
    } catch (_) {}
  }

  void _closeBankPopup() {
    _bankPopupTimer?.cancel();
    if (mounted) setState(() => _popupBankEvent = null);
  }

  Future<void> _initDeepLinkHandler() async {
    _deepLinkChannel.setMethodCallHandler((call) async {
      if (call.method == 'onDeepLink') {
        _handleDeepLink(call.arguments?.toString());
      }
    });
    try {
      final pending = await _deepLinkChannel.invokeMethod<String>('getPendingDeepLink');
      _handleDeepLink(pending);
    } catch (_) {}
  }

  void _triggerOrderFocus(String? code, String kind) {
    final c = code?.trim() ?? '';
    if (c.isEmpty) return;
    _focusTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _focusedOrderCode = c;
      _focusedOrderType = kind;
    });
    _focusTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _focusedOrderCode = null;
          _focusedOrderType = null;
        });
      }
    });
  }

  void _handleDeepLink(String? raw) {
    if (raw == null || raw.trim().isEmpty) return;
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || uri.scheme.toLowerCase() != 'huhipos') return;
    final code = uri.queryParameters['code']?.trim();
    final kind = uri.queryParameters['type']?.trim();
    if (!mounted) return;
    setState(() {
      _tabIndex = 1;
      _kdsPeriod = 'today';
      _kdsPayFilter = 'all';
      _kdsSourceFilter = 'all';
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_kdsScrollCtrl.hasClients) {
        _kdsScrollCtrl.animateTo(0, duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
      }
    });
    _triggerOrderFocus(code, (kind != null && kind.isNotEmpty) ? kind : 'new');
  }

  Future<void> _initPushNotifications() async {
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);
      final token = await messaging.getToken();
      if (token != null && token.isNotEmpty) {
        await _saveFcmToken(token);
      }
      messaging.onTokenRefresh.listen((newToken) {
        if (newToken.isNotEmpty) _saveFcmToken(newToken);
      });
      FirebaseMessaging.onMessage.listen((msg) {
        final notif = msg.notification;
        if (notif != null && _soundOn) {
          _showLocalNotif(notif.title ?? 'HUHI POS', notif.body ?? 'Có đơn mới!');
        }
      });
    } catch (_) {
      // AltStore free Apple IDs do not have APNs entitlement; silently skip push setup.
    }
  }

  Future<void> _saveFcmToken(String token) async {
    try {
      final plat = defaultTargetPlatform == TargetPlatform.iOS
          ? 'ios'
          : (defaultTargetPlatform == TargetPlatform.android ? 'android' : 'web');
      await FirebaseFirestore.instance.collection('fcm_tokens').doc(token).set({
        'token': token,
        'platform': plat,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  Future<void> _startAndroidKeepAlive() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'huhi_keepalive',
        'HUHI Chạy ngầm',
        importance: Importance.low,
        priority: Priority.low,
        ongoing: true,
        autoCancel: false,
        playSound: false,
        enableVibration: false,
      ),
    );
    try {
      await kNotif.show(8888, 'HUHI POS đang chạy ngầm', 'Sẵn sàng nhận thông báo đơn mới & chuyển khoản', details);
    } catch (_) {}
  }

  Future<void> _initTts() async {
    await _tts.setLanguage('vi-VN');
    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(1.0);
  }

  Map<String, ModifierGroup> _mergedModifiers({bool includeUnavailable = false}) {
    final map = <String, ModifierGroup>{};
    kModifierGroups.forEach((id, g) {
      map[id] = ModifierGroup(
        id: g.id,
        name: g.name,
        required: g.required,
        maxSelect: g.maxSelect,
        allowQuantity: g.allowQuantity,
        options: g.options.map((o) => ModifierOption(o.name, o.price, available: o.available)).toList(),
      );
    });
    _modOverrides.forEach((id, raw) {
      if (raw['deleted'] == true) {
        map.remove(id);
      } else {
        final opts = (raw['options'] as List? ?? [])
            .where((o) => o is Map && (includeUnavailable || o['available'] != false))
            .map((o) => ModifierOption(
                  o['name']?.toString() ?? '',
                  (o['price'] as num? ?? 0).toInt(),
                  available: o['available'] != false,
                ))
            .toList();
        map[id] = ModifierGroup(
          id: id,
          name: raw['name']?.toString() ?? id,
          required: raw['required'] == true,
          maxSelect: (raw['maxSelect'] as num? ?? 10).toInt(),
          allowQuantity: raw['allowQuantity'] == true,
          options: opts,
        );
      }
    });
    return map;
  }

  void _handleOrdersDocs(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final list = <Map<String, dynamic>>[];
    bool ringNew = false;
    bool ringCancel = false;
    bool ringEdit = false;
    String? lastNewCode;
    String? lastCancelCode;
    String? lastEditCode;
    int paidAmount = 0;
    String? newTitle;
    String? newBody;
    final grabAutoPrintQueue = <Map<String, dynamic>>[];

    for (final d in docs) {
      final data = {'id': d.id, ...d.data()};
      list.add(data);
      final status = data['status']?.toString() ?? '';
      final sig = jsonEncode({
        'items': data['items'] ?? [],
        'totalAmount': data['totalAmount'] ?? 0,
        'shippingFee': data['shippingFee'] ?? 0,
        'discount': data['discount'] ?? 0,
        'note': data['note'] ?? '',
      });

      if (!_firstOrders && !_seenOrders.contains(d.id) && (status == 'new' || status == 'doing')) {
        ringNew = true;
        lastNewCode = data['orderCode']?.toString();
        final isGrabOrd = data['source'] == 'grab';
        newTitle = '${isGrabOrd ? "Đơn Grab mới" : "Đơn mới"} #${data['orderCode']} · ${fmtVnd(data['totalAmount'] ?? 0)}';
        final items = (data['items'] as List? ?? []).map((i) => '${i['qty']}× ${i['name']}').join(', ');
        newBody = '${data['customerName'] ?? 'Khách'} · $items';
        if (isGrabOrd && status == 'new' && !_printedGrabIds.contains(d.id)) {
          _printedGrabIds.add(d.id);
          grabAutoPrintQueue.add(data);
        }
      } else if (!_firstOrders && _seenOrders.contains(d.id)) {
        final prevStatus = _orderStatuses[d.id];
        final prevSig = _orderSignatures[d.id];
        if (prevStatus != 'cancelled' && status == 'cancelled') {
          ringCancel = true;
          lastCancelCode = data['orderCode']?.toString();
        } else if (status != 'cancelled' && prevSig != null && prevSig != sig) {
          ringEdit = true;
          lastEditCode = data['orderCode']?.toString();
        }
      }
      if (!_firstOrders && data['paymentStatus'] == 'paid' && !_paidOrders.contains(d.id) && data['source'] == 'qr') {
        paidAmount = (data['totalAmount'] as num? ?? 0).toInt();
      }
      if (data['paymentStatus'] == 'paid') _paidOrders.add(d.id);
      _seenOrders.add(d.id);
      _orderStatuses[d.id] = status;
      _orderSignatures[d.id] = sig;
    }
    _firstOrders = false;
    list.sort((a, b) {
      final ta = (a['createdAt'] as Timestamp?)?.seconds ?? 0;
      final tb = (b['createdAt'] as Timestamp?)?.seconds ?? 0;
      return tb.compareTo(ta);
    });
    if (mounted) {
      setState(() {
        _orders = list;
        if (_kdsPeriod == 'today') _rangeOrders = list;
      });
    }
    if (ringNew) {
      _triggerOrderFocus(lastNewCode, 'new');
      if (_orderNotifOn) {
        _playAsset('co-don.wav');
        if (newTitle != null) _showLocalNotif(newTitle, newBody ?? '');
      }
    } else if (ringCancel) {
      _triggerOrderFocus(lastCancelCode, 'cancel');
      if (_orderNotifOn) _playAsset('huy-don.wav');
    } else if (ringEdit) {
      _triggerOrderFocus(lastEditCode, 'edit');
      if (_orderNotifOn) _playAsset('doi-mon.wav');
    } else if (paidAmount > 0) {
      if (_bankNotifOn) _playMoneyReceived(paidAmount);
    }
    if (grabAutoPrintQueue.isNotEmpty) {
      _enqueueGrabAutoPrint(grabAutoPrintQueue);
    }
  }

  Future<void> _grabPrintChain = Future.value();
  void _enqueueGrabAutoPrint(List<Map<String, dynamic>> queue) {
    _grabPrintChain = _grabPrintChain.then((_) async {
      final pSvc = HuhiPrinterService.instance;
      if (!pSvc.bill.autoPrintGrab && !pSvc.label.autoPrintGrab) return;
      final sp = await SharedPreferences.getInstance();
      final saved = (sp.getStringList('huhi_printed_grab_ids') ?? const <String>[]).toSet();
      _printedGrabIds.addAll(saved);
      for (final gOrd in queue) {
        final gid = (gOrd['id'] ?? '').toString();
        if (gid.isEmpty) continue;
        if (saved.contains(gid)) continue;
        saved.add(gid);
        _printedGrabIds.add(gid);
        final keep = saved.length > 200 ? saved.skip(saved.length - 200).toList() : saved.toList();
        await sp.setStringList('huhi_printed_grab_ids', keep);
        if (pSvc.bill.isConfigured && pSvc.bill.autoPrintGrab) {
          await _printOrderBill(gOrd, silentOk: true);
        }
        if (pSvc.label.isConfigured && pSvc.label.autoPrintGrab) {
          await _printOrderLabels(gOrd, silentOk: true);
        }
      }
    }).catchError((_) {});
  }

  void _listenFirestore() {
    final day = vnDayKey();
    _subOrders = FirebaseFirestore.instance
        .collection('orders')
        .where('dayKey', isEqualTo: day)
        .snapshots()
        .listen(
      (snap) => _handleOrdersDocs(snap.docs),
      onError: (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi đồng bộ đơn: $e')));
        }
      },
    );

    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
      try {
        final snap = await FirebaseFirestore.instance
            .collection('orders')
            .where('dayKey', isEqualTo: vnDayKey())
            .get(const GetOptions(source: Source.server));
        _handleOrdersDocs(snap.docs);
      } catch (_) {}
    });

    _subBank = FirebaseFirestore.instance
        .collection('bank_events')
        .where('dayKey', isEqualTo: day)
        .snapshots()
        .listen((snap) {
      final rawList = <Map<String, dynamic>>[];
      for (final d in snap.docs) {
        rawList.add({'id': d.id, ...d.data()});
      }
      int eventTs(Map<String, dynamic> e) {
        for (final k in ['createdAt', 'receivedAt', 'timestamp', 'transactionDate']) {
          final v = e[k];
          if (v is Timestamp) return v.millisecondsSinceEpoch;
          if (v is int) return v;
        }
        return 0;
      }
      rawList.sort((a, b) => eventTs(b).compareTo(eventTs(a)));

      final seenSig = <String>{};
      final allEvs = <Map<String, dynamic>>[];
      final unreadEvs = <Map<String, dynamic>>[];
      int newAmt = 0;
      String? newContent;

      for (final data in rawList) {
        final sig = '${data['amount'] ?? 0}|${(data['content'] ?? '').toString().trim()}';
        if (seenSig.contains(sig)) continue;
        seenSig.add(sig);
        allEvs.add(data);
        final id = data['id'] as String;
        if (data['acknowledged'] != true && !_dismissedBank.contains(id)) {
          unreadEvs.add(data);
          if (!_firstBank && !_seenBank.contains(id)) {
            newAmt = (data['amount'] as num? ?? 0).toInt();
            newContent = data['content']?.toString();
          }
        }
        _seenBank.add(id);
      }
      _firstBank = false;
      if (mounted) {
        setState(() {
          _rawBankIds = rawList.map((e) => e['id'] as String).toList();
          _allBankEvents = allEvs;
          _bankEvents = unreadEvs;
        });
      }
      if (newAmt > 0 && _bankNotifOn) {
        if (unreadEvs.isNotEmpty && mounted) {
          _bankPopupTimer?.cancel();
          setState(() => _popupBankEvent = unreadEvs.first);
          _bankPopupTimer = Timer(const Duration(seconds: 5), () {
            if (mounted) setState(() => _popupBankEvent = null);
          });
        }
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

    _subMods = FirebaseFirestore.instance.collection('menu_config').doc('modifiers').snapshots().listen((snap) {
      if (snap.exists && mounted) {
        final raw = snap.data()?['groups'] as Map<String, dynamic>? ?? {};
        setState(() => _modOverrides = raw.map((k, v) => MapEntry(k, Map<String, dynamic>.from(v as Map))));
      }
    });

    _subHours = FirebaseFirestore.instance.collection('menu_config').doc('hours').snapshots().listen((snap) {
      if (snap.exists && mounted) {
        setState(() => _shopHours = {'enabled': true, 'openTime': '17:00', 'closeTime': '22:00', ...?snap.data()});
      }
    });

    _subGift = FirebaseFirestore.instance.collection('menu_config').doc('gift').snapshots().listen((snap) {
      if (snap.exists && mounted) {
        final next = {'enabled': false, 'minAmount': 100000, 'giftName': '1 móc khóa HUHI', ...?snap.data()};
        setState(() {
          _shopGift = next;
          _giftMinCtrl.text = '${next['minAmount'] ?? 100000}';
          _giftNameCtrl.text = next['giftName']?.toString() ?? '1 móc khóa HUHI';
        });
      }
    });

    _subTables = FirebaseFirestore.instance.collection('menu_config').doc('tables').snapshots().listen((snap) {
      if (mounted) {
        final list = (snap.data()?['tables'] as List? ?? []).map((e) => e.toString()).toList();
        setState(() => _shopTables = list);
      }
    });
    _subReceiptTpls = FirebaseFirestore.instance.collection('menu_config').doc('receipt_templates').snapshots().listen((snap) async {
      if (!snap.exists) return;
      final data = snap.data() ?? {};
      final svc = HuhiPrinterService.instance;
      if (data['pos'] is Map) {
        svc.template = ReceiptTemplate.fromJson(Map<String, dynamic>.from(data['pos'] as Map));
      }
      if (data['grab'] is Map) {
        svc.templateGrab = ReceiptTemplate.fromJson(Map<String, dynamic>.from(data['grab'] as Map), defaultPrices: true);
      }
      await svc.save();
      if (mounted) setState(() {});
    });

    if (_isAdmin) {
      _subStaff = FirebaseFirestore.instance.collection('staff_accounts').snapshots().listen((snap) {
        if (mounted) {
          setState(() => _staffAccounts = snap.docs.map((d) => {'id': d.id, ...d.data()}).toList());
        }
      });
    }
  }

  String _fmtIso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _loadRangeOrders(String period, {DateTimeRange? customRange, bool forRev = false}) async {
    if (period == 'today') {
      if (mounted) {
        setState(() {
          if (forRev) {
            _revRangeOrders = _orders;
          } else {
            _rangeOrders = _orders;
          }
        });
      }
      return;
    }
    QuerySnapshot<Map<String, dynamic>> snap;
    final col = FirebaseFirestore.instance.collection('orders');
    final nowVn = DateTime.now().toUtc().add(const Duration(hours: 7));
    if (period == 'yesterday') {
      snap = await col.where('dayKey', isEqualTo: vnDayKey(-1)).get();
    } else if (period == '7days') {
      snap = await col.where('dayKey', isGreaterThanOrEqualTo: vnDayKey(-6)).get();
    } else if (period == 'month') {
      final ym = vnDayKey(0).substring(0, 7);
      snap = await col.where('dayKey', isGreaterThanOrEqualTo: '$ym-01').get();
    } else if (period == 'prev_month') {
      final firstThis = DateTime(nowVn.year, nowVn.month, 1);
      final lastPrev = firstThis.subtract(const Duration(days: 1));
      final firstPrev = DateTime(lastPrev.year, lastPrev.month, 1);
      snap = await col
          .where('dayKey', isGreaterThanOrEqualTo: _fmtIso(firstPrev))
          .where('dayKey', isLessThanOrEqualTo: _fmtIso(lastPrev))
          .get();
    } else if (period == 'quarter') {
      final qStartMonth = ((nowVn.month - 1) ~/ 3) * 3 + 1;
      final qStart = DateTime(nowVn.year, qStartMonth, 1);
      snap = await col.where('dayKey', isGreaterThanOrEqualTo: _fmtIso(qStart)).get();
    } else if (period == 'year') {
      snap = await col.where('dayKey', isGreaterThanOrEqualTo: '${nowVn.year}-01-01').get();
    } else if (period == 'custom' && (customRange ?? _revCustomRange) != null) {
      final r = customRange ?? _revCustomRange!;
      snap = await col
          .where('dayKey', isGreaterThanOrEqualTo: _fmtIso(r.start))
          .where('dayKey', isLessThanOrEqualTo: _fmtIso(r.end))
          .get();
    } else {
      snap = await col.orderBy('createdAt', descending: true).limit(1000).get();
    }
    final list = snap.docs.map((d) => {'id': d.id, ...d.data()}).toList();
    list.sort((a, b) {
      final ta = (a['createdAt'] as Timestamp?)?.seconds ?? 0;
      final tb = (b['createdAt'] as Timestamp?)?.seconds ?? 0;
      return tb.compareTo(ta);
    });
    if (mounted) {
      setState(() {
        if (forRev) {
          _revRangeOrders = list;
        } else {
          _rangeOrders = list;
        }
      });
    }
  }

  Future<void> _playAsset(String file) async {
    if (!_soundOn) return;
    try {
      await _player.stop();
      await _player.play(AssetSource(file));
    } catch (_) {}
  }

  Future<void> _playMoneyReceived(int amount) async {
    if (!_soundOn) return;
    try {
      await _player.stop();
      await _player.play(AssetSource('ting.wav'));
      await Future.delayed(const Duration(milliseconds: 450));
      await _tts.stop();
      await _tts.speak('Đã nhận ${NumberFormat('#,###', 'vi_VN').format(amount)} đồng');
    } catch (_) {}
  }

  Future<void> _showLocalNotif(String title, String body) async {
    const details = NotificationDetails(
      android: AndroidNotificationDetails('huhi_orders', 'Đơn hàng HUHI', importance: Importance.max, priority: Priority.high),
      iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
    );
    try {
      await kNotif.show(DateTime.now().millisecondsSinceEpoch ~/ 1000, title, body, details);
    } catch (_) {}
  }

  @override
  void dispose() {
    _subOrders?.cancel();
    _subBank?.cancel();
    _subMenu?.cancel();
    _subMods?.cancel();
    _subHours?.cancel();
    _subGift?.cancel();
    _subTables?.cancel();
    _subReceiptTpls?.cancel();
    _subStaff?.cancel();
    _syncTimer?.cancel();
    _focusTimer?.cancel();
    _bankPopupTimer?.cancel();
    _kdsScrollCtrl.dispose();
    _player.dispose();
    _tts.stop();
    _posCustCtrl.dispose();
    _posSearchCtrl.dispose();
    _menuSearchCtrl.dispose();
    _giftMinCtrl.dispose();
    _giftNameCtrl.dispose();
    super.dispose();
  }

  List<MenuCategoryData> _mergedCategories({bool includeHidden = false}) {
    final cats = <MenuCategoryData>[];
    for (final c in kBaseCategories) {
      final items = <MenuItemData>[];
      for (final item in c.items) {
        final ov = _menuOverrides[item.id];
        if (ov?['deleted'] == true) continue;
        final avail = ov != null ? (ov['available'] != false) : true;
        if (!includeHidden && !avail) continue;
        items.add(MenuItemData(
          id: item.id,
          categoryId: c.id,
          name: ov?['name']?.toString() ?? item.name,
          price: (ov?['price'] as num?)?.toInt() ?? item.price,
          description: ov?['description']?.toString() ?? item.description,
          image: ov?['image']?.toString() ?? '',
          modifierIds: (ov?['modifierIds'] as List?)?.cast<String>() ?? item.modifierIds,
          available: avail,
        ));
      }
      _menuOverrides.forEach((id, ov) {
        if (ov['deleted'] != true && ov['isCustom'] == true && (ov['categoryId'] ?? kBaseCategories.first.id) == c.id) {
          final avail = ov['available'] != false;
          if (!includeHidden && !avail) return;
          if (!items.any((x) => x.id == id)) {
            items.add(MenuItemData(
              id: id,
              categoryId: c.id,
              name: ov['name']?.toString() ?? id,
              price: (ov['price'] as num? ?? 0).toInt(),
              description: ov['description']?.toString() ?? '',
              image: ov['image']?.toString() ?? '',
              modifierIds: (ov['modifierIds'] as List?)?.cast<String>() ?? const [],
              available: avail,
              isCustom: true,
            ));
          }
        }
      });
      if (includeHidden || items.isNotEmpty) {
        cats.add(MenuCategoryData(c.id, c.name, items));
      }
    }
    return cats;
  }

  Future<void> _dismissAllBankEvents() async {
    final ids = {..._rawBankIds, ..._bankEvents.map((e) => e['id'] as String)}.toList();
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titles = ['Tổng quan', 'Đơn hàng', _editingOrder != null ? 'Sửa đơn #${_editingOrder!['orderCode']}' : 'Tạo đơn', 'Thực đơn', 'Nhiều hơn'];
    final kbOpen = MediaQuery.of(context).viewInsets.bottom > 100;

    return Stack(
      children: [
        Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        systemOverlayStyle: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        title: Row(
          children: [
            ClipRRect(borderRadius: BorderRadius.circular(9), child: Image.asset('assets/icon.png', width: 32, height: 32)),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titles[_tabIndex], style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                Text('Hôm nay: ${vnDayKey().split('-').reversed.join('/')}', style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.black54)),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _soundOn ? 'Đang bật âm thanh' : 'Đang tắt âm thanh',
            icon: Icon(_soundOn ? Icons.volume_up : Icons.volume_off, color: _soundOn ? const Color(0xFF16A34A) : Colors.grey),
            onPressed: () => setState(() => _soundOn = !_soundOn),
          ),
          IconButton(
            tooltip: 'Thông báo đơn & chuyển khoản',
            icon: Badge(
              label: Text('${_bankEvents.length}'),
              isLabelVisible: _bankEvents.isNotEmpty,
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: _showNotificationsSheet,
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? const [Color(0xFF1A1408), Color(0xFF0F0E13), Color(0xFF06070A)]
                      : const [Color(0xFFFDF6D8), Color(0xFFF5DF9D), Color(0xFFE4BE63)],
                ),
              ),
            ),
          ),
          Positioned(
            top: -70,
            left: -70,
            child: Container(
              width: 340,
              height: 340,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    (isDark ? const Color(0xFFFBBF24) : const Color(0xFFFFFFFF)).withOpacity(isDark ? 0.26 : 0.55),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -60,
            right: -90,
            child: Container(
              width: 380,
              height: 380,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    (isDark ? const Color(0xFFD97706) : const Color(0xFFF59E0B)).withOpacity(isDark ? 0.24 : 0.26),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          if (isDark)
            Positioned(
              bottom: -40,
              left: -40,
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFF59E0B).withOpacity(0.16),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                Expanded(
                  child: IndexedStack(
                    index: _tabIndex,
                    children: [
                      _buildOverviewTab(isDark),
                      _buildKdsTab(isDark),
                      _buildPosTab(isDark, kbOpen: kbOpen),
                      _buildMenuEditorTab(isDark),
                      _buildMoreTab(isDark),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildLiquidGlassNav(isDark),
        ),
        if (_popupBankEvent != null)
          Positioned(
            top: MediaQuery.of(context).padding.top + 6,
            left: 12,
            right: 12,
            child: Material(
              type: MaterialType.transparency,
              child: _buildBankPopup(_popupBankEvent!),
            ),
          ),
      ],
    );
  }

  Widget _buildLiquidGlassNav(bool isDark) {
    final items = [
      (Icons.bar_chart_rounded, 'Tổng quan', 0),
      (Icons.receipt_long_rounded, 'Đơn hàng', 1),
      (Icons.add_rounded, 'Tạo đơn', 2),
      (Icons.restaurant_menu_rounded, 'Thực đơn', 3),
      (Icons.grid_view_rounded, 'Nhiều hơn', 4),
    ];
    final sysBottom = MediaQuery.of(context).padding.bottom;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final screenSize = MediaQuery.sizeOf(context);
    final bottomPad = sysBottom > 0 ? (sysBottom * 0.45).clamp(6.0, 16.0) : 8.0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _dockKey.currentContext;
      if (ctx == null) return;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      final pos = box.localToGlobal(Offset.zero);
      final rectPx = Rect.fromLTWH(pos.dx * dpr, pos.dy * dpr, box.size.width * dpr, box.size.height * dpr);
      if (_dockRectPx == null ||
          (_dockRectPx!.left - rectPx.left).abs() > 1.0 ||
          (_dockRectPx!.top - rectPx.top).abs() > 1.0 ||
          (_dockRectPx!.width - rectPx.width).abs() > 1.0 ||
          (_dockRectPx!.height - rectPx.height).abs() > 1.0) {
        if (mounted) setState(() => _dockRectPx = rectPx);
      }
    });
    final fallbackRectPx = Rect.fromLTWH(
      10 * dpr,
      (screenSize.height - bottomPad - 58) * dpr,
      (screenSize.width - 20) * dpr,
      58 * dpr,
    );
    final dockRectPx = _dockRectPx ?? fallbackRectPx;
    return ValueListenableBuilder<double>(
      valueListenable: kGlassOpacity,
      builder: (_, glassAlpha, __) {
        final blurAmt = 1.2 + glassAlpha * 16.0;
        ImageFilter glassFilter;
        final prog = kLiquidGlassProgram;
        if (prog != null) {
          final shader = prog.fragmentShader();
          shader.setFloat(2, dockRectPx.left);
          shader.setFloat(3, dockRectPx.top);
          shader.setFloat(4, dockRectPx.width);
          shader.setFloat(5, dockRectPx.height);
          shader.setFloat(6, glassAlpha);
          shader.setFloat(7, isDark ? 1.0 : 0.0);
          shader.setFloat(8, dpr);
          glassFilter = ImageFilter.shader(shader);
        } else {
          glassFilter = ImageFilter.compose(
            outer: ImageFilter.blur(sigmaX: blurAmt, sigmaY: blurAmt),
            inner: ImageFilter.matrix(
              Matrix4.diagonal3Values(1.06, 1.06, 1.0).storage,
              filterQuality: FilterQuality.medium,
            ),
          );
        }
        final hasPosData = _posCart.isNotEmpty ||
        _posShippingFee > 0 ||
        _posDiscount > 0 ||
        _posOrderNote.isNotEmpty ||
        _posCustCtrl.text.trim().isNotEmpty ||
        _posTableName.isNotEmpty ||
        _editingOrder != null;

    Widget buildResetOrderBtn({double vPad = 4}) {
      if (!hasPosData) return const SizedBox.shrink();
      return GestureDetector(
        onTap: _confirmResetPosOrder,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: vPad),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF7F1D1D).withOpacity(0.45) : const Color(0xFFFEE2E2),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: isDark ? const Color(0xFFF87171).withOpacity(0.55) : const Color(0xFFFCA5A5)),
          ),
          child: Text(
            '↺ Đơn mới',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626),
            ),
          ),
        ),
      );
    }

    return Padding(
          padding: EdgeInsets.fromLTRB(10, 0, 10, bottomPad),
          child: Container(
            key: _dockKey,
            height: 58,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(isDark ? 0.56 : 0.22),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: BackdropFilter(
                filter: glassFilter,
                child: Container(
                  height: 58,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: prog != null ? Colors.transparent : (isDark ? const Color(0xFFFFEBAF).withOpacity(0.08) : Colors.white.withOpacity(glassAlpha)),
                    border: Border.all(
                      color: isDark ? const Color(0xFFFDE047).withOpacity(0.24) : Colors.white.withOpacity(0.75),
                      width: 0.5,
                    ),
                  ),
                  child: Row(
                    children: items.map((it) {
                      final (icon, label, idx) = it;
                      if (idx == 2) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          child: GestureDetector(
                            onTap: () => setState(() => _tabIndex = 2),
                            child: Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [Color(0xFFFB923C), Color(0xFFD97706)],
                                ),
                                border: Border.all(color: Colors.white.withOpacity(0.75), width: 0.5),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFD97706).withOpacity(0.45),
                                    blurRadius: 14,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
                            ),
                          ),
                        );
                      }
                      final active = _tabIndex == idx;
                      final fg = active ? Colors.white : (isDark ? const Color(0xFFFDE68A) : const Color(0xFF3B2808));
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _tabIndex = idx),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            height: 46,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              gradient: active
                                  ? const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [Color(0xFFFBBF24), Color(0xFFD97706)],
                                    )
                                  : null,
                              border: active ? Border.all(color: Colors.white.withOpacity(0.65), width: 0.5) : null,
                              boxShadow: active
                                  ? [BoxShadow(color: const Color(0xFFF59E0B).withOpacity(0.42), blurRadius: 12, offset: const Offset(0, 4))]
                                  : null,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(icon, size: 18, color: fg),
                                const SizedBox(height: 1),
                                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 9.0, fontWeight: FontWeight.w700, color: fg)),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBankPopup(Map<String, dynamic> ev) {
    final amt = (ev['amount'] as num? ?? 0).toInt();
    final candidate = _orders.cast<Map<String, dynamic>?>().firstWhere(
          (o) => o!['paymentMethod'] == 'vietqr' && o['paymentStatus'] != 'paid' && o['totalAmount'] == amt && o['status'] != 'cancelled',
          orElse: () => null,
        );
    final isDarkPopup = Theme.of(context).brightness == Brightness.dark;
    final glassFilter = ImageFilter.blur(sigmaX: 30, sigmaY: 30);

    final titleColor = isDarkPopup ? const Color(0xFFDCFCE7) : const Color(0xFF166534);
    final subColor = isDarkPopup ? const Color(0xFFBBF7D0) : const Color(0xFF14532D);

    return ValueListenableBuilder<double>(
      valueListenable: kPopupGlassOpacity,
      builder: (_, rawAlpha, __) {
        final fixedAlpha = (rawAlpha + 0.18).clamp(0.48, 0.90);
        return TweenAnimationBuilder<double>(
      key: ValueKey('bank_anim_${ev['id']}'),
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 480),
      curve: Curves.easeOutBack,
      builder: (_, t, child) {
        if (t >= 0.999) return child!;
        final op = t.clamp(0.0, 1.0);
        final dy = -78.0 * (1.0 - t);
        final sc = 0.90 + 0.10 * t;
        return Opacity(
          opacity: op,
          child: Transform.translate(
            offset: Offset(0, dy),
            child: Transform.scale(scale: sc, alignment: Alignment.topCenter, child: child),
          ),
        );
      },
      child: Dismissible(
        key: ValueKey('bank_popup_up_${ev['id']}'),
        direction: DismissDirection.up,
        onDismissed: (_) => _closeBankPopup(),
        child: Dismissible(
          key: ValueKey('bank_popup_${ev['id']}'),
          direction: DismissDirection.horizontal,
          onDismissed: (_) => _closeBankPopup(),
          child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF16A34A).withOpacity(isDarkPopup ? 0.35 : 0.24),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: BackdropFilter(
              filter: glassFilter,
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 11, 8, 11),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  color: isDarkPopup
                      ? const Color(0xFF14532D).withOpacity(fixedAlpha)
                      : const Color(0xFFDCFCE7).withOpacity(fixedAlpha),
                  border: Border.all(
                    color: isDarkPopup
                        ? const Color(0xFF4ADE80).withOpacity(0.45)
                        : Colors.white.withOpacity(0.75),
                    width: 1.3,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('💰 MB Bank vừa nhận +${fmtVnd(amt)}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: titleColor)),
                          const SizedBox(height: 2),
                          Text('ND: ${ev['content'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: subColor)),
                          if (candidate != null) ...[
                            const SizedBox(height: 6),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF16A34A),
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () async {
                                final ordId = candidate['id'] as String;
                                await FirebaseFirestore.instance.collection('orders').doc(ordId).update({'paymentStatus': 'paid'});
                                _closeBankPopup();
                                await _dismissAllBankEvents();
                              },
                              child: Text('Gắn #${candidate['orderCode']}'),
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Đóng',
                      icon: Icon(Icons.close, size: 20, color: titleColor),
                      onPressed: _closeBankPopup,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
    );
      },
    );
  }

  void _showNotificationsSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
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
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Đánh dấu tất cả đã đọc',
                            icon: const Icon(Icons.done_all),
                            onPressed: () async {
                              await _dismissAllBankEvents();
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                          ),
                          IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                        ],
                      ),
                    ],
                  ),
                ),
                StatefulBuilder(
                  builder: (_, setSheet) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    child: Column(
                      children: [
                        SwitchListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                          title: const Text('🔔 Thông báo đơn hàng', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                          value: _orderNotifOn,
                          onChanged: (v) async {
                            await _setOrderNotif(v);
                            setSheet(() {});
                          },
                        ),
                        SwitchListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                          title: const Text('💰 Thông báo chuyển tiền', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                          value: _bankNotifOn,
                          onChanged: (v) async {
                            await _setBankNotif(v);
                            setSheet(() {});
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                TabBar(
                  labelColor: const Color(0xFFD97706),
                  indicatorColor: const Color(0xFFD97706),
                  tabs: [
                    Tab(text: 'Đơn (${_orders.length})'),
                    Tab(text: 'Chuyển khoản (${_allBankEvents.length})'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _orders.isEmpty
                          ? const Center(child: Text('Chưa có đơn nào hôm nay.'))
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
                                final itemsText = (o['items'] as List? ?? []).map((it) => '${it['qty']}× ${it['name']}').join(', ');
                                return Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(child: Text('#${o['orderCode']} · ${o['customerName'] ?? 'Khách'} ($timeStr)', style: const TextStyle(fontWeight: FontWeight.w800))),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                              decoration: BoxDecoration(color: stBg, borderRadius: BorderRadius.circular(20)),
                                              child: Text(stLabel, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: stFg)),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(itemsText, style: const TextStyle(fontSize: 12.5)),
                                        const SizedBox(height: 4),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(o['paymentStatus'] == 'paid' ? '✓ Đã thanh toán' : 'Chưa thanh toán',
                                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: o['paymentStatus'] == 'paid' ? Colors.green : Colors.orange)),
                                            Text(fmtVnd(o['totalAmount'] ?? 0), style: const TextStyle(fontWeight: FontWeight.w800)),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                      _allBankEvents.isEmpty
                          ? const Center(child: Text('Chưa có tin chuyển khoản nào hôm nay.'))
                          : ListView.separated(
                              padding: const EdgeInsets.all(12),
                              itemCount: _allBankEvents.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 8),
                              itemBuilder: (_, i) {
                                final ev = _allBankEvents[i];
                                final amt = (ev['amount'] as num? ?? 0).toInt();
                                final isRead = ev['acknowledged'] == true || _dismissedBank.contains(ev['id']);
                                final ts = ev['createdAt'] as Timestamp?;
                                final timeStr = ts != null ? DateFormat('HH:mm').format(ts.toDate()) : '';
                                return Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text('+${fmtVnd(amt)}${timeStr.isNotEmpty ? ' · $timeStr' : ''}',
                                                style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF16A34A), fontSize: 15)),
                                            Text(isRead ? 'Đã xem' : 'Mới', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: isRead ? Colors.grey : Colors.green)),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text('ND: ${ev['content'] ?? '(không có)'}', style: const TextStyle(fontSize: 12.5)),
                                      ],
                                    ),
                                  ),
                                );
                              },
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

  // ==========================================
  // TAB 1: ĐƠN HÀNG (Knote Orders + Bếp)
  // ==========================================
  Future<T?> _showLiquidGlassSheet<T>(Widget child, {double? opacity}) {
    final effectiveOpacity = opacity ?? kPopupGlassOpacity.value;
    final isDarkBarrier = Theme.of(context).brightness == Brightness.dark;
    return showModalBottomSheet<T>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(isDarkBarrier ? 0.35 : 0.12),
      isScrollControlled: true,
      builder: (ctx) {
        final isDarkSheet = Theme.of(ctx).brightness == Brightness.dark;
        final sz = MediaQuery.sizeOf(ctx);
        final glassFilter = ImageFilter.blur(sigmaX: 22, sigmaY: 22);
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          child: BackdropFilter(
            filter: glassFilter,
            child: Container(
              constraints: BoxConstraints(maxHeight: sz.height * 0.85),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
                color: (isDarkSheet ? const Color(0xFF0F172A) : Colors.white).withOpacity(effectiveOpacity),
                border: Border(
                  top: BorderSide(
                    color: isDarkSheet ? Colors.white.withOpacity(0.22) : Colors.white.withOpacity(0.82),
                    width: 1.3,
                  ),
                ),
              ),
              child: SafeArea(top: false, child: child),
            ),
          ),
        );
      },
    );
  }

  Future<DateTimeRange?> _pickKnoteDateRange(BuildContext hostContext, {DateTimeRange? initial}) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    DateTime start = initial != null ? DateTime(initial.start.year, initial.start.month, initial.start.day) : today.subtract(const Duration(days: 6));
    DateTime? end = initial != null ? DateTime(initial.end.year, initial.end.month, initial.end.day) : today;
    DateTime viewMonth = DateTime((end ?? start).year, (end ?? start).month, 1);
    bool pickingYear = false;
    String fmtD(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

    return _showLiquidGlassSheet<DateTimeRange>(
      StatefulBuilder(
        builder: (ctx, setS) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final pillBg = isDark ? const Color(0xFF1E293B).withOpacity(0.85) : const Color(0xFFF1F5F9).withOpacity(0.90);
          final bandBg = isDark ? const Color(0xFF1D4ED8).withOpacity(0.32) : const Color(0xFFDBEAFE);
          final subText = isDark ? Colors.white60 : const Color(0xFF64748B);
          final daysInMonth = DateUtils.getDaysInMonth(viewMonth.year, viewMonth.month);
          final firstWeekdayOffset = viewMonth.weekday % 7; // Sunday = 0, Monday = 1, ...
          final totalCells = ((firstWeekdayOffset + daysInMonth + 6) ~/ 7) * 7;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(color: subText.withOpacity(0.35), borderRadius: BorderRadius.circular(99)),
                ),
                Row(
                  children: [
                    const Expanded(child: Text('Chọn khoảng thời gian', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
                    InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => Navigator.pop(ctx),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: pillBg),
                        child: Icon(Icons.close, size: 18, color: isDark ? Colors.white70 : const Color(0xFF475569)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(color: pillBg, borderRadius: BorderRadius.circular(14)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('Từ  ', style: TextStyle(fontSize: 14, color: subText)),
                      Text(fmtD(start), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                      Text('   đến   ', style: TextStyle(fontSize: 14, color: subText)),
                      Text(fmtD(end ?? start), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => setS(() {
                        if (pickingYear) {
                          viewMonth = DateTime(viewMonth.year - 1, viewMonth.month, 1);
                        } else {
                          viewMonth = DateTime(viewMonth.year, viewMonth.month - 1, 1);
                        }
                      }),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: pillBg),
                        child: const Icon(Icons.chevron_left, size: 20),
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => setS(() => pickingYear = !pickingYear),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('Tháng ${viewMonth.month}, ${viewMonth.year}', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                            const SizedBox(width: 4),
                            Icon(pickingYear ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down, size: 18),
                          ],
                        ),
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => setS(() {
                        if (pickingYear) {
                          viewMonth = DateTime(viewMonth.year + 1, viewMonth.month, 1);
                        } else {
                          viewMonth = DateTime(viewMonth.year, viewMonth.month + 1, 1);
                        }
                      }),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: pillBg),
                        child: const Icon(Icons.chevron_right, size: 20),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (pickingYear)
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: 21,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      childAspectRatio: 2.35,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 12,
                    ),
                    itemBuilder: (_, idx) {
                      final yr = 2018 + idx;
                      final selected = yr == viewMonth.year;
                      return InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => setS(() {
                          viewMonth = DateTime(yr, viewMonth.month, 1);
                          pickingYear = false;
                        }),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            color: selected ? const Color(0xFFD97706) : Colors.transparent,
                          ),
                          child: Text(
                            '$yr',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                              color: selected ? Colors.white : null,
                            ),
                          ),
                        ),
                      );
                    },
                  )
                else ...[
                  Row(
                    children: [
                      for (final w in ['CN', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7'])
                        Expanded(
                          child: Center(
                            child: Text(w, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: subText)),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (int row = 0; row < totalCells ~/ 7; row++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          for (int col = 0; col < 7; col++)
                            Expanded(
                              child: Builder(
                                builder: (_) {
                                  final cellIndex = row * 7 + col;
                                  final dayNum = cellIndex - firstWeekdayOffset + 1;
                                  if (dayNum < 1 || dayNum > daysInMonth) {
                                    return const SizedBox(height: 40);
                                  }
                                  final cellDate = DateTime(viewMonth.year, viewMonth.month, dayNum);
                                  final effEnd = end ?? start;
                                  final isStart = sameDay(cellDate, start);
                                  final isEnd = sameDay(cellDate, effEnd);
                                  final isEndpoint = isStart || isEnd;
                                  final inRange = !cellDate.isBefore(start) && !cellDate.isAfter(effEnd);
                                  final isToday = sameDay(cellDate, today);

                                  return GestureDetector(
                                    onTap: () {
                                      setS(() {
                                        if (end != null) {
                                          start = cellDate;
                                          end = null;
                                        } else if (cellDate.isBefore(start)) {
                                          end = start;
                                          start = cellDate;
                                        } else {
                                          end = cellDate;
                                        }
                                      });
                                    },
                                    child: Container(
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: inRange && !sameDay(start, effEnd) ? bandBg : Colors.transparent,
                                        borderRadius: BorderRadius.horizontal(
                                          left: isStart ? const Radius.circular(999) : Radius.zero,
                                          right: isEnd ? const Radius.circular(999) : Radius.zero,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Container(
                                        width: 38,
                                        height: 38,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: isEndpoint ? const Color(0xFFD97706) : Colors.transparent,
                                          border: !isEndpoint && isToday
                                              ? Border.all(color: const Color(0xFFD97706), width: 1.4)
                                              : null,
                                        ),
                                        child: Text(
                                          '$dayNum',
                                          style: TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: isEndpoint || isToday ? FontWeight.w700 : FontWeight.w500,
                                            color: isEndpoint ? Colors.white : null,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFD97706),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                    ),
                    onPressed: () {
                      final finalEnd = end ?? start;
                      Navigator.pop(ctx, DateTimeRange(start: start, end: finalEnd));
                    },
                    child: const Text('Xác nhận', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildFilterDropdown({
    required bool isDark,
    required String title,
    required String label,
    required String value,
    required List<(String, String)> options,
    required ValueChanged<String> onChanged,
  }) {
    final isActive = value != 'all' && value != 'today';
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: () {
        _showLiquidGlassSheet(
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                    IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
                  ],
                ),
                for (final opt in options)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                    title: Text(opt.$2, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500)),
                    trailing: opt.$1 == value ? const Icon(Icons.check, color: Color(0xFFD97706)) : null,
                    onTap: () {
                      Navigator.pop(context);
                      onChanged(opt.$1);
                    },
                  ),
              ],
            ),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFFD97706) : (isDark ? const Color(0xFF1E293B) : Colors.white),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: isActive ? const Color(0xFFD97706) : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0))),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: isActive ? Colors.white : null)),
            const SizedBox(width: 4),
            Icon(Icons.keyboard_arrow_down, size: 17, color: isActive ? Colors.white : null),
          ],
        ),
      ),
    );
  }

  int _orderNet(Map<String, dynamic> o) {
    if (o['source'] == 'grab_ad') {
      final ad = (o['adFee'] as num? ?? o['netAmount'] as num? ?? 0).toInt().abs();
      return -ad;
    }
    final isGrab = o['source'] == 'grab';
    final net = (o['netAmount'] as num? ?? 0).toInt();
    final gross = (o['totalAmount'] as num? ?? 0).toInt();
    return (isGrab && net > 0) ? net : gross;
  }

  int _orderTaxComm(Map<String, dynamic> o) {
    final isGrab = o['source'] == 'grab';
    final net = (o['netAmount'] as num? ?? 0).toInt();
    final gross = (o['totalAmount'] as num? ?? 0).toInt();
    return (isGrab && net > 0) ? max(0, gross - net) : 0;
  }

  int _orderAdFee(Map<String, dynamic> o) =>
      o['source'] == 'grab_ad' ? (o['adFee'] as num? ?? o['netAmount'] as num? ?? 0).toInt().abs() : 0;

  bool _matchesChannel(Map<String, dynamic> o) {
    final isGrab = o['source'] == 'grab' || o['source'] == 'grab_ad';
    if (_channelFilter == 'grab') return isGrab;
    if (_channelFilter == 'non_grab') return !isGrab;
    return true;
  }

  Widget _buildChannelSwitcher(bool isDark) {
    final pendingGrab = _orders.where((o) => o['source'] == 'grab' && (o['status'] == 'new' || o['status'] == 'doing')).length;
    final pendingOther = _orders.where((o) => o['source'] != 'grab' && (o['status'] == 'new' || o['status'] == 'doing')).length;
    final pendingAll = pendingGrab + pendingOther;
    final opts = [
      ('all', 'Tất cả', pendingAll),
      ('non_grab', 'Ngoài app', pendingOther),
      ('grab', 'Grab', pendingGrab),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
      child: Row(
        children: [
          for (var i = 0; i < opts.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => setState(() => _channelFilter = opts[i].$1),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      decoration: BoxDecoration(
                        color: _channelFilter == opts[i].$1
                            ? (opts[i].$1 == 'grab' ? const Color(0xFF00B14F) : const Color(0xFFD97706))
                            : (isDark ? const Color(0xFFFFEBAF).withOpacity(0.08) : Colors.white.withOpacity(0.65)),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: _channelFilter == opts[i].$1
                              ? Colors.white.withOpacity(0.65)
                              : (isDark ? const Color(0xFFFDE047).withOpacity(0.18) : Colors.white.withOpacity(0.8)),
                          width: 0.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        opts[i].$2,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: _channelFilter == opts[i].$1 ? Colors.white : (isDark ? const Color(0xFFFDE68A) : const Color(0xFF3B2808)),
                        ),
                      ),
                    ),
                  ),
                  if (opts[i].$3 > 0)
                    Positioned(
                      top: -5,
                      right: 2,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: Colors.white, width: 1),
                          ),
                          child: Text(
                            '${opts[i].$3}',
                            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900, height: 1.1),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  BoxDecoration _bubblyDecoration(bool isDark, {double radius = 20}) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.48, 1.0],
        colors: isDark
            ? [
                const Color(0xFFFFEBAF).withOpacity(0.20),
                const Color(0xFF2B2111).withOpacity(0.48),
                const Color(0xFF1A140A).withOpacity(0.72),
              ]
            : [
                Colors.white.withOpacity(0.84),
                Colors.white.withOpacity(0.36),
                const Color(0xFFFFF7D6).withOpacity(0.68),
              ],
      ),
      border: Border.all(
        color: isDark ? const Color(0xFFFDE047).withOpacity(0.34) : Colors.white.withOpacity(0.96),
        width: 1.0,
      ),
      boxShadow: [
        BoxShadow(
          color: (isDark ? Colors.black : const Color(0xFF7A5608)).withOpacity(isDark ? 0.62 : 0.26),
          blurRadius: 24,
          spreadRadius: 0.5,
          offset: const Offset(0, 10),
        ),
        BoxShadow(
          color: (isDark ? Colors.black : const Color(0xFF7A5608)).withOpacity(isDark ? 0.30 : 0.10),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ],
    );
  }

  Widget _bubblyGlassCard(bool isDark, {double radius = 20, EdgeInsetsGeometry? margin, required Widget child}) {
    return Container(
      margin: margin,
      decoration: _bubblyDecoration(isDark, radius: radius),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: child,
        ),
      ),
    );
  }

  Widget _buildKdsTab(bool isDark) {
    final source = _kdsPeriod == 'today' ? _orders : _rangeOrders;
    final filtered = source.where((o) {
      if (!_matchesChannel(o)) return false;
      if (_kdsSourceFilter != 'all' && (o['source'] ?? 'pos') != _kdsSourceFilter) return false;
      if (_kdsPayFilter == 'unpaid') return o['paymentStatus'] != 'paid' && o['status'] != 'cancelled';
      if (_kdsPayFilter == 'paid') return o['paymentStatus'] == 'paid' && o['status'] != 'cancelled';
      if (_kdsPayFilter == 'active') return o['status'] == 'new' || o['status'] == 'doing';
      if (_kdsPayFilter == 'cancelled') return o['status'] == 'cancelled';
      return true;
    }).toList();
    if (_focusedOrderCode != null && _focusedOrderCode!.isNotEmpty) {
      final idx = filtered.indexWhere((o) => (o['orderCode']?.toString() ?? '') == _focusedOrderCode);
      if (idx > 0) {
        final targetOrder = filtered.removeAt(idx);
        filtered.insert(0, targetOrder);
      }
    }

    final valid = source.where((o) => _matchesChannel(o) && o['status'] != 'cancelled' && (_kdsSourceFilter == 'all' || (o['source'] ?? 'pos') == _kdsSourceFilter)).toList();
    final validOrdersCnt = valid.where((o) => o['source'] != 'grab_ad').length;
    final revSum = valid.fold<int>(0, (s, o) => s + _orderNet(o));
    final grabDiscSum = valid.where((o) => o['source'] == 'grab').fold<int>(0, (s, o) => s + (o['discount'] as num? ?? 0).toInt());
    final grossSum = valid.fold<int>(0, (s, o) {
      if (o['source'] == 'grab_ad') return s;
      final tot = (o['totalAmount'] as num? ?? 0).toInt();
      final disc = o['source'] == 'grab' ? (o['discount'] as num? ?? 0).toInt() : 0;
      return s + tot + disc;
    });
    final taxCommSum = valid.fold<int>(0, (s, o) => s + _orderTaxComm(o));
    final adFeeSum = valid.fold<int>(0, (s, o) => s + _orderAdFee(o));
    final paidSum = valid.where((o) => o['source'] != 'grab_ad' && o['paymentStatus'] == 'paid').fold<int>(0, (s, o) {
      final tot = (o['totalAmount'] as num? ?? 0).toInt();
      final disc = o['source'] == 'grab' ? (o['discount'] as num? ?? 0).toInt() : 0;
      return s + tot + disc;
    });
    final debtSum = max(0, grossSum - paidSum);

    const periodOpts = [
      ('today', 'Hôm nay'),
      ('yesterday', 'Hôm qua'),
      ('7days', '7 ngày qua'),
      ('month', 'Tháng này'),
      ('prev_month', 'Tháng trước'),
      ('quarter', 'Quý này'),
      ('year', 'Năm nay'),
      ('all', 'Toàn thời gian'),
      ('custom', 'Tuỳ chỉnh'),
    ];
    const payOpts = [('all', 'Tất cả đơn'), ('active', 'Đang chờ / Làm'), ('unpaid', 'Chưa nhận tiền'), ('paid', 'Nhận đủ tiền'), ('cancelled', 'Đã hủy')];
    const srcOpts = [('all', 'Tất cả loại đơn'), ('qr', 'Khách QR'), ('pos', 'Tại quầy')];
    final periodLabel = periodOpts.firstWhere((e) => e.$1 == _kdsPeriod, orElse: () => periodOpts.first).$2;
    final payLabel = payOpts.firstWhere((e) => e.$1 == _kdsPayFilter, orElse: () => payOpts.first).$2;
    final srcLabel = srcOpts.firstWhere((e) => e.$1 == _kdsSourceFilter, orElse: () => srcOpts.first).$2;

    return Column(
      children: [
        _buildChannelSwitcher(isDark),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterDropdown(
                  isDark: isDark,
                  title: 'Chọn thời gian',
                  label: periodLabel,
                  value: _kdsPeriod,
                  options: periodOpts,
                  onChanged: (v) async {
                    if (v == 'custom') {
                      final picked = await _pickKnoteDateRange(context);
                      if (picked == null) return;
                      setState(() => _kdsPeriod = 'custom');
                      await _loadRangeOrders('custom', customRange: picked);
                    } else {
                      setState(() => _kdsPeriod = v);
                      await _loadRangeOrders(v);
                    }
                  },
                ),
                const SizedBox(width: 8),
                _buildFilterDropdown(
                  isDark: isDark,
                  title: 'Trạng thái đơn',
                  label: payLabel,
                  value: _kdsPayFilter,
                  options: payOpts,
                  onChanged: (v) => setState(() => _kdsPayFilter = v),
                ),
                const SizedBox(width: 8),
                _buildFilterDropdown(
                  isDark: isDark,
                  title: 'Loại đơn',
                  label: srcLabel,
                  value: _kdsSourceFilter,
                  options: srcOpts,
                  onChanged: (v) => setState(() => _kdsSourceFilter = v),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              try {
                if (_revPeriod == 'today') {
                  final snap = await FirebaseFirestore.instance
                      .collection('orders')
                      .where('dayKey', isEqualTo: vnDayKey())
                      .get(const GetOptions(source: Source.server));
                  _handleOrdersDocs(snap.docs);
                } else {
                  await _loadRangeOrders(_revPeriod, customRange: _revCustomRange, forRev: true);
                }
              } catch (_) {}
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 100),
            children: [
              _bubblyGlassCard(
          isDark,
          radius: 18,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _channelFilter == 'grab' ? 'Thực nhận Grab ($validOrdersCnt đơn hợp lệ)' : 'Doanh thu ($validOrdersCnt đơn hợp lệ)',
                  style: TextStyle(fontSize: 12, color: isDark ? Colors.white60 : Colors.black54, fontWeight: FontWeight.w700),
                ),
                Text(fmtVnd(revSum), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Color(0xFFD97706))),
                const Divider(),
                if (_channelFilter == 'grab') ...[
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Tổng đơn', style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white60 : Colors.black54)),
                    Text(fmtVnd(grossSum), style: const TextStyle(fontWeight: FontWeight.w800)),
                  ]),
                  if (taxCommSum > 0 || adFeeSum > 0 || grabDiscSum > 0) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 18,
                      runSpacing: 6,
                      children: [
                        if (taxCommSum > 0)
                          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Thuế & CK', style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white60 : Colors.black54)),
                            Text('-${fmtVnd(taxCommSum)}', style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.red)),
                          ]),
                        if (adFeeSum > 0)
                          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('QC Grab', style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white60 : Colors.black54)),
                            Text('-${fmtVnd(adFeeSum)}', style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.red)),
                          ]),
                        if (grabDiscSum > 0)
                          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Mã giảm', style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white60 : Colors.black54)),
                            Text('-${fmtVnd(grabDiscSum)}', style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.red)),
                          ]),
                      ],
                    ),
                  ],
                ] else ...[
                  Wrap(
                    spacing: 24,
                    runSpacing: 6,
                    children: [
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Đã nhận', style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white60 : Colors.black54)),
                        Text(fmtVnd(paidSum), style: const TextStyle(fontWeight: FontWeight.w800)),
                      ]),
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Còn nợ', style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white60 : Colors.black54)),
                        Text(fmtVnd(debtSum), style: TextStyle(fontWeight: FontWeight.w800, color: debtSum > 0 ? Colors.orange : null)),
                      ]),
                    ],
                  ),
                  if (_channelFilter == 'all' && (taxCommSum > 0 || adFeeSum > 0 || grabDiscSum > 0)) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 18,
                      runSpacing: 6,
                      children: [
                        if (taxCommSum > 0)
                          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Thuế & CK', style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white60 : Colors.black54)),
                            Text('-${fmtVnd(taxCommSum)}', style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.red)),
                          ]),
                        if (adFeeSum > 0)
                          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('QC Grab', style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white60 : Colors.black54)),
                            Text('-${fmtVnd(adFeeSum)}', style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.red)),
                          ]),
                        if (grabDiscSum > 0)
                          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Mã giảm', style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white60 : Colors.black54)),
                            Text('-${fmtVnd(grabDiscSum)}', style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.red)),
                          ]),
                      ],
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (filtered.isEmpty)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: Text('Chưa có đơn nào trong mục này.')),
          )
        else
          for (final o in filtered) _buildOrderCard(o),
            ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> o) {
    final isDarkCard = Theme.of(context).brightness == Brightness.dark;
    if (o['source'] == 'grab_ad') {
      final fee = _orderAdFee(o);
      final ts = o['createdAt'] as Timestamp?;
      final timeStr = ts != null ? DateFormat('HH:mm').format(ts.toDate()) : '';
      return Card(
        margin: const EdgeInsets.only(bottom: 10),
        elevation: 12,
        color: isDarkCard ? const Color(0xFF451212) : const Color(0xFFFEE2E2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: Colors.red.withOpacity(0.4), width: 0.8),
        ),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$timeStr · #${o['orderCode'] ?? 'QC-GRAB'}',
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: isDarkCard ? Colors.red[200] : const Color(0xFF991B1B))),
                      Text('📢 Quảng cáo GrabFood',
                          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: isDarkCard ? Colors.red[100] : const Color(0xFF991B1B))),
                    ],
                  ),
                  const Chip(
                    label: Text('QC Grab', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                    backgroundColor: Color(0xFFEF4444),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              if ((o['note'] ?? '').toString().trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('${o['note']}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: isDarkCard ? Colors.red[100] : const Color(0xFF7F1D1D))),
                ),
              const Divider(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Trừ phí QC:', style: TextStyle(fontWeight: FontWeight.w700, color: isDarkCard ? Colors.red[200] : const Color(0xFF991B1B))),
                  Text('-${fmtVnd(fee)}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFFEF4444))),
                ],
              ),
            ],
          ),
        ),
      );
    }
    final status = o['status'] ?? 'new';
    final isPaid = o['paymentStatus'] == 'paid';
    final isQr = o['source'] == 'qr';
    final isShip = o['deliveryType'] == 'ship';
    final items = (o['items'] as List? ?? []);
    final ts = o['createdAt'] as Timestamp?;
    final timeStr = ts != null ? DateFormat('HH:mm').format(ts.toDate()) : '';
    final canEdit = status != 'cancelled' && (!isPaid || status == 'new' || status == 'doing');
    final shipFee = (o['shippingFee'] as num? ?? 0).toInt();
    final disc = (o['discount'] as num? ?? 0).toInt();
    final isActiveOrder = (status == 'new' || status == 'doing');
    final isCancelledOrder = (status == 'cancelled');
    final isCodeFocused = _focusedOrderCode != null && (o['orderCode']?.toString() ?? '') == _focusedOrderCode;
    final isFocused = isCodeFocused || isActiveOrder || isCancelledOrder;
    final focusKind = isCodeFocused
        ? (_focusedOrderType ?? (isCancelledOrder ? 'cancel' : 'new'))
        : (isCancelledOrder ? 'cancel' : 'new');
    final Color focusBorder = focusKind == 'cancel'
        ? const Color(0xFFF87171)
        : (focusKind == 'edit' ? const Color(0xFFFBBF24) : const Color(0xFF4ADE80));
    final Color focusFill = focusKind == 'cancel'
        ? (isDarkCard ? const Color(0xFF331B1B) : const Color(0xFFFFF1F2))
        : (focusKind == 'edit'
            ? (isDarkCard ? const Color(0xFF332A16) : const Color(0xFFFFFBEB))
            : (isDarkCard ? const Color(0xFF172D20) : const Color(0xFFF0FDF4)));
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: isFocused ? 18 : 14,
      color: isFocused ? focusFill : null,
      shadowColor: isFocused
          ? focusBorder.withOpacity(0.28)
          : Colors.black.withOpacity(isDarkCard ? 0.72 : 0.28),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: isFocused ? BorderSide(color: focusBorder.withOpacity(0.75), width: 2.0) : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _showOrderDetailSheet(o),
        child: Padding(
          padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if ((o['tableName'] ?? '').toString().trim().isNotEmpty)
                        Row(
                          children: [
                            Text(
                              '#${o['tableName']}',
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFFF59E0B)),
                            ),
                            const SizedBox(width: 6),
                            Text('$timeStr · #${o['orderCode']}', style: const TextStyle(fontSize: 11.5, color: Colors.grey, fontWeight: FontWeight.w700)),
                          ],
                        )
                      else
                        Text('$timeStr · #${o['orderCode']}', style: const TextStyle(fontSize: 11.5, color: Colors.grey, fontWeight: FontWeight.w700)),
                      Text('${o['customerName'] ?? 'Khách lẻ'}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5)),
                      if ((o['note'] ?? '').toString().trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text('📝 ${o['note']}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFD97706))),
                        ),
                    ],
                  ),
                ),
                Wrap(
                  spacing: 4,
                  children: [
                    Chip(
                      label: Text(
                        o['source'] == 'grab' ? 'GrabFood' : (isQr ? 'Khách QR' : 'Tại quầy'),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: o['source'] == 'grab' ? Colors.white : Colors.black87),
                      ),
                      backgroundColor: o['source'] == 'grab' ? const Color(0xFF00B14F) : (isQr ? const Color(0xFFDBEAFE) : const Color(0xFFF1F5F9)),
                      labelStyle: const TextStyle(color: Colors.black87),
                      visualDensity: VisualDensity.compact,
                    ),
                    Chip(
                      label: Text(status == 'cancelled' ? 'Đã hủy' : (isPaid ? '✓ Nhận đủ tiền' : 'Chưa thu'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      backgroundColor: status == 'cancelled' ? const Color(0xFFFEE2E2) : (isPaid ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7)),
                      labelStyle: const TextStyle(color: Colors.black87),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ],
            ),
            if (isShip) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(10)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('🛵 Giao ship · ${o['phone'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
                    if ((o['address'] ?? '').toString().isNotEmpty) Text('📍 ${o['address']}', style: const TextStyle(fontSize: 12, color: Colors.black87)),
                    Row(
                      children: [
                        if ((o['phone'] ?? '').toString().isNotEmpty)
                          TextButton(onPressed: () => launchUrl(Uri.parse('tel:${o['phone']}')), child: const Text('Gọi khách')),
                        if ((o['mapLink'] ?? '').toString().isNotEmpty)
                          TextButton(onPressed: () => launchUrl(Uri.parse(o['mapLink']), mode: LaunchMode.externalApplication), child: const Text('Mở Google Maps ↗')),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const Divider(),
            for (final it in items) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: Text('${it['name']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                  Text('x ${it['qty']} · ${fmtVnd((it['unitPrice'] ?? 0) * (it['qty'] ?? 1))}', style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
              if ((it['modifiers'] as List? ?? []).isNotEmpty)
                Text('↳ ${(it['modifiers'] as List).map((m) => m['qty'] > 1 ? '${m['qty']}× ${m['name']}' : m['name']).join(', ')}',
                    style: TextStyle(color: isDarkCard ? Colors.white54 : const Color(0xFF64748B), fontSize: 11.5, fontWeight: FontWeight.w500)),
              if ((it['note'] ?? '').toString().isNotEmpty)
                Text('↳ ${it['note']}', style: TextStyle(color: isDarkCard ? Colors.white54 : const Color(0xFF64748B), fontSize: 11.5, fontWeight: FontWeight.w500)),
              const SizedBox(height: 4),
            ],
            const Divider(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Tổng cộng:', style: TextStyle(fontWeight: FontWeight.w700)),
                Text(fmtVnd(o['totalAmount'] ?? 0), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFFD97706))),
              ],
            ),
            if ((o['netAmount'] as num? ?? 0).toInt() > 0)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Thực nhận (sau thuế & CK):', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF16A34A))),
                    Text(fmtVnd((o['netAmount'] as num).toInt()), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFF16A34A))),
                  ],
                ),
              ),
            if (shipFee > 0 || disc > 0)
              Align(
                alignment: Alignment.centerRight,
                child: Text('${shipFee > 0 ? 'Phí ship: ${fmtVnd(shipFee)} ' : ''}${disc > 0 ? '· Giảm: -${fmtVnd(disc)}' : ''}',
                    style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Xóa hẳn đơn này?'),
                        content: Text('Đơn #${o['orderCode']} sẽ bị xóa vĩnh viễn.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Không')),
                          FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(ctx, true), child: const Text('Xóa')),
                        ],
                      ),
                    );
                    if (ok == true) {
                      await FirebaseFirestore.instance.collection('orders').doc(o['id']).delete();
                      if (mounted) setState(() => _rangeOrders.removeWhere((x) => x['id'] == o['id']));
                    }
                  },
                  icon: const Icon(Icons.delete_outline, size: 16),
                  label: const Text('Xóa'),
                ),
                if (canEdit)
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _editingOrder = o;
                        final dk = o['dayKey']?.toString() ?? vnDayKey(0);
                        if (dk == vnDayKey(-1)) {
                          _posDateOffset = -1;
                        } else if (dk == vnDayKey(-2)) {
                          _posDateOffset = -2;
                        } else {
                          _posDateOffset = 0;
                        }
                        _posCart.clear();
                        for (final it in (o['items'] as List? ?? [])) {
                          _posCart.add(CartLine(
                            id: it['id']?.toString() ?? '',
                            name: it['name']?.toString() ?? '',
                            qty: (it['qty'] as num? ?? 1).toInt(),
                            unitPrice: (it['unitPrice'] as num? ?? 0).toInt(),
                            modifiers: (it['modifiers'] as List? ?? []).map((m) => Map<String, dynamic>.from(m as Map)).toList(),
                            note: it['note']?.toString() ?? '',
                          ));
                        }
                        _posCustCtrl.text = o['customerName']?.toString() ?? '';
                        _posTableName = (o['tableName'] ?? '').toString();
                        _posPayMethod = o['paymentMethod']?.toString() ?? 'cash';
                        _posShippingFee = shipFee;
                        _posDiscount = disc;
                        _posOrderNote = o['note']?.toString() ?? '';
                        _tabIndex = 2;
                      });
                    },
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Sửa'),
                  ),
                OutlinedButton.icon(
                  onPressed: () => _printOrderBill(o),
                  icon: const Icon(Icons.receipt_long_outlined, size: 16),
                  label: const Text('In Bill'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _printOrderLabels(o),
                  icon: const Icon(Icons.local_drink_outlined, size: 16),
                  label: const Text('In Tem'),
                ),
                if (!isPaid && status != 'cancelled')
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD97706)),
                    onPressed: () {
                      _playMoneyReceived((o['totalAmount'] as num? ?? 0).toInt());
                      FirebaseFirestore.instance.collection('orders').doc(o['id']).update({'paymentStatus': 'paid'});
                    },
                    child: const Text('✓ Đã TT'),
                  ),
                if (status == 'new')
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0D9488)),
                    onPressed: () => FirebaseFirestore.instance.collection('orders').doc(o['id']).update({'status': 'doing'}),
                    child: const Text('Làm →'),
                  ),
                if (status == 'doing')
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16A34A)),
                    onPressed: () => FirebaseFirestore.instance.collection('orders').doc(o['id']).update({'status': 'done', 'paymentStatus': 'paid'}),
                    child: const Text('✓ Xong'),
                  ),
              ],
            ),
          ],
        ),
      ),
      ),
    );
  }

  Future<void> _printOrderBill(Map<String, dynamic> o, {bool silentOk = false}) async {
    final svc = HuhiPrinterService.instance;
    if (!svc.bill.isConfigured) {
      if (!silentOk && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Chưa bật/cấu hình máy in Bill.'),
            action: SnackBarAction(label: 'Cài đặt', onPressed: _openPrinterSettingsSheet),
          ),
        );
      }
      return;
    }
    final err = await svc.printReceipt(o);
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err), backgroundColor: Colors.red));
    } else if (!silentOk) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã gửi lệnh in Bill!')));
    }
  }

  Future<void> _printOrderLabels(Map<String, dynamic> o, {bool silentOk = false}) async {
    final svc = HuhiPrinterService.instance;
    if (!svc.label.isConfigured) {
      if (!silentOk && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Chưa bật/cấu hình máy in Tem dán ly.'),
            action: SnackBarAction(label: 'Cài đặt', onPressed: _openPrinterSettingsSheet),
          ),
        );
      }
      return;
    }
    final err = await svc.printCupLabels(o);
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err), backgroundColor: Colors.red));
    } else if (!silentOk) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã gửi lệnh in Tem dán ly!')));
    }
  }

  void _openPrinterSettingsSheet() {
    final svc = HuhiPrinterService.instance;
    final billIpCtrl = TextEditingController(text: svc.bill.lanIp);
    final labelIpCtrl = TextEditingController(text: svc.label.lanIp);
    bool scanningLan = false;
    List<String> foundIps = [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          Widget buildProfileCard({
            required String title,
            required String subtitle,
            required IconData icon,
            required PrinterProfile prof,
            required TextEditingController ipCtrl,
            required bool isLabel,
          }) {
            final sizeOptions = isLabel
                ? const [('50x30', '50×30mm'), ('40x30', '40×30mm'), ('50x40', '50×40mm')]
                : const [('k80', 'K80 (80mm)'), ('k58', 'K58 (58mm)')];
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(icon, color: const Color(0xFFD97706)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                              Text(subtitle, style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
                            ],
                          ),
                        ),
                        Switch(
                          value: prof.enabled,
                          onChanged: (v) => setS(() => prof.enabled = v),
                        ),
                      ],
                    ),
                    if (prof.enabled) ...[
                      const Divider(height: 16),
                      const Text('Kiểu kết nối', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                      const SizedBox(height: 6),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'lan', icon: Icon(Icons.wifi, size: 16), label: Text('LAN / Wi-Fi')),
                          ButtonSegment(value: 'bt', icon: Icon(Icons.bluetooth, size: 16), label: Text('Bluetooth')),
                        ],
                        selected: {prof.connType},
                        onSelectionChanged: (v) => setS(() => prof.connType = v.first),
                      ),
                      const SizedBox(height: 10),
                      if (prof.connType == 'lan') ...[
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: ipCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'Địa chỉ IP máy in (port 9100)',
                                  hintText: 'VD: 192.168.1.200',
                                ),
                                onChanged: (v) => prof.lanIp = v.trim(),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.tonalIcon(
                              onPressed: scanningLan
                                  ? null
                                  : () async {
                                      setS(() => scanningLan = true);
                                      final ips = await svc.scanLanPrinters();
                                      if (!ctx.mounted) return;
                                      setS(() {
                                        foundIps = ips;
                                        scanningLan = false;
                                      });
                                      if (ips.isEmpty) {
                                        ScaffoldMessenger.of(ctx).showSnackBar(
                                          const SnackBar(content: Text('Không tìm thấy máy in cổng 9100 trong mạng Wi-Fi hiện tại.')),
                                        );
                                      }
                                    },
                              icon: scanningLan
                                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                                  : const Icon(Icons.search, size: 16),
                              label: const Text('Dò LAN'),
                            ),
                          ],
                        ),
                        if (foundIps.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            children: foundIps
                                .map((ip) => ActionChip(
                                      label: Text(ip),
                                      onPressed: () => setS(() {
                                        ipCtrl.text = ip;
                                        prof.lanIp = ip;
                                      }),
                                    ))
                                .toList(),
                          ),
                        ],
                      ] else ...[
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    prof.btMac.isNotEmpty
                                        ? 'Đã chọn: ${prof.btName.isNotEmpty ? prof.btName : prof.btMac}'
                                        : 'Chưa chọn thiết bị Bluetooth',
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                  if (prof.btMac.isNotEmpty)
                                    Text(
                                      svc.connectedBtMac == prof.btMac
                                          ? '🟢 Đã kết nối (tự nối lại khi lại gần)'
                                          : '⚪ Chưa kết nối',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: svc.connectedBtMac == prof.btMac ? const Color(0xFF16A34A) : Colors.black54,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: () {
                                bool scanning = true;
                                String? scanErr;
                                List<BluetoothInfo> printerDevs = [];
                                String? connectingMac;
                                bool started = false;
                                showDialog(
                                  context: ctx,
                                  builder: (dCtx) => StatefulBuilder(
                                    builder: (_, setDlg) {
                                      if (!started) {
                                        started = true;
                                        Future.microtask(() async {
                                          final (devs, err) = await svc.listBluetoothPrinters();
                                          if (!dCtx.mounted) return;
                                          setDlg(() {
                                            scanning = false;
                                            scanErr = err;
                                            printerDevs = devs.where((d) => HuhiPrinterService.isLikelyPrinterName(d.name)).toList();
                                          });
                                        });
                                      }
                                      return AlertDialog(
                                        title: Text('Chọn máy in (${printerDevs.length})'),
                                        content: SizedBox(
                                          width: double.maxFinite,
                                          child: scanning
                                              ? const Padding(
                                                  padding: EdgeInsets.symmetric(vertical: 20),
                                                  child: Row(
                                                    mainAxisAlignment: MainAxisAlignment.center,
                                                    children: [
                                                      SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2)),
                                                      SizedBox(width: 12),
                                                      Text('Đang dò máy in Bluetooth...'),
                                                    ],
                                                  ),
                                                )
                                              : (scanErr != null
                                                  ? Text(scanErr!, style: const TextStyle(color: Colors.red, fontSize: 13))
                                                  : (printerDevs.isEmpty
                                                      ? const Padding(
                                                          padding: EdgeInsets.symmetric(vertical: 12),
                                                          child: Text(
                                                            'Không tìm thấy máy in nào (0).\nHãy bật máy in và ghép đôi Bluetooth trong Cài đặt máy rồi bấm Dò lại.',
                                                            style: TextStyle(fontSize: 13, color: Colors.black54),
                                                          ),
                                                        )
                                                      : ListView.builder(
                                                          shrinkWrap: true,
                                                          itemCount: printerDevs.length,
                                                          itemBuilder: (_, idx) {
                                                            final d = printerDevs[idx];
                                                            final isBusy = connectingMac == d.macAdress;
                                                            return ListTile(
                                                              leading: isBusy
                                                                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                                                                  : const Icon(Icons.print, color: Color(0xFF16A34A)),
                                                              title: Text(d.name.isNotEmpty ? d.name : 'Máy in Bluetooth'),
                                                              subtitle: Text(d.macAdress),
                                                              onTap: connectingMac != null
                                                                  ? null
                                                                  : () async {
                                                                      setDlg(() => connectingMac = d.macAdress);
                                                                      final ok = await svc.connectBluetooth(d.macAdress);
                                                                      if (!dCtx.mounted) return;
                                                                      if (ok) {
                                                                        setS(() {
                                                                          prof.btMac = d.macAdress;
                                                                          prof.btName = d.name.isNotEmpty ? d.name : d.macAdress;
                                                                        });
                                                                        await svc.save();
                                                                        if (dCtx.mounted) Navigator.pop(dCtx);
                                                                      } else {
                                                                        setDlg(() => connectingMac = null);
                                                                        if (ctx.mounted) {
                                                                          ScaffoldMessenger.of(ctx).showSnackBar(
                                                                            const SnackBar(
                                                                              content: Text('Không kết nối được máy in này (kiểm tra máy in đã bật chưa).'),
                                                                              backgroundColor: Colors.red,
                                                                            ),
                                                                          );
                                                                        }
                                                                      }
                                                                    },
                                                            );
                                                          },
                                                        ))),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: scanning
                                                ? null
                                                : () async {
                                                    setDlg(() {
                                                      scanning = true;
                                                      scanErr = null;
                                                    });
                                                    final (devs, err) = await svc.listBluetoothPrinters();
                                                    if (!dCtx.mounted) return;
                                                    setDlg(() {
                                                      scanning = false;
                                                      scanErr = err;
                                                      printerDevs = devs.where((d) => HuhiPrinterService.isLikelyPrinterName(d.name)).toList();
                                                    });
                                                  },
                                            child: const Text('Dò lại'),
                                          ),
                                          TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('Đóng')),
                                        ],
                                      );
                                    },
                                  ),
                                );
                              },
                              icon: const Icon(Icons.bluetooth_searching, size: 16),
                              label: const Text('Chọn máy'),
                            ),
                          ],
                        ),
                        if (prof.btMac.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              if (svc.connectedBtMac != prof.btMac)
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final ok = await svc.connectBluetooth(prof.btMac);
                                    if (!ctx.mounted) return;
                                    setS(() {});
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(content: Text(ok ? 'Đã kết nối lại máy in!' : 'Chưa kết nối được máy in.')),
                                    );
                                  },
                                  icon: const Icon(Icons.bluetooth_connected, size: 15),
                                  label: const Text('Kết nối lại', style: TextStyle(fontSize: 12)),
                                )
                              else
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    await svc.disconnectBluetooth(pauseAuto: true);
                                    if (!ctx.mounted) return;
                                    setS(() {});
                                  },
                                  icon: const Icon(Icons.link_off, size: 15),
                                  label: const Text('Ngắt kết nối', style: TextStyle(fontSize: 12)),
                                ),
                              OutlinedButton.icon(
                                onPressed: () async {
                                  await svc.disconnectBluetooth(pauseAuto: true);
                                  setS(() {
                                    prof.btMac = '';
                                    prof.btName = '';
                                  });
                                  await svc.save();
                                },
                                icon: const Icon(Icons.delete_outline, size: 15, color: Colors.red),
                                label: const Text('Quên thiết bị', style: TextStyle(fontSize: 12, color: Colors.red)),
                              ),
                            ],
                          ),
                        ],
                      ],
                      const SizedBox(height: 10),
                      Text(isLabel ? 'Khổ tem' : 'Khổ giấy', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        children: sizeOptions
                            .map((opt) => ChoiceChip(
                                  label: Text(opt.$2),
                                  selected: prof.paperSize == opt.$1,
                                  onSelected: (_) => setS(() => prof.paperSize = opt.$1),
                                ))
                            .toList(),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Tự động in khi có đơn Grab mới', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                        subtitle: const Text('Khuyên bật để in ngay khi đơn Grab đổ về', style: TextStyle(fontSize: 11)),
                        value: prof.autoPrintGrab,
                        onChanged: (v) => setS(() => prof.autoPrintGrab = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Tự động in đơn tạo tại quầy', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        value: prof.autoPrint,
                        onChanged: (v) => setS(() => prof.autoPrint = v),
                      ),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () async {
                              prof.lanIp = ipCtrl.text.trim();
                              await svc.save();
                              final err = await svc.testPrintTextOnly(isLabel: isLabel);
                              if (!ctx.mounted) return;
                              showDialog(
                                context: ctx,
                                builder: (dCtx) => AlertDialog(
                                  title: Text(err == null ? '✓ Đã gửi lệnh in chữ' : 'Lỗi in chữ'),
                                  content: Text(err ?? 'Đã gửi test chữ tới máy in. Nếu giấy ra chữ "HUHI POS - TEST IN CHU" là kết nối OK!'),
                                  actions: [TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('Đóng'))],
                                ),
                              );
                            },
                            icon: const Icon(Icons.text_fields, size: 16),
                            label: const Text('In thử chữ'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () async {
                              prof.lanIp = ipCtrl.text.trim();
                              await svc.save();
                              if (!ctx.mounted) return;
                              showDialog(
                                context: ctx,
                                barrierDismissible: false,
                                builder: (_) => const AlertDialog(
                                  content: Row(
                                    children: [
                                      SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
                                      SizedBox(width: 14),
                                      Expanded(child: Text('Đang tạo & gửi lệnh in tới máy in...')),
                                    ],
                                  ),
                                ),
                              );
                              String? err;
                              try {
                                err = isLabel ? await svc.testPrintLabel() : await svc.testPrintBill();
                              } catch (e) {
                                err = 'Lỗi ngoại lệ: $e';
                              }
                              if (ctx.mounted) Navigator.of(ctx, rootNavigator: false).pop();
                              if (!ctx.mounted) return;
                              showDialog(
                                context: ctx,
                                builder: (dCtx) => AlertDialog(
                                  title: Text(err == null ? '✓ Đã gửi lệnh in' : 'Lỗi in'),
                                  content: Text(err ?? 'Đã gửi dữ liệu in tới máy in!'),
                                  actions: [TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('Đóng'))],
                                ),
                              );
                            },
                            icon: const Icon(Icons.print_outlined, size: 16),
                            label: Text(isLabel ? 'In thử Tem' : 'In thử Bill'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          }

          return DraggableScrollableSheet(
            initialChildSize: 0.86,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            expand: false,
            builder: (_, scrollCtrl) => Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 10, 8),
                    child: Row(
                      children: [
                        const Icon(Icons.print_rounded, color: Color(0xFFD97706)),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text('Cài đặt máy in Bill & Tem dán ly', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                        ),
                        IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                      children: [
                        buildProfileCard(
                          title: 'Máy in Bill (Hóa đơn)',
                          subtitle: 'Khổ K80 / K58 · Hỗ trợ tiếng Việt nét qua ESC/POS',
                          icon: Icons.receipt_long_rounded,
                          prof: svc.bill,
                          ipCtrl: billIpCtrl,
                          isLabel: false,
                        ),
                        buildProfileCard(
                          title: 'Máy in Tem dán ly (Sticker)',
                          subtitle: 'Khổ 50×30 / 40×30mm · Tự tách từng ly (1/2, 2/2) qua TSPL',
                          icon: Icons.local_drink_rounded,
                          prof: svc.label,
                          ipCtrl: labelIpCtrl,
                          isLabel: true,
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD97706), padding: const EdgeInsets.symmetric(vertical: 13)),
                        onPressed: () async {
                          svc.bill.lanIp = billIpCtrl.text.trim();
                          svc.label.lanIp = labelIpCtrl.text.trim();
                          await svc.save();
                          svc.startAutoReconnectLoop();
                          if (mounted) setState(() {});
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        child: const Text('Lưu cấu hình máy in', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      ),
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

  void _openReceiptTemplateSheet() {
    final svc = HuhiPrinterService.instance;
    String editChannel = 'pos'; // 'pos' | 'grab'
    ReceiptTemplate curTpl() => editChannel == 'grab' ? svc.templateGrab : svc.template;

    final shopCtrl = TextEditingController(text: curTpl().shopName);
    final titleCtrl = TextEditingController(text: curTpl().headerTitle);
    final addrCtrl = TextEditingController(text: curTpl().shopAddress);
    final extraNoteCtrl = TextEditingController(text: curTpl().extraNote);
    final footerCtrl = TextEditingController(text: curTpl().footerText);

    void syncCtrlsFromTpl() {
      final t = curTpl();
      shopCtrl.text = t.shopName;
      titleCtrl.text = t.headerTitle;
      addrCtrl.text = t.shopAddress;
      extraNoteCtrl.text = t.extraNote;
      footerCtrl.text = t.footerText;
    }

    void flushCtrlsToTpl() {
      final t = curTpl();
      t.shopName = shopCtrl.text.trim();
      t.headerTitle = titleCtrl.text.trim();
      t.shopAddress = addrCtrl.text.trim();
      t.extraNote = extraNoteCtrl.text.trim();
      t.footerText = footerCtrl.text.trim();
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final tpl = curTpl();
          return DraggableScrollableSheet(
            initialChildSize: 0.90,
            minChildSize: 0.5,
            maxChildSize: 0.96,
            expand: false,
            builder: (_, scrollCtrl) => Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 10, 8),
                    child: Row(
                      children: [
                        const Icon(Icons.edit_document, color: Color(0xFFD97706)),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text('Chỉnh sửa mẫu in đơn (Bill)', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                        ),
                        IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                    child: SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'pos', label: Text('Đơn ngoài app')),
                        ButtonSegment(value: 'grab', label: Text('Đơn Grab')),
                      ],
                      selected: {editChannel},
                      onSelectionChanged: (v) {
                        flushCtrlsToTpl();
                        setS(() {
                          editChannel = v.first;
                          syncCtrlsFromTpl();
                        });
                      },
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.black12),
                          ),
                          child: DefaultTextStyle(
                            style: TextStyle(
                              color: Colors.black87,
                              fontSize: 12,
                              fontFamily: 'monospace',
                              height: switch (tpl.lineSpacing) { 'tight' => 1.05, 'loose' => 1.4, _ => 1.2 },
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (titleCtrl.text.trim().isNotEmpty)
                                  Text(titleCtrl.text.trim(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                                if (editChannel == 'grab')
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2, bottom: 3),
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: Image.asset('assets/grabfood-logo.png', height: 19, fit: BoxFit.contain),
                                    ),
                                  )
                                else if (shopCtrl.text.trim().isNotEmpty)
                                  Text(shopCtrl.text.trim(), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                                if (tpl.showOrderMeta)
                                  Text(
                                    editChannel == 'grab' ? 'GF-676' : '#DH488',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: switch (tpl.codeScale) { 'sm' => 14, 'lg' => 20, 'xl' => 24, _ => 17 },
                                    ),
                                  ),
                                if (tpl.showCustomer)
                                  Text(
                                    editChannel == 'grab' ? '2 sản phẩm cho Đức Duy' : '2 sản phẩm cho #Bàn 3',
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                                  ),
                                const Text(
                                  '----------------------------------------------------------------------------------------------------------------------------------------------------------------',
                                  maxLines: 1,
                                  overflow: TextOverflow.clip,
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1),
                                ),
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                      margin: const EdgeInsets.only(right: 6),
                                      decoration: BoxDecoration(
                                        border: Border.all(color: Colors.black87, width: 1.2),
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                      child: const Text('2x', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11)),
                                    ),
                                    const Expanded(child: Text('Đậu Hủ Bắc Thảo', style: TextStyle(fontWeight: FontWeight.w800))),
                                    if (tpl.showPrices) const Text('50.000 đ', style: TextStyle(fontWeight: FontWeight.w700)),
                                  ],
                                ),
                                if (tpl.showNoteAndMods)
                                  const Padding(
                                    padding: EdgeInsets.only(left: 24),
                                    child: Text('• Hủ hì chiên (S)'),
                                  ),
                                if (extraNoteCtrl.text.trim().isNotEmpty)
                                  Text(extraNoteCtrl.text.trim(), style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600)),
                                const Text(
                                  '----------------------------------------------------------------------------------------------------------------------------------------------------------------',
                                  maxLines: 1,
                                  overflow: TextOverflow.clip,
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1),
                                ),
                                if (editChannel == 'grab' && tpl.showCutlery) ...[
                                  const Text('✗ Không cần dụng cụ ăn uống', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5)),
                                  const Text(
                                  '----------------------------------------------------------------------------------------------------------------------------------------------------------------',
                                  maxLines: 1,
                                  overflow: TextOverflow.clip,
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1),
                                ),
                                ],
                                if (tpl.showPrices) ...[
                                  const Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [Text('Giảm giá', style: TextStyle(fontSize: 11)), Text('-12.500 đ', style: TextStyle(fontSize: 11))],
                                  ),
                                  const Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [Text('TỔNG CỘNG', style: TextStyle(fontWeight: FontWeight.w900)), Text('37.500 đ', style: TextStyle(fontWeight: FontWeight.w900))],
                                  ),
                                ],
                                if (editChannel == 'grab' && shopCtrl.text.trim().isNotEmpty)
                                  Text(shopCtrl.text.trim(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
                                if (addrCtrl.text.trim().isNotEmpty)
                                  Text(addrCtrl.text.trim(), style: const TextStyle(fontSize: 11)),
                                if (tpl.showOrderMeta)
                                  const Text('Đã đặt lúc 09:45, 26/12', style: TextStyle(fontSize: 11)),
                                if (tpl.showPaymentStatus && tpl.showPrices)
                                  Text(
                                    editChannel == 'grab' ? 'Nguồn: GrabFood (Đã thanh toán)' : 'Trạng thái: Đã thanh toán',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                if (footerCtrl.text.trim().isNotEmpty)
                                  Text(
                                    '${editChannel == 'grab' && tpl.showCustomer ? 'Ghi chú cho Đức Duy: ' : ''}${footerCtrl.text.trim()}',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                if (editChannel != 'grab' && tpl.showQr)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: tpl.showQrSticker
                                        ? Row(
                                            mainAxisAlignment: MainAxisAlignment.end,
                                            crossAxisAlignment: CrossAxisAlignment.end,
                                            children: [
                                              Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: const [
                                                  Text('HO KINH DOANH HUHI', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800)),
                                                  Text('MB Bank · 9917653391 · 37.500 đ', style: TextStyle(fontSize: 8.5)),
                                                  SizedBox(height: 2),
                                                  Icon(Icons.qr_code_2_rounded, size: 58, color: Colors.black87),
                                                ],
                                              ),
                                              const SizedBox(width: 4),
                                              Image.asset('assets/qr-meme-bw.png', height: 64),
                                            ],
                                          )
                                        : const Center(
                                            child: Column(
                                              children: [
                                                Icon(Icons.qr_code_2_rounded, size: 54, color: Colors.black87),
                                                Text('MB Bank · 9917653391', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                                              ],
                                            ),
                                          ),
                                  ),
                                const SizedBox(height: 4),
                                const Text(
                                  '================================================================================================================================================================',
                                  maxLines: 1,
                                  overflow: TextOverflow.clip,
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1),
                                ),
                              ],
                            ),
                          ),
                        ),
                        TextField(
                          controller: shopCtrl,
                          decoration: const InputDecoration(labelText: 'Tên quán (Header)'),
                          onChanged: (_) => setS(() {}),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: titleCtrl,
                          decoration: const InputDecoration(labelText: 'Tiêu đề phiếu'),
                          onChanged: (_) => setS(() {}),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: addrCtrl,
                          decoration: const InputDecoration(labelText: 'Địa chỉ / SĐT (để trống nếu không in)'),
                          onChanged: (_) => setS(() {}),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: extraNoteCtrl,
                          decoration: const InputDecoration(labelText: 'Lưu ý dưới món (để trống nếu không in)'),
                          maxLines: 2,
                          onChanged: (_) => setS(() {}),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: footerCtrl,
                          decoration: const InputDecoration(labelText: 'Lời cảm ơn / Ghi chú cuối (Footer)'),
                          onChanged: (_) => setS(() {}),
                        ),
                        const SizedBox(height: 12),
                        const Text('Cỡ chữ trên Bill', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                        const SizedBox(height: 6),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(value: 'sm', label: Text('Nhỏ')),
                            ButtonSegment(value: 'md', label: Text('Vừa')),
                            ButtonSegment(value: 'lg', label: Text('Lớn')),
                          ],
                          selected: {tpl.fontScale},
                          onSelectionChanged: (v) => setS(() => tpl.fontScale = v.first),
                        ),
                        const SizedBox(height: 10),
                        const Text('Kích thước mã đơn (#GF / #DH)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                        const SizedBox(height: 6),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(value: 'sm', label: Text('Nhỏ')),
                            ButtonSegment(value: 'md', label: Text('Vừa')),
                            ButtonSegment(value: 'lg', label: Text('Lớn')),
                            ButtonSegment(value: 'xl', label: Text('Rất lớn')),
                          ],
                          selected: {tpl.codeScale},
                          onSelectionChanged: (v) => setS(() => tpl.codeScale = v.first),
                        ),
                        const SizedBox(height: 10),
                        const Text('Khoảng cách dòng (tiết kiệm giấy)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                        const SizedBox(height: 6),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(value: 'tight', label: Text('Sát')),
                            ButtonSegment(value: 'normal', label: Text('Vừa')),
                            ButtonSegment(value: 'loose', label: Text('Thoáng')),
                          ],
                          selected: {tpl.lineSpacing},
                          onSelectionChanged: (v) => setS(() => tpl.lineSpacing = v.first),
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Hiện mã đơn & ngày giờ'),
                          value: tpl.showOrderMeta,
                          onChanged: (v) => setS(() => tpl.showOrderMeta = v),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Hiện tên khách & vị trí/bàn'),
                          value: tpl.showCustomer,
                          onChanged: (v) => setS(() => tpl.showCustomer = v),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Hiện topping & ghi chú món'),
                          value: tpl.showNoteAndMods,
                          onChanged: (v) => setS(() => tpl.showNoteAndMods = v),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Hiện giá tiền & tổng cộng'),
                          value: tpl.showPrices,
                          onChanged: (v) => setS(() => tpl.showPrices = v),
                        ),
                        if (editChannel == 'grab')
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Hiện dòng dụng cụ ăn uống'),
                            value: tpl.showCutlery,
                            onChanged: (v) => setS(() => tpl.showCutlery = v),
                          ),
                        if (editChannel != 'grab') ...[
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('In mã QR thanh toán VietQR'),
                            value: tpl.showQr,
                            onChanged: (v) => setS(() => tpl.showQr = v),
                          ),
                          if (tpl.showQr)
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Hiện sticker cạnh mã QR'),
                              value: tpl.showQrSticker,
                              onChanged: (v) => setS(() => tpl.showQrSticker = v),
                            ),
                        ],
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Hiện trạng thái thanh toán'),
                          value: tpl.showPaymentStatus,
                          onChanged: (v) => setS(() => tpl.showPaymentStatus = v),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD97706), padding: const EdgeInsets.symmetric(vertical: 13)),
                        onPressed: () async {
                          flushCtrlsToTpl();
                          await svc.save();
                          try {
                            await FirebaseFirestore.instance.collection('menu_config').doc('receipt_templates').set({
                              'pos': svc.template.toJson(),
                              'grab': svc.templateGrab.toJson(),
                              'updatedAt': FieldValue.serverTimestamp(),
                            }, SetOptions(merge: true));
                          } catch (_) {}
                          svc.startAutoReconnectLoop();
                          if (mounted) setState(() {});
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã lưu mẫu in đơn (Ngoài app & Grab)!')));
                          }
                        },
                        child: const Text('Lưu mẫu in đơn', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      ),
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

  void _showOrderDetailSheet(Map<String, dynamic> o) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _OrderReceiptPage(
          order: o,
          onShowQr: (total, code) => _showQrStickerDialog(total, code),
          onPlayMoney: (total) => _playMoneyReceived(total),
        ),
      ),
    );
  }

  void _showQrStickerDialog(int total, String code) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        titlePadding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
        contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        title: Row(
          children: [
            const Expanded(child: Text('Quét mã VietQR thanh toán', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
            IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 280,
                child: AspectRatio(
                  aspectRatio: 1,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: LayoutBuilder(
                      builder: (_, box) {
                        final w = box.maxWidth;
                        return Stack(
                          children: [
                            Positioned.fill(child: Image.asset('assets/qr-meme-bg.png', fit: BoxFit.cover)),
                            Positioned(
                              left: w * 0.045,
                              top: w * 0.16,
                              width: w * 0.48,
                              height: w * 0.48,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                                child: Image.network(vietQrUrl(total, code), fit: BoxFit.contain),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Text('MB Bank · 9917653391', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              const Text('HO KINH DOANH HUHI', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
              const SizedBox(height: 2),
              Text('${fmtVnd(total)} · ND: HUHI $code', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5, color: Color(0xFFD97706))),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // TAB 2: TẠO ĐƠN / SỬA ĐƠN
  // ==========================================
  _PosCommand? _parsePosCommand(String raw, int subTotal) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final norm = stripDiacritics(trimmed.toLowerCase());
    if (norm == 'freeship' || norm == 'free ship') {
      return const _PosCommand('set_ship', 0, 'Miễn phí ship (0 đ)');
    }
    final reg = RegExp(r'(?:^|\s)(\d+(?:[.,]\d+)?)\s*(%|k|đ|d)?(?=\s|$)', caseSensitive: false);
    final m = reg.firstMatch(trimmed);
    if (m == null) return null;
    final numVal = double.tryParse(m.group(1)!.replaceAll(',', '.')) ?? 0;
    final unit = (m.group(2) ?? '').toLowerCase();
    final isPct = unit == '%';
    final amount = isPct
        ? ((subTotal * numVal) / 100).round()
        : (numVal * (unit == 'k' || (unit.isEmpty && numVal < 500) ? 1000 : 1)).round();
    if (amount <= 0) return null;

    final rest = ('${trimmed.substring(0, m.start)} ${trimmed.substring(m.end)}').trim();
    final restNorm = stripDiacritics(rest.toLowerCase());
    final hasMinus = RegExp(r'\b(giam|tru|bot|chiet khau|km)\b').hasMatch(restNorm) || trimmed.startsWith('-');
    final hasShip = RegExp(r'\b(ship|phi ship|giao)\b').hasMatch(restNorm);

    if (hasShip && hasMinus) return _PosCommand('sub_ship', amount, 'Giảm phí ship -${fmtVnd(amount)}');
    if (hasShip) return _PosCommand('set_ship', amount, 'Phí ship: ${fmtVnd(amount)}');
    if (hasMinus || isPct) return _PosCommand('add_disc', amount, 'Giảm giá: -${fmtVnd(amount)}');
    final itemName = rest.replaceFirst(RegExp(r'^[-+]+'), '').trim();
    final labelName = itemName.isEmpty ? 'Món khác' : itemName;
    return _PosCommand('custom_item', amount, 'Thêm "$labelName" (${fmtVnd(amount)})', name: labelName);
  }

  void _applyPosCommand(_PosCommand cmd) {
    setState(() {
      if (cmd.type == 'set_ship') _posShippingFee = max(0, cmd.val);
      else if (cmd.type == 'sub_ship') _posShippingFee = max(0, _posShippingFee - cmd.val);
      else if (cmd.type == 'add_disc') _posDiscount = max(0, _posDiscount + cmd.val);
      else if (cmd.type == 'custom_item') {
        _posCart.add(CartLine(
          id: 'quick-${DateTime.now().millisecondsSinceEpoch}',
          name: cmd.name ?? 'Món khác',
          qty: 1,
          unitPrice: cmd.val,
          modifiers: [],
          note: '',
        ));
      }
      _posSearch = '';
      _posSearchCtrl.clear();
    });
  }

  Widget _buildPosTab(bool isDark, {bool kbOpen = false}) {
    final baseCats = _mergedCategories();
    final soldCounts = <String, int>{};
    for (final o in [..._orders, ..._rangeOrders]) {
      if (o['status'] == 'cancelled') continue;
      for (final it in (o['items'] as List? ?? [])) {
        if (it['id'] == 'gift-promo' || it['isGift'] == true) continue;
        final id = it['id']?.toString() ?? '';
        final nm = it['name']?.toString() ?? '';
        final qty = (it['qty'] as num? ?? 1).toInt();
        if (id.isNotEmpty) soldCounts[id] = (soldCounts[id] ?? 0) + qty;
        if (nm.isNotEmpty) soldCounts[nm] = (soldCounts[nm] ?? 0) + qty;
      }
    }
    final allBaseItems = baseCats.expand((c) => c.items).toList();
    const fallbackBestIds = ['bt-3', 'bt-6', 'dau-ngay', 'dau-mam', 'tra-tac'];
    final List<MenuItemData> bestItems;
    if (soldCounts.isNotEmpty) {
      bestItems = allBaseItems
          .where((i) => (soldCounts[i.id] ?? soldCounts[i.name] ?? 0) > 0)
          .toList()
        ..sort((a, b) => (soldCounts[b.id] ?? soldCounts[b.name] ?? 0).compareTo(soldCounts[a.id] ?? soldCounts[a.name] ?? 0));
    } else {
      bestItems = fallbackBestIds
          .map((id) => allBaseItems.cast<MenuItemData?>().firstWhere((i) => i?.id == id, orElse: () => null))
          .whereType<MenuItemData>()
          .toList();
    }
    final cats = [
      MenuCategoryData('__best__', '🔥 Bán chạy', bestItems.take(12).toList()),
      ...baseCats,
    ];
    final activeCat = cats.firstWhere((c) => c.id == _posCatId, orElse: () => cats.first);
    final q = _posSearch.trim().toLowerCase();
    final items = q.isNotEmpty
        ? allBaseItems.where((i) => i.name.toLowerCase().contains(q)).toList()
        : activeCat.items;
    final subTotal = _posCart.fold<int>(0, (s, c) => s + c.unitPrice * c.qty);
    final total = max(0, subTotal + _posShippingFee - _posDiscount);
    final cmdMatch = _parsePosCommand(_posSearch, subTotal);
    final screenSz = MediaQuery.of(context).size;
    final isLandscape = MediaQuery.of(context).orientation == Orientation.landscape;
    final isCompactLandscape = isLandscape && screenSz.height < 550;
    final bottomPad = kbOpen
        ? 18.0
        : (isCompactLandscape ? 70.0 : 88.0 + MediaQuery.of(context).padding.bottom * 0.45);

    final hasPosData = _posCart.isNotEmpty ||
        _posShippingFee > 0 ||
        _posDiscount > 0 ||
        _posOrderNote.isNotEmpty ||
        _posCustCtrl.text.trim().isNotEmpty ||
        _posTableName.isNotEmpty ||
        _editingOrder != null;

    Widget buildResetOrderBtn({double vPad = 4}) {
      if (!hasPosData) return const SizedBox.shrink();
      return GestureDetector(
        onTap: _confirmResetPosOrder,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: vPad),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF7F1D1D).withOpacity(0.45) : const Color(0xFFFEE2E2),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: isDark ? const Color(0xFFF87171).withOpacity(0.55) : const Color(0xFFFCA5A5)),
          ),
          child: Text(
            '↺ Đơn mới',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(12, isCompactLandscape ? 0 : 4, 12, bottomPad),
      child: Column(
        children: [
          if (_editingOrder != null)
            Card(
              color: const Color(0xFFFEF3C7),
              child: ListTile(
                dense: true,
                title: Text('✏️ Đang sửa đơn #${_editingOrder!['orderCode']}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF92400E))),
                trailing: TextButton(
                  onPressed: () => setState(() {
                    _editingOrder = null;
                    _posDateOffset = 0;
                    _posCart.clear();
                    _posCustCtrl.clear();
                    _posShippingFee = 0;
                    _posDiscount = 0;
                    _posOrderNote = '';
                    _tabIndex = 1;
                  }),
                  child: const Text('Hủy sửa'),
                ),
              ),
            ),
          if (!isCompactLandscape)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Chọn món nhanh', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasPosData) ...[
                        buildResetOrderBtn(vPad: 4),
                        const SizedBox(width: 6),
                      ],
                      PopupMenuButton<int>(
                  initialValue: _posDateOffset,
                  onSelected: (v) => setState(() => _posDateOffset = v),
                  itemBuilder: (_) {
                    String shortDay(int off) {
                      final p = vnDayKey(off).split('-');
                      return '${p[2]}/${p[1]}';
                    }
                    return [
                      PopupMenuItem(value: 0, child: Text('Hôm nay (${shortDay(0)})')),
                      PopupMenuItem(value: -1, child: Text('Hôm qua (${shortDay(-1)})')),
                      PopupMenuItem(value: -2, child: Text('Hôm kia (${shortDay(-2)})')),
                    ];
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _posDateOffset == 0 ? (isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC)) : const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: _posDateOffset == 0 ? (isDark ? Colors.white24 : const Color(0xFFCBD5E1)) : const Color(0xFFF59E0B)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          () {
                            final p = vnDayKey(_posDateOffset).split('-');
                            final dStr = '${p[2]}/${p[1]}';
                            if (_posDateOffset == -1) return 'Hôm qua ($dStr)';
                            if (_posDateOffset == -2) return 'Hôm kia ($dStr)';
                            return 'Hôm nay ($dStr)';
                          }(),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: _posDateOffset == 0 ? (isDark ? Colors.white : const Color(0xFF0F172A)) : const Color(0xFF92400E),
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.arrow_drop_down,
                          size: 16,
                          color: _posDateOffset == 0 ? (isDark ? Colors.white70 : const Color(0xFF475569)) : const Color(0xFF92400E),
                        ),
                      ],
                    ),
                  ),
                ),
                    ],
                  ),
                ],
              ),
            ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _posSearchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Tìm món hoặc gõ: ship 15k, giảm 10k, Bánh gà 10k...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _posSearch.isNotEmpty
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Lưu thành Tên khách hoặc Ghi chú',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                                icon: _posAiBusy
                                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                    : const Icon(Icons.send_rounded, size: 19, color: Color(0xFFD97706)),
                                onPressed: _posAiBusy ? null : () => _handlePosSmartSend(cmdMatch),
                              ),
                              IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 32, minHeight: 34),
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () => setState(() {
                                  _posSearch = '';
                                  _posSearchCtrl.clear();
                                }),
                              ),
                            ],
                          )
                        : null,
                    filled: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    isDense: true,
                    contentPadding: isCompactLandscape ? const EdgeInsets.symmetric(vertical: 8, horizontal: 10) : null,
                  ),
                  onChanged: (v) => setState(() => _posSearch = v),
                  onSubmitted: (_) {
                    FocusScope.of(context).unfocus();
                  },
                ),
              ),
              if (isCompactLandscape) ...[
                if (hasPosData) ...[
                  const SizedBox(width: 6),
                  buildResetOrderBtn(vPad: 7),
                ],
                const SizedBox(width: 6),
                PopupMenuButton<int>(
                  initialValue: _posDateOffset,
                  onSelected: (v) => setState(() => _posDateOffset = v),
                  itemBuilder: (_) {
                    String shortDay(int off) {
                      final p = vnDayKey(off).split('-');
                      return '${p[2]}/${p[1]}';
                    }
                    return [
                      PopupMenuItem(value: 0, child: Text('Hôm nay (${shortDay(0)})')),
                      PopupMenuItem(value: -1, child: Text('Hôm qua (${shortDay(-1)})')),
                      PopupMenuItem(value: -2, child: Text('Hôm kia (${shortDay(-2)})')),
                    ];
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: _posDateOffset == 0 ? (isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC)) : const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: _posDateOffset == 0 ? (isDark ? Colors.white24 : const Color(0xFFCBD5E1)) : const Color(0xFFF59E0B)),
                    ),
                    child: Text(
                      () {
                        final p = vnDayKey(_posDateOffset).split('-');
                        final dStr = '${p[2]}/${p[1]}';
                        if (_posDateOffset == -1) return 'Hôm qua ($dStr) ▾';
                        if (_posDateOffset == -2) return 'Hôm kia ($dStr) ▾';
                        return 'Hôm nay ($dStr) ▾';
                      }(),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: _posDateOffset == 0 ? (isDark ? Colors.white : const Color(0xFF0F172A)) : const Color(0xFF92400E),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (cmdMatch != null) ...[
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD97706)),
                onPressed: () => _applyPosCommand(cmdMatch),
                child: Text('✓ Áp dụng: ${cmdMatch.label}'),
              ),
            ),
          ],
          if (!(kbOpen && _posSearch.trim().isNotEmpty)) ...[
            const SizedBox(height: 6),
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: cats.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (_, i) {
                  final c = cats[i];
                  final selected = _posCatId == c.id && q.isEmpty;
                  return ChoiceChip(
                    label: Text(c.name),
                    selected: selected,
                    onSelected: (_) => setState(() {
                      _posSearch = '';
                      _posSearchCtrl.clear();
                      _posCatId = c.id;
                    }),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 6),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final isWide = isLandscape;
                final cols = isWide ? 4 : 3;
                final cardH = isWide ? 46.0 : 56.0;
                final avail = box.maxHeight;
                final minMenuH = kbOpen
                    ? (_posSearch.trim().isNotEmpty ? 116.0 : 64.0)
                    : (isWide ? (avail >= 280 ? 102.0 : 54.0) : 155.0);
                final maxCartH = avail >= 260
                    ? (avail - 6 - minMenuH).clamp(130.0, avail - 6)
                    : (avail - 6 - (kbOpen ? 58.0 : (isWide ? 52.0 : 0.0))).clamp(92.0, avail);
                final faintDividerColor = isDark ? Colors.white12 : const Color(0xFFE2E8F0);

                Widget buildCartLines() {
                  return ListView.builder(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: _posCart.length,
                    itemBuilder: (_, i) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${_posCart[i].name}${_posCart[i].modifiers.isNotEmpty ? ' (${_posCart[i].modifiers.map((m) => m['name']).join(', ')})' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                            ),
                          ),
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                            visualDensity: const VisualDensity(horizontal: -4, vertical: -4),
                            icon: const Icon(Icons.remove_circle_outline, size: 18),
                            onPressed: () => setState(() {
                              if (--_posCart[i].qty <= 0) _posCart.removeAt(i);
                            }),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            child: Text('${_posCart[i].qty}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          ),
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                            visualDensity: const VisualDensity(horizontal: -4, vertical: -4),
                            icon: const Icon(Icons.add_circle_outline, size: 18),
                            onPressed: () => setState(() => _posCart[i].qty++),
                          ),
                          SizedBox(
                            width: 68,
                            child: Text(
                              fmtVnd(_posCart[i].unitPrice * _posCart[i].qty),
                              textAlign: TextAlign.right,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                Widget buildBadges() {
                  if (_posShippingFee <= 0 && _posDiscount <= 0 && _posOrderNote.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  final hasPosData = _posCart.isNotEmpty ||
        _posShippingFee > 0 ||
        _posDiscount > 0 ||
        _posOrderNote.isNotEmpty ||
        _posCustCtrl.text.trim().isNotEmpty ||
        _posTableName.isNotEmpty ||
        _editingOrder != null;

    Widget buildResetOrderBtn({double vPad = 4}) {
      if (!hasPosData) return const SizedBox.shrink();
      return GestureDetector(
        onTap: _confirmResetPosOrder,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: vPad),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF7F1D1D).withOpacity(0.45) : const Color(0xFFFEE2E2),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: isDark ? const Color(0xFFF87171).withOpacity(0.55) : const Color(0xFFFCA5A5)),
          ),
          child: Text(
            '↺ Đơn mới',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626),
            ),
          ),
        ),
      );
    }

    return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_posShippingFee > 0 || _posDiscount > 0)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              if (_posShippingFee > 0)
                                GestureDetector(onTap: () => setState(() => _posShippingFee = 0), child: Text('Ship: ${fmtVnd(_posShippingFee)} ✕', style: const TextStyle(fontSize: 11.5, color: Colors.grey))),
                              if (_posDiscount > 0)
                                GestureDetector(onTap: () => setState(() => _posDiscount = 0), child: Text('Giảm: -${fmtVnd(_posDiscount)} ✕', style: const TextStyle(fontSize: 11.5, color: Colors.red))),
                            ],
                          ),
                        if (_posOrderNote.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => setState(() {
                                      final v = _posOrderNote.trim();
                                      _posCustCtrl.text = v;
                                      _posOrderNote = '';
                                      _rememberSmartChoice(v, 'customer');
                                    }),
                                    child: Text('📝 Ghi chú: $_posOrderNote', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFFD97706))),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => setState(() => _posOrderNote = ''),
                                  child: const Padding(
                                    padding: EdgeInsets.only(left: 6),
                                    child: Text('✕', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.red)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  );
                }

                Widget buildTableChips({double maxH = 68}) {
                  if (_shopTables.isEmpty) return const SizedBox.shrink();
                  return Align(
                    alignment: Alignment.topLeft,
                    heightFactor: 1.0,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: maxH),
                      child: SingleChildScrollView(
                        child: Wrap(
                          spacing: 5,
                          runSpacing: 4,
                          children: [
                            ChoiceChip(
                              label: const Text('Tại quầy', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                              selected: _posTableName.isEmpty,
                              labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              visualDensity: const VisualDensity(horizontal: -2, vertical: -4),
                              onSelected: (_) => setState(() => _posTableName = ''),
                            ),
                            for (final t in _shopTables)
                              ChoiceChip(
                                label: Text('#$t', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: _posTableName == t ? Colors.white : const Color(0xFFD97706))),
                                selected: _posTableName == t,
                                selectedColor: const Color(0xFFF59E0B),
                                labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                visualDensity: const VisualDensity(horizontal: -2, vertical: -4),
                                onSelected: (_) => setState(() => _posTableName = t),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                Widget buildMenuGrid() {
                  return MediaQuery.removePadding(
                    context: context,
                    removeTop: true,
                    removeBottom: true,
                    child: SingleChildScrollView(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          for (int r = 0; r < items.length; r += cols) ...[
                            if (r > 0) const SizedBox(height: 6),
                            Row(
                              children: [
                                for (int c = 0; c < cols; c++) ...[
                                  if (c > 0) const SizedBox(width: 6),
                                  Expanded(
                                    child: (r + c < items.length)
                                        ? Builder(builder: (_) {
                                            final item = items[r + c];
                                            final len = item.name.length;
                                            final fz = isWide
                                                ? (len > 36 ? 11.5 : (len > 26 ? 12.5 : (len > 16 ? 13.5 : 14.5)))
                                                : (len > 36 ? 10.5 : (len > 26 ? 11.5 : (len > 16 ? 12.2 : 13.0)));
                                            return SizedBox(
                                              height: cardH,
                                              child: Card(
                                                margin: EdgeInsets.zero,
                                                clipBehavior: Clip.antiAlias,
                                                child: InkWell(
                                                  onTap: () => _onTapPosItem(item),
                                                  child: Padding(
                                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                                    child: Center(
                                                      child: Text(
                                                        item.name,
                                                        maxLines: 2,
                                                        overflow: TextOverflow.ellipsis,
                                                        textAlign: TextAlign.center,
                                                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: fz, height: 1.15),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            );
                                          })
                                        : SizedBox(height: cardH),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }

                Widget buildCartCard() {
                  return Card(
                    margin: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: EdgeInsets.all(isCompactLandscape ? 8 : 10),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isWide) ...[
                            Flexible(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 14,
                                    child: Padding(
                                      padding: const EdgeInsets.only(right: 10),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          if (_posCart.isNotEmpty) Flexible(child: buildCartLines()),
                                          buildBadges(),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (!kbOpen && _shopTables.isNotEmpty)
                                    Expanded(
                                      flex: 10,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          border: Border(left: BorderSide(color: faintDividerColor, width: 1)),
                                        ),
                                        padding: const EdgeInsets.only(left: 10),
                                        child: buildTableChips(maxH: isCompactLandscape ? 54 : 100),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Divider(height: isCompactLandscape ? 8 : 12, thickness: 0.8, color: faintDividerColor),
                          ] else ...[
                            if (_posCart.isNotEmpty) Flexible(child: buildCartLines()),
                            buildBadges(),
                            if (!kbOpen && _shopTables.isNotEmpty) ...[
                              if (_posCart.isNotEmpty || _posShippingFee > 0 || _posDiscount > 0 || _posOrderNote.isNotEmpty)
                                Divider(height: 12, thickness: 0.8, color: faintDividerColor),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: buildTableChips(maxH: 68),
                              ),
                            ] else
                              const SizedBox(height: 6),
                          ],
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              if (_posCustCtrl.text.trim().isNotEmpty) ...[
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 105),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: isDark ? const Color(0xFF451A03) : const Color(0xFFFEF3C7),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: isDark ? const Color(0xFFF59E0B).withOpacity(0.4) : const Color(0xFFFDE68A)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Flexible(
                                          child: GestureDetector(
                                            onTap: () => setState(() {
                                              final v = _posCustCtrl.text.trim();
                                              _posOrderNote = _posOrderNote.isEmpty ? v : '$_posOrderNote; $v';
                                              _posCustCtrl.clear();
                                              _rememberSmartChoice(v, 'note');
                                            }),
                                            child: Text(
                                              '👤 ${_posCustCtrl.text.trim()}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFFD97706)),
                                            ),
                                          ),
                                        ),
                                        GestureDetector(
                                          onTap: () => setState(() => _posCustCtrl.clear()),
                                          child: const Padding(
                                            padding: EdgeInsets.only(left: 4),
                                            child: Text('✕', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: Color(0xFFDC2626))),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Tổng cộng', style: TextStyle(fontSize: 11, color: Colors.grey)),
                                  Text(fmtVnd(total), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: Color(0xFFD97706))),
                                ],
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: SizedBox(
                                  height: (isWide || kbOpen) ? 38 : 42,
                                  child: FilledButton(
                                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD97706)),
                                    onPressed: _posCart.isEmpty ? null : () => _submitPosOrder(total),
                                    child: Text(_editingOrder != null ? 'Lưu đơn' : 'Tạo đơn', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return Column(
                  children: [
                    Expanded(child: buildMenuGrid()),
                    const SizedBox(height: 6),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: maxCartH),
                      child: buildCartCard(),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _smartKey(String raw) => stripDiacritics(raw.trim().toLowerCase()).replaceAll(RegExp(r'\s+'), ' ');

  Future<void> _rememberSmartChoice(String raw, String kind) async {
    final k = _smartKey(raw);
    if (k.isEmpty) return;
    _smartMemory[k] = kind;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('huhi_smart_memory', jsonEncode(_smartMemory));
    } catch (_) {}
  }

  String? _lookupSmartMemory(String raw) {
    final k = _smartKey(raw);
    if (k.isEmpty) return null;
    if (_smartMemory.containsKey(k)) return _smartMemory[k];
    for (final o in [..._orders, ..._rangeOrders]) {
      final cname = (o['customerName'] ?? '').toString().trim();
      if (cname.isNotEmpty && cname.toLowerCase() != 'khách lẻ' && _smartKey(cname) == k) {
        return 'customer';
      }
    }
    return null;
  }

  Future<void> _confirmResetPosOrder() async {
    final ok = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withOpacity(0.18),
      builder: (ctx) => AlertDialog(
        title: const Text('Tạo đơn mới?', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        content: const Text('Toàn bộ món đã chọn, bàn, tên khách và ghi chú hiện tại sẽ được xoá để tạo đơn mới.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Tạo đơn mới', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      FocusScope.of(context).unfocus();
      setState(() {
        _editingOrder = null;
        _posDateOffset = 0;
        _posCart.clear();
        _posCustCtrl.clear();
        _posTableName = '';
        _posShippingFee = 0;
        _posDiscount = 0;
        _posOrderNote = '';
        _posSearch = '';
        _posSearchCtrl.clear();
      });
    }
  }

  Future<void> _handlePosSmartSend(dynamic cmdMatch) async {
    if (cmdMatch != null) {
      _applyPosCommand(cmdMatch);
      return;
    }
    final txt = _posSearch.trim();
    if (txt.isEmpty) return;
    FocusScope.of(context).unfocus();

    String? type = _lookupSmartMemory(txt);
    String custVal = txt;
    String noteVal = txt;

    if (type == null && _geminiApiKey.trim().isNotEmpty) {
      setState(() => _posAiBusy = true);
      try {
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
        final uri = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${Uri.encodeComponent(_geminiApiKey.trim())}',
        );
        final req = await client.postUrl(uri).timeout(const Duration(seconds: 4));
        req.headers.set('Content-Type', 'application/json');
        req.headers.set('x-goog-api-key', _geminiApiKey.trim());
        final prompt = 'Phân loại và tách chuỗi nhập cho đơn quán ăn Việt Nam: "$txt"\n'
            'Trả về JSON duy nhất: {"type":"customer"|"note"|"both"|"ambiguous","customer":"...","note":"..."}\n'
            'Quy tắc:\n'
            '- Giữ nguyên xưng hô (Anh, Chị, Em, Cô, Chú, Bác, Bé, Bạn...) trong customer, KHÔNG được cắt bỏ.\n'
            '- Nếu vừa có tên người vừa có yêu cầu/thời gian/ngày (vd: "duy không ăn hành", "chị hoa ít cay", "Duy ghé 8h30", "Duy 9h ghé", "Duy 9h", "Bi 26/12", "Bi 26-12") -> type="both", tách riêng customer="Duy", note="ghé 8h30" (hoặc "9h", "26/12").\n'
            '- Nếu chỉ là tên người (vd: "Bơ", "Chị Hoa", "Mai Ơi Mai") -> type="customer".\n'
            '- Nếu chỉ là yêu cầu món/giao hàng (vd: "ít cay", "không hành", "giao 5h") -> type="note".\n'
            '- Nếu thực sự không chắc -> type="ambiguous".';
        req.add(utf8.encode(jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': prompt}
              ]
            }
          ],
          'generationConfig': {'temperature': 0.0, 'responseMimeType': 'application/json'},
        })));
        final res = await req.close().timeout(const Duration(seconds: 4));
        if (res.statusCode == 200) {
          final body = await utf8.decodeStream(res);
          final data = jsonDecode(body) as Map<String, dynamic>;
          final text = (data['candidates']?[0]?['content']?['parts']?[0]?['text'] ?? '').toString().trim();
          final parsed = jsonDecode(text) as Map<String, dynamic>;
          type = parsed['type']?.toString();
          if ((parsed['customer']?.toString() ?? '').trim().isNotEmpty) {
            custVal = parsed['customer'].toString().trim();
          }
          if ((parsed['note']?.toString() ?? '').trim().isNotEmpty) {
            noteVal = parsed['note'].toString().trim();
          }
        }
        client.close(force: true);
      } catch (_) {}
      if (mounted) setState(() => _posAiBusy = false);
    }

    if (type == null) {
      final off = _classifyPosInputOffline(txt);
      type = off['type'];
      custVal = off['customer'] ?? txt;
      noteVal = off['note'] ?? txt;
    }

    if (type == 'customer') {
      setState(() {
        _posCustCtrl.text = custVal;
        _posSearch = '';
        _posSearchCtrl.clear();
      });
      return;
    }
    if (type == 'note') {
      setState(() {
        _posOrderNote = _posOrderNote.isEmpty ? noteVal : '$_posOrderNote; $noteVal';
        _posSearch = '';
        _posSearchCtrl.clear();
      });
      return;
    }
    if (type == 'both') {
      setState(() {
        if (custVal.isNotEmpty) _posCustCtrl.text = custVal;
        if (noteVal.isNotEmpty) _posOrderNote = _posOrderNote.isEmpty ? noteVal : '$_posOrderNote; $noteVal';
        _posSearch = '';
        _posSearchCtrl.clear();
      });
      return;
    }

    if (!mounted) return;
    final choice = await showDialog<String>(
      context: context,
      barrierColor: Colors.black.withOpacity(0.18),
      builder: (ctx) => AlertDialog(
        title: const Text('Lưu vào đâu?', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        content: Text('"$txt" là tên khách hay ghi chú đơn hàng?'),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.pop(ctx, 'note'),
            icon: const Icon(Icons.edit_note_rounded, color: Color(0xFFD97706)),
            label: const Text('Ghi chú', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFFD97706))),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD97706)),
            onPressed: () => Navigator.pop(ctx, 'customer'),
            icon: const Icon(Icons.person_outline_rounded, size: 18),
            label: const Text('Tên khách', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (!mounted || choice == null) return;
    _rememberSmartChoice(txt, choice);
    setState(() {
      if (choice == 'customer') {
        _posCustCtrl.text = txt;
      } else {
        _posOrderNote = _posOrderNote.isEmpty ? txt : '$_posOrderNote; $txt';
      }
      _posSearch = '';
      _posSearchCtrl.clear();
    });
  }

  Map<String, String> _classifyPosInputOffline(String raw) {
    final trimmed = raw.trim();
    final rawLower = trimmed.toLowerCase();
    final norm = stripDiacritics(rawLower);
    final rawWords = trimmed.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final words = norm.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return {'type': 'ambiguous', 'customer': trimmed, 'note': trimmed};

    const noteKeywords = {
      'cay', 'hanh', 'toi', 'ot', 'da', 'duong', 'sua', 'nuoc', 'tuong', 'mam',
      'sot', 'it', 'nhieu', 'khong', 'ko', 'them', 'rieng', 'chung', 'nong',
      'lanh', 'gion', 'mem', 'chin', 'ky', 'giao', 'ship', 'lay', 'mang', 'doi',
      'cho', 'hop', 'bich', 'ly', 'to', 'phan', 'cuc', 'mieng', 'tui', 'muong',
      'dua', 'truoc', 'sau', 'luc', 'gio', 'phut', 'tac', 'chanh', 'bot', 'cham',
      'trung', 'xien', 'chien', 'hap', 'lac', 'dau',
    };
    const noteStarters = {
      'khong', 'ko', 'it', 'nhieu', 'them', 'lay', 'ship', 'giao', 'rieng', 'chung', 'mang', 'doi', 'cho',
      'ghe', 'hen', 'qua', 'toi', 'sang', 'trua', 'chieu',
    };
    const honorifics = {'anh', 'chi', 'em', 'co', 'chu', 'bac', 'be', 'ban', 'ong', 'ba'};
    final timeDateReg = RegExp(r'^(\d{1,2}h(\d{1,2})?|\d{1,2}:\d{2}|\d{1,2}[/-]\d{1,2}([/-]\d{2,4})?)$');

    if (words.length >= 2 && !noteKeywords.contains(words.first) && rawWords.first.toLowerCase() != 'bỏ') {
      int splitIdx = -1;
      for (int i = 1; i < words.length && i <= 3; i++) {
        if (noteStarters.contains(words[i]) || rawWords[i].toLowerCase() == 'bỏ' || timeDateReg.hasMatch(words[i])) {
          splitIdx = i;
          break;
        }
      }
      if (splitIdx >= 1) {
        final prefixRaw = rawWords.sublist(0, splitIdx).join(' ');
        final prefixNorm = words.sublist(0, splitIdx).join(' ');
        final prefixLetters = RegExp(r'^[a-z\s]+$').hasMatch(prefixNorm);
        final knownCust = _lookupSmartMemory(prefixRaw) == 'customer';
        final hasHon = honorifics.contains(words.first) && splitIdx >= 2;
        if (knownCust || hasHon || (splitIdx == 1 && prefixLetters)) {
          return {
            'type': 'both',
            'customer': prefixRaw,
            'note': rawWords.sublist(splitIdx).join(' '),
          };
        }
      }
    }

    if (RegExp(r'\d').hasMatch(norm)) return {'type': 'note', 'customer': '', 'note': trimmed};
    if (RegExp(r'\bbỏ\b').hasMatch(rawLower) || RegExp(r'\bphô mai\b').hasMatch(rawLower)) {
      return {'type': 'note', 'customer': '', 'note': trimmed};
    }
    if (words.any((w) => noteKeywords.contains(w)) && words.length > 1) {
      return {'type': 'note', 'customer': '', 'note': trimmed};
    }
    if (words.length == 1 && noteKeywords.contains(words.first)) {
      return {'type': 'note', 'customer': '', 'note': trimmed};
    }

    final pureLetters = RegExp(r'^[a-z\s]+$').hasMatch(norm);
    if (pureLetters && honorifics.contains(words.first) && words.length >= 2 && words.length <= 4) {
      return {'type': 'customer', 'customer': trimmed, 'note': ''};
    }
    if (pureLetters && words.length <= 2 && trimmed.length <= 16) {
      return {'type': 'customer', 'customer': trimmed, 'note': ''};
    }
    return {'type': 'ambiguous', 'customer': trimmed, 'note': trimmed};
  }

  Future<void> _onTapPosItem(MenuItemData item) async {
    if (item.modifierIds.isEmpty) {
      setState(() {
        final idx = _posCart.indexWhere((c) => c.id == item.id && c.modifiers.isEmpty && c.note.isEmpty);
        if (idx >= 0) _posCart[idx].qty++;
        else _posCart.add(CartLine(id: item.id, name: item.name, qty: 1, unitPrice: item.price, modifiers: [], note: ''));
      });
      return;
    }
    final modGroups = _mergedModifiers();
    final sel = <String, Map<String, int>>{};
    for (final gid in item.modifierIds) {
      final g = modGroups[gid];
      if (g == null) continue;
      sel[gid] = {};
      if (g.required && g.options.isNotEmpty) sel[gid]![g.options.first.name] = 1;
    }
    int qty = 1;
    final noteCtrl = TextEditingController();
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setM) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${item.name} · ${fmtVnd(item.price)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                for (final gid in item.modifierIds)
                  if (modGroups[gid] != null) ...[
                    Text('${modGroups[gid]!.name} (${modGroups[gid]!.required ? "Bắt buộc" : "Tối đa ${modGroups[gid]!.maxSelect}"})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    for (final opt in modGroups[gid]!.options)
                      CheckboxListTile(
                        dense: true,
                        title: Text(opt.name),
                        secondary: Text(opt.price > 0 ? '+${fmtVnd(opt.price)}' : '0 đ'),
                        value: (sel[gid]?[opt.name] ?? 0) > 0,
                        onChanged: (v) {
                          setM(() {
                            if (modGroups[gid]!.maxSelect == 1) {
                              sel[gid] = {if (v == true || modGroups[gid]!.required) opt.name: 1};
                            } else {
                              if (v == true) sel[gid]![opt.name] = 1;
                              else sel[gid]!.remove(opt.name);
                            }
                          });
                        },
                      ),
                  ],
                TextField(controller: noteCtrl, decoration: const InputDecoration(hintText: 'Ghi chú món...', isDense: true)),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(children: [
                      IconButton(onPressed: () { if (qty > 1) setM(() => qty--); }, icon: const Icon(Icons.remove_circle_outline)),
                      Text('$qty', style: const TextStyle(fontWeight: FontWeight.bold)),
                      IconButton(onPressed: () => setM(() => qty++), icon: const Icon(Icons.add_circle_outline)),
                    ]),
                    FilledButton(
                      onPressed: () {
                        final mods = <Map<String, dynamic>>[];
                        int extra = 0;
                        for (final gid in item.modifierIds) {
                          final g = modGroups[gid];
                          if (g == null) continue;
                          for (final opt in g.options) {
                            final q = sel[gid]?[opt.name] ?? 0;
                            if (q > 0) {
                              mods.add({'group': g.name, 'name': opt.name, 'price': opt.price, 'qty': q});
                              extra += opt.price * q;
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
                      child: const Text('Thêm vào đơn'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const List<String> _barkKeys = [
    'kYNK9AKiL4ZFHHArdYDKWW',
    'YBrnkvaXvFkCvVb6Q9KzWT',
    'jdxftbaSrS2pqdgU2oAwUa',
  ];

  Future<void> _sendBarkPush({
    required String title,
    required String body,
    String sound = 'co-don 2',
    String orderCode = '',
    String eventType = 'new',
  }) async {
    try {
      final path = '${Uri.encodeComponent(title)}/${Uri.encodeComponent(body)}';
      final deepUrl = orderCode.isNotEmpty
          ? 'huhipos://order?code=${Uri.encodeComponent(orderCode)}&type=${Uri.encodeComponent(eventType)}'
          : 'huhipos://order';
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
      await Future.wait(_barkKeys.map((key) async {
        try {
          final uri = Uri.parse('https://api.day.app/$key/$path').replace(
            queryParameters: {
              'icon': 'https://huhi-pos.web.app/images/icon-192.png',
              'sound': sound,
              'group': 'huhi',
              'level': 'timeSensitive',
              'url': deepUrl,
            },
          );
          final req = await client.getUrl(uri).timeout(const Duration(seconds: 4));
          final res = await req.close().timeout(const Duration(seconds: 4));
          await res.drain<void>();
        } catch (_) {}
      }));
      client.close();
    } catch (_) {}
  }

  Future<void> _submitPosOrder(int total) async {
    final finalItems = _posCart.where((c) => c.id != 'gift-promo').map((c) => c.toJson()).toList();
    final subForGift = _posCart.where((c) => c.id != 'gift-promo').fold<int>(0, (s, c) => s + c.unitPrice * c.qty);
    final giftEnabled = _shopGift['enabled'] == true;
    final giftMin = (_shopGift['minAmount'] as num? ?? 100000).toInt();
    final giftName = (_shopGift['giftName']?.toString() ?? '').trim();
    if (giftEnabled && giftName.isNotEmpty && subForGift >= giftMin) {
      finalItems.add({
        'id': 'gift-promo',
        'name': '🎁 $giftName',
        'qty': 1,
        'unitPrice': 0,
        'modifiers': [],
        'note': 'Quà tặng kèm',
        'isGift': true,
      });
    }

    try {
      final targetDayKey = vnDayKey(_posDateOffset);
      final targetCreatedAt = _posDateOffset == 0
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(DateTime.now().add(Duration(days: _posDateOffset)));

      if (_editingOrder != null) {
        final rawNote = _posOrderNote.trim();
        final editNote = rawNote.contains('#sửa đơn') ? rawNote : '${rawNote.isNotEmpty ? '$rawNote ' : ''}#sửa đơn';
        final editedCode = _editingOrder!['orderCode']?.toString() ?? '';
        final updateData = <String, dynamic>{
          'items': finalItems,
          'shippingFee': _posShippingFee,
          'discount': _posDiscount,
          'totalAmount': total,
          'customerName': _posCustCtrl.text.trim().isEmpty ? (_editingOrder!['customerName'] ?? 'Khách lẻ') : _posCustCtrl.text.trim(),
          'tableName': _posTableName,
          'deliveryType': _posTableName.isNotEmpty ? 'dinein' : (_editingOrder!['deliveryType'] ?? 'pickup'),
          'paymentMethod': _posPayMethod,
          'note': editNote,
        };
        if (targetDayKey != (_editingOrder!['dayKey']?.toString() ?? vnDayKey(0))) {
          updateData['dayKey'] = targetDayKey;
          updateData['createdAt'] = targetCreatedAt;
        }
        await FirebaseFirestore.instance.collection('orders').doc(_editingOrder!['id']).update(updateData);
        final editCust = updateData['customerName']?.toString() ?? 'Khách lẻ';
        _sendBarkPush(
          title: '✏️ Sửa đơn #$editedCode',
          body: '$editCust · ${fmtVnd(total)}',
          sound: 'doi-mon 2',
          orderCode: editedCode,
          eventType: 'edit',
        );
        if (_kdsPeriod != 'today') _loadRangeOrders(_kdsPeriod);
        setState(() {
          _editingOrder = null;
          _posDateOffset = 0;
          _posCart.clear();
          _posCustCtrl.clear();
          _posTableName = '';
          _posShippingFee = 0;
          _posDiscount = 0;
          _posOrderNote = '';
          _tabIndex = 1;
        });
        _triggerOrderFocus(editedCode, 'edit');
        return;
      }

      final code = makeOrderCode();
      final newCust = _posCustCtrl.text.trim().isEmpty ? (_posTableName.isNotEmpty ? 'Khách lẻ' : 'Khách tại quầy') : _posCustCtrl.text.trim();
      final newTbl = _posTableName;
      await FirebaseFirestore.instance.collection('orders').add({
        'orderCode': code,
        'source': 'pos',
        'status': 'doing',
        'paymentMethod': 'cash',
        'paymentStatus': 'unpaid',
        'items': finalItems,
        'shippingFee': _posShippingFee,
        'discount': _posDiscount,
        'totalAmount': total,
        'customerName': newCust,
        'tableName': newTbl,
        'deliveryType': newTbl.isNotEmpty ? 'dinein' : 'pickup',
        'note': _posOrderNote.trim(),
        'dayKey': targetDayKey,
        'createdAt': targetCreatedAt,
      });
      _sendBarkPush(
        title: newTbl.isNotEmpty ? '🔔 Đơn #$newTbl · #$code' : '🔔 Đơn mới #$code',
        body: '$newCust · ${fmtVnd(total)}',
        sound: 'co-don 2',
        orderCode: code,
        eventType: 'new',
      );
      if (_kdsPeriod != 'today') _loadRangeOrders(_kdsPeriod);
      final createdOrderMap = {
        'orderCode': code,
        'items': finalItems,
        'shippingFee': _posShippingFee,
        'discount': _posDiscount,
        'totalAmount': total,
        'customerName': newCust,
        'tableName': newTbl,
        'paymentMethod': _posPayMethod,
        'paymentStatus': 'unpaid',
        'note': _posOrderNote.trim(),
      };
      if (HuhiPrinterService.instance.bill.autoPrint && HuhiPrinterService.instance.bill.isConfigured) {
        _printOrderBill(createdOrderMap, silentOk: true);
      }
      if (HuhiPrinterService.instance.label.autoPrint && HuhiPrinterService.instance.label.isConfigured) {
        _printOrderLabels(createdOrderMap, silentOk: true);
      }
      setState(() {
        _posDateOffset = 0;
        _posCart.clear();
        _posCustCtrl.clear();
        _posTableName = '';
        _posShippingFee = 0;
        _posDiscount = 0;
        _posOrderNote = '';
        _tabIndex = 1;
      });
      _triggerOrderFocus(code, 'new');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi tạo/lưu đơn: $e'), backgroundColor: Colors.red));
      }
    }
  }

  // ==========================================
  // TAB 0: TỔNG QUAN (Knote Overview)
  // ==========================================
  List<({String label, int value, bool showLabel})> _buildOverviewBuckets(List<Map<String, dynamic>> valid) {
    final nowVn = DateTime.now().toUtc().add(const Duration(hours: 7));
    if (_revPeriod == 'today' || _revPeriod == 'yesterday') {
      final sums = List<int>.filled(12, 0);
      for (final o in valid) {
        final ts = o['createdAt'];
        if (ts is Timestamp) {
          final dt = ts.toDate().toUtc().add(const Duration(hours: 7));
          sums[(dt.hour ~/ 2).clamp(0, 11)] += _orderNet(o);
        }
      }
      return [
        for (int i = 0; i < 12; i++)
          (label: '${i * 2}-${i * 2 + 2}h', value: sums[i], showLabel: i == 0 || i == 3 || i == 6 || i == 9)
      ];
    }
    if (_revPeriod == 'month' || _revPeriod == 'prev_month') {
      final ref = _revPeriod == 'month'
          ? DateTime(nowVn.year, nowVn.month, 1)
          : DateTime(nowVn.year, nowVn.month, 1).subtract(const Duration(days: 1));
      final mm = ref.month;
      final lastDay = DateTime(ref.year, ref.month + 1, 0).day;
      final sums = List<int>.filled(5, 0);
      for (final o in valid) {
        final dk = (o['dayKey'] ?? '').toString();
        if (dk.length >= 10) {
          final day = int.tryParse(dk.substring(8, 10)) ?? 1;
          final idx = day <= 7 ? 0 : day <= 14 ? 1 : day <= 21 ? 2 : day <= 28 ? 3 : 4;
          sums[idx] += _orderNet(o);
        }
      }
      final labels = ['1-7/$mm', '8-14/$mm', '15-21/$mm', '22-28/$mm', lastDay > 29 ? '29-$lastDay/$mm' : '29/$mm'];
      return [for (int i = 0; i < 5; i++) (label: labels[i], value: sums[i], showLabel: true)];
    }
    if (_revPeriod == 'quarter' || _revPeriod == 'year' || _revPeriod == 'all') {
      final byYm = <String, int>{};
      for (final o in valid) {
        final dk = (o['dayKey'] ?? '').toString();
        if (dk.length >= 7) {
          final ym = dk.substring(0, 7);
          byYm[ym] = (byYm[ym] ?? 0) + _orderNet(o);
        }
      }
      final keys = byYm.keys.toList()..sort();
      return [
        for (final k in keys)
          (label: 'T${int.tryParse(k.substring(5, 7)) ?? k}', value: byYm[k] ?? 0, showLabel: true)
      ];
    }
    // 7days or custom: group by day
    final byDay = <String, int>{};
    for (final o in valid) {
      final dk = (o['dayKey'] ?? '').toString();
      if (dk.isNotEmpty) byDay[dk] = (byDay[dk] ?? 0) + _orderNet(o);
    }
    final keys = byDay.keys.toList()..sort();
    final step = keys.length > 8 ? (keys.length / 5).ceil() : 1;
    return [
      for (int i = 0; i < keys.length; i++)
        (
          label: keys[i].length >= 10 ? '${keys[i].substring(8, 10)}/${keys[i].substring(5, 7)}' : keys[i],
          value: byDay[keys[i]] ?? 0,
          showLabel: i % step == 0 || i == keys.length - 1,
        )
    ];
  }

  Future<void> _openPeriodPickerSheet() async {
    const opts = [
      ('today', 'Hôm nay'),
      ('yesterday', 'Hôm qua'),
      ('7days', '7 ngày qua'),
      ('month', 'Tháng này'),
      ('prev_month', 'Tháng trước'),
      ('quarter', 'Quý này'),
      ('year', 'Năm nay'),
      ('custom', 'Tuỳ chỉnh'),
    ];
    await _showLiquidGlassSheet(
      SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Expanded(child: Text('Chọn thời gian', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
              ],
            ),
            for (final o in opts)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                title: Text(o.$2, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500)),
                trailing: _revPeriod == o.$1 ? const Icon(Icons.check, color: Color(0xFFD97706)) : null,
                onTap: () async {
                  Navigator.pop(context);
                  if (o.$1 == 'custom') {
                    final picked = await _pickKnoteDateRange(context, initial: _revCustomRange);
                    if (picked == null) return;
                    setState(() {
                      _revCustomRange = picked;
                      _revPeriod = 'custom';
                    });
                    await _loadRangeOrders('custom', customRange: picked, forRev: true);
                  } else {
                    setState(() => _revPeriod = o.$1);
                    await _loadRangeOrders(o.$1, forRev: true);
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewTab(bool isDark) {
    final list = _revPeriod == 'today' ? _orders : _revRangeOrders;
    final valid = list.where((o) => _matchesChannel(o) && o['status'] != 'cancelled').toList();
    final validOrdersCnt = valid.where((o) => o['source'] != 'grab_ad').length;
    final total = valid.fold<int>(0, (s, o) => s + _orderNet(o));
    final grabDiscSum = valid.where((o) => o['source'] == 'grab').fold<int>(0, (s, o) => s + (o['discount'] as num? ?? 0).toInt());
    final grossSum = valid.fold<int>(0, (s, o) {
      if (o['source'] == 'grab_ad') return s;
      final tot = (o['totalAmount'] as num? ?? 0).toInt();
      final disc = o['source'] == 'grab' ? (o['discount'] as num? ?? 0).toInt() : 0;
      return s + tot + disc;
    });
    final taxCommSum = valid.fold<int>(0, (s, o) => s + _orderTaxComm(o));
    final adFeeSum = valid.fold<int>(0, (s, o) => s + _orderAdFee(o));
    final paidSum = valid.where((o) => o['source'] != 'grab_ad' && o['paymentStatus'] == 'paid').fold<int>(0, (s, o) {
      final tot = (o['totalAmount'] as num? ?? 0).toInt();
      final disc = o['source'] == 'grab' ? (o['discount'] as num? ?? 0).toInt() : 0;
      return s + tot + disc;
    });
    final debtSum = max(0, grossSum - paidSum);
    final buckets = _buildOverviewBuckets(valid);
    final maxBucket = max(1, buckets.fold<int>(0, (m, b) => max(m, b.value)));
    final isOtherActive = !const {'today', 'yesterday', 'month'}.contains(_revPeriod);

    final itemCounts = <String, int>{};
    for (final o in valid) {
      for (final it in (o['items'] as List? ?? [])) {
        final nm = it['name']?.toString() ?? '';
        itemCounts[nm] = (itemCounts[nm] ?? 0) + (it['qty'] as num? ?? 1).toInt();
      }
    }
    final topItems = itemCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    return Column(
      children: [
        _buildChannelSwitcher(isDark),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final p in [('today', 'Hôm nay'), ('yesterday', 'Hôm qua'), ('month', 'Tháng này')])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(p.$2, style: TextStyle(fontWeight: FontWeight.w600, color: _revPeriod == p.$1 ? Colors.white : null)),
                      selected: _revPeriod == p.$1,
                      selectedColor: const Color(0xFFD97706),
                      onSelected: (_) async {
                        setState(() => _revPeriod = p.$1);
                        await _loadRangeOrders(p.$1, forRev: true);
                      },
                    ),
                  ),
                ChoiceChip(
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Khác', style: TextStyle(fontWeight: FontWeight.w600, color: isOtherActive ? Colors.white : null)),
                      const SizedBox(width: 2),
                      Icon(Icons.keyboard_arrow_down, size: 17, color: isOtherActive ? Colors.white : null),
                    ],
                  ),
                  selected: isOtherActive,
                  selectedColor: const Color(0xFFD97706),
                  onSelected: (_) => _openPeriodPickerSheet(),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              try {
                if (_revPeriod == 'today') {
                  final snap = await FirebaseFirestore.instance
                      .collection('orders')
                      .where('dayKey', isEqualTo: vnDayKey())
                      .get(const GetOptions(source: Source.server));
                  _handleOrdersDocs(snap.docs);
                } else {
                  await _loadRangeOrders(_revPeriod, customRange: _revCustomRange, forRev: true);
                }
              } catch (_) {}
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 100),
            children: [
              _bubblyGlassCard(
          isDark,
          radius: 20,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_channelFilter == 'grab' ? 'Thực nhận Grab ($validOrdersCnt đơn)' : 'Doanh thu ($validOrdersCnt đơn)',
                            style: const TextStyle(color: Color(0xFF9333EA), fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text(fmtVnd(total), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Color(0xFFD946EF))),
                        const SizedBox(height: 4),
                        Text(
                          _channelFilter == 'grab'
                              ? 'Tổng đơn: ${fmtVnd(grossSum)}${(taxCommSum > 0 || adFeeSum > 0 || grabDiscSum > 0) ? '\n${[if (taxCommSum > 0) 'Thuế & CK: -${fmtVnd(taxCommSum)}', if (adFeeSum > 0) 'QC: -${fmtVnd(adFeeSum)}', if (grabDiscSum > 0) 'Mã giảm: -${fmtVnd(grabDiscSum)}'].join(' · ')}' : ''}'
                              : 'Đã nhận: ${fmtVnd(paidSum)} · Còn nợ: ${fmtVnd(debtSum)}${_channelFilter == 'all' && (taxCommSum > 0 || adFeeSum > 0 || grabDiscSum > 0) ? '\n${[if (taxCommSum > 0) 'Thuế & CK: -${fmtVnd(taxCommSum)}', if (adFeeSum > 0) 'QC: -${fmtVnd(adFeeSum)}', if (grabDiscSum > 0) 'Mã giảm: -${fmtVnd(grabDiscSum)}'].join(' · ')}' : ''}',
                          style: TextStyle(fontSize: 12.5, color: isDark ? Colors.white60 : const Color(0xFF64748B), height: 1.4),
                        ),
                      ],
                    ),
                    Container(
                      width: 42,
                      height: 42,
                      decoration: const BoxDecoration(color: Color(0xFFA855F7), shape: BoxShape.circle),
                      child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 22),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (buckets.isNotEmpty) ...[
                  SizedBox(
                    height: 145,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final b in buckets)
                          Expanded(
                            child: Tooltip(
                              message: '${b.label}: ${fmtVnd(b.value)}',
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 3),
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: b.value <= 0
                                      ? const SizedBox(height: 2)
                                      : Container(
                                          height: max(12.0, (b.value / maxBucket) * 135.0),
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(8),
                                            gradient: const LinearGradient(
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                              colors: [Color(0xFFFBBF24), Color(0xFFD97706)],
                                            ),
                                          ),
                                        ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (final b in buckets)
                        Expanded(
                          child: SizedBox(
                            height: 18,
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  b.showLabel ? b.label : '',
                                  maxLines: 1,
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: isDark ? Colors.white60 : const Color(0xFF64748B)),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(width: 8, height: 8, decoration: const BoxDecoration(color: Color(0xFFD97706), shape: BoxShape.circle)),
                      const SizedBox(width: 6),
                      const Text('Doanh thu', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        _bubblyGlassCard(
          isDark,
          radius: 20,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Hàng hóa bán chạy', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                if (topItems.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Text('Chưa có món nào bán ra.', style: TextStyle(color: Colors.grey, fontSize: 14.5)),
                  )
                else
                  for (int i = 0; i < min(5, topItems.length); i++) ...[
                    if (i > 0) Divider(height: 1, thickness: 0.7, color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 28,
                            child: Text('${i + 1}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: isDark ? Colors.white60 : const Color(0xFF64748B))),
                          ),
                          Expanded(
                            child: Text(
                              topItems[i].key,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.3),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text('x${topItems[i].value}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ],
                if (topItems.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Center(
                    child: TextButton(
                      onPressed: _openTopItemsSheet,
                      child: const Text('Xem tất cả', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
            ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openTopItemsSheet() async {
    String period = _revPeriod;
    DateTimeRange? customRange = _revCustomRange;
    List<Map<String, dynamic>> sheetOrders = period == 'today'
        ? List<Map<String, dynamic>>.from(_orders)
        : List<Map<String, dynamic>>.from(_revRangeOrders);
    bool loading = false;

    String fmtIso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    String fmtShort(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

    Future<List<Map<String, dynamic>>> fetchRange(String p, DateTimeRange? r) async {
      final col = FirebaseFirestore.instance.collection('orders');
      QuerySnapshot<Map<String, dynamic>> snap;
      if (p == 'today') {
        snap = await col.where('dayKey', isEqualTo: vnDayKey(0)).get();
      } else if (p == 'yesterday') {
        snap = await col.where('dayKey', isEqualTo: vnDayKey(-1)).get();
      } else if (p == 'month') {
        final ym = vnDayKey(0).substring(0, 7);
        snap = await col.where('dayKey', isGreaterThanOrEqualTo: '$ym-01').get();
      } else if (p == 'prev_month') {
        final now = DateTime.now().toUtc().add(const Duration(hours: 7));
        final firstThis = DateTime(now.year, now.month, 1);
        final lastPrev = firstThis.subtract(const Duration(days: 1));
        final firstPrev = DateTime(lastPrev.year, lastPrev.month, 1);
        snap = await col
            .where('dayKey', isGreaterThanOrEqualTo: fmtIso(firstPrev))
            .where('dayKey', isLessThanOrEqualTo: fmtIso(lastPrev))
            .get();
      } else if (p == 'custom' && r != null) {
        snap = await col
            .where('dayKey', isGreaterThanOrEqualTo: fmtIso(r.start))
            .where('dayKey', isLessThanOrEqualTo: fmtIso(r.end))
            .get();
      } else {
        snap = await col.orderBy('createdAt', descending: true).limit(1000).get();
      }
      return snap.docs.map((d) => {'id': d.id, ...d.data()}).toList();
    }

    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final valid = sheetOrders.where((o) => o['status'] != 'cancelled').toList();
          final counts = <String, int>{};
          final revs = <String, int>{};
          for (final o in valid) {
            for (final it in (o['items'] as List? ?? [])) {
              final n = (it['name'] ?? '').toString();
              if (n.isEmpty) continue;
              final q = (it['qty'] as num?)?.toInt() ?? 1;
              final up = (it['unitPrice'] as num?)?.toInt() ?? 0;
              counts[n] = (counts[n] ?? 0) + q;
              revs[n] = (revs[n] ?? 0) + q * up;
            }
          }
          final ranked = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
          final totalQty = ranked.fold<int>(0, (s, e) => s + e.value);

          Future<void> selectPeriod(String p) async {
            if (p == 'custom') {
              final picked = await _pickKnoteDateRange(ctx, initial: customRange);
              if (picked == null) return;
              customRange = picked;
            }
            setS(() { period = p; loading = true; });
            try {
              final rows = await fetchRange(p, customRange);
              if (ctx.mounted) setS(() { sheetOrders = rows; loading = false; });
            } catch (_) {
              if (ctx.mounted) setS(() => loading = false);
            }
          }

          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.9,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 10, 8),
                  child: Row(
                    children: [
                      const Expanded(child: Text('Hàng hóa bán chạy', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
                      IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                    ],
                  ),
                ),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    children: [
                      for (final p in [
                        ('today', 'Hôm nay'),
                        ('yesterday', 'Hôm qua'),
                        ('month', 'Tháng này'),
                        ('prev_month', 'Tháng trước'),
                        ('all', 'Tất cả'),
                        ('custom', customRange != null && period == 'custom' ? '${fmtShort(customRange!.start)} - ${fmtShort(customRange!.end)}' : '📅 Tùy chỉnh'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(p.$2, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: period == p.$1 ? Colors.white : null)),
                            selected: period == p.$1,
                            selectedColor: const Color(0xFFD97706),
                            onSelected: (_) => selectPeriod(p.$1),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('${ranked.length} mặt hàng · $totalQty phần', style: TextStyle(fontSize: 13, color: isDark ? Colors.white60 : const Color(0xFF64748B))),
                      Text('${valid.length} đơn', style: TextStyle(fontSize: 13, color: isDark ? Colors.white60 : const Color(0xFF64748B))),
                    ],
                  ),
                ),
                Divider(height: 1, color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                Expanded(
                  child: loading
                      ? const Center(child: CircularProgressIndicator())
                      : ranked.isEmpty
                          ? const Center(child: Text('Chưa có món nào bán ra trong khoảng này.', style: TextStyle(color: Colors.grey)))
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
                              itemCount: ranked.length,
                              separatorBuilder: (_, __) => Divider(height: 1, thickness: 0.7, color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                              itemBuilder: (_, i) {
                                final e = ranked[i];
                                final rev = revs[e.key] ?? 0;
                                final hasPosData = _posCart.isNotEmpty ||
        _posShippingFee > 0 ||
        _posDiscount > 0 ||
        _posOrderNote.isNotEmpty ||
        _posCustCtrl.text.trim().isNotEmpty ||
        _posTableName.isNotEmpty ||
        _editingOrder != null;

    Widget buildResetOrderBtn({double vPad = 4}) {
      if (!hasPosData) return const SizedBox.shrink();
      return GestureDetector(
        onTap: _confirmResetPosOrder,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: vPad),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF7F1D1D).withOpacity(0.45) : const Color(0xFFFEE2E2),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: isDark ? const Color(0xFFF87171).withOpacity(0.55) : const Color(0xFFFCA5A5)),
          ),
          child: Text(
            '↺ Đơn mới',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626),
            ),
          ),
        ),
      );
    }

    return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 30,
                                        child: Text('${i + 1}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: isDark ? Colors.white60 : const Color(0xFF64748B))),
                                      ),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(e.key, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                                            if (rev > 0)
                                              Text(fmtVnd(rev), style: TextStyle(fontSize: 12.5, color: isDark ? Colors.white54 : const Color(0xFF64748B))),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Text('x${e.value}', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                                    ],
                                  ),
                                );
                              },
                            ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ==========================================
  // TAB 3: THỰC ĐƠN (GrabMerchant Style)
  // ==========================================
  Widget _buildDishThumb(String img, {double size = 44}) {
    Widget child;
    if (img.startsWith('data:image')) {
      try {
        final b64 = img.split(',').last;
        child = Image.memory(base64Decode(b64), width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Image.asset('assets/icon.png', width: size, height: size, fit: BoxFit.cover));
      } catch (_) {
        child = Image.asset('assets/icon.png', width: size, height: size, fit: BoxFit.cover);
      }
    } else if (img.startsWith('http')) {
      child = Image.network(img, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Image.asset('assets/icon.png', width: size, height: size, fit: BoxFit.cover));
    } else {
      child = Image.asset('assets/icon.png', width: size, height: size, fit: BoxFit.cover);
    }
    return ClipRRect(borderRadius: BorderRadius.circular(10), child: child);
  }

  Widget _buildMenuEditorTab(bool isDark) {
    final cats = _mergedCategories(includeHidden: true);
    final modGroups = _mergedModifiers(includeUnavailable: true);
    final q = _menuFilter.trim().toLowerCase();

    final hasPosData = _posCart.isNotEmpty ||
        _posShippingFee > 0 ||
        _posDiscount > 0 ||
        _posOrderNote.isNotEmpty ||
        _posCustCtrl.text.trim().isNotEmpty ||
        _posTableName.isNotEmpty ||
        _editingOrder != null;

    Widget buildResetOrderBtn({double vPad = 4}) {
      if (!hasPosData) return const SizedBox.shrink();
      return GestureDetector(
        onTap: _confirmResetPosOrder,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: vPad),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF7F1D1D).withOpacity(0.45) : const Color(0xFFFEE2E2),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: isDark ? const Color(0xFFF87171).withOpacity(0.55) : const Color(0xFFFCA5A5)),
          ),
          child: Text(
            '↺ Đơn mới',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 88),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: const Center(child: Text('Món')),
                  selected: _menuSubTab == 'items',
                  onSelected: (_) => setState(() => _menuSubTab = 'items'),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: ChoiceChip(
                  label: const Center(child: Text('Tuỳ chọn')),
                  selected: _menuSubTab == 'groups',
                  onSelected: (_) => setState(() => _menuSubTab = 'groups'),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: ChoiceChip(
                  label: const Center(child: Text('🎁 Quà')),
                  selected: _menuSubTab == 'gift',
                  onSelected: (_) => setState(() => _menuSubTab = 'gift'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_menuSubTab == 'items') ...[
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _menuSearchCtrl,
                    decoration: InputDecoration(
                      hintText: 'Tìm món cần sửa...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _menuFilter.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () => setState(() {
                                _menuFilter = '';
                                _menuSearchCtrl.clear();
                              }),
                            )
                          : null,
                      filled: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _menuFilter = v),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF00B14F)),
                  onPressed: () => _openDishEditDialog(null),
                  child: const Text('+ Thêm'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 12),
                children: [
                  for (final cat in cats)
                    Builder(builder: (_) {
                      final catItems = cat.items.where((i) => q.isEmpty || i.name.toLowerCase().contains(q)).toList();
                      if (q.isNotEmpty && catItems.isEmpty) return const SizedBox.shrink();
                      final isOpen = q.isNotEmpty || _openCats.contains(cat.id);
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          children: [
                            ListTile(
                              title: Text('${cat.name} (${catItems.length} món)', style: const TextStyle(fontWeight: FontWeight.bold)),
                              trailing: Icon(isOpen ? Icons.expand_less : Icons.expand_more),
                              onTap: () => setState(() {
                                if (_openCats.contains(cat.id)) _openCats.remove(cat.id);
                                else _openCats.add(cat.id);
                              }),
                            ),
                            if (isOpen)
                              for (int di = 0; di < catItems.length; di++) ...[
                                Divider(
                                  height: 1,
                                  thickness: 0.7,
                                  indent: 16,
                                  endIndent: 16,
                                  color: isDark ? Colors.white.withOpacity(0.16) : Colors.black.withOpacity(0.14),
                                ),
                                ListTile(
                                  leading: _buildDishThumb(catItems[di].image, size: 44),
                                  title: Text(catItems[di].name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                                  subtitle: Text('${fmtVnd(catItems[di].price)} · ${catItems[di].modifierIds.length} nhóm topping', style: const TextStyle(fontSize: 12)),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Switch(
                                        value: catItems[di].available,
                                        onChanged: (val) => FirebaseFirestore.instance.collection('menu_items').doc(catItems[di].id).set({'available': val}, SetOptions(merge: true)),
                                      ),
                                      TextButton(onPressed: () => _openDishEditDialog(catItems[di], defaultCatId: cat.id), child: const Text('Sửa')),
                                    ],
                                  ),
                                ),
                              ],
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ] else if (_menuSubTab == 'groups') ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(child: Text('Chạm để xem hoặc bấm Sửa nhóm', style: TextStyle(fontSize: 12.5, color: Colors.grey, fontWeight: FontWeight.w600))),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF00B14F), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  onPressed: () => _openModGroupEditDialog(null),
                  icon: const Icon(Icons.add, size: 17),
                  label: const Text('Thêm nhóm'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 12),
                children: [
                  for (final entry in modGroups.entries)
                    Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () => setState(() {
                              if (_openModGroups.contains(entry.key)) _openModGroups.remove(entry.key);
                              else _openModGroups.add(entry.key);
                            }),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(entry.value.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                                        const SizedBox(height: 5),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: entry.value.required ? const Color(0xFFFEE2E2) : const Color(0xFFDCFCE7),
                                                borderRadius: BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                entry.value.required ? 'Bắt buộc' : 'Tuỳ chọn',
                                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: entry.value.required ? const Color(0xFFB91C1C) : const Color(0xFF15803D)),
                                              ),
                                            ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                              decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(999)),
                                              child: Text('${entry.value.options.length} món · Tối đa ${entry.value.maxSelect}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF1D4ED8))),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  FilledButton.tonal(
                                    style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                                    onPressed: () => _openModGroupEditDialog(entry.key, existing: entry.value),
                                    child: const Text('Sửa', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(_openModGroups.contains(entry.key) ? Icons.expand_less : Icons.expand_more, color: Colors.grey),
                                ],
                              ),
                            ),
                          ),
                          if (_openModGroups.contains(entry.key)) ...[
                            const Divider(height: 1),
                            for (final opt in entry.value.options)
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(color: opt.available ? const Color(0xFF00B14F) : Colors.grey, shape: BoxShape.circle),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        opt.name,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13.5,
                                          decoration: opt.available ? null : TextDecoration.lineThrough,
                                          color: opt.available ? null : Colors.grey,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        opt.price > 0 ? '+${fmtVnd(opt.price)}' : 'Miễn phí',
                                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: opt.price > 0 ? const Color(0xFF00B14F) : Colors.grey),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ] else if (_menuSubTab == 'gift') ...[
            Expanded(
              child: SingleChildScrollView(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('🎁 Setup tặng quà theo hóa đơn', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Bật chương trình tặng quà'),
                          value: _shopGift['enabled'] == true,
                          onChanged: (v) {
                            setState(() => _shopGift['enabled'] = v);
                            FirebaseFirestore.instance.collection('menu_config').doc('gift').set({'enabled': v}, SetOptions(merge: true));
                          },
                        ),
                        TextField(controller: _giftMinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Đơn từ (VNĐ)', border: OutlineInputBorder(), isDense: true)),
                        const SizedBox(height: 10),
                        TextField(controller: _giftNameCtrl, decoration: const InputDecoration(labelText: 'Quà tặng kèm', border: OutlineInputBorder(), isDense: true)),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () {
                              FirebaseFirestore.instance.collection('menu_config').doc('gift').set({
                                'enabled': _shopGift['enabled'] == true,
                                'minAmount': int.tryParse(_giftMinCtrl.text.trim()) ?? 100000,
                                'giftName': _giftNameCtrl.text.trim().isEmpty ? '1 móc khóa HUHI' : _giftNameCtrl.text.trim(),
                              }, SetOptions(merge: true));
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã lưu setup quà tặng!')));
                            },
                            child: const Text('Lưu setup quà'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openDishEditDialog(MenuItemData? item, {String? defaultCatId}) async {
    final nameCtrl = TextEditingController(text: item?.name ?? '');
    final priceCtrl = TextEditingController(text: item != null ? '${item.price}' : '');
    final descCtrl = TextEditingController(text: item?.description ?? '');
    String imgData = item?.image ?? '';
    final imgUrlCtrl = TextEditingController(text: imgData.startsWith('data:') ? '' : imgData);
    String catId = defaultCatId ?? kBaseCategories.first.id;
    final mods = Set<String>.from(item?.modifierIds ?? []);
    final allGroups = _mergedModifiers();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final hasPosData = _posCart.isNotEmpty ||
        _posShippingFee > 0 ||
        _posDiscount > 0 ||
        _posOrderNote.isNotEmpty ||
        _posCustCtrl.text.trim().isNotEmpty ||
        _posTableName.isNotEmpty ||
        _editingOrder != null;

    Widget buildResetOrderBtn({double vPad = 4}) {
      if (!hasPosData) return const SizedBox.shrink();
      return GestureDetector(
        onTap: _confirmResetPosOrder,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: vPad),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF7F1D1D).withOpacity(0.45) : const Color(0xFFFEE2E2),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: isDark ? const Color(0xFFF87171).withOpacity(0.55) : const Color(0xFFFCA5A5)),
          ),
          child: Text(
            '↺ Đơn mới',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626),
            ),
          ),
        ),
      );
    }

    return Padding(
            padding: EdgeInsets.fromLTRB(16, 10, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.88),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(99))),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: Text(item == null ? 'Thêm món mới' : 'Chỉnh sửa món', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
                      IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                            ),
                            child: Row(
                              children: [
                                _buildDishThumb(imgData, size: 74),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    children: [
                                      SizedBox(
                                        width: double.infinity,
                                        child: FilledButton.tonalIcon(
                                          onPressed: () async {
                                            final picked = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 640, maxHeight: 640, imageQuality: 75);
                                            if (picked == null) return;
                                            final bytes = await picked.readAsBytes();
                                            setD(() {
                                              imgData = 'data:image/jpeg;base64,${base64Encode(bytes)}';
                                              imgUrlCtrl.clear();
                                            });
                                          },
                                          icon: const Icon(Icons.photo_library_outlined, size: 17),
                                          label: const Text('Chọn ảnh từ máy', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      TextField(
                                        controller: imgUrlCtrl,
                                        decoration: const InputDecoration(hintText: 'Hoặc dán link ảnh...'),
                                        onChanged: (v) => setD(() => imgData = v.trim()),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            value: catId,
                            decoration: const InputDecoration(labelText: 'Danh mục'),
                            items: [for (final c in kBaseCategories) DropdownMenuItem(value: c.id, child: Text(c.name))],
                            onChanged: (v) { if (v != null) setD(() => catId = v); },
                          ),
                          const SizedBox(height: 10),
                          TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Tên món')),
                          const SizedBox(height: 10),
                          TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Giá bán (VNĐ)')),
                          const SizedBox(height: 10),
                          TextField(controller: descCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Mô tả món (không bắt buộc)')),
                          const SizedBox(height: 14),
                          const Text('Gắn nhóm tuỳ chọn / Topping', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                          const SizedBox(height: 6),
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                            ),
                            child: Column(
                              children: [
                                for (final g in allGroups.entries)
                                  CheckboxListTile(
                                    dense: true,
                                    activeColor: const Color(0xFF00B14F),
                                    title: Text(g.value.name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                                    value: mods.contains(g.key),
                                    onChanged: (v) => setD(() { if (v == true) mods.add(g.key); else mods.remove(g.key); }),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (item != null) ...[
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFDC2626),
                            side: const BorderSide(color: Color(0xFFFCA5A5)),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: ctx,
                              builder: (c2) => AlertDialog(
                                title: const Text('Xóa món?'),
                                content: Text('Xóa "${item.name}" khỏi thực đơn?'),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(c2, false), child: const Text('Hủy')),
                                  FilledButton(style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)), onPressed: () => Navigator.pop(c2, true), child: const Text('Xóa')),
                                ],
                              ),
                            );
                            if (ok != true) return;
                            if (item.isCustom) {
                              await FirebaseFirestore.instance.collection('menu_items').doc(item.id).delete();
                            } else {
                              await FirebaseFirestore.instance.collection('menu_items').doc(item.id).set({'deleted': true, 'available': false}, SetOptions(merge: true));
                            }
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text('Xóa', style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF00B14F),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: () async {
                            final n = nameCtrl.text.trim();
                            final p = int.tryParse(priceCtrl.text.trim()) ?? 0;
                            if (n.isEmpty || p <= 0) return;
                            final id = item?.id ?? 'custom-${DateTime.now().millisecondsSinceEpoch}';
                            await FirebaseFirestore.instance.collection('menu_items').doc(id).set({
                              'id': id,
                              'name': n,
                              'price': p,
                              'categoryId': catId,
                              'description': descCtrl.text.trim(),
                              if (imgData.isNotEmpty) 'image': imgData,
                              'modifierIds': mods.toList(),
                              'available': item?.available ?? true,
                              if (item == null || item.isCustom) 'isCustom': true,
                            }, SetOptions(merge: true));
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                          child: const Text('Lưu món', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openModGroupEditDialog(String? gid, {ModifierGroup? existing}) async {
    final isNew = gid == null;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    bool req = existing?.required ?? false;
    final maxCtrl = TextEditingController(text: '${existing?.maxSelect ?? 10}');
    final opts = (existing?.options ?? [])
        .map((o) => <String, dynamic>{'name': o.name, 'price': o.price, 'available': o.available})
        .toList();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final borderCol = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
          final boxBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
          final hasPosData = _posCart.isNotEmpty ||
        _posShippingFee > 0 ||
        _posDiscount > 0 ||
        _posOrderNote.isNotEmpty ||
        _posCustCtrl.text.trim().isNotEmpty ||
        _posTableName.isNotEmpty ||
        _editingOrder != null;

    Widget buildResetOrderBtn({double vPad = 4}) {
      if (!hasPosData) return const SizedBox.shrink();
      return GestureDetector(
        onTap: _confirmResetPosOrder,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: vPad),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF7F1D1D).withOpacity(0.45) : const Color(0xFFFEE2E2),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: isDark ? const Color(0xFFF87171).withOpacity(0.55) : const Color(0xFFFCA5A5)),
          ),
          child: Text(
            '↺ Đơn mới',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626),
            ),
          ),
        ),
      );
    }

    return Padding(
            padding: EdgeInsets.fromLTRB(16, 10, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.88),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(99))),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: Text(isNew ? 'Thêm nhóm tuỳ chọn' : 'Tuỳ chọn nhóm', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
                      IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: boxBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: borderCol)),
                            child: Column(
                              children: [
                                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Tên nhóm (VD: Topping, Sốt chấm...)')),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: SwitchListTile(
                                        contentPadding: EdgeInsets.zero,
                                        dense: true,
                                        activeColor: const Color(0xFF00B14F),
                                        title: const Text('Bắt buộc chọn', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                                        value: req,
                                        onChanged: (v) => setD(() => req = v),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    SizedBox(
                                      width: 96,
                                      child: TextField(controller: maxCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Tối đa')),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Các lựa chọn (${opts.length})', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                              FilledButton.tonalIcon(
                                onPressed: () => setD(() => opts.add({'name': '', 'price': 0, 'available': true})),
                                icon: const Icon(Icons.add, size: 17),
                                label: const Text('Thêm lựa chọn', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          for (int i = 0; i < opts.length; i++)
                            Container(
                              key: ValueKey('opt_${i}_${opts.length}'),
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(color: boxBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: borderCol)),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextFormField(
                                          initialValue: opts[i]['name']?.toString() ?? '',
                                          decoration: const InputDecoration(labelText: 'Tên lựa chọn'),
                                          onChanged: (v) => opts[i]['name'] = v,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 20),
                                        onPressed: () => setD(() => opts.removeAt(i)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextFormField(
                                          initialValue: '${opts[i]['price'] ?? 0}',
                                          keyboardType: TextInputType.number,
                                          decoration: const InputDecoration(labelText: 'Giá thêm (VNĐ)'),
                                          onChanged: (v) => opts[i]['price'] = int.tryParse(v.trim()) ?? 0,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Text(opts[i]['available'] != false ? 'Đang bán' : 'Tạm hết', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: opts[i]['available'] != false ? const Color(0xFF00B14F) : Colors.grey)),
                                      Switch(
                                        activeColor: const Color(0xFF00B14F),
                                        value: opts[i]['available'] != false,
                                        onChanged: (v) => setD(() => opts[i]['available'] = v),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (!isNew) ...[
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFDC2626),
                            side: const BorderSide(color: Color(0xFFFCA5A5)),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: () async {
                            await FirebaseFirestore.instance.collection('menu_modifiers').doc(gid).set({'deleted': true}, SetOptions(merge: true));
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text('Xóa', style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF00B14F),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: () async {
                            final n = nameCtrl.text.trim();
                            if (n.isEmpty) return;
                            final id = gid ?? 'grp-${DateTime.now().millisecondsSinceEpoch}';
                            final cleanOpts = opts
                                .where((o) => (o['name']?.toString().trim() ?? '').isNotEmpty)
                                .map((o) => {'name': o['name'].toString().trim(), 'price': (o['price'] as num? ?? 0).toInt(), 'available': o['available'] != false})
                                .toList();
                            await FirebaseFirestore.instance.collection('menu_modifiers').doc(id).set({
                              'id': id,
                              'name': n,
                              'required': req,
                              'minSelect': req ? 1 : 0,
                              'maxSelect': max(1, int.tryParse(maxCtrl.text.trim()) ?? 1),
                              'allowQuantity': existing?.allowQuantity ?? false,
                              'options': cleanOpts,
                              'deleted': false,
                            }, SetOptions(merge: true));
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                          child: const Text('Lưu nhóm', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _pickShopTime(String key, String currentVal) async {
    final parts = currentVal.split(':');
    final initH = int.tryParse(parts.isNotEmpty ? parts[0] : '17') ?? 17;
    final initM = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
    DateTime picked = DateTime(2026, 1, 1, initH.clamp(0, 23), initM.clamp(0, 59));

    await showCupertinoModalPopup(
      context: context,
      builder: (ctx) => Container(
        height: 260,
        color: Theme.of(ctx).cardColor,
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
                Text(key == 'openTime' ? 'Giờ mở cửa' : 'Giờ đóng cửa', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                TextButton(
                  onPressed: () {
                    final formatted = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
                    setState(() => _shopHours[key] = formatted);
                    Navigator.pop(ctx);
                  },
                  child: const Text('Chọn', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            Expanded(
              child: CupertinoDatePicker(
                mode: CupertinoDatePickerMode.time,
                use24hFormat: true,
                initialDateTime: picked,
                onDateTimeChanged: (dt) => picked = dt,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // TAB 4: NHIỀU HƠN (Knote More)
  // ==========================================
  Widget _buildMoreTab(bool isDark) {
    final openTimeStr = _shopHours['openTime']?.toString() ?? '17:00';
    final closeTimeStr = _shopHours['closeTime']?.toString() ?? '22:00';
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 100),
      children: [
        Container(
          decoration: _bubblyDecoration(isDark, radius: 20),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.asset('assets/icon.png', width: 58, height: 58)),
                const SizedBox(height: 8),
                const Text('Hủ Hỉ · Đậu Hủ Trứng Bắc Thảo', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                Text(
                  widget.staffUsername != null ? 'Nhân viên: @${widget.staffUsername}' : (widget.user.email ?? ''),
                  style: const TextStyle(color: Colors.grey, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('🔔 Chuông báo & đọc tiền (tổng)'),
                value: _soundOn,
                onChanged: (v) => setState(() => _soundOn = v),
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('🛎️ Thông báo đơn hàng'),
                subtitle: const Text('Chuông & thông báo khi có đơn mới, sửa đơn, hủy đơn', style: TextStyle(fontSize: 12)),
                value: _orderNotifOn,
                onChanged: _setOrderNotif,
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('💰 Thông báo chuyển tiền'),
                subtitle: const Text('Popup 5s, ting ting & đọc số tiền khi có chuyển khoản', style: TextStyle(fontSize: 12)),
                value: _bankNotifOn,
                onChanged: _setBankNotif,
              ),
              if (defaultTargetPlatform == TargetPlatform.android) ...[
                const Divider(height: 1),
                ListTile(
                  title: const Text('🔋 Cho phép chạy ngầm & Tự khởi động'),
                  subtitle: const Text('Tắt tiết kiệm pin để nhận đơn khi ẩn app / trên màn hình xe', style: TextStyle(fontSize: 12)),
                  trailing: FilledButton.tonal(
                    onPressed: () async {
                      bool opened = false;
                      try {
                        opened = await const MethodChannel('com.huhi.bep/background').invokeMethod<bool>('requestIgnoreBattery') ?? false;
                      } catch (_) {}
                      if (!opened && context.mounted) {
                        showDialog(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Bật chạy ngầm trên xe BYD'),
                            content: const Text(
                              'Hệ thống IVI của xe BYD khóa mở cài đặt trực tiếp từ app. Bạn bật thủ công 1 lần theo đúng 2 bước sau:\n\n'
                              '1. Vào Cài đặt xe → Hệ thống (Chung) → Ứng dụng → Tắt tự khởi động.\n'
                              '2. Tìm "HUHI POS" và GẠT TẮT (màu xám) — trên xe BYD, tắt "Tắt tự khởi động" nghĩa là CHO PHÉP app chạy ngầm & tự khởi động.\n\n'
                              'App đã có sẵn dịch vụ chạy ngầm (Foreground Service) hoạt động liên tục.',
                            ),
                            actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Đã hiểu'))],
                          ),
                        );
                      }
                    },
                    child: const Text('Hướng dẫn'),
                  ),
                ),
              ],
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('🎨 Giao diện hiển thị', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    ValueListenableBuilder<ThemeMode>(
                      valueListenable: kThemeMode,
                      builder: (_, mode, __) => Row(
                        children: [
                          for (final t in [(ThemeMode.light, '☀️ Sáng'), (ThemeMode.dark, '🌙 Tối'), (ThemeMode.system, '📱 Theo máy')])
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 3),
                                child: ChoiceChip(
                                  label: Center(child: Text(t.$2, style: const TextStyle(fontSize: 12))),
                                  selected: mode == t.$1,
                                  onSelected: (_) async {
                                    kThemeMode.value = t.$1;
                                    try {
                                      final prefs = await SharedPreferences.getInstance();
                                      final val = t.$1 == ThemeMode.light ? 'light' : (t.$1 == ThemeMode.dark ? 'dark' : 'system');
                                      await prefs.setString('huhi_theme_mode', val);
                                    } catch (_) {}
                                  },
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    ValueListenableBuilder<double>(
                      valueListenable: kGlassOpacity,
                      builder: (_, alpha, __) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('🫧 Độ đục Liquid Glass thanh công cụ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                              Text('${(alpha * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFD97706))),
                            ],
                          ),
                          Slider(
                            value: alpha.clamp(0.01, 0.45),
                            min: 0.01,
                            max: 0.45,
                            divisions: 44,
                            onChanged: (v) => kGlassOpacity.value = v,
                            onChangeEnd: (v) async {
                              try {
                                final prefs = await SharedPreferences.getInstance();
                                await prefs.setDouble('huhi_glass_opacity', v);
                              } catch (_) {}
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    ValueListenableBuilder<double>(
                      valueListenable: kPopupGlassOpacity,
                      builder: (_, pAlpha, __) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('🪟 Độ đục Popup & Bảng chọn', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                              Text('${(pAlpha * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFD97706))),
                            ],
                          ),
                          Slider(
                            value: pAlpha.clamp(0.30, 0.70),
                            min: 0.30,
                            max: 0.70,
                            divisions: 40,
                            onChanged: (v) => kPopupGlassOpacity.value = v,
                            onChangeEnd: (v) async {
                              try {
                                final prefs = await SharedPreferences.getInstance();
                                await prefs.setDouble('huhi_popup_glass_opacity', v);
                              } catch (_) {}
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('⏰ Giờ mở cửa đặt món (Web Order)', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => _pickShopTime('openTime', openTimeStr),
                            child: InputDecorator(
                              decoration: const InputDecoration(labelText: 'Mở cửa', isDense: true, border: OutlineInputBorder()),
                              child: Text(openTimeStr, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            ),
                          ),
                        ),
                        const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('→')),
                        Expanded(
                          child: InkWell(
                            onTap: () => _pickShopTime('closeTime', closeTimeStr),
                            child: InputDecorator(
                              decoration: const InputDecoration(labelText: 'Đóng cửa', isDense: true, border: OutlineInputBorder()),
                              child: Text(closeTimeStr, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: () {
                            FirebaseFirestore.instance.collection('menu_config').doc('hours').set({
                              'openTime': openTimeStr,
                              'closeTime': closeTimeStr,
                              'enabled': _shopHours['enabled'] == true,
                            }, SetOptions(merge: true));
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã lưu giờ mở cửa!')));
                          },
                          child: const Text('Lưu'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: ListTile(
            leading: const Icon(Icons.print_rounded, color: Color(0xFFD97706)),
            title: const Text('🖨️ Máy in Bill & Tem dán ly', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            subtitle: Text(
              'Bill: ${HuhiPrinterService.instance.bill.isConfigured ? (HuhiPrinterService.instance.bill.connType == 'lan' ? HuhiPrinterService.instance.bill.lanIp : HuhiPrinterService.instance.bill.btName) : 'Chưa bật'} · '
              'Tem: ${HuhiPrinterService.instance.label.isConfigured ? (HuhiPrinterService.instance.label.connType == 'lan' ? HuhiPrinterService.instance.label.lanIp : HuhiPrinterService.instance.label.btName) : 'Chưa bật'}',
              style: const TextStyle(fontSize: 12),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: _openPrinterSettingsSheet,
          ),
        ),
        const SizedBox(height: 10),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: ListTile(
            leading: const Icon(Icons.edit_document, color: Color(0xFFD97706)),
            title: const Text('📝 Chỉnh sửa mẫu in đơn', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            subtitle: Text(
              '${HuhiPrinterService.instance.template.shopName} · Cỡ chữ ${HuhiPrinterService.instance.template.fontScale.toUpperCase()}',
              style: const TextStyle(fontSize: 12),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: _openReceiptTemplateSheet,
          ),
        ),
        if (_isAdmin) ...[
          const SizedBox(height: 10),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: ListTile(
              leading: const Icon(Icons.auto_awesome_rounded, color: Color(0xFFD97706)),
              title: const Text('AI phân loại Tên khách / Ghi chú', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              subtitle: Text(
                _geminiApiKey.isEmpty ? 'Chưa gắn Gemini API Key (đang dùng lọc thông minh trên máy)' : 'Đã gắn Gemini API Key',
                style: const TextStyle(fontSize: 12),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final ctrl = TextEditingController(text: _geminiApiKey);
                final saved = await showDialog<String>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Gemini API Key', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    content: TextField(
                      controller: ctrl,
                      decoration: const InputDecoration(
                        hintText: 'AIza... (để trống nếu dùng lọc trên máy)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Lưu')),
                    ],
                  ),
                );
                if (saved == null) return;
                try {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setString('huhi_gemini_key', saved);
                } catch (_) {}
                if (mounted) setState(() => _geminiApiKey = saved);
              },
            ),
          ),
        ],
        if (_isAdmin) ...[
          const SizedBox(height: 10),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(child: Text('🪑 Quản lý bàn & In QR tại bàn', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                      FilledButton.tonalIcon(
                        onPressed: _openAddTableDialog,
                        icon: const Icon(Icons.add, size: 17),
                        label: const Text('Thêm bàn'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFF59E0B)),
                    ),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('🌐 Order Online (Cố định)', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: Color(0xFF1D4ED8))),
                              Text('https://huhi-pos.web.app/', style: TextStyle(fontSize: 11, color: Color(0xFF475569))),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Xem / In QR Online',
                          icon: const Icon(Icons.qr_code_2_rounded, color: Color(0xFFD97706)),
                          onPressed: _showOnlineQrDialog,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_shopTables.isEmpty)
                    const Text('Chưa có bàn nào. Bấm "Thêm bàn" để tạo mã QR dán bàn.', style: TextStyle(fontSize: 12.5, color: Colors.grey))
                  else
                    for (final t in _shopTables)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text('#$t', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Color(0xFFF59E0B))),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Xem / In QR',
                              icon: const Icon(Icons.qr_code_2_rounded, color: Color(0xFFD97706)),
                              onPressed: () => _showTableQrDialog(t),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 20),
                              onPressed: () async {
                                final next = _shopTables.where((x) => x != t).toList();
                                await FirebaseFirestore.instance.collection('menu_config').doc('tables').set({'tables': next}, SetOptions(merge: true));
                              },
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
        if (_isAdmin) ...[
          const SizedBox(height: 10),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(child: Text('👥 Quản lý nhân viên (Username / MK)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                      FilledButton.tonalIcon(
                        onPressed: _openAddStaffDialog,
                        icon: const Icon(Icons.person_add_alt_1, size: 17),
                        label: const Text('Thêm'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (_staffAccounts.isEmpty)
                    const Text('Chưa có tài khoản nhân viên nào.', style: TextStyle(color: Colors.grey, fontSize: 12.5))
                  else
                    for (final st in _staffAccounts)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(st['displayName']?.toString() ?? st['username']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('@${st['username']} · ${st['active'] != false ? 'Đang hoạt động' : 'Đã khóa'}', style: const TextStyle(fontSize: 12)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Switch(
                              value: st['active'] != false,
                              onChanged: (v) => FirebaseFirestore.instance.collection('staff_accounts').doc(st['id']).update({'active': v}),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 20),
                              onPressed: () => FirebaseFirestore.instance.collection('staff_accounts').doc(st['id']).delete(),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        FilledButton.tonal(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFEE2E2), foregroundColor: const Color(0xFFB91C1C), padding: const EdgeInsets.symmetric(vertical: 14)),
          onPressed: () async {
            if (widget.user.isAnonymous) {
              await FirebaseFirestore.instance.collection('staff_sessions').doc(widget.user.uid).delete().catchError((_) {});
            }
            await FirebaseAuth.instance.signOut();
          },
          child: const Text('Đăng xuất', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  Future<void> _openAddTableDialog() async {
    final ctrl = TextEditingController(text: 'Bàn ${_shopTables.length + 1}');
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Thêm bàn mới', style: TextStyle(fontWeight: FontWeight.w900)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Tên bàn (VD: Bàn 1, Bàn VIP...)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          FilledButton(
            onPressed: () async {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              if (!_shopTables.contains(name)) {
                final next = [..._shopTables, name];
                await FirebaseFirestore.instance.collection('menu_config').doc('tables').set({'tables': next}, SetOptions(merge: true));
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  void _showOnlineQrDialog() {
    const url = 'https://huhi-pos.web.app/';
    final qrUrl = 'https://api.qrserver.com/v1/create-qr-code/?size=420x420&data=${Uri.encodeComponent(url)}';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        contentPadding: const EdgeInsets.all(20),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('HUHI BẾP · ĐẶT MÓN ONLINE', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.grey)),
            const SizedBox(height: 4),
            const Text('🌐 ORDER ONLINE', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFFD97706))),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFD97706), width: 2),
              ),
              child: Image.network(qrUrl, width: 220, height: 220),
            ),
            const SizedBox(height: 10),
            const SelectableText(url, style: TextStyle(fontSize: 11.5, color: Colors.grey), textAlign: TextAlign.center),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Đóng')),
        ],
      ),
    );
  }

  void _showTableQrDialog(String tableName) {
    final url = 'https://huhi-pos.web.app/?ban=${Uri.encodeComponent(tableName)}';
    final qrUrl = 'https://api.qrserver.com/v1/create-qr-code/?size=420x420&data=${Uri.encodeComponent(url)}';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        contentPadding: const EdgeInsets.all(20),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('HUHI BẾP · QUÉT MÃ ĐẶT MÓN', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.grey)),
            const SizedBox(height: 4),
            Text('#$tableName', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Color(0xFFF59E0B))),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFF59E0B), width: 2),
              ),
              child: Image.network(qrUrl, width: 220, height: 220),
            ),
            const SizedBox(height: 10),
            SelectableText(url, style: const TextStyle(fontSize: 11, color: Colors.grey), textAlign: TextAlign.center),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Đóng')),
        ],
      ),
    );
  }

  Future<void> _openAddStaffDialog() async {
    final nameCtrl = TextEditingController();
    final userCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    String? err;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Thêm tài khoản nhân viên'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Tên hiển thị (VD: Bếp 1)')),
              const SizedBox(height: 8),
              TextField(controller: userCtrl, decoration: const InputDecoration(labelText: 'Tên đăng nhập (VD: bep1)')),
              const SizedBox(height: 8),
              TextField(controller: passCtrl, decoration: const InputDecoration(labelText: 'Mật khẩu (>= 3 ký tự)')),
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(err!, style: const TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
            FilledButton(
              onPressed: () async {
                final dn = nameCtrl.text.trim();
                final un = userCtrl.text.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9._-]'), '');
                final pw = passCtrl.text;
                if (un.length < 2 || pw.length < 3) {
                  setD(() => err = 'Username >= 2 ký tự (không dấu) và mật khẩu >= 3 ký tự.');
                  return;
                }
                await FirebaseFirestore.instance.collection('staff_accounts').doc(un).set({
                  'username': un,
                  'displayName': dn.isEmpty ? un : dn,
                  'passHash': hashStaffPass(un, pw),
                  'active': true,
                  'createdAt': FieldValue.serverTimestamp(),
                });
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderReceiptPage extends StatefulWidget {
  final Map<String, dynamic> order;
  final void Function(int total, String code) onShowQr;
  final void Function(int total) onPlayMoney;

  const _OrderReceiptPage({
    required this.order,
    required this.onShowQr,
    required this.onPlayMoney,
  });

  @override
  State<_OrderReceiptPage> createState() => _OrderReceiptPageState();
}

class _OrderReceiptPageState extends State<_OrderReceiptPage> {
  static const _channel = MethodChannel('com.huhi.bep/receipt');
  final GlobalKey _receiptKey = GlobalKey();
  final ScrollController _scrollCtrl = ScrollController();
  bool _capturing = false;

  @override
  void initState() {
    super.initState();
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onScreenshot' && mounted) {
        final isOverflow = _scrollCtrl.hasClients && _scrollCtrl.position.maxScrollExtent > 4;
        if (isOverflow) {
          await _captureAndShareReceipt(share: false);
        }
      }
    });
  }

  @override
  void dispose() {
    _channel.setMethodCallHandler(null);
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _captureAndShareReceipt({bool share = false}) async {
    if (_capturing) return;
    _capturing = true;
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary = _receiptKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 2.5);
      final byteData = await image.toByteData(format: ImageByteFormat.png);
      if (byteData == null) return;
      final pngBytes = byteData.buffer.asUint8List();
      await _channel.invokeMethod('saveAndSharePng', {'bytes': pngBytes, 'share': share});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã lưu ảnh full hóa đơn vào Photos!'), duration: Duration(seconds: 2)),
        );
      }
    } catch (_) {
    } finally {
      _capturing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final items = (o['items'] as List? ?? []);
    final subTotal = items.fold<int>(0, (s, it) => s + ((it['unitPrice'] as num? ?? 0) * (it['qty'] as num? ?? 1)).toInt());
    final shipFee = (o['shippingFee'] as num? ?? 0).toInt();
    final disc = (o['discount'] as num? ?? 0).toInt();
    final total = (o['totalAmount'] as num? ?? 0).toInt();
    final isPaid = o['paymentStatus'] == 'paid';
    final code = o['orderCode']?.toString() ?? '';
    final isDarkPage = Theme.of(context).brightness == Brightness.dark;
    final subColor = isDarkPage ? Colors.white54 : const Color(0xFF64748B);

    return Scaffold(
      backgroundColor: isDarkPage ? const Color(0xFF040B14) : const Color(0xFFFFFBEB),
      appBar: AppBar(
        title: Text('Hóa đơn #$code', style: const TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Chụp & gửi full bill',
            onPressed: () => _captureAndShareReceipt(share: true),
            icon: const Icon(Icons.ios_share_rounded),
          ),
        ],
      ),
      body: SingleChildScrollView(
        controller: _scrollCtrl,
        child: RepaintBoundary(
          key: _receiptKey,
          child: Container(
            color: isDarkPage ? const Color(0xFF040B14) : const Color(0xFFFFFBEB),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            child: Card(
            elevation: 14,
            shadowColor: Colors.black.withOpacity(isDarkPage ? 0.72 : 0.28),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide.none),
            color: isDarkPage ? const Color(0xFF111827) : Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if ((o['tableName'] ?? '').toString().trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('#${o['tableName']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFFF59E0B))),
                    ),
                  Text('#$code · ${o['customerName'] ?? 'Khách lẻ'}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  Builder(
                    builder: (_) {
                      final custRaw = (o['customerName'] ?? '').toString();
                      final m = RegExp(r'\((\d{8,15})\)').firstMatch(custRaw);
                      final phoneStr = ((o['phone'] ?? '').toString().trim().isNotEmpty)
                          ? o['phone'].toString().trim()
                          : (m?.group(1) ?? '');
                      if (phoneStr.isEmpty) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () => launchUrl(Uri.parse('tel:$phoneStr')),
                          onLongPress: () {
                            Clipboard.setData(ClipboardData(text: phoneStr));
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Đã sao chép SĐT: $phoneStr')));
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0D9488).withOpacity(0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text('📞 $phoneStr (chạm gọi · giữ copy)', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF0D9488))),
                          ),
                        ),
                      );
                    },
                  ),
                  if ((o['dayKey'] ?? '').toString().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Builder(
                        builder: (_) {
                          final rawDay = o['dayKey'].toString();
                          final p = rawDay.split('-');
                          final fmtDay = p.length == 3 ? '${p[2]}-${p[1]}-${p[0]}' : rawDay;
                          return Text('Ngày: $fmtDay', style: TextStyle(fontSize: 12, color: subColor));
                        },
                      ),
                    ),
                  if ((o['note'] ?? '').toString().trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('📝 ${o['note']}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFFD97706))),
                    ),
                  if ((o['address'] ?? '').toString().trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          final raw = o['address'].toString().trim();
                          final m = RegExp(r'^(-?\d+\.\d+)\s*,\s*(-?\d+\.\d+)').firstMatch(raw);
                          final q = m != null ? '${m.group(1)},${m.group(2)}' : raw;
                          launchUrl(
                            Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(q)}'),
                            mode: LaunchMode.externalApplication,
                          );
                        },
                        onLongPress: () {
                          final addr = o['address'].toString().trim();
                          Clipboard.setData(ClipboardData(text: addr));
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Đã sao chép địa chỉ: $addr')));
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B).withOpacity(0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '📍 ${o['address'].toString().trim()} (chạm mở Map · giữ copy)',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFFB45309)),
                          ),
                        ),
                      ),
                    ),
                  const Divider(height: 22),
                  for (final it in items)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${it['name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                                if ((it['modifiers'] as List? ?? []).isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      '↳ ${(it['modifiers'] as List).map((m) => (m['qty'] ?? 1) > 1 ? '${m['qty']}× ${m['name']}' : m['name']).join(', ')}',
                                      style: TextStyle(fontSize: 12, color: subColor),
                                    ),
                                  ),
                                if ((it['note'] ?? '').toString().trim().isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text('↳ ${it['note']}', style: TextStyle(fontSize: 12, color: subColor)),
                                  ),
                                Text('${it['qty']} × ${fmtVnd(it['unitPrice'] ?? 0)}', style: TextStyle(fontSize: 12, color: subColor)),
                              ],
                            ),
                          ),
                          Text(fmtVnd((it['unitPrice'] ?? 0) * (it['qty'] ?? 1)), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                        ],
                      ),
                    ),
                  const Divider(height: 22),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Tổng tiền hàng'), Text(fmtVnd(subTotal))]),
                  if (shipFee > 0) Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Phí ship'), Text(fmtVnd(shipFee))]),
                  if (disc > 0) Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Giảm giá', style: TextStyle(color: Colors.red)), Text('-${fmtVnd(disc)}', style: const TextStyle(color: Colors.red))]),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Tổng cộng', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16.5)),
                      Text(fmtVnd(total), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: Color(0xFFD97706))),
                    ],
                  ),
                  if ((o['netAmount'] as num? ?? 0).toInt() > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Thực nhận (sau thuế & CK)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: Color(0xFF16A34A))),
                          Text(fmtVnd((o['netAmount'] as num).toInt()), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Color(0xFF16A34A))),
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDarkPage ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () => widget.onShowQr(total, code),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              color: Colors.white,
                              padding: const EdgeInsets.all(4),
                              child: Image.network(vietQrUrl(total, code), width: 112, height: 112),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Cửa hàng Hủ Hỉ', style: TextStyle(fontSize: 11.5, color: subColor)),
                              const Text('HO KINH DOANH HUHI', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                              const Text('MB · 9917653391', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                              Text(fmtVnd(total), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5, color: Color(0xFFD97706))),
                              const SizedBox(height: 8),
                              if (isPaid)
                                const Text('✓ Đã nhận đủ tiền', style: TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.bold))
                              else
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD97706)),
                                  onPressed: () async {
                                    widget.onPlayMoney(total);
                                    await FirebaseFirestore.instance.collection('orders').doc(o['id']).update({'paymentStatus': 'paid'});
                                    if (mounted) Navigator.pop(context);
                                  },
                                  icon: const Icon(Icons.check_circle, size: 17),
                                  label: const Text('Nhận đủ tiền'),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          ),
        ),
      ),
    );
  }
}
