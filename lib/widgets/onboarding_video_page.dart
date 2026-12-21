import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class _UseCase {
  final String label;
  final IconData icon;
  final String asset;
  final String caption;

  const _UseCase(this.label, this.icon, this.asset, this.caption);
}

const _useCases = [
  _UseCase(
    'Gym',
    Icons.home_work_rounded,
    'assets/videos/onboarding/gym_bouldering.mp4',
    'Open the app at your gym: it finds the location, you tap the colors you climbed and save.',
  ),
  _UseCase(
    'Outdoor',
    Icons.terrain_rounded,
    'assets/videos/onboarding/climbing_outside.mp4',
    'At the crag: log your sends with grade and style, name your route and check your stats.',
  ),
  _UseCase(
    'Home',
    Icons.fitness_center_rounded,
    'assets/videos/onboarding/training_home.mp4',
    'Training at home: pick your workout, adjust sets, reps and weight, save.',
  ),
];

// Size of the encoded clips; keeps the layout stable while a clip loads.
const double _clipAspectRatio = 720 / 1560;

/// Onboarding page with a looping, muted screen recording per use case.
/// Plays only while [active] (the page is visible) and restarts from the
/// beginning each time the page becomes visible.
class OnboardingVideoPage extends StatefulWidget {
  final bool active;

  const OnboardingVideoPage({super.key, required this.active});

  @override
  State<OnboardingVideoPage> createState() => _OnboardingVideoPageState();
}

class _OnboardingVideoPageState extends State<OnboardingVideoPage> {
  int _selected = 0;
  VideoPlayerController? _controller;

  @override
  void initState() {
    super.initState();
    _load(_selected);
  }

  @override
  void didUpdateWidget(covariant OnboardingVideoPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final controller = _controller;
    if (oldWidget.active == widget.active || controller == null) return;
    if (!controller.value.isInitialized) return;
    if (widget.active) {
      controller.seekTo(Duration.zero);
      controller.play();
    } else {
      controller.pause();
    }
  }

  Future<void> _load(int index) async {
    final old = _controller;
    final controller = VideoPlayerController.asset(_useCases[index].asset);
    setState(() => _controller = controller);

    // Dispose the previous clip only after the frame that stops showing it.
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }

    try {
      await controller.initialize();
    } catch (e) {
      debugPrint('Onboarding video failed to load: $e');
    }

    // Another use case was picked (or the page closed) while loading.
    if (!mounted || _controller != controller) {
      controller.dispose();
      return;
    }

    await controller.setLooping(true);
    await controller.setVolume(0);
    if (widget.active) await controller.play();
    if (mounted) setState(() {});
  }

  void _select(int index) {
    if (index == _selected) return;
    setState(() => _selected = index);
    _load(index);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final controller = _controller;
    final ready = controller != null && controller.value.isInitialized;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        children: [
          Text(
            'See it in action',
            style: theme.textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: [
              for (int i = 0; i < _useCases.length; i++)
                ButtonSegment(
                  value: i,
                  icon: Icon(_useCases[i].icon),
                  label: Text(_useCases[i].label),
                ),
            ],
            selected: {_selected},
            onSelectionChanged: (selection) => _select(selection.first),
          ),
          const SizedBox(height: 12),
          SizedBox(
            // Fixed height so switching captions doesn't move the video.
            height: 48,
            child: Text(
              _useCases[_selected].caption,
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: _clipAspectRatio,
                child: Container(
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ready
                      ? VideoPlayer(controller)
                      : const Center(child: CircularProgressIndicator()),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
