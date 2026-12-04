import 'package:mirkasir/core/printing/printer.dart';

/// Printer Bluetooth palsu untuk tes: mencatat semua yang dikirim.
class FakePrinterPort implements PrinterPort {
  FakePrinterPort({
    this.permission = true,
    this.bluetooth = true,
    this.connectOk = true,
    this.devices = const [PrinterDevice('RPP-80', '66:02:BD:06:18:7B')],
  });

  bool permission;
  bool bluetooth;
  bool connectOk;
  List<PrinterDevice> devices;
  bool connected = false;
  final writes = <List<int>>[];

  @override
  Future<bool> requestPermission() async => permission;
  @override
  Future<bool> bluetoothOn() async => bluetooth;
  @override
  Future<List<PrinterDevice>> paired() async => devices;
  @override
  Future<bool> isConnected() async => connected;
  @override
  Future<bool> connect(String address) async => connected = connectOk;
  @override
  Future<bool> write(List<int> bytes) async {
    writes.add(bytes);
    return true;
  }

  @override
  Future<void> disconnect() async => connected = false;
}
