import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import 'package:sagahelper/components/styled_buttons.dart';

typedef SliderSelectorBuilderCallback = Widget Function(
  int index,
  BuildContext context,
);

class SliderSelector extends StatefulWidget {
  const SliderSelector({
    super.key,
    required this.length,
    required this.currentIndex,
    required this.onValueChanged,
    required this.builder,
    this.minIndex = 0,
  });

  final int length;
  final int currentIndex;
  final int minIndex;

  final ValueChanged<int> onValueChanged;
  final SliderSelectorBuilderCallback builder;

  @override
  State<SliderSelector> createState() => _SliderSelectorState();
}

class _SliderSelectorState extends State<SliderSelector> {
  late final CarouselSliderController _carouselController;
  int? _lastIndex;

  @override
  void initState() {
    super.initState();
    _carouselController = CarouselSliderController();
  }

  @override
  void didUpdateWidget(covariant SliderSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentIndex == _lastIndex) return;
    final int relative = (widget.currentIndex - widget.minIndex)
        .clamp(0, _visibleLength - 1)
        .toInt();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.currentIndex == _lastIndex) return;
      _carouselController.jumpToPage(relative);
    });
  }

  int get _visibleLength =>
      (widget.length - widget.minIndex).clamp(1, widget.length).toInt();

  @override
  Widget build(BuildContext context) {
    final int visibleLength = _visibleLength;
    final int relativeCurrent = (widget.currentIndex - widget.minIndex)
        .clamp(0, visibleLength - 1)
        .toInt();
    _lastIndex = widget.currentIndex;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Expanded(
          child: CarouselSlider(
            carouselController: _carouselController,
            options: CarouselOptions(
              scrollDirection: Axis.vertical,
              initialPage: relativeCurrent,
              onPageChanged: (int index, _) {
                _lastIndex = index + widget.minIndex;
                widget.onValueChanged.call(index + widget.minIndex);
              },
              enableInfiniteScroll: false,
              reverse: true,
              aspectRatio: 1,
              viewportFraction: 1.0,
            ),
            items: List.generate(
              visibleLength,
              (int index) {
                return Center(
                  child: widget.builder.call(index + widget.minIndex, context),
                );
              },
            ),
          ),
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Visibility.maintain(
              visible: relativeCurrent != visibleLength - 1,
              child: LilButton(
                icon: const Icon(Icons.arrow_drop_up_rounded),
                fun: () => _carouselController.animateToPage(
                  relativeCurrent + 1,
                  curve: Curves.easeOutCubic,
                ),
                padding: const EdgeInsets.all(0.0),
                backgroundColor:
                    Theme.of(context).colorScheme.secondaryContainer,
              ),
            ),
            Visibility.maintain(
              visible: relativeCurrent != 0,
              child: LilButton(
                icon: const Icon(Icons.arrow_drop_down_rounded),
                fun: () => _carouselController.animateToPage(
                  relativeCurrent - 1,
                  curve: Curves.easeOutCubic,
                ),
                padding: const EdgeInsets.all(0.0),
                backgroundColor:
                    Theme.of(context).colorScheme.secondaryContainer,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
