import 'package:get/get.dart';

import '../services/app_catalog.dart';

/// The searchable list of installed apps.
class AppListController extends GetxController {
  final _apps = <InstalledApp>[].obs;
  final query = ''.obs;
  final includeSystem = false.obs;
  final isLoading = true.obs;

  int get total => _apps.length;

  /// Apps that match the search, grouped by first letter.
  Map<String, List<InstalledApp>> get groups {
    final search = query.value.trim().toLowerCase();
    final result = <String, List<InstalledApp>>{};
    for (final app in _apps) {
      if (search.isEmpty ||
          app.name.toLowerCase().contains(search) ||
          app.packageName.toLowerCase().contains(search)) {
        result.putIfAbsent(_groupOf(app.name), () => []).add(app);
      }
    }
    return result;
  }

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    isLoading.value = true;
    _apps.assignAll(
      await Get.find<AppCatalog>().load(includeSystem: includeSystem.value),
    );
    isLoading.value = false;
  }

  void toggleSystem() {
    includeSystem.toggle();
    load();
  }

  /// Letters of any alphabet get their own group. Digits and symbols share one.
  static String _groupOf(String name) {
    final first = String.fromCharCode(name.runes.first).toUpperCase();
    return RegExp(r'\p{L}', unicode: true).hasMatch(first) ? first : '#';
  }
}
