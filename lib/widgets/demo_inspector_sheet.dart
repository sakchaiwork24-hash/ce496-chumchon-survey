import 'package:material_ui/material_ui.dart';

import '../config/app_config.dart';
import '../services/api_service.dart';
import '../services/local_storage_service.dart';
import 'error_diagnostics_sheet.dart';

/// Bottom sheet allowing the presenter (or instructor during live grading)
/// to inspect/change `X-Team-ID`, trigger any of the error scenarios (including
/// partial section failure & single-item corruption), open the Error Diagnostics
/// Log, or reset local persistence for a fresh demo run.
class DemoInspectorSheet extends StatefulWidget {
  const DemoInspectorSheet({
    super.key,
    required this.api,
    required this.storage,
    required this.onApplied,
  });

  final CommunitySurveyApiService api;
  final LocalStorageService storage;
  final VoidCallback onApplied;

  @override
  State<DemoInspectorSheet> createState() => _DemoInspectorSheetState();
}

class _DemoInspectorSheetState extends State<DemoInspectorSheet> {
  late TextEditingController _teamController;
  late DemoFaultMode _selectedMode;
  int _bookmarkCount = 0;
  int _voteCount = 0;

  @override
  void initState() {
    super.initState();
    _teamController = TextEditingController(text: widget.api.teamId);
    _selectedMode = widget.api.faultMode;
    _loadLocalCounts();
  }

  Future<void> _loadLocalCounts() async {
    final bm = await widget.storage.getBookmarkedSurveyIds();
    final issues = await widget.storage.getUpvotedIssueIds();
    final polls = await widget.storage.getPollVotes();
    if (!mounted) return;
    setState(() {
      _bookmarkCount = bm.length;
      _voteCount = issues.length + polls.length;
    });
  }

  @override
  void dispose() {
    _teamController.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final nextTeam = _teamController.text.trim();
    widget.api.teamId = nextTeam;
    widget.api.faultMode = _selectedMode;
    await widget.storage.saveTeamId(
      nextTeam == AppConfig.defaultTeamId ? '' : nextTeam,
    );
    widget.onApplied();
    if (mounted) Navigator.pop(context);
  }

  Future<void> _resetLocal() async {
    await widget.storage.clearAllLocalData();
    widget.api.teamId = AppConfig.defaultTeamId;
    widget.api.faultMode = DemoFaultMode.normal;
    widget.api.errorLog.clear();
    _teamController.text = AppConfig.defaultTeamId;
    setState(() {
      _selectedMode = DemoFaultMode.normal;
      _bookmarkCount = 0;
      _voteCount = 0;
    });
    widget.onApplied();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ล้างข้อมูลบนเครื่องและ Log เรียบร้อยแล้ว')),
      );
    }
  }

  void _openDiagnostics() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ErrorDiagnosticsSheet(errorLog: widget.api.errorLog),
    );
  }

  @override
  Widget build(BuildContext context) {
    final logCount = widget.api.errorLog.count;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.tune),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'โหมดทดสอบ & Error Diagnostics (CE496)',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                key: const Key('open_diagnostics_from_sheet_btn'),
                onPressed: _openDiagnostics,
                icon: const Icon(Icons.bug_report_outlined, size: 18),
                label: Text('เปิด Error Diagnostics Log (บันทึกแล้ว $logCount รายการ)'),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _teamController,
              decoration: const InputDecoration(
                labelText: 'Header X-Team-ID',
                hintText: 'team-2569-0010',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ActionChip(
                  label: const Text('ใช้ team-2569-0010'),
                  onPressed: () =>
                      setState(() => _teamController.text = AppConfig.defaultTeamId),
                ),
                ActionChip(
                  label: const Text('ใส่รหัสผิด (ทดสอบ HTTP 403)'),
                  onPressed: () =>
                      setState(() => _teamController.text = 'invalid-team-test'),
                ),
              ],
            ),
            const Divider(height: 20),
            Text(
              'จำลองกรณี API ผิดปกติ (ครบทั้งหน้า + พังบางส่วนระดับ Section / Item)',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 4),
            RadioGroup<DemoFaultMode>(
              groupValue: _selectedMode,
              onChanged: (val) {
                if (val != null) setState(() => _selectedMode = val);
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final mode in DemoFaultMode.values)
                    RadioListTile<DemoFaultMode>(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: mode,
                      title: Text(mode.labelTh),
                    ),
                ],
              ),
            ),
            const Divider(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'ข้อมูลบนเครื่อง: ปักหมุด $_bookmarkCount • โหวต $_voteCount',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                TextButton.icon(
                  onPressed: _resetLocal,
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('ล้าง Local'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _apply,
                icon: const Icon(Icons.check),
                label: const Text('บันทึกและรีโหลดข้อมูล'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
