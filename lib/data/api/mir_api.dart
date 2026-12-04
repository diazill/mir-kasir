import 'dart:math';

import 'package:dio/dio.dart';

/// Alamat API Laravel. Ganti saat build:
/// `flutter run --dart-define=MIR_API_URL=http://10.0.2.2:8000/api/v1`
const kMirApiUrl = String.fromEnvironment('MIR_API_URL', defaultValue: 'https://www.mirpakanternak.store/api/v1');

/// Kesalahan API dengan pesan yang siap ditampilkan ke staf.
/// [code] mengikuti backend (`{code, message}`), mis. `STOK_TIDAK_CUKUP`,
/// atau kode lokal `TIDAK_ADA_KONEKSI` / `WAKTU_HABIS` / `SERVER_GAGAL`.
/// Aplikasi memeriksa [code], bukan status HTTP (status bisa berbeda antar endpoint).
class ApiException implements Exception {
  const ApiException(this.code, this.message, {this.status, this.details, this.errors});
  final String code;
  final String message;
  final int? status;

  /// Isi `details` dari server (mis. pemilik barcode pada `BARCODE_SUDAH_DIPAKAI`).
  final Map<String, dynamic>? details;

  /// Pesan validasi per kolom (422 `errors`), mis. `{'price': ['Harga di luar batas wajar.']}`.
  final Map<String, List<String>>? errors;

  /// Pesan pertama untuk [field], untuk ditampilkan di bawah kolomnya.
  String? fieldError(String field) => errors?[field]?.firstOrNull;

  /// Gagal karena jaringan: aman dicoba ulang dengan kunci idempotensi yang sama.
  bool get isNetwork => code == 'TIDAK_ADA_KONEKSI' || code == 'WAKTU_HABIS';

  @override
  String toString() => 'ApiException($code, $message)';
}

/// UUID v4 untuk header `Idempotency-Key` (tanpa paket tambahan).
String newIdempotencyKey() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

/// Klien HTTP ke Laravel. Satu instance dipakai seluruh aplikasi.
class MirApi {
  MirApi({Dio? dio, String baseUrl = kMirApiUrl})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: baseUrl,
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 30),
              sendTimeout: const Duration(seconds: 60),
              headers: const {'Accept': 'application/json'},
            ),
          );

  final Dio _dio;

  /// Token Sanctum dari login; null = belum masuk.
  String? token;

  /// Kode perangkat terdaftar (mis. `K01`), dikirim sebagai `X-Device-Code`.
  String? deviceCode;

  /// Dipanggil saat server menjawab 401 untuk request yang membawa token
  /// (token habis atau dicabut admin) → aplikasi kembali ke layar masuk.
  void Function()? onUnauthorized;

  Map<String, String> _headers([Map<String, String>? extra]) => {
    if (token != null) 'Authorization': 'Bearer $token',
    if (deviceCode != null && deviceCode!.isNotEmpty) 'X-Device-Code': deviceCode!,
    ...?extra,
  };

  Future<Map<String, dynamic>> _send(Future<Response<Object?>> Function(Options o) call, Options o) async {
    try {
      final res = await call(o);
      final data = res.data;
      if (data is Map<String, dynamic>) return data;
      throw const ApiException('RESPON_TIDAK_VALID', 'Jawaban server tidak bisa dibaca.');
    } on DioException catch (e) {
      final ex = toApiException(e);
      if (ex.status == 401 && token != null) onUnauthorized?.call();
      throw ex;
    }
  }

  /// GET yang mengembalikan objek JSON; semua kegagalan jadi [ApiException].
  Future<Map<String, dynamic>> getJson(String path, {Map<String, dynamic>? query}) =>
      _send((o) => _dio.get<Object?>(path, queryParameters: query, options: o), Options(headers: _headers()));

  Future<Map<String, dynamic>> postJson(String path, Object? body, {Map<String, String>? headers}) =>
      _send((o) => _dio.post<Object?>(path, data: body, options: o), Options(headers: _headers(headers)));

  Future<Map<String, dynamic>> putJson(String path, Object? body, {Map<String, String>? headers}) =>
      _send((o) => _dio.put<Object?>(path, data: body, options: o), Options(headers: _headers(headers)));

  Future<Map<String, dynamic>> patchJson(String path, Object? body, {Map<String, String>? headers}) =>
      _send((o) => _dio.patch<Object?>(path, data: body, options: o), Options(headers: _headers(headers)));

  /// Unggah berkas (multipart/form-data). [onProgress] 0..1.
  Future<Map<String, dynamic>> postForm(String path, FormData form, {void Function(double)? onProgress}) => _send(
    (o) => _dio.post<Object?>(
      path,
      data: form,
      options: o,
      onSendProgress: onProgress == null ? null : (sent, total) => onProgress(total <= 0 ? 0 : sent / total),
    ),
    Options(headers: _headers()),
  );
}

ApiException toApiException(DioException e) {
  switch (e.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.sendTimeout:
      return const ApiException('WAKTU_HABIS', 'Server terlalu lama menjawab. Periksa sinyal lalu coba lagi.');
    case DioExceptionType.connectionError:
      return const ApiException('TIDAK_ADA_KONEKSI', 'Tidak ada koneksi internet. Periksa Wi-Fi atau data seluler.');
    case DioExceptionType.badResponse:
      final status = e.response?.statusCode;
      final body = e.response?.data;
      if (body is Map && body['message'] is String) {
        final details = body['details'];
        return ApiException(
          body['code'] is String ? body['code'] as String : 'HTTP_$status',
          _firstValidationMessage(body) ?? body['message'] as String,
          status: status,
          details: details is Map<String, dynamic> ? details : null,
          errors: _validationErrors(body),
        );
      }
      return ApiException(
        'SERVER_GAGAL',
        'Server sedang bermasalah (kode $status). Coba lagi sebentar.',
        status: status,
      );
    default:
      return const ApiException('TIDAK_ADA_KONEKSI', 'Gagal menghubungi server. Coba lagi.');
  }
}

Map<String, List<String>>? _validationErrors(Map body) {
  final errors = body['errors'];
  if (errors is! Map) return null;
  return {
    for (final e in errors.entries)
      if (e.value is List) '${e.key}': [for (final m in e.value as List) '$m'],
  };
}

/// Untuk 422 validasi: pesan field pertama lebih jelas daripada "Data tidak valid".
String? _firstValidationMessage(Map body) {
  final errors = body['errors'];
  if (errors is! Map) return null;
  for (final v in errors.values) {
    if (v is List && v.isNotEmpty && v.first is String) return v.first as String;
  }
  return null;
}
