import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../app/navigation.dart';
import '../app/palette.dart';
import '../app/verdict_text.dart';
import '../models/scan_report.dart';
import '../services/history_service.dart';
import '../widgets/controls.dart';
import '../widgets/report_tile.dart';

/// Every app and file that was checked, with a filter per verdict.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, this.filter});

  final Verdict? filter;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  late Verdict? _filter = widget.filter;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Checked apps')),
    body: Column(
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: Row(
              children: [
                _choice(null, 'All'),
                for (final verdict in Verdict.values)
                  _choice(verdict, verdict.label),
              ],
            ),
          ),
        ),
        Expanded(
          child: Obx(() {
            final reports = Get.find<HistoryService>().reports
                .where((r) => _filter == null || r.verdict == _filter)
                .toList();
            if (reports.isEmpty) {
              return ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: const [
                  EmptyNote(
                    title: 'Nothing here',
                    detail: 'No checked app has this result.',
                  ),
                ],
              );
            }
            return ListView.separated(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              itemCount: reports.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, index) => ReportTile(
                report: reports[index],
                onTap: () => openReport(reports[index]),
              ),
            );
          }),
        ),
      ],
    ),
  );

  Widget _choice(Verdict? verdict, String label) {
    final palette = Palette.of(context);
    final tone = verdict == null ? palette.lilac : palette.forVerdict(verdict);
    final isOn = _filter == verdict;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: isOn,
        showCheckmark: false,
        onSelected: (_) => setState(() => _filter = verdict),
        backgroundColor: palette.surface,
        selectedColor: tone.fill,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        labelStyle: Theme.of(context).textTheme.labelMedium!.copyWith(
          color: isOn ? tone.ink : palette.inkSoft,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      ),
    );
  }
}
