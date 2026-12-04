import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

/// Printer Bluetooth yang sudah dipasangkan (pairing) di HP.
class PrinterDevice extends Equatable {
  const PrinterDevice(this.name, this.address);
  final String name;
  final String address;

  Map<String, String> toJson() => {'name': name, 'address': address};
  static PrinterDevice? fromJson(Object? j) =>
      j is Map && j['address'] is String ? PrinterDevice('${j['name'] ?? 'Printer'}', j['address'] as String) : null;

  @override
  List<Object?> get props => [address];
}

/// Pesan siap tampil untuk staf.
class PrinterException implements Exception {
  const PrinterException(this.message);
  final String message;
  @override
  String toString() => 'PrinterException($message)';
}

/// Jalur ke printer (diganti di tes).
abstract interface class PrinterPort {
  /// Android 12+: minta izin "Perangkat sekitar". True bila diizinkan.
  Future<bool> requestPermission();
  Future<bool> bluetoothOn();
  Future<List<PrinterDevice>> paired();
  Future<bool> isConnected();
  Future<bool> connect(String address);
  Future<bool> write(List<int> bytes);
  Future<void> disconnect();
}

/// Bluetooth klasik (SPP) lewat paket print_bluetooth_thermal.
class BluetoothPrinterPort implements PrinterPort {
  const BluetoothPrinterPort();

  @override
  Future<bool> requestPermission() => PrintBluetoothThermal.isPermissionBluetoothGranted;
  @override
  Future<bool> bluetoothOn() => PrintBluetoothThermal.bluetoothEnabled;
  @override
  Future<List<PrinterDevice>> paired() async => [
    for (final d in await PrintBluetoothThermal.pairedBluetooths) PrinterDevice(d.name, d.macAdress),
  ];
  @override
  Future<bool> isConnected() => PrintBluetoothThermal.connectionStatus;
  @override
  Future<bool> connect(String address) => PrintBluetoothThermal.connect(macPrinterAddress: address);
  @override
  Future<bool> write(List<int> bytes) => PrintBluetoothThermal.writeBytes(bytes);
  @override
  Future<void> disconnect() => PrintBluetoothThermal.disconnect;
}

/// Mengingat printer pilihan di HP ini.
abstract interface class PrinterStore {
  Future<PrinterDevice?> read();
  Future<void> write(PrinterDevice? d);
}

class SecurePrinterStore implements PrinterStore {
  const SecurePrinterStore([this._s = const FlutterSecureStorage()]);
  final FlutterSecureStorage _s;
  static const _key = 'mir.printer';

  @override
  Future<PrinterDevice?> read() async {
    final raw = await _s.read(key: _key);
    return raw == null ? null : PrinterDevice.fromJson(jsonDecode(raw));
  }

  @override
  Future<void> write(PrinterDevice? d) =>
      d == null ? _s.delete(key: _key) : _s.write(key: _key, value: jsonEncode(d.toJson()));
}

class MemoryPrinterStore implements PrinterStore {
  MemoryPrinterStore([this._d]);
  PrinterDevice? _d;
  @override
  Future<PrinterDevice?> read() async => _d;
  @override
  Future<void> write(PrinterDevice? d) async => _d = d;
}

class PrinterState extends Equatable {
  const PrinterState({this.device, this.busy = false});
  final PrinterDevice? device;
  final bool busy;

  @override
  List<Object?> get props => [device, busy];
}

/// Printer pilihan + kirim cetakan. Menyambung otomatis saat mencetak.
class PrinterCubit extends Cubit<PrinterState> {
  PrinterCubit(this.port, this.store) : super(const PrinterState());
  final PrinterPort port;
  final PrinterStore store;

  Future<void> restore() async {
    try {
      final d = await store.read();
      if (!isClosed) emit(PrinterState(device: d));
    } catch (_) {
      // Penyimpanan tidak terbaca: anggap belum memilih printer.
    }
  }

  Future<void> _ready() async {
    if (!await port.requestPermission()) {
      throw const PrinterException(
        'Izin Bluetooth ditolak. Buka Pengaturan HP → Aplikasi → MIR Kasir → Izin → izinkan "Perangkat sekitar".',
      );
    }
    if (!await port.bluetoothOn()) {
      throw const PrinterException('Bluetooth HP mati. Nyalakan Bluetooth lalu coba lagi.');
    }
  }

  /// Printer yang sudah dipasangkan di Pengaturan HP → Bluetooth.
  Future<List<PrinterDevice>> pairedPrinters() async {
    await _ready();
    return port.paired();
  }

  Future<void> select(PrinterDevice? d) async {
    if (state.device != null && state.device != d) {
      try {
        await port.disconnect();
      } catch (_) {}
    }
    await store.write(d);
    emit(PrinterState(device: d));
  }

  /// Kirim [bytes] ke printer pilihan. Gagal → [PrinterException] dengan pesan untuk staf.
  Future<void> printBytes(List<int> bytes) async {
    final d = state.device;
    if (d == null) throw const PrinterException('Pilih printer dulu.');
    if (state.busy) return;
    emit(PrinterState(device: d, busy: true));
    try {
      await _ready();
      if (!await port.isConnected() && !await port.connect(d.address)) {
        throw PrinterException(
          'Printer "${d.name}" tidak tersambung. Pastikan printer menyala, dekat dengan HP, '
          'dan tidak sedang tersambung ke HP lain.',
        );
      }
      if (!await port.write(bytes)) {
        throw const PrinterException('Gagal mengirim ke printer. Coba lagi.');
      }
    } on PrinterException {
      rethrow;
    } catch (_) {
      throw const PrinterException('Printer tidak bisa dipakai. Matikan lalu nyalakan printer, lalu coba lagi.');
    } finally {
      if (!isClosed) emit(PrinterState(device: d));
    }
  }
}
