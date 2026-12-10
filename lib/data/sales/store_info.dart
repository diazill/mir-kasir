import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../api/mir_api.dart';
import '../mock/cart_controller.dart' show CartStore;

/// Kepala struk dari `GET /store` (diatur owner di panel: Pengaturan → Pengaturan Toko).
class StoreInfo extends Equatable {
  const StoreInfo({this.name = 'MIR Pakan Ternak', this.address, this.phone, this.footer = 'Terima kasih'});
  final String name;
  final String? address;
  final String? phone;
  final String footer;

  static StoreInfo fromJson(Map<String, dynamic> j) {
    String? s(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
    return StoreInfo(
      name: s(j['name']) ?? 'MIR Pakan Ternak',
      address: s(j['address']),
      phone: s(j['phone']),
      footer: s(j['receipt_footer']) ?? 'Terima kasih',
    );
  }

  Map<String, Object?> toJson() => {'name': name, 'address': address, 'phone': phone, 'receipt_footer': footer};

  @override
  List<Object?> get props => [name, address, phone, footer];
}

abstract interface class StoreInfoService {
  Future<StoreInfo> fetch();
}

class ApiStoreInfoService implements StoreInfoService {
  ApiStoreInfoService(this._api);
  final MirApi _api;

  @override
  Future<StoreInfo> fetch() async {
    final json = await _api.getJson('/store');
    final data = json['data'];
    return data is Map<String, dynamic> ? StoreInfo.fromJson(data) : const StoreInfo();
  }
}

class DefaultStoreInfoService implements StoreInfoService {
  const DefaultStoreInfoService();
  @override
  Future<StoreInfo> fetch() async => const StoreInfo();
}

/// Info toko untuk struk. Diambil saat masuk; salinan terakhir disimpan di HP
/// supaya struk tetap lengkap walau server sedang tidak terjangkau.
class StoreInfoCubit extends Cubit<StoreInfo> {
  StoreInfoCubit(this._service, {CartStore? cache}) : _cache = cache, super(const StoreInfo());
  final StoreInfoService _service;
  final CartStore? _cache;

  Future<void> restore() async {
    try {
      final raw = await _cache?.read();
      if (raw != null && raw.isNotEmpty && !isClosed) emit(StoreInfo.fromJson(jsonDecode(raw) as Map<String, dynamic>));
    } catch (_) {}
  }

  Future<void> load() async {
    try {
      final info = await _service.fetch();
      if (isClosed) return;
      emit(info);
      await _cache?.write(jsonEncode(info.toJson()));
    } catch (_) {
      // Gagal: tetap pakai salinan terakhir.
    }
  }
}
