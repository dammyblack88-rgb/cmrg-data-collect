import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/cmrg_theme.dart';

class CmrgBrandLogo extends StatelessWidget {
  const CmrgBrandLogo({super.key, this.compact = false, this.animated = false});

  final bool compact;
  final bool animated;

  @override
  Widget build(BuildContext context) {
    final title = Text(
      'CMRG Ltd',
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurface,
        fontSize: compact ? 15 : 24,
        fontWeight: FontWeight.w800,
        letterSpacing: compact ? 0 : -0.5,
      ),
    );
    final badge = Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: cmrgCoral,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        'RC37852',
        style: TextStyle(
          color: cmrgWhite,
          fontSize: compact ? 8 : 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
      ),
    );
    final matrix = CmrgDataMatrix(
      squareSize: compact ? 5 : 10,
      gap: compact ? 3 : 5,
      animated: animated,
    );

    return Semantics(
      label: 'CMRG Ltd, registration RC37852',
      child: compact
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                matrix,
                const SizedBox(width: 9),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [title, const SizedBox(height: 3), badge],
                ),
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                title,
                const SizedBox(height: 5),
                badge,
                const SizedBox(height: 12),
                matrix,
              ],
            ),
    );
  }
}

class CmrgDataMatrix extends StatefulWidget {
  const CmrgDataMatrix({
    super.key,
    this.squareSize = 9,
    this.gap = 4,
    this.animated = true,
  });

  final double squareSize;
  final double gap;
  final bool animated;

  @override
  State<CmrgDataMatrix> createState() => _CmrgDataMatrixState();
}

class _CmrgDataMatrixState extends State<CmrgDataMatrix>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    );
    if (widget.animated) _controller.forward();
  }

  @override
  void didUpdateWidget(covariant CmrgDataMatrix oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animated == widget.animated) return;
    if (widget.animated) {
      _controller.forward(from: 0);
    } else {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return Semantics(
      label: 'Two-row CMRG data matrix',
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: List<Widget>.generate(2, (row) {
              return Padding(
                padding: EdgeInsets.only(bottom: row == 0 ? widget.gap : 0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List<Widget>.generate(3, (column) {
                    final index = row * 3 + column;
                    final phase = reduceMotion || !widget.animated
                        ? 0.72
                        : (math.sin(
                                    (_controller.value * math.pi * 2) -
                                        (column * 0.8) -
                                        (row * 0.35),
                                  ) +
                                  1) /
                              2;
                    final scale = 0.68 + (phase * 0.32);
                    return Padding(
                      padding: EdgeInsets.only(
                        right: column < 2 ? widget.gap : 0,
                      ),
                      child: Transform.scale(
                        scale: scale,
                        child: Opacity(
                          opacity: 0.45 + (phase * 0.55),
                          child: Container(
                            key: ValueKey('cmrg-matrix-square-$index'),
                            width: widget.squareSize,
                            height: widget.squareSize,
                            decoration: BoxDecoration(
                              color: cmrgCoral,
                              borderRadius: BorderRadius.circular(
                                widget.squareSize * 0.28,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class CmrgDataMatrixIndicator extends StatelessWidget {
  const CmrgDataMatrixIndicator({super.key, this.label, this.squareSize = 7});

  final String? label;
  final double squareSize;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CmrgDataMatrix(squareSize: squareSize, gap: 3),
        if (label != null) ...[
          const SizedBox(width: 8),
          Text(label!, style: Theme.of(context).textTheme.labelMedium),
        ],
      ],
    );
  }
}
