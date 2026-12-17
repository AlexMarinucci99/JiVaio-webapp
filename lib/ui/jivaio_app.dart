import 'package:flutter/material.dart';

import 'reveal.dart';

import '../i18n/app_language.dart';

import '../data/jivaio_store.dart';
import '../theme/jivaio_theme.dart';

class PublicScaffold extends StatelessWidget {
  const PublicScaffold({
    required this.store,
    required this.child,
    this.flatNavigation = false,
    super.key,
  });

  final JivaioStore store;
  final Widget child;
  final bool flatNavigation;

  @override
  Widget build(BuildContext context) {
    final path = ModalRoute.of(context)?.settings.name ?? '/';
    final selected = path.startsWith('/line') ? '/lines' : path;
    final base = Theme.of(context);
    return Theme(
      data: base.copyWith(
        scaffoldBackgroundColor: const Color(0xFFF5F8FC),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: JivaioColors.border),
          ),
        ),
      ),
      child: Scaffold(
        extendBody: false,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _TopNavigation(selected: selected),
              AnimatedBuilder(
                animation: store,
                builder: (context, _) => store.loadError == null
                    ? const SizedBox.shrink()
                    : MaterialBanner(
                        content: TText(store.loadError!),
                        actions: [
                          TextButton(
                            onPressed: () => store.refreshCloud(),
                            child: const TText('Riprova'),
                          ),
                        ],
                      ),
              ),
              Expanded(child: child),
            ],
          ),
        ),
        bottomNavigationBar: _MobileNavigation(
          selected: selected,
          flat: flatNavigation,
        ),
      ),
    );
  }
}

class _TopNavigation extends StatelessWidget {
  const _TopNavigation({required this.selected});
  final String selected;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 800 ||
            MediaQuery.textScalerOf(context).scale(16) > 20) {
          return const _Header(compact: true);
        }
        return _Header(
          compact: false,
          links: [
            _NavLink(label: 'Home', route: '/', selected: selected == '/'),
            _NavLink(
              label: 'Linee',
              route: '/lines',
              selected: selected == '/lines',
            ),
            _NavLink(
              label: 'Avvisi',
              route: '/alerts',
              selected: selected == '/alerts',
            ),
          ],
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.compact, this.links = const []});
  final bool compact;
  final List<Widget> links;
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: JivaioColors.border)),
        boxShadow: [
          BoxShadow(
            color: Color(0x08102E52),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1248),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 16 : 24,
              vertical: compact ? 8 : 14,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(80, 48),
                      ),
                      onPressed: () => _go(context, '/'),
                      child: Text.rich(
                        const TextSpan(
                          text: 'Ji',
                          children: [
                            TextSpan(
                              text: 'Vaio',
                              style: TextStyle(color: JivaioColors.blue),
                            ),
                          ],
                        ),
                        semanticsLabel: tr(context, 'JiVaio'),
                        textDirection: TextDirection.ltr,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontSize: compact ? 28 : 32,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -1.6,
                          color: JivaioColors.navy,
                        ),
                      ),
                    ),
                  ),
                ),
                if (!compact)
                  DecoratedBox(
                    decoration: const ShapeDecoration(
                      color: JivaioColors.page,
                      shape: StadiumBorder(),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: links,
                      ),
                    ),
                  ),
                const Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: LanguageButton(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void _go(BuildContext context, String path) {
  if (ModalRoute.of(context)?.settings.name != path) {
    Navigator.of(context).pushReplacementNamed(path);
  }
}

class _NavLink extends StatelessWidget {
  const _NavLink({
    required this.label,
    required this.route,
    required this.selected,
  });
  final String label;
  final String route;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: TextButton(
        onPressed: () => _go(context, route),
        style: TextButton.styleFrom(
          foregroundColor: selected ? Colors.white : JivaioColors.secondary,
          backgroundColor: selected ? JivaioColors.blue : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          shape: const StadiumBorder(),
          textStyle: TextStyle(
            fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
            fontSize: 15,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(switch (route) {
              '/' => Icons.home_outlined,
              '/lines' => Icons.format_list_bulleted_rounded,
              _ => Icons.campaign_outlined,
            }, size: 20),
            const SizedBox(width: 8),
            TText(label),
          ],
        ),
      ),
    );
  }
}

