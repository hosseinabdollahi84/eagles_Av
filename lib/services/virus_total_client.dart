import 'dart:convert';

import 'package:dio/dio.dart';

import '../models/scan_report.dart';
import 'online_exception.dart';

/// VirusTotal API v3. The free tier allows four requests a minute, so polling is slow
/// on purpose.
class VirusTotalClient {
  VirusTotalClient(
    this._dio, {
    required String apiKey,
    this.pollEvery = const Duration(seconds: 20),
    this.giveUpAfter = const Duration(minutes: 6),
  }) : _options = Options(headers: {'x-apikey': apiKey});

  static const _base = 'https://www.virustotal.com/api/v3';
  static const _service = 'VirusTotal';

  /// Larger files need a one-time upload address.
  static const _directUploadLimit = 32 * 1024 * 1024;
  static const _uploadLimit = 650 * 1024 * 1024;

  final Dio _dio;
  final Options _options;
  final Duration pollEvery;
  final Duration giveUpAfter;

  /// What the engines said about this exact file, or null if it was never submitted.
  Future<CloudResult?> lookup(String sha256, {CancelToken? cancel}) async {
    try {
      final data = await _get('/files/$sha256', cancel);
      return _parse(data['attributes'] as Map<String, dynamic>);
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      if (e.response?.statusCode == 404) return null;
      throw OnlineException.from(e, _service);
    }
  }

  /// What the engines said about this link, or null if nobody ever asked.
  Future<CloudResult?> lookupUrl(Uri url, {CancelToken? cancel}) async {
    // VirusTotal names a link by its base64 form without padding.
    final id = base64Url.encode(utf8.encode('$url')).replaceAll('=', '');
    try {
      final data = await _get('/urls/$id', cancel);
      return _parse(data['attributes'] as Map<String, dynamic>);
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      if (e.response?.statusCode == 404) return null;
      throw OnlineException.from(e, _service);
    }
  }

  /// Submits the file and waits for the engines. Returns null if they need longer
  /// than [giveUpAfter].
  Future<CloudResult?> submit(
    String path, {
    required String sha256,
    required int size,
    void Function(double progress)? onUpload,
    CancelToken? cancel,
  }) async {
    if (size > _uploadLimit) {
      throw const OnlineException('The file is too large for $_service.');
    }
    try {
      final address = size < _directUploadLimit
          ? '$_base/files'
          : (await _dio.get<Map<String, dynamic>>(
                  '$_base/files/upload_url',
                  options: _options,
                  cancelToken: cancel,
                )).data!['data']
                as String;
      final response = await _dio.post<Map<String, dynamic>>(
        address,
        data: FormData.fromMap({
          'file': await MultipartFile.fromFile(path, filename: 'app.apk'),
        }),
        options: _options,
        cancelToken: cancel,
        onSendProgress: (sent, total) {
          if (total > 0) onUpload?.call(sent / total);
        },
      );
      final id = (response.data!['data'] as Map<String, dynamic>)['id'];

      final waited = Stopwatch()..start();
      while (waited.elapsed < giveUpAfter) {
        await _pause(cancel);
        final analysis = await _get('/analyses/$id', cancel);
        final attributes = analysis['attributes'] as Map<String, dynamic>;
        if (attributes['status'] == 'completed') {
          return await lookup(sha256, cancel: cancel);
        }
      }
      return null;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw OnlineException.from(e, _service);
    }
  }

  /// Adds what the app did in a sandbox. Most files have no such report, so a missing
  /// one is not an error.
  Future<CloudResult> addActivity(
    CloudResult result,
    String sha256, {
    CancelToken? cancel,
  }) async {
    try {
      final data = await _get('/files/$sha256/behaviour_summary', cancel);
      return result.withActivity(
        hosts: _hosts(data),
        behaviours: _behaviours(data),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      return result;
    }
  }

  Future<Map<String, dynamic>> _get(String path, CancelToken? cancel) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '$_base$path',
      options: _options,
      cancelToken: cancel,
    );
    return response.data!['data'] as Map<String, dynamic>;
  }

  Future<void> _pause(CancelToken? cancel) async {
    final wait = Future<void>.delayed(pollEvery);
    if (cancel == null) return wait;
    await Future.any([wait, cancel.whenCancel]);
    cancel.throwIfCancelled();
  }

  static CloudResult? _parse(Map<String, dynamic> attributes) {
    final stats = attributes['last_analysis_stats'] as Map<String, dynamic>?;
    if (stats == null) return null;
    int count(String key) => stats[key] as int? ?? 0;

    final total =
        count('malicious') +
        count('suspicious') +
        count('undetected') +
        count('harmless');
    // A file that is still in the queue has a report with nothing in it.
    if (total == 0) return null;

    final results = attributes['last_analysis_results'] as Map? ?? const {};
    final threat = attributes['popular_threat_classification'] as Map?;
    return CloudResult(
      malicious: count('malicious'),
      suspicious: count('suspicious'),
      total: total,
      label: threat?['suggested_threat_label'] as String?,
      engines: {
        for (final MapEntry(:key, :value) in results.entries)
          if (value is Map && value['category'] == 'malicious')
            '$key': '${value['result'] ?? 'Malicious'}',
      },
    );
  }

  static List<String> _hosts(Map<String, dynamic> data) {
    final hosts = <String>{
      for (final item in _maps(data['dns_lookups'])) ?_text(item['hostname']),
      for (final item in _maps(data['http_conversations']))
        ?Uri.tryParse('${item['url']}')?.host,
      for (final item in _maps(data['ip_traffic']))
        ?_text(item['destination_ip']),
    }..remove('');
    return hosts.take(30).toList();
  }

  static List<String> _behaviours(Map<String, dynamic> data) => {
    for (final item in _maps(data['signature_matches']))
      ?_text(item['description'] ?? item['name']),
    for (final item in _maps(data['mitre_attack_techniques']))
      ?_text(item['signature_description']),
  }.take(20).toList();

  static Iterable<Map<dynamic, dynamic>> _maps(Object? value) =>
      value is List ? value.whereType<Map<dynamic, dynamic>>() : const [];

  static String? _text(Object? value) =>
      value is String && value.isNotEmpty ? value : null;
}

extension on CancelToken {
  void throwIfCancelled() {
    final error = cancelError;
    if (error != null) throw error;
  }
}
