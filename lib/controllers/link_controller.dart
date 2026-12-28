import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../analysis/url_check.dart';
import '../services/link_resolver.dart';
import '../services/online_exception.dart';
import '../services/virus_total_client.dart';

/// The reports for the links in one message, with the optional online checks.
class LinkController extends GetxController {
  LinkController(
    List<UrlReport> reports, {
    required this.resolver,
    this.virusTotal,
  }) : reports = reports.toList().obs;

  final LinkResolver resolver;

  /// Null until the user adds a key.
  final VirusTotalClient? virusTotal;

  final RxList<UrlReport> reports;
  final selected = 0.obs;
  final isBusy = false.obs;
  final note = RxnString();

  final _cancel = CancelToken();

  UrlReport get report => reports[selected.value];

  @override
  void onClose() {
    _cancel.cancel();
    super.onClose();
  }

  void select(int index) {
    selected.value = index;
    note.value = null;
  }

  /// Replaces a short link by the address behind it.
  Future<void> reveal() => _online(() async {
    final target = await resolver.resolve(report.uri);
    reports[selected.value] = UrlCheck.check(target);
  });

  Future<void> askVirusTotal() => _online(() async {
    final result = await virusTotal!.lookupUrl(report.uri, cancel: _cancel);
    if (result == null) {
      note.value = 'VirusTotal has never seen this link.';
    } else {
      reports[selected.value] = report.withCloud(result);
    }
  });

  Future<void> _online(Future<void> Function() work) async {
    isBusy.value = true;
    note.value = null;
    try {
      await work();
    } on OnlineException catch (e) {
      note.value = e.message;
    } on DioException {
      // The page was closed.
    } finally {
      isBusy.value = false;
    }
  }
}
