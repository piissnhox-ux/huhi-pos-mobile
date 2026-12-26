import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PrinterProfile {
  bool enabled;
  String connType; // 'lan' | 'bt'
  String lanIp;
  int lanPort;
  String btMac;
  String btName;
  String paperSize; // Bill: 'k80' | 'k58' ; Label: '50x30' | '40x30' | '50x40'
  bool autoPrint; // auto-print POS/QR orders
  bool autoPrintGrab; // auto-print incoming Grab orders

  PrinterProfile({
    required this.enabled,
    required this.connType,
    required this.lanIp,
    required this.lanPort,
    required this.btMac,
    required this.btName,
    required this.paperSize,
    required this.autoPrint,
    this.autoPrintGrab = true,
  });

  bool get isConfigured =>
      enabled && ((connType == 'lan' && lanIp.trim().isNotEmpty) || (connType == 'bt' && btMac.trim().isNotEmpty));

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'connType': connType,
        'lanIp': lanIp,
        'lanPort': lanPort,
        'btMac': btMac,
        'btName': btName,
        'paperSize': paperSize,
        'autoPrint': autoPrint,
        'autoPrintGrab': autoPrintGrab,
      };

  factory PrinterProfile.fromJson(Map<String, dynamic> j, {required bool isLabel}) => PrinterProfile(
        enabled: j['enabled'] == true,
        connType: (j['connType']?.toString() == 'bt') ? 'bt' : 'lan',
        lanIp: j['lanIp']?.toString() ?? '',
        lanPort: (j['lanPort'] as num?)?.toInt() ?? 9100,
        btMac: j['btMac']?.toString() ?? '',
        btName: j['btName']?.toString() ?? '',
        paperSize: j['paperSize']?.toString() ?? (isLabel ? '50x30' : 'k80'),
        autoPrint: j['autoPrint'] == true,
        autoPrintGrab: j['autoPrintGrab'] != false,
      );
}

class ReceiptTemplate {
  String shopName;
  String headerTitle;
  String shopAddress;
  String footerText;
  bool showOrderMeta;
  bool showCustomer;
  bool showNoteAndMods;
  bool showPaymentStatus;
  bool showPrices;
  bool showQr;
  bool showQrSticker;
  bool showCutlery;
  String extraNote;
  String fontScale; // 'sm' | 'md' | 'lg'
  String codeScale; // 'sm' | 'md' | 'lg' | 'xl'
  String lineSpacing; // 'tight' | 'normal' | 'loose'

  ReceiptTemplate({
    this.shopName = 'HUHI · ĐẬU HỦ & ĐỒ UỐNG',
    this.headerTitle = 'HÓA ĐƠN THANH TOÁN',
    this.shopAddress = '',
    this.footerText = 'Cảm ơn quý khách! Hẹn gặp lại!',
    this.showOrderMeta = true,
    this.showCustomer = true,
    this.showNoteAndMods = true,
    this.showPaymentStatus = true,
    this.showPrices = true,
    this.showQr = true,
    this.showQrSticker = true,
    this.showCutlery = true,
    this.extraNote = '',
    this.fontScale = 'md',
    this.codeScale = 'md',
    this.lineSpacing = 'tight',
  });

  Map<String, dynamic> toJson() => {
        'shopName': shopName,
        'headerTitle': headerTitle,
        'shopAddress': shopAddress,
        'footerText': footerText,
        'showOrderMeta': showOrderMeta,
        'showCustomer': showCustomer,
        'showNoteAndMods': showNoteAndMods,
        'showPaymentStatus': showPaymentStatus,
        'showPrices': showPrices,
        'showQr': showQr,
        'showQrSticker': showQrSticker,
        'showCutlery': showCutlery,
        'extraNote': extraNote,
        'fontScale': fontScale,
        'codeScale': codeScale,
        'lineSpacing': lineSpacing,
      };

  factory ReceiptTemplate.fromJson(Map<String, dynamic> j, {bool defaultPrices = true}) => ReceiptTemplate(
        shopName: j['shopName']?.toString() ?? 'HUHI · ĐẬU HỦ & ĐỒ UỐNG',
        headerTitle: j['headerTitle']?.toString() ?? 'HÓA ĐƠN THANH TOÁN',
        shopAddress: j['shopAddress']?.toString() ?? '',
        footerText: j['footerText']?.toString() ?? 'Cảm ơn quý khách! Hẹn gặp lại!',
        showOrderMeta: j['showOrderMeta'] != false,
        showCustomer: j['showCustomer'] != false,
        showNoteAndMods: j['showNoteAndMods'] != false,
        showPaymentStatus: j['showPaymentStatus'] != false,
        showPrices: j['showPrices'] != null ? j['showPrices'] == true : defaultPrices,
        showQr: j['showQr'] != null ? j['showQr'] == true : defaultPrices,
        showQrSticker: j['showQrSticker'] != false,
        showCutlery: j['showCutlery'] != false,
        extraNote: j['extraNote']?.toString() ?? (defaultPrices ? '' : '* Đối với những món đã hết, vui lòng xem ghi chú của khách hàng trên ứng dụng'),
        fontScale: j['fontScale']?.toString() ?? 'md',
        codeScale: j['codeScale']?.toString() ?? 'md',
        lineSpacing: j['lineSpacing']?.toString() ?? 'tight',
      );
}

class HuhiPrinterService {
  HuhiPrinterService._();
  static final HuhiPrinterService instance = HuhiPrinterService._();

  static const _kBillKey = 'huhi_printer_bill_v1';
  static const _kLabelKey = 'huhi_printer_label_v1';
  static const _kTplKey = 'huhi_receipt_tpl_v1';
  static const _kTplGrabKey = 'huhi_receipt_tpl_grab_v1';

  ReceiptTemplate template = ReceiptTemplate();
  ReceiptTemplate templateGrab = ReceiptTemplate(
    headerTitle: 'BẢN GIAO CHO KHÁCH HÀNG',
    shopName: 'HUHI · ĐẬU HỦ & ĐỒ UỐNG',
    footerText: 'Vui lòng kiểm tra hoá đơn trên ứng dụng.',
    showPrices: true,
    showPaymentStatus: true,
    showQr: false,
    showCutlery: true,
    extraNote: '* Đối với những món đã hết, vui lòng xem ghi chú của khách hàng trên ứng dụng',
    codeScale: 'xl',
  );

