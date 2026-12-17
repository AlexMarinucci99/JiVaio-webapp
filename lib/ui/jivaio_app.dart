import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../i18n/app_language.dart';

import '../data/jivaio_store.dart';
import '../theme/jivaio_theme.dart';

class PublicScaffold extends StatelessWidget {
  const PublicScaffold({
    required this.store,
    required this.child,
    this.showBrandMark = true,
    this.flatNavigation = false,
    super.key,
  });

  final JivaioStore store;
  final Widget child;
  final bool showBrandMark;
  final bool flatNavigation;

  @override
  Widget build(BuildContext context) {
    final path = ModalRoute.of(context)?.settings.name ?? '/';
    final selected = path.startsWith('/line') ? '/lines' : path;
    final base = Theme.of(context);
    return Theme(
      data: base.copyWith(
        scaffoldBackgroundColor: const Color(0xFFF9FAFC),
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
        extendBody: true,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _TopNavigation(
                selected: selected,
                showBrandMark: showBrandMark,
                flat: flatNavigation,
              ),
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
  const _TopNavigation({
    required this.selected,
    required this.showBrandMark,
    required this.flat,
  });
  final String selected;
  final bool showBrandMark;
  final bool flat;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 650) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Container(
              height: 54,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: JivaioColors.border),
              ),
              child: Row(
                textDirection: TextDirection.ltr,
                children: [
                  TText(
                    'JiVaio',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontSize: 21),
                  ),
                  const Spacer(),
                  const LanguageButton(),
                ],
              ),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1320),
              child: Container(
                height: 68,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                decoration: BoxDecoration(
                  color: flat
                      ? Colors.white
                      : Colors.white.withValues(alpha: .93),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: JivaioColors.border),
                  boxShadow: flat
                      ? null
                      : const [
                          BoxShadow(
                            color: Color(0x101B3B6B),
                            blurRadius: 18,
                            offset: Offset(0, 7),
                          ),
                        ],
                ),
                child: Row(
                  children: [
                    TText(
                      'JiVaio',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontSize: 25),
                    ),
                    const SizedBox(width: 32),
                    _NavLink(
                      label: 'Home',
                      route: '/',
                      selected: selected == '/',
                    ),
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
                    const Spacer(),
                    const LanguageButton(),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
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
      padding: const EdgeInsets.only(left: 10),
      child: TextButton(
        onPressed: () => Navigator.of(context).pushReplacementNamed(route),
        style: TextButton.styleFrom(
          foregroundColor: selected
              ? JivaioColors.navy
              : JivaioColors.secondary,
          backgroundColor: selected
              ? JivaioColors.blueLight
              : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 21, vertical: 13),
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
              '/lines' => Icons.directions_bus_outlined,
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
        if (MediaQuery.sizeOf(context).width >= 650) {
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
          Icons.directions_bus_outlined,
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
                  child: BackdropFilter(
                    enabled: !flat,
                    filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                    child: Container(
                      decoration: BoxDecoration(
                        color: flat
                            ? JivaioColors.surface
                            : JivaioColors.surface.withValues(alpha: .72),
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
                                  onPressed: () =>
                                      Navigator.of(context)
                                          .pushReplacementNamed(routes[i]),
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

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 42});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: JivaioColors.blue,
        borderRadius: BorderRadius.circular(size * .28),
      ),
      child: Icon(
        Icons.directions_bus_rounded,
        color: Colors.white,
        size: size * .62,
      ),
    );
  }
}

class PageFrame extends StatelessWidget {
  const PageFrame({
    required this.child,
    super.key,
    this.width = 1320,
    this.padding = const EdgeInsets.fromLTRB(24, 28, 24, 52),
  });
  final Widget child;
  final double width;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      // Scaffold.extendBody exposes the navigation bar height as bottom padding.
      // Reserve it at the end so the final content remains reachable.
      padding: padding.add(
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
              Semantics(
                header: true,
                child: TText(
                  title,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              const SizedBox(height: 6),
              TText(
                subtitle,
                style: Theme.of(context).textTheme.bodyLarge
                    ?.copyWith(color: JivaioColors.secondary),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: JivaioColors.noticeSurface,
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
    );
  }
}