class _MobileNavigation extends StatelessWidget {
  const _MobileNavigation({required this.selected, required this.flat});
  final String selected;
  final bool flat;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (MediaQuery.sizeOf(context).width >= 800 &&
            MediaQuery.textScalerOf(context).scale(16) <= 20) {
          return const SizedBox.shrink();
        }
        final index = switch (selected) {
          '/lines' => 1,
          '/alerts' => 2,
          _ => 0,
        };
        const labels = ['Home', 'Linee', 'Avvisi'];
        const routes = ['/', '/lines', '/alerts'];
        const icons = [
          Icons.home_outlined,
          Icons.format_list_bulleted_rounded,
          Icons.campaign_outlined,
        ];
        return SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: flat
                      ? null
                      : const [
                          BoxShadow(
                            color: Color(0x14182C45),
                            blurRadius: 16,
                            offset: Offset(0, 4),
                          ),
                        ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Material(
                    color: Colors.white,
                    child: Container(
                      decoration: BoxDecoration(
                        color: JivaioColors.surface,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: JivaioColors.surface.withValues(alpha: .90),
                        ),
                      ),
                      padding: const EdgeInsets.all(3),
                      child: Row(
                        children: [
                          for (var i = 0; i < labels.length; i++)
                            Expanded(
                              child: Semantics(
                                selected: i == index,
                                child: TextButton(
                                  onPressed: () => _go(context, routes[i]),
                                  style: TextButton.styleFrom(
                                    foregroundColor: i == index
                                        ? JivaioColors.navy
                                        : JivaioColors.secondary,
                                    backgroundColor: i == index
                                        ? JivaioColors.blue.withValues(
                                            alpha: .11,
                                          )
                                        : Colors.transparent,
                                    minimumSize: const Size(48, 52),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 4,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(24),
                                    ),
                                    textStyle: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(icons[i], size: 22),
                                      const SizedBox(height: 2),
                                      TText(labels[i], maxLines: 1),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class PageFrame extends StatelessWidget {
  const PageFrame({
    required this.child,
    super.key,
    this.width = 1200,
    this.padding = const EdgeInsets.fromLTRB(24, 28, 24, 52),
  });
  final Widget child;
  final double width;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding:
          (MediaQuery.sizeOf(context).width < 650
                  ? const EdgeInsets.fromLTRB(14, 16, 14, 32)
                  : padding)
              .add(
                EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
              ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    );
  }
}

class PageHeading extends StatelessWidget {
  const PageHeading({
    required this.title,
    required this.subtitle,
    super.key,
    this.trailing,
  });
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      runAlignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 16,
      runSpacing: 14,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Reveal(
                child: Semantics(
                  header: true,
                  child: TText(
                    title,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Reveal(
                delayMs: 80,
                child: TText(
                  subtitle,
                  style: Theme.of(context).textTheme.bodyLarge
                      ?.copyWith(color: JivaioColors.secondary),
                ),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class PreviewNotice extends StatelessWidget {
  const PreviewNotice({required this.store, super.key});
  final JivaioStore store;

  @override
  Widget build(BuildContext context) {
    return Reveal(
      delayMs: 110,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: const Color(0xfffff6e5),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: JivaioColors.noticeBorder),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.info_outline,
              size: 19,
              color: JivaioColors.noticeText,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: TText(
                store.usesCloud
                    ? 'Orari in aggiornamento: verifica eventuali variazioni sui canali ufficiali AMA.'
                    : 'Dati di anteprima: gli orari locali provengono da un archivio precedente e vanno aggiornati prima della pubblicazione.',
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: JivaioColors.noticeText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