  ReceiptTemplate templateForOrder(Map<String, dynamic> o) =>
      o['source'] == 'grab' ? templateGrab : template;

  PrinterProfile bill = PrinterProfile(
    enabled: false,
    connType: 'lan',
    lanIp: '',
    lanPort: 9100,
    btMac: '',
    btName: '',
    paperSize: 'k80',
    autoPrint: false,
  );

  PrinterProfile label = PrinterProfile(
    enabled: false,
    connType: 'lan',
    lanIp: '',
    lanPort: 9100,
    btMac: '',
    btName: '',
    paperSize: '50x30',
    autoPrint: false,
  );

  String? _connectedBtMac;
  Timer? _btReconnectTimer;
  bool _btReconnecting = false;
  bool _pausedAutoReconnect = false;

  String? get connectedBtMac => _connectedBtMac;

  void startAutoReconnectLoop() {
    _pausedAutoReconnect = false;
    _btReconnectTimer?.cancel();
    ensureBluetoothConnected();
    _btReconnectTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      ensureBluetoothConnected();
    });
  }

  Future<bool> connectBluetooth(String mac) async {
    final m = mac.trim();
    if (m.isEmpty) return false;
    _pausedAutoReconnect = false;
    if (_btReconnecting) return false;
    _btReconnecting = true;
    try {
      final isConn = await PrintBluetoothThermal.connectionStatus;
      if (isConn && _connectedBtMac == m) return true;
      if (isConn) {
        await PrintBluetoothThermal.disconnect;
        await Future.delayed(const Duration(milliseconds: 250));
      }
      final ok = await PrintBluetoothThermal.connect(macPrinterAddress: m);
      if (ok) _connectedBtMac = m;
      return ok;
    } catch (_) {
      return false;
    } finally {
      _btReconnecting = false;
    }
  }

  Future<void> disconnectBluetooth({bool pauseAuto = true}) async {
    _pausedAutoReconnect = pauseAuto;
    try {
      await PrintBluetoothThermal.disconnect;
    } catch (_) {}
    _connectedBtMac = null;
  }

  Future<bool> ensureBluetoothConnected({bool force = false}) async {
    if (_pausedAutoReconnect && !force) return false;
    final target = (bill.enabled && bill.connType == 'bt' && bill.btMac.trim().isNotEmpty)
        ? bill
        : ((label.enabled && label.connType == 'bt' && label.btMac.trim().isNotEmpty) ? label : null);
    if (target == null) return false;
    final mac = target.btMac.trim();
    if (_btReconnecting) return false;
    _btReconnecting = true;
    try {
      final granted = await PrintBluetoothThermal.isPermissionBluetoothGranted;
      if (!granted) return false;
      final enabled = await PrintBluetoothThermal.bluetoothEnabled;
      if (!enabled) return false;
      final isConn = await PrintBluetoothThermal.connectionStatus;
      if (isConn && _connectedBtMac == mac && !force) return true;
      if (isConn && (_connectedBtMac != mac || force)) {
        await PrintBluetoothThermal.disconnect;
        await Future.delayed(const Duration(milliseconds: 250));
      }
      final ok = await PrintBluetoothThermal.connect(macPrinterAddress: mac);
      if (ok) _connectedBtMac = mac;
      return ok;
    } catch (_) {
      return false;
    } finally {
      _btReconnecting = false;
    }
  }

  Future<void> load() async {
    final sp = await SharedPreferences.getInstance();
    final bRaw = sp.getString(_kBillKey);
    if (bRaw != null && bRaw.isNotEmpty) {
      try {
        bill = PrinterProfile.fromJson(Map<String, dynamic>.from(jsonDecode(bRaw) as Map), isLabel: false);
      } catch (_) {}
    }
    final lRaw = sp.getString(_kLabelKey);
    if (lRaw != null && lRaw.isNotEmpty) {
      try {
        label = PrinterProfile.fromJson(Map<String, dynamic>.from(jsonDecode(lRaw) as Map), isLabel: true);
      } catch (_) {}
    }
    final tRaw = sp.getString(_kTplKey);
    if (tRaw != null && tRaw.isNotEmpty) {
      try {
        template = ReceiptTemplate.fromJson(Map<String, dynamic>.from(jsonDecode(tRaw) as Map));
      } catch (_) {}
    }
    final tgRaw = sp.getString(_kTplGrabKey);
    if (tgRaw != null && tgRaw.isNotEmpty) {
      try {
        templateGrab = ReceiptTemplate.fromJson(Map<String, dynamic>.from(jsonDecode(tgRaw) as Map), defaultPrices: true);
      } catch (_) {}
    }
  }

  Future<void> save() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_kBillKey, jsonEncode(bill.toJson()));
    await sp.setString(_kLabelKey, jsonEncode(label.toJson()));
    await sp.setString(_kTplKey, jsonEncode(template.toJson()));
    await sp.setString(_kTplGrabKey, jsonEncode(templateGrab.toJson()));
  }

  Future<List<String>> scanLanPrinters({int port = 9100}) async {
    final found = <String>[];
    final subnets = <String>{};
    try {
      final ifaces = await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: false);
      for (final iface in ifaces) {
        for (final addr in iface.addresses) {
          final parts = addr.address.split('.');
          if (parts.length == 4 && !addr.address.startsWith('127.')) {
            subnets.add('${parts[0]}.${parts[1]}.${parts[2]}');
          }
        }
      }
    } catch (_) {}
    if (subnets.isEmpty) subnets.add('192.168.1');

    for (final sub in subnets.take(2)) {
      final ips = List<String>.generate(254, (i) => '$sub.${i + 1}');
      for (var i = 0; i < ips.length; i += 32) {
        final batch = ips.sublist(i, (i + 32 > ips.length) ? ips.length : i + 32);
        await Future.wait(batch.map((ip) async {
          try {
            final sock = await Socket.connect(ip, port, timeout: const Duration(milliseconds: 350));
            sock.destroy();
            found.add(ip);
          } catch (_) {}
        }));
      }
    }
    return found;
  }

  static bool isLikelyPrinterName(String name) {
    final n = name.trim().toLowerCase();
    if (n.isEmpty) return false;
    const exclude = [
      'airpods', 'earbuds', 'buds', 'headphone', 'headset', 'speaker',
      'watch', 'mi band', 'amazfit', 'garmin', 'apple pencil', 'keyboard',
      'mouse', 'trackpad', 'soundbar', 'car ', 'byd', 'tesla', 'toyota', 'honda',
      'jbl', 'marshall', 'bose', 'sony wh', 'sony wf', 'galaxy buds', 'tv',
      'iphone', 'ipad', 'macbook', 'airtag', 'xiaomi', 'samsung',
    ];
    if (exclude.any((k) => n.contains(k))) return false;
    const printerHints = [
      'print', 'pos', 'xprinter', 'xp-', 'zywell', 'zy-', 'gprinter', 'gp-',
      'epson', 'tm-', 'bixolon', 'sunmi', 'rongta', 'rpp', 'hprt', 'pt-',
      'mtp', 'thermal', 'receipt', 'label', 'k80', 'k58', '58mm', '80mm',
      'tsc', 'niimbot', 'phomemo', 'peripage', 'sprt', 'star ', 'citizen',
      'sewoo', 'gainscha', 'godex', 'zjiang', 'zj-', 'hoin', 'munbyn',
      'kpos', 'imin', 'may in', 'máy in', 'atpos', 'shoptida',
    ];
    return printerHints.any((k) => n.contains(k));
  }

  Future<(List<BluetoothInfo>, String?)> listBluetoothPrinters() async {
    try {
      final granted = await PrintBluetoothThermal.isPermissionBluetoothGranted;
      if (!granted) {
        return (<BluetoothInfo>[], 'Chưa cấp quyền Bluetooth cho ứng dụng.');
      }
      final enabled = await PrintBluetoothThermal.bluetoothEnabled;
      if (!enabled) {
        return (<BluetoothInfo>[], 'Vui lòng bật Bluetooth trên điện thoại/iPad.');
      }
      final list = await PrintBluetoothThermal.pairedBluetooths;
      final sorted = [...list]..sort((a, b) {
          final ap = isLikelyPrinterName(a.name) ? 0 : 1;
          final bp = isLikelyPrinterName(b.name) ? 0 : 1;
          if (ap != bp) return ap.compareTo(bp);
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
      return (sorted, null);
    } catch (e) {
      return (<BluetoothInfo>[], 'Lỗi đọc danh sách Bluetooth: $e');
    }
  }

  Future<String?> sendRawBytes(PrinterProfile p, List<int> bytes) async {
    if (!p.enabled) return 'Máy in đang tắt.';
    if (p.connType == 'lan') {
      final ip = p.lanIp.trim();
      if (ip.isEmpty) return 'Chưa nhập địa chỉ IP máy in.';
      try {
        final sock = await Socket.connect(ip, p.lanPort, timeout: const Duration(seconds: 4));
        sock.add(bytes);
        await sock.flush();
        await sock.close();
        return null;
      } catch (e) {
        return 'Không kết nối được máy in LAN $ip:${p.lanPort} ($e)';
      }
    } else {
      final mac = p.btMac.trim();
      if (mac.isEmpty) return 'Chưa chọn máy in Bluetooth.';
      try {
        final isConn = await PrintBluetoothThermal.connectionStatus;
        if (!isConn || _connectedBtMac != mac) {
          if (isConn && _connectedBtMac != null && _connectedBtMac != mac) {
            await PrintBluetoothThermal.disconnect;
            await Future.delayed(const Duration(milliseconds: 250));
          }
          final ok = await PrintBluetoothThermal.connect(macPrinterAddress: mac);
          if (!ok) return 'Không kết nối được máy in Bluetooth ${p.btName.isNotEmpty ? p.btName : mac}.';
          _connectedBtMac = mac;
        }
        var okWrite = await _writeBluetoothChunked(bytes);
        if (!okWrite) {
          // Stale connection after walking out of range: reconnect once and retry
          try {
            await PrintBluetoothThermal.disconnect;
            await Future.delayed(const Duration(milliseconds: 300));
            final reOk = await PrintBluetoothThermal.connect(macPrinterAddress: mac);
            if (reOk) {
              _connectedBtMac = mac;
              okWrite = await _writeBluetoothChunked(bytes);
            }
          } catch (_) {}
        }
        if (!okWrite) return 'Gửi dữ liệu in Bluetooth thất bại (${_lastBtErr ?? "unknown"}).';
        return null;
      } catch (e) {
        return 'Lỗi in Bluetooth: $e';
      }
    }
  }

  String _fmtVnd(num v) => '${NumberFormat('#,###', 'vi_VN').format(v).replaceAll(',', '.')} đ';

  Future<String?> printReceipt(Map<String, dynamic> order, {bool force = false}) async {
    if (!bill.enabled && !force) return 'Máy in Bill đang tắt.';
    if (!bill.isConfigured) return 'Chưa cấu hình máy in Bill (IP LAN hoặc Bluetooth).';
    try {
      final widthPx = bill.paperSize == 'k58' ? 384 : 576;
      final raster = await _renderReceiptBitmap(order, widthPx);
      final bytes = _encodeEscPosRaster(raster.$1, raster.$2, raster.$3);
      final err = await sendRawBytes(bill, bytes);
      if (err != null && bill.connType == 'bt') {
        final txtBytes = _encodeEscPosTextFallback(order);
        final fbErr = await sendRawBytes(bill, txtBytes);
        if (fbErr == null) {
          return 'Đã in bằng chế độ chữ dự phòng (ảnh lỗi: $err)';
        }
      }
      return err;
    } catch (e) {
      return 'Lỗi tạo/in bill: $e';
    }
  }

  String _stripVn(String s) {
    const src = 'àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵđ'
        'ÀÁẢÃẠĂẰẮẲẴẶÂẦẤẨẪẬÈÉẺẼẸÊỀẾỂỄỆÌÍỈĨỊÒÓỎÕỌÔỒỐỔỖỘƠỜỚỞỠỢÙÚỦŨỤƯỪỨỬỮỰỲÝỶỸỴĐ';
    const dst = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd'
        'AAAAAAAAAAAAAAAAAEEEEEEEEEEEIIIIIOOOOOOOOOOOOOOOOOUUUUUUUUUUUYYYYYD';
    final buf = StringBuffer();
    for (final ch in s.split('')) {
      final idx = src.indexOf(ch);
      buf.write(idx >= 0 ? dst[idx] : ch);
    }
    return buf.toString();
  }

  List<int> _encodeEscPosTextFallback(Map<String, dynamic> o) {
    final isGrab = o['source'] == 'grab';
    final tpl = templateForOrder(o);
    final sb = StringBuffer();
    final code = (o['orderCode'] ?? '').toString();
    sb.writeln(_stripVn(tpl.shopName.isNotEmpty ? tpl.shopName : 'HUHI'));
    sb.writeln('${isGrab ? "GRABFOOD " : ""}#${_stripVn(code)}');
    final cust = _stripVn((o['customerName'] ?? '').toString());
    if (cust.isNotEmpty) sb.writeln('Khach: $cust');
    sb.writeln('--------------------------------');
    for (final raw in (o['items'] as List? ?? [])) {
      final it = Map<String, dynamic>.from(raw as Map);
      final qty = (it['qty'] as num?)?.toInt() ?? 1;
      final price = (it['unitPrice'] as num?)?.toInt() ?? 0;
      final nm = _stripVn((it['name'] ?? '').toString());
      sb.writeln(tpl.showPrices ? '${qty}x $nm - ${_fmtVnd(price * qty)}' : '${qty}x $nm');
      for (final m in (it['modifiers'] as List? ?? [])) {
        sb.writeln('  + ${_stripVn((m['name'] ?? '').toString())}');
      }
      final n = (it['note'] ?? '').toString().trim();
      if (n.isNotEmpty) sb.writeln('  * ${_stripVn(n)}');
    }
    sb.writeln('--------------------------------');
    if (tpl.showPrices) {
      final tot = (o['totalAmount'] as num?)?.toInt() ?? 0;
      sb.writeln('TONG CONG: ${_fmtVnd(tot).replaceAll(' đ', 'd')}');
    }
    sb.writeln('================================\n\n\n');
    return <int>[0x1B, 0x40, ...ascii.encode(sb.toString())];
  }

  Future<String?> printCupLabels(Map<String, dynamic> order, {bool force = false}) async {
    if (!label.enabled && !force) return 'Máy in Tem đang tắt.';
    if (!label.isConfigured) return 'Chưa cấu hình máy in Tem (IP LAN hoặc Bluetooth).';
    final (wMm, hMm, wPx, hPx) = switch (label.paperSize) {
      '40x30' => (40, 30, 320, 240),
      '50x40' => (50, 40, 400, 320),
      _ => (50, 30, 400, 240),
    };
    final items = (order['items'] as List? ?? []);
    if (items.isEmpty) return 'Đơn không có món để in tem.';

    final allBytes = BytesBuilder();
    for (final raw in items) {
      final it = Map<String, dynamic>.from(raw as Map);
      final qty = ((it['qty'] as num?)?.toInt() ?? 1).clamp(1, 50);
      for (var cupIdx = 1; cupIdx <= qty; cupIdx++) {
        final rgba = await _renderLabelBitmap(order, it, cupIdx, qty, wPx, hPx);
        allBytes.add(_encodeTsplBitmap(wMm, hMm, wPx, hPx, rgba));
      }
    }
    return sendRawBytes(label, allBytes.toBytes());
  }

  Future<String?> testPrintTextOnly({bool isLabel = false}) async {
    final p = isLabel ? label : bill;
    if (!p.isConfigured) return 'Chưa cấu hình máy in.';
    final bytes = <int>[
      0x1B, 0x40, // ESC @
      ...'HUHI POS - TEST IN CHU\n'.codeUnits,
      ...'May in: ${p.btName.isNotEmpty ? p.btName : p.lanIp}\n'.codeUnits,
      ...'Ket noi OK!\n\n\n\n'.codeUnits,
    ];
    return sendRawBytes(p, bytes);
  }

  Future<String?> testPrintBill() async {
    return printReceipt({
      'orderCode': 'TEST01',
      'tableName': 'Bàn 1',
      'customerName': 'Khách in thử',
      'note': 'Kiểm tra máy in Bill HUHI',
      'paymentMethod': 'cash',
      'paymentStatus': 'paid',
      'totalAmount': 55000,
      'items': [
        {
          'name': 'Đậu Hủ Trứng Bắc Thảo - 3 Cục',
          'qty': 1,
          'unitPrice': 25000,
          'modifiers': [
            {'name': 'HỦ HÌ CHIÊN (S)', 'qty': 1}
          ],
          'note': '',
        },
        {
          'name': 'Trà Tắc',
          'qty': 2,
          'unitPrice': 15000,
          'modifiers': [],
          'note': 'Ít đá, ít ngọt',
        },
      ],
    }, force: true);
  }

  Future<String?> testPrintLabel() async {
    return printCupLabels({
      'orderCode': 'TEST01',
      'tableName': 'Bàn 1',
      'customerName': 'Anh Duy',
      'items': [
        {
          'name': 'Trà Sữa Trân Châu Đường Đen',
          'qty': 1,
          'unitPrice': 30000,
          'modifiers': [
            {'name': 'Thêm trân châu trắng', 'qty': 1},
            {'name': '70% đường', 'qty': 1},
          ],
          'note': 'Ít đá',
        },
      ],
    }, force: true);
  }

  Future<(Uint8List, int, int)> _renderReceiptBitmap(Map<String, dynamic> o, int widthPx) async {
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    final pad = 14.0;
    final maxW = widthPx - pad * 2;
    final isSmall = widthPx <= 400;
    double y = 12;

    double drawText(
      String text, {
      double size = 22,
      FontWeight weight = FontWeight.w500,
      TextAlign align = TextAlign.left,
      double? maxWidth,
      double bottomGap = 4,
    }) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: const Color(0xFF000000), fontSize: size, fontWeight: weight, height: 1.2),
        ),
        textDirection: ui.TextDirection.ltr,
        textAlign: align,
      )..layout(maxWidth: maxWidth ?? maxW);
      double dx = pad;
      if (align == TextAlign.center) dx = pad + (maxW - tp.width) / 2;
      if (align == TextAlign.right) dx = widthPx - pad - tp.width;
      tp.paint(canvas, Offset(dx, y));
      y += tp.height + bottomGap;
      return tp.height;
    }

    void drawRow(String left, String right, {double size = 21, FontWeight weight = FontWeight.w600, double bottomGap = 3}) {
      final rp = TextPainter(
        text: TextSpan(text: right, style: TextStyle(color: const Color(0xFF000000), fontSize: size, fontWeight: weight)),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      final lw = (maxW - rp.width - 10).clamp(60.0, maxW);
      final lp = TextPainter(
        text: TextSpan(text: left, style: TextStyle(color: const Color(0xFF000000), fontSize: size, fontWeight: weight, height: 1.2)),
        textDirection: ui.TextDirection.ltr,
      )..layout(maxWidth: lw);
      lp.paint(canvas, Offset(pad, y));
      rp.paint(canvas, Offset(widthPx - pad - rp.width, y));
      y += (lp.height > rp.height ? lp.height : rp.height) + bottomGap;
    }

    void drawDashed() {
      y += 4;
      final p = Paint()..color = const Color(0xFF000000)..strokeWidth = 2;
      for (double x = 2.0; x < widthPx - 2.0; x += 12) {
        canvas.drawLine(Offset(x, y), Offset((x + 7).clamp(2.0, widthPx - 2.0), y), p);
      }
      y += 10;
    }

    final tpl = templateForOrder(o);
    final scaleMul = switch (tpl.fontScale) {
      'sm' => 0.98,
      'lg' => 1.26,
      _ => 1.12,
    };
    final lineH = switch (tpl.lineSpacing) {
      'tight' => 1.05,
      'loose' => 1.35,
      _ => 1.18,
    };
    final gapBase = switch (tpl.lineSpacing) {
      'tight' => 1.0,
      'loose' => 5.0,
      _ => 3.0,
    };
    y = tpl.lineSpacing == 'tight' ? 6 : 12;
    double fs(double base) => base * scaleMul;

    double drawTextC(
      String text, {
      double size = 22,
      FontWeight weight = FontWeight.w500,
      TextAlign align = TextAlign.left,
      double? bottomGap,
      double leftIndent = 0,
    }) {
      final availW = (maxW - leftIndent).clamp(40.0, maxW);
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: const Color(0xFF000000), fontSize: size, fontWeight: weight, height: lineH),
        ),
        textDirection: ui.TextDirection.ltr,
        textAlign: align,
      )..layout(maxWidth: availW);
      double dx = pad + leftIndent;
      if (align == TextAlign.center) dx = pad + (maxW - tp.width) / 2;
      if (align == TextAlign.right) dx = widthPx - pad - tp.width;
      tp.paint(canvas, Offset(dx, y));
      y += tp.height + (bottomGap ?? gapBase);
      return tp.height;
    }

    void drawRowC(String left, String right, {double size = 21, FontWeight weight = FontWeight.w600, double? bottomGap}) {
      final rp = TextPainter(
        text: TextSpan(text: right, style: TextStyle(color: const Color(0xFF000000), fontSize: size, fontWeight: weight, height: lineH)),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      final lw = (maxW - rp.width - 10).clamp(60.0, maxW);
      final lp = TextPainter(
        text: TextSpan(text: left, style: TextStyle(color: const Color(0xFF000000), fontSize: size, fontWeight: weight, height: lineH)),
        textDirection: ui.TextDirection.ltr,
      )..layout(maxWidth: lw);
      lp.paint(canvas, Offset(pad, y));
      rp.paint(canvas, Offset(widthPx - pad - rp.width, y));
      y += (lp.height > rp.height ? lp.height : rp.height) + (bottomGap ?? gapBase);
    }

    void drawDashedC() {
      y += gapBase;
      final p = Paint()..color = const Color(0xFF000000)..strokeWidth = 2;
      for (double x = 2.0; x < widthPx - 2.0; x += 12) {
        canvas.drawLine(Offset(x, y), Offset((x + 7).clamp(2.0, widthPx - 2.0), y), p);
      }
      y += gapBase + 3;
    }

    void drawBottomEqualsC() {
      y += gapBase;
      final p = Paint()..color = const Color(0xFF000000)..strokeWidth = 1.8;
      for (double x = 2.0; x < widthPx - 2.0; x += 12) {
        final x2 = (x + 8).clamp(2.0, widthPx - 2.0);
        canvas.drawLine(Offset(x, y), Offset(x2, y), p);
        canvas.drawLine(Offset(x, y + 4), Offset(x2, y + 4), p);
      }
      y += gapBase + 6;
    }

    // Paint a big white background first (up to 4000px, cropped at endHeight)
    canvas.drawRect(Rect.fromLTWH(0, 0, widthPx.toDouble(), 4000), Paint()..color = const Color(0xFFFFFFFF));

    final nowStr = DateFormat('HH:mm, dd/MM').format(DateTime.now());
    final code = o['orderCode']?.toString() ?? '';
    final tableName = (o['tableName'] ?? '').toString();
    final rawCust = (o['customerName'] ?? '').toString();
    final custNoPhone = rawCust.replaceAll(RegExp(r'\s*\([^)]*\)\s*'), ' ').trim();
    final orderNote = (o['note'] ?? '').toString();
    final isGrab = o['source'] == 'grab';
    final items = (o['items'] as List? ?? []);
    final totalQty = items.fold<int>(0, (s, raw) => s + ((raw as Map)['qty'] as num? ?? 1).toInt());

    if (tpl.headerTitle.trim().isNotEmpty) {
      drawTextC(tpl.headerTitle.trim(), size: fs(isSmall ? 18 : 22), weight: FontWeight.w800, bottomGap: gapBase + 1);
    }
    if (isGrab) {
      final logoImg = await _loadAssetImage('assets/grabfood-logo.png');
      if (logoImg != null) {
        final targetW = isSmall ? 165.0 : 210.0;
        final targetH = targetW * (logoImg.height / logoImg.width);
        canvas.drawImageRect(
          logoImg,
          Rect.fromLTWH(0, 0, logoImg.width.toDouble(), logoImg.height.toDouble()),
          Rect.fromLTWH(pad, y, targetW, targetH),
          Paint(),
        );
        y += targetH + 4;
      } else {
        drawTextC('GrabFood', size: fs(isSmall ? 22 : 26), weight: FontWeight.w600, bottomGap: 0);
      }
    } else if (tpl.shopName.trim().isNotEmpty) {
      drawTextC(tpl.shopName.trim(), size: fs(isSmall ? 22 : 26), weight: FontWeight.w900, bottomGap: 0);
    }
    if (tpl.showOrderMeta) {
      final codeSize = switch (tpl.codeScale) {
        'sm' => fs(isSmall ? 22 : 26),
        'lg' => fs(isSmall ? 34 : 42),
        'xl' => fs(isSmall ? 40 : 48),
        _ => fs(isSmall ? 28 : 34),
      };
      drawTextC(isGrab ? code : '#$code', size: codeSize, weight: FontWeight.w900, bottomGap: gapBase);
    }
    if (tpl.showCustomer) {
      final targetLbl = tableName.isNotEmpty
          ? '#$tableName${custNoPhone.isNotEmpty && custNoPhone != 'Khách lẻ' ? ' · $custNoPhone' : ''}'
          : (custNoPhone.isNotEmpty ? custNoPhone : 'Khách lẻ');
      drawTextC('$totalQty sản phẩm cho $targetLbl', size: fs(isSmall ? 19 : 23), weight: FontWeight.w700, bottomGap: gapBase);
    }
    drawDashedC();

    for (final raw in items) {
      final it = Map<String, dynamic>.from(raw as Map);
      final name = it['name']?.toString() ?? '';
      final qty = (it['qty'] as num?)?.toInt() ?? 1;
      final price = (it['unitPrice'] as num?)?.toInt() ?? 0;
      final itemSz = fs(isSmall ? 19 : 23);
      final qtyTp = TextPainter(
        text: TextSpan(text: '${qty}x', style: TextStyle(color: const Color(0xFF000000), fontSize: itemSz * 0.9, fontWeight: FontWeight.w900, height: 1.05)),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      final boxW = qtyTp.width + 10;
      final boxH = qtyTp.height + 6;
      double rightW = 0;
      TextPainter? priceTp;
      if (tpl.showPrices) {
        priceTp = TextPainter(
          text: TextSpan(text: _fmtVnd(price * qty), style: TextStyle(color: const Color(0xFF000000), fontSize: itemSz, fontWeight: FontWeight.w800, height: lineH)),
          textDirection: ui.TextDirection.ltr,
        )..layout();
        rightW = priceTp.width + 8;
      }
      final nameMaxW = (maxW - boxW - 8 - rightW).clamp(60.0, maxW);
      final nameTp = TextPainter(
        text: TextSpan(text: name, style: TextStyle(color: const Color(0xFF000000), fontSize: itemSz, fontWeight: FontWeight.w800, height: lineH)),
        textDirection: ui.TextDirection.ltr,
      )..layout(maxWidth: nameMaxW);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(pad, y + 1, boxW, boxH), const Radius.circular(3)),
        Paint()..color = const Color(0xFF000000)..style = PaintingStyle.stroke..strokeWidth = 2,
      );
      qtyTp.paint(canvas, Offset(pad + 5, y + 4));
      nameTp.paint(canvas, Offset(pad + boxW + 8, y));
      if (priceTp != null) {
        priceTp.paint(canvas, Offset(widthPx - pad - priceTp.width, y));
      }
      final rowH = [boxH + 2, nameTp.height, priceTp?.height ?? 0.0].reduce((a, b) => a > b ? a : b);
      y += rowH + gapBase;
      if (tpl.showNoteAndMods) {
        final iNote = (it['note'] ?? '').toString().trim();
        if (iNote.isNotEmpty) {
          drawTextC('($iNote)', size: fs(isSmall ? 17 : 20), weight: FontWeight.w600, bottomGap: gapBase, leftIndent: 26);
        }
        final mods = (it['modifiers'] as List? ?? []);
        for (final m in mods) {
          final mName = (m['name'] ?? '').toString();
          final mQty = (m['qty'] as num?)?.toInt() ?? 1;
          if (mName.isEmpty) continue;
          drawTextC('• ${mQty > 1 ? '${mQty}x ' : ''}$mName', size: fs(isSmall ? 17 : 20), weight: FontWeight.w500, bottomGap: gapBase, leftIndent: 26);
        }
      }
      y += gapBase;
    }

    if (tpl.showNoteAndMods && orderNote.isNotEmpty) {
      drawTextC('* $orderNote', size: fs(isSmall ? 17 : 20), weight: FontWeight.w700, bottomGap: gapBase);
    }
    if (tpl.extraNote.trim().isNotEmpty) {
      drawTextC(tpl.extraNote.trim(), size: fs(isSmall ? 15 : 18), weight: FontWeight.w600, bottomGap: gapBase);
    }
    drawDashedC();
    if (isGrab && tpl.showCutlery) {
      final needCutlery = o['cutlery'] == true;
      drawTextC(
        needCutlery ? '✓ Cần dụng cụ ăn uống' : '✗ Không cần dụng cụ ăn uống',
        size: fs(isSmall ? 17 : 20),
        weight: FontWeight.w800,
        bottomGap: gapBase,
      );
      drawDashedC();
    }
    final total = (o['totalAmount'] as num?)?.toInt() ?? 0;
    if (tpl.showPrices) {
      final ship = (o['shippingFee'] as num?)?.toInt() ?? 0;
      final disc = (o['discount'] as num?)?.toInt() ?? 0;
      if (ship > 0) drawRowC('Phí ship', _fmtVnd(ship), size: fs(isSmall ? 18 : 21), weight: FontWeight.w600);
      if (disc > 0) drawRowC('Giảm giá', '-${_fmtVnd(disc)}', size: fs(isSmall ? 18 : 21), weight: FontWeight.w600);
      drawRowC('TỔNG CỘNG', _fmtVnd(total), size: fs(isSmall ? 24 : 30), weight: FontWeight.w900, bottomGap: gapBase + 1);
    }
    if (tpl.shopName.trim().isNotEmpty && isGrab) {
      drawTextC(tpl.shopName.trim(), size: fs(isSmall ? 16 : 19), weight: FontWeight.w800, bottomGap: gapBase);
    }
    if (tpl.shopAddress.trim().isNotEmpty) {
      drawTextC(tpl.shopAddress.trim(), size: fs(isSmall ? 15 : 18), weight: FontWeight.w500, bottomGap: gapBase);
    }
    if (tpl.showOrderMeta) {
      drawTextC('Đã đặt lúc $nowStr', size: fs(isSmall ? 15 : 18), weight: FontWeight.w600, bottomGap: gapBase);
    }
    if (tpl.showPaymentStatus && tpl.showPrices) {
      final paidText = isGrab
          ? 'Nguồn: GrabFood (Đã thanh toán)'
          : (o['paymentStatus'] == 'paid'
              ? 'Trạng thái: Đã thanh toán'
              : (o['paymentMethod'] == 'vietqr' ? 'Chuyển khoản · Chờ thanh toán' : 'Tiền mặt · Chờ thanh toán'));
      drawTextC(paidText, size: fs(isSmall ? 16 : 19), weight: FontWeight.w600, bottomGap: gapBase);
    }
    if (tpl.footerText.trim().isNotEmpty) {
      final prefix = (tpl.showCustomer && custNoPhone.isNotEmpty && isGrab) ? 'Ghi chú cho $custNoPhone: ' : '';
      drawTextC('$prefix${tpl.footerText.trim()}', size: fs(isSmall ? 15 : 18), weight: FontWeight.w600, bottomGap: gapBase);
    }
    var printedBottomMeme = false;
    if (tpl.showQr && !isGrab && total > 0) {
      final qrImg = await _fetchVietQrImage(total, code);
      final memeImg = tpl.showQrSticker ? await _loadAssetImage('assets/qr-meme-bw.png') : null;
      if (qrImg != null) {
        y += 2;
        if (memeImg != null) {
          final memeH = isSmall ? 155.0 : 220.0;
          final memeW = memeH * (memeImg.width / memeImg.height);
          final qrSize = isSmall ? 150.0 : 220.0;
          final memeX = widthPx - memeW;
          final qrX = (memeX - qrSize - 6.0).clamp(8.0, widthPx - qrSize);
          // Compact account + amount header right above QR, shifted up
          final tp1 = TextPainter(
            text: TextSpan(
              text: 'HO KINH DOANH HUHI',
              style: TextStyle(color: Colors.black, fontSize: fs(isSmall ? 13 : 16), fontWeight: FontWeight.w800),
            ),
            textDirection: ui.TextDirection.ltr,
          )..layout(maxWidth: widthPx - qrX - 8);
          tp1.paint(canvas, Offset(qrX, y));
          y += tp1.height + 1;
          final tp2 = TextPainter(
            text: TextSpan(
              text: 'MB Bank · 9917653391 · ${_fmtVnd(total)}',
              style: TextStyle(color: Colors.black, fontSize: fs(isSmall ? 12 : 15), fontWeight: FontWeight.w600),
            ),
            textDirection: ui.TextDirection.ltr,
          )..layout(maxWidth: widthPx - qrX - 8);
          tp2.paint(canvas, Offset(qrX, y));
          y += tp2.height + 4;
          final blockBottom = y + qrSize;
          canvas.drawImageRect(
            qrImg,
            Rect.fromLTWH(0, 0, qrImg.width.toDouble(), qrImg.height.toDouble()),
            Rect.fromLTWH(qrX, y, qrSize, qrSize),
            Paint(),
          );
          canvas.drawImageRect(
            memeImg,
            Rect.fromLTWH(0, 0, memeImg.width.toDouble(), memeImg.height.toDouble()),
            Rect.fromLTWH(memeX, blockBottom - memeH, memeW, memeH),
            Paint(),
          );
          y = blockBottom;
          printedBottomMeme = true;
        } else {
          final qrSize = isSmall ? 190.0 : 240.0;
          final dx = (widthPx - qrSize) / 2;
          canvas.drawImageRect(
            qrImg,
            Rect.fromLTWH(0, 0, qrImg.width.toDouble(), qrImg.height.toDouble()),
            Rect.fromLTWH(dx, y + 2, qrSize, qrSize),
            Paint(),
          );
          y += qrSize + 6;
          drawTextC('MB Bank · 9917653391 · HUHI', size: fs(isSmall ? 15 : 18), weight: FontWeight.w700, align: TextAlign.center, bottomGap: 4);
        }
      }
    }
    if (!printedBottomMeme) {
      y += (tpl.lineSpacing == 'tight' ? 4 : 8);
    }
    drawBottomEqualsC();
    y += 4;

    final heightPx = y.ceil().clamp(64, 3800);
    final pic = rec.endRecording();
    final img = await pic.toImage(widthPx, heightPx);
    final bd = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    return (bd!.buffer.asUint8List(), widthPx, heightPx);
  }

  Future<ui.Image?> _loadAssetImage(String assetPath) async {
    try {
      final bd = await rootBundle.load(assetPath);
      final codec = await ui.instantiateImageCodec(bd.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      return frame.image;
    } catch (_) {
      return null;
    }
  }

  Future<ui.Image?> _fetchVietQrImage(int amount, String code) async {
    try {
      return await (() async {
        final uri = Uri.parse(
          'https://img.vietqr.io/image/MB-9917653391-qr_only.png?amount=$amount&addInfo=${Uri.encodeComponent(code)}&accountName=HO%20KINH%20DOANH%20HUHI',
        );
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
        final req = await client.getUrl(uri);
        final resp = await req.close().timeout(const Duration(seconds: 4));
        if (resp.statusCode != 200) return null;
        final builder = BytesBuilder();
        await for (final chunk in resp) {
          builder.add(chunk);
        }
        final codec = await ui.instantiateImageCodec(builder.toBytes());
        final frame = await codec.getNextFrame();
        return frame.image;
      })().timeout(const Duration(seconds: 5), onTimeout: () => null);
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List> _renderLabelBitmap(
    Map<String, dynamic> o,
    Map<String, dynamic> item,
    int cupIdx,
    int totalQty,
    int widthPx,
    int heightPx,
  ) async {
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    canvas.drawRect(Rect.fromLTWH(0, 0, widthPx.toDouble(), heightPx.toDouble()), Paint()..color = const Color(0xFFFFFFFF));

    final pad = 12.0;
    final maxW = widthPx - pad * 2;
    double y = 10;

    final code = o['orderCode']?.toString() ?? '';
    final timeStr = DateFormat('HH:mm').format(DateTime.now());
    final tableName = (o['tableName'] ?? '').toString();
    final custName = (o['customerName'] ?? '').toString();
    final tagParts = <String>[
      '#$code · $timeStr',
      if (tableName.isNotEmpty) '#$tableName',
      if (custName.isNotEmpty && custName != 'Khách lẻ') custName,
    ];

    final countBadge = '$cupIdx/$totalQty';
    final rp = TextPainter(
      text: TextSpan(text: countBadge, style: const TextStyle(color: Color(0xFF000000), fontSize: 22, fontWeight: FontWeight.w900)),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    final lp = TextPainter(
      text: TextSpan(text: tagParts.join(' · '), style: const TextStyle(color: Color(0xFF000000), fontSize: 18, fontWeight: FontWeight.w700)),
      textDirection: ui.TextDirection.ltr,
      maxLines: 1,
      ellipsis: '...',
    )..layout(maxWidth: maxW - rp.width - 8);
    lp.paint(canvas, Offset(pad, y));
    rp.paint(canvas, Offset(widthPx - pad - rp.width, y - 2));
    y += lp.height + 5;

    canvas.drawLine(Offset(pad, y), Offset(widthPx - pad, y), Paint()..color = const Color(0xFF000000)..strokeWidth = 2);
    y += 7;

    final itemName = item['name']?.toString() ?? '';
    final nameTp = TextPainter(
      text: TextSpan(
        text: itemName,
        style: TextStyle(color: const Color(0xFF000000), fontSize: widthPx <= 340 ? 25 : 29, fontWeight: FontWeight.w900, height: 1.15),
      ),
      textDirection: ui.TextDirection.ltr,
      maxLines: 2,
      ellipsis: '...',
    )..layout(maxWidth: maxW);
    nameTp.paint(canvas, Offset(pad, y));
    y += nameTp.height + 6;

    final mods = (item['modifiers'] as List? ?? []).map((m) => (m['qty'] ?? 1) > 1 ? '${m['qty']}x ${m['name']}' : '${m['name']}').toList();
    final iNote = (item['note'] ?? '').toString().trim();
    if (iNote.isNotEmpty) mods.add('* $iNote');
    if (mods.isNotEmpty) {
      final remH = (heightPx - y - 8).clamp(20.0, 120.0);
      final modTp = TextPainter(
        text: TextSpan(
          text: mods.join(' · '),
          style: TextStyle(color: const Color(0xFF000000), fontSize: widthPx <= 340 ? 18 : 20, fontWeight: FontWeight.w600, height: 1.2),
        ),
        textDirection: ui.TextDirection.ltr,
        maxLines: (remH / 22).floor().clamp(1, 4),
        ellipsis: '...',
      )..layout(maxWidth: maxW);
      modTp.paint(canvas, Offset(pad, y));
    }

    final pic = rec.endRecording();
    final img = await pic.toImage(widthPx, heightPx);
    final bd = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    return bd!.buffer.asUint8List();
  }

  String? _lastBtErr;
  int? _workingBtChunkSize;

  Future<bool> _writeBluetoothChunked(List<int> bytes) async {
    _lastBtErr = null;
    final candidates = _workingBtChunkSize != null
        ? [_workingBtChunkSize!, ...const [120, 80, 48, 20].where((c) => c != _workingBtChunkSize)]
        : const [120, 80, 48, 20];
    for (final chunkSize in candidates) {
      var okAll = true;
      for (var i = 0; i < bytes.length; i += chunkSize) {
        final end = (i + chunkSize < bytes.length) ? i + chunkSize : bytes.length;
        final slice = bytes.sublist(i, end);
        var ok = await PrintBluetoothThermal.writeBytes(slice)
            .timeout(const Duration(seconds: 8), onTimeout: () => false);
        if (!ok) {
          await Future.delayed(const Duration(milliseconds: 80));
          ok = await PrintBluetoothThermal.writeBytes(slice)
              .timeout(const Duration(seconds: 8), onTimeout: () => false);
        }
        if (!ok) {
          _lastBtErr = 'chunk=$chunkSize @ $i/${bytes.length}';
          _workingBtChunkSize = null;
          okAll = false;
          if (i > 0) return false;
          break;
        }
        await Future.delayed(Duration(milliseconds: chunkSize <= 20 ? 12 : 16));
      }
      if (okAll) {
        _workingBtChunkSize = chunkSize;
        return true;
      }
    }
    return false;
  }

  /// ESC/POS GS v 0 monochrome raster in 24-row bands, skipping blank bands with ESC J.
  List<int> _encodeEscPosRaster(Uint8List rgba, int w, int h) {
    final wb = (w + 7) ~/ 8;
    final out = BytesBuilder();
    out.add([0x1B, 0x40]); // ESC @ init
    const bandRows = 24;
    for (var y0 = 0; y0 < h; y0 += bandRows) {
      final bandH = (y0 + bandRows <= h) ? bandRows : (h - y0);
      final bandBytes = Uint8List(bandH * wb);
      var hasBlack = false;
      var pos = 0;
      for (var y = y0; y < y0 + bandH; y++) {
        for (var xb = 0; xb < wb; xb++) {
          var b = 0;
          for (var bit = 0; bit < 8; bit++) {
            final x = xb * 8 + bit;
            if (x < w) {
              final idx = (y * w + x) * 4;
              final luma = (rgba[idx] * 299 + rgba[idx + 1] * 587 + rgba[idx + 2] * 114) ~/ 1000;
              if (luma < 170) b |= (0x80 >> bit);
            }
          }
          if (b != 0) hasBlack = true;
          bandBytes[pos++] = b;
        }
      }
      if (!hasBlack) {
        out.add([0x1B, 0x4A, bandH]); // ESC J n: feed blank rows without sending 0s
      } else {
        out.add([0x1D, 0x76, 0x30, 0x00, wb & 0xFF, (wb >> 8) & 0xFF, bandH & 0xFF, (bandH >> 8) & 0xFF]);
        out.add(bandBytes);
      }
    }
    out.add([0x1B, 0x64, 0x04]); // Feed 4 lines
    out.add([0x1D, 0x56, 0x42, 0x00]); // Partial cut
    return out.toBytes();
  }

  /// TSPL BITMAP: standard TSPL bit 1 = black dot, bit 0 = white.
  List<int> _encodeTsplBitmap(int wMm, int hMm, int wPx, int hPx, Uint8List rgba) {
    final wb = (wPx + 7) ~/ 8;
    final out = BytesBuilder();
    out.add(ascii.encode('SIZE $wMm mm,$hMm mm\r\nGAP 2 mm,0 mm\r\nDIRECTION 1\r\nCLS\r\nBITMAP 0,0,$wb,$hPx,0,'));
    for (var y = 0; y < hPx; y++) {
      for (var xb = 0; xb < wb; xb++) {
        var b = 0;
        for (var bit = 0; bit < 8; bit++) {
          final x = xb * 8 + bit;
          if (x < wPx) {
            final idx = (y * wPx + x) * 4;
            final luma = (rgba[idx] * 299 + rgba[idx + 1] * 587 + rgba[idx + 2] * 114) ~/ 1000;
            if (luma < 170) b |= (0x80 >> bit);
          }
        }
        out.addByte(b);
      }
    }
    out.add(ascii.encode('\r\nPRINT 1,1\r\n'));
    return out.toBytes();
  }
}
