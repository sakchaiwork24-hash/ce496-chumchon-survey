import 'package:material_ui/material_ui.dart';

import 'config/app_config.dart';
import 'models/issue.dart';
import 'models/survey.dart';
import 'screens/dashboard_tab.dart';
import 'screens/issues_tab.dart';
import 'screens/polls_tab.dart';
import 'screens/surveys_tab.dart';
import 'services/api_service.dart';
import 'services/error_log_service.dart';
import 'services/local_storage_service.dart';
import 'widgets/demo_inspector_sheet.dart';
import 'widgets/error_diagnostics_sheet.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Capture Flutter framework / widget build errors into the in-app Error
  // Diagnostics Log so even UI-level faults can be localized immediately.
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    ErrorLogService.instance.recordFlutterError(details);
    if (previousOnError != null) {
      previousOnError(details);
    } else {
      FlutterError.presentError(details);
    }
  };

  runApp(ChumchonSurveyApp());
}

class ChumchonSurveyApp extends StatelessWidget {
  ChumchonSurveyApp({
    super.key,
    CommunitySurveyApiService? apiService,
    LocalStorageService? storageService,
  })  : apiService = apiService ?? CommunitySurveyApiService(),
        storageService = storageService ?? LocalStorageService();

  final CommunitySurveyApiService apiService;
  final LocalStorageService storageService;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0F766E),
      brightness: Brightness.light,
    );

    return MaterialApp(
      title: 'เสียงชุมชน · แมวอ้วนน',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
        ),
      ),
      home: HomeShell(api: apiService, storage: storageService),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.api,
    required this.storage,
  });

  final CommunitySurveyApiService api;
  final LocalStorageService storage;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tabIndex = 0;
  int _refreshSignal = 0;

  // Cross-tab workflow handoffs (F3 Issue -> F4 Poll, F5 Low-Score -> F3 Issue)
  CommunityIssue? _pendingPollIssue;
  int _pollHandoffToken = 0;
  Survey? _pendingIssueSurvey;
  int _issueHandoffToken = 0;

  @override
  void initState() {
    super.initState();
    _restoreSavedTeamId();
  }

  Future<void> _restoreSavedTeamId() async {
    final saved = await widget.storage.getSavedTeamId();
    if (saved != null && saved.isNotEmpty && mounted) {
      setState(() {
        widget.api.teamId = saved;
        _refreshSignal++;
      });
    }
  }

  void _triggerRefresh() {
    setState(() => _refreshSignal++);
  }

  void _escalateIssueToPoll(CommunityIssue issue) {
    setState(() {
      _pendingPollIssue = issue;
      _pollHandoffToken++;
      _tabIndex = 1; // Switch directly to PollsTab
    });
  }

  void _proposeIssueForSurvey(Survey survey) {
    setState(() {
      _pendingIssueSurvey = survey;
      _issueHandoffToken++;
      _tabIndex = 2; // Switch directly to IssuesTab
    });
  }

  Future<void> _openDemoInspector() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DemoInspectorSheet(
        api: widget.api,
        storage: widget.storage,
        onApplied: _triggerRefresh,
      ),
    );
  }

  Future<void> _openDiagnostics() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ErrorDiagnosticsSheet(errorLog: widget.api.errorLog),
    );
  }

  static const _titles = [
    'แบบสำรวจชุมชน',
    'โพลโหวตชุมชน',
    'ประเด็นปรับปรุงชุมชน',
    'สรุปผลความพึงพอใจ',
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDemoModeActive = widget.api.faultMode != DemoFaultMode.normal ||
        widget.api.teamId != AppConfig.defaultTeamId;

    final bodyContent = Column(
      children: [
        if (isDemoModeActive)
          Material(
            color: scheme.tertiaryContainer,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.science_outlined,
                      size: 18, color: scheme.onTertiaryContainer),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'โหมดทดสอบ: ${widget.api.faultMode.labelTh} • Team: ${widget.api.teamId}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: scheme.onTertiaryContainer,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        widget.api.faultMode = DemoFaultMode.normal;
                        widget.api.teamId = AppConfig.defaultTeamId;
                        _refreshSignal++;
                      });
                    },
                    child: const Text('คืนค่าปกติ'),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: IndexedStack(
            index: _tabIndex,
            children: [
              SurveysTab(
                api: widget.api,
                storage: widget.storage,
                refreshSignal: _refreshSignal,
                onDataMutated: _triggerRefresh,
                onOpenDiagnostics: _openDiagnostics,
              ),
              PollsTab(
                api: widget.api,
                storage: widget.storage,
                refreshSignal: _refreshSignal,
                onDataMutated: _triggerRefresh,
                onOpenDiagnostics: _openDiagnostics,
                prefillIssue: _pendingPollIssue,
                prefillToken: _pollHandoffToken,
              ),
              IssuesTab(
                api: widget.api,
                storage: widget.storage,
                refreshSignal: _refreshSignal,
                onDataMutated: _triggerRefresh,
                onOpenDiagnostics: _openDiagnostics,
                onEscalateToPoll: _escalateIssueToPoll,
                prefillSurvey: _pendingIssueSurvey,
                prefillToken: _issueHandoffToken,
              ),
              DashboardTab(
                api: widget.api,
                refreshSignal: _refreshSignal,
                onOpenDiagnostics: _openDiagnostics,
                onProposeIssueForSurvey: _proposeIssueForSurvey,
              ),
            ],
          ),
        ),
      ],
    );

    final scaffold = Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _titles[_tabIndex],
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            Text(
              'เสียงชุมชน • แมวอ้วนน (${widget.api.teamId})',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
        actions: [
          ValueListenableBuilder<int>(
            valueListenable: widget.api.errorLog.version,
            builder: (context, _, _) {
              final errCount = widget.api.errorLog.count;
              return IconButton(
                key: const Key('error_diagnostics_btn'),
                tooltip: 'บันทึกจุดผิดพลาด (Error Diagnostics Log)',
                onPressed: _openDiagnostics,
                icon: Badge(
                  isLabelVisible: errCount > 0,
                  label: Text('$errCount'),
                  child: Icon(
                    Icons.bug_report_outlined,
                    color: errCount > 0 ? scheme.error : null,
                  ),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'รีเฟรชข้อมูลจาก API',
            onPressed: _triggerRefresh,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            key: const Key('demo_inspector_btn'),
            tooltip: 'โหมดทดสอบ Error & Team ID',
            onPressed: _openDemoInspector,
            icon: Icon(
              Icons.tune,
              color: isDemoModeActive ? scheme.error : null,
            ),
          ),
        ],
      ),
      body: bodyContent,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'สำรวจ',
          ),
          NavigationDestination(
            icon: Icon(Icons.how_to_vote_outlined),
            selectedIcon: Icon(Icons.how_to_vote),
            label: 'โพลโหวต',
          ),
          NavigationDestination(
            icon: Icon(Icons.campaign_outlined),
            selectedIcon: Icon(Icons.campaign),
            label: 'ประเด็น',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'สรุปผล',
          ),
        ],
      ),
    );

    // Keep mobile proportions crisp & clean when presenting on wide Chrome Web viewports.
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= 560) return scaffold;
        return ColoredBox(
          color: scheme.surfaceContainerLowest,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(25),
                      blurRadius: 24,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: scaffold,
              ),
            ),
          ),
        );
      },
    );
  }
}
