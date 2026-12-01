import 'package:material_ui/material_ui.dart';

import 'config/app_config.dart';
import 'screens/dashboard_tab.dart';
import 'screens/issues_tab.dart';
import 'screens/polls_tab.dart';
import 'screens/surveys_tab.dart';
import 'services/api_service.dart';
import 'services/local_storage_service.dart';
import 'widgets/demo_inspector_sheet.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
              ),
              PollsTab(
                api: widget.api,
                storage: widget.storage,
                refreshSignal: _refreshSignal,
                onDataMutated: _triggerRefresh,
              ),
              IssuesTab(
                api: widget.api,
                storage: widget.storage,
                refreshSignal: _refreshSignal,
                onDataMutated: _triggerRefresh,
              ),
              DashboardTab(
                api: widget.api,
                refreshSignal: _refreshSignal,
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
