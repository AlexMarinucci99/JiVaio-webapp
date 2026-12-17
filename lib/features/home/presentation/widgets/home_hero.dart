import 'package:flutter/material.dart';

import '../../../../ui/reveal.dart';

import '../../../../i18n/app_language.dart';
import '../home_hero_content.dart';
import 'scene_stub.dart' if (dart.library.js_interop) 'scene_web.dart';

class HomeHero extends StatefulWidget {
  const HomeHero({required this.onOpenLines, super.key});
  final VoidCallback onOpenLines;
  @override
  State<HomeHero> createState() => _HomeHeroState();
}

class _HomeHeroState extends State<HomeHero> {
  final _search = TextEditingController();
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _submit() {
    final query = _search.text.trim();
    if (query.isEmpty) {
      widget.onOpenLines();
      return;
    }
    Navigator.of(context).pushNamed('/lines', arguments: query);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final compact = w < 760;
        final inset = compact
            ? 18.0
            : w < 980
            ? 30.0
            : 48.0;
        final sceneWidth = compact ? (w * .79).clamp(0.0, 360.0) : w * .55;
        final sceneHeight = sceneWidth * 390 / 720;
        final title = tr(context, HomeHeroContent.title);
        return ClipRRect(
          key: const Key('home-hero-layout'),
          borderRadius: BorderRadius.circular(26),
          child: ColoredBox(
            color: const Color(0xffe4f3ff),
            child: Stack(
              children: [
                Positioned(
                  right: 0,
                  bottom: 0,
                  width: sceneWidth,
                  height: sceneHeight,
                  child: ExcludeSemantics(child: cityScene()),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    inset,
                    compact ? 22 : 36,
                    compact ? inset : w * .49,
                    compact ? sceneHeight - 8 : 36,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: compact ? 0 : sceneHeight - 72,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Reveal(
                          child: Semantics(
                            header: true,
                            child: Text(
                              compact ? title.replaceAll('\n', ' ') : title,
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(
                                    fontSize: compact
                                        ? (w * .085).clamp(25.0, 36.0)
                                        : (w * .048).clamp(36.0, 58.0),
                                    height: 1.04,
                                    letterSpacing: -1.3,
                                  ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Reveal(
                          delayMs: 90,
                          child: TText(
                            HomeHeroContent.description,
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(fontSize: compact ? 15 : 18),
                          ),
                        ),
                        SizedBox(height: compact ? 18 : 26),
                        Material(
                          color: Colors.white,
                          elevation: 4,
                          shadowColor: const Color(0x30245aa9),
                          borderRadius: BorderRadius.circular(16),
                          child: TextField(
                            controller: _search,
                            style: TextStyle(fontSize: compact ? 14 : 16),
                            onSubmitted: (_) => _submit(),
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText: tr(
                                context,
                                'Cerca linea, fermata o destinazione',
                              ),
                              prefixIcon: const Icon(Icons.search),
                              hintStyle: TextStyle(
                                fontSize: compact ? 14 : 16,
                                color: const Color(0xff506379),
                              ),
                              hintMaxLines: 2,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 19,
                              ),
                              suffixIcon: Padding(
                                padding: const EdgeInsets.all(5),
                                child: IconButton.filled(
                                  tooltip: tr(context, 'Cerca'),
                                  onPressed: _submit,
                                  icon: const Icon(
                                    Icons.arrow_forward,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
