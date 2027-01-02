import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'data/app_store.dart';
import 'features/cards/cards_screen.dart';
import 'features/home/home_screen.dart';
import 'features/insights/insights_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/onboarding/splash_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/transfer/transfer_overall_screen.dart';
import 'shared/widgets/finease_widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FinEaseApp());
}

class FinEaseApp extends StatelessWidget {
  const FinEaseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppStore()..init(),
      child: Consumer<AppStore>(
        builder: (_, store, _) => MaterialApp(
          title: 'FinEase',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          locale: Locale(store.localeCode),
          supportedLocales: const [
            Locale('en'),
            Locale('ar'),
          ],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const _RootGate(),
        ),
      ),
    );
  }
}

class _RootGate extends StatefulWidget {
  const _RootGate();

  @override
  State<_RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<_RootGate> with WidgetsBindingObserver {
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<AppStore>().checkInactivityTimeout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();

    if (!_splashDone || !store.initialized) {
      return SplashScreen(
        onFinished: () {
          if (mounted) setState(() => _splashDone = true);
        },
      );
    }

    if (!store.isAuthenticated) {
      return const OnboardingScreen();
    }

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => store.recordUserActivity(),
      child: const _MainShell(),
    );
  }
}

class _MainShell extends StatelessWidget {
  const _MainShell();

  static const _tabs = <Widget>[
    HomeScreen(),
    CardsScreen(),
    TransferOverallScreen(),
    InsightsScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();

    return Scaffold(
      body: IndexedStack(
        index: store.currentTab,
        children: _tabs,
      ),
      bottomNavigationBar: FinEaseBottomNavBar(
        currentIndex: store.currentTab,
        onTap: store.setTab,
      ),
    );
  }
}
