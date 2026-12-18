import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'i18n/app_language.dart';

import 'data/jivaio_store.dart';
import 'data/supabase_config.dart';
import 'theme/jivaio_theme.dart';
import 'ui/admin_access_page.dart' deferred as admin;
import 'ui/desktop_scroll_behavior.dart';
import 'ui/public_pages.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Sul web Flutter crea l'albero accessibile solo dopo un clic su un
  // pulsante nascosto: lo attiviamo subito per lettori di schermo e
  // navigazione da tastiera.
  if (kIsWeb) SemanticsBinding.instance.ensureSemantics();
  final (_, language) = await (
    SupabaseConfig.initialize(),
    AppLanguage.load(),
  ).wait;
  runApp(JivaioRoot(language: language));
}

class JivaioRoot extends StatefulWidget {
  const JivaioRoot({required this.language, super.key});

  final AppLanguage language;

  @override
  State<JivaioRoot> createState() => _JivaioRootState();
}

class _JivaioRootState extends State<JivaioRoot> {
  late final JivaioStore _store;
  final SectionRouteObserver _sectionRoutes = SectionRouteObserver();

  @override
  void initState() {
    super.initState();
    _store = JivaioStore()..load();
  }

  @override
  void dispose() {
    _store.dispose();
    super.dispose();
  }

  Route<dynamic> _route(RouteSettings settings) {
    final name = settings.name ?? '/';
    final detail = name.startsWith('/line/');
    if (detail || name == '/' || name == '/lines' || name == '/alerts') {
      return PageRouteBuilder<void>(
        settings: settings,
        transitionDuration: const Duration(milliseconds: 240),
        reverseTransitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (context, animation, secondaryAnimation) => switch (name) {
          _ when detail => LineDetailPage(
            store: _store,
            lineId: Uri.decodeComponent(name.substring('/line/'.length)),
          ),
          '/lines' => LinesPage(store: _store),
          '/alerts' => AlertsPage(store: _store),
          _ => HomePage(store: _store),
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          if (MediaQuery.disableAnimationsOf(context)) return child;
          final curve = animation.drive(CurveTween(curve: Curves.easeOutCubic));
          return FadeTransition(
            opacity: curve,
            child: SlideTransition(
              textDirection: Directionality.of(context),
              position: Tween<Offset>(
                begin: detail ? const Offset(.035, 0) : const Offset(0, .012),
                end: Offset.zero,
              ).animate(curve),
              child: child,
            ),
          );
        },
      );
    }
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => name == '/admin'
          ? _AdminRoute(store: _store)
          : HomePage(store: _store),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LanguageScope(
      language: widget.language,
      child: AnimatedBuilder(
        animation: widget.language,
        builder: (context, _) => MaterialApp(
          locale: Locale(widget.language.code),
          supportedLocales: languageNames.keys.map(Locale.new),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          title: tr(context, 'JiVaio · Linee e orari'),
          debugShowCheckedModeBanner: false,
          theme: buildJivaioTheme(),
          scrollBehavior: SectionScrollBehavior(_sectionRoutes),
          navigatorObservers: [_sectionRoutes],
          onGenerateRoute: _route,
          initialRoute: '/',
        ),
      ),
    );
  }
}

// Keep the management UI out of the passenger's initial download.
class _AdminRoute extends StatefulWidget {
  const _AdminRoute({required this.store});
  final JivaioStore store;

  @override
  State<_AdminRoute> createState() => _AdminRouteState();
}

class _AdminRouteState extends State<_AdminRoute> {
  late Future<void> _loading = admin.loadLibrary();

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _loading,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done &&
          !snapshot.hasError) {
        return admin.AdminAccessPage(store: widget.store);
      }
      return Scaffold(
        body: Center(
          child: snapshot.hasError
              ? FilledButton(
                  onPressed: () =>
                      setState(() => _loading = admin.loadLibrary()),
                  child: const TText('Riprova'),
                )
              : const CircularProgressIndicator(),
        ),
      );
    },
  );
}
