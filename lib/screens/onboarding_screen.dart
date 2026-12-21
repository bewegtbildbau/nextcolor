import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:nextcolor/constants/constants_design.dart';
import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/providers/provider_appuser.dart';
import 'package:nextcolor/widgets/logo_widget.dart';
import 'package:nextcolor/widgets/onboarding_video_page.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  static const int _totalPages = 6;
  static const int _videoPage = 1;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onComplete() {
    context.read<AppUser>().setHasSeenOnboarding(true);
    Navigator.of(context).pop();
  }

  void _nextPage() {
    if (_currentPage < _totalPages - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _onComplete();
    }
  }

  Widget _buildDotIndicator() {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(_totalPages, (index) {
        final isActive = index == _currentPage;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: isActive ? 24 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: isActive ? colorScheme.primary : colorScheme.outlineVariant,
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }

  Widget _buildPage({
    required Widget icon,
    required String title,
    required Widget body,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          icon,
          const SizedBox(height: 32),
          Text(
            title,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          body,
        ],
      ),
    );
  }

  Widget _pageWelcome() {
    return _buildPage(
      icon: const NextColorLogo(size: 120),
      title: 'Hello there!',
      body: Text(
        '$appName helps you track and analyse your bouldering and climbing progress by logging sents, activities, workouts and exercises.',
        style: Theme.of(context).textTheme.bodyLarge,
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _pageLocations() {
    final sampleColors = ['Red', 'Blue', 'Green', 'Yellow', 'Orange', 'Purple'];
    return _buildPage(
      icon: Icon(
        Icons.location_pin,
        size: 80,
        color: Theme.of(context).colorScheme.primary,
      ),
      title: 'Locations',
      body: Column(
        children: [
          Text(
            'Add your favourite gyms and crags.\n\n'
            'You can setup up your gym grading system, with colors and text.',
            style: Theme.of(context).textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: sampleColors.map((name) {
              return Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: stringToColor(name),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _pageSmartLogging() {
    return _buildPage(
      icon: Icon(
        Icons.bolt,
        size: 80,
        color: Theme.of(context).colorScheme.primary,
      ),
      title: 'Log Fast, Climb More',
      body: Column(
        children: [
          Text(
            'The app does the thinking so you can focus on climbing:',
            style: Theme.of(context).textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          _sourceRow(Icons.my_location, 'Auto-detect location',
              'GPS matches you to your nearest gym or crag'),
          const SizedBox(height: 12),
          _sourceRow(historyIcon, 'Pre-load your activities',
              'Activities and workouts from your last visit are ready to go'),
          const SizedBox(height: 12),
          _sourceRow(Icons.auto_fix_high, 'Pre-fill workout data',
              'Sets, reps and weights carry over from your previous session'),
          const SizedBox(height: 12),
          _sourceRow(Icons.category_rounded, 'Auto-select discipline',
              'Bouldering or climbing is picked based on your location type'),
        ],
      ),
    );
  }

  Widget _pageSources() {
    final colorScheme = Theme.of(context).colorScheme;
    return _buildPage(
      icon: Icon(
        Icons.library_books_rounded,
        size: 80,
        color: colorScheme.primary,
      ),
      title: 'Icons for Sources',
      body: Column(
        children: [
          Text(
            'Locations, activities, workouts, exercises can be loaded from different sources:',
            style: Theme.of(context).textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          _sourceRow(publicIcon, 'Public', 'Community activities'),
          const SizedBox(height: 12),
          _sourceRow(userIconSaved, 'Saved', 'Your personal collection'),
          const SizedBox(height: 12),
          _sourceRow(historyIcon, 'Previous', 'From your past sessions'),
        ],
      ),
    );
  }

  Widget _sourceRow(IconData icon, String label, String description) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 28, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 12),
        SizedBox(
          width: 200,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
              Text(description, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }

  Widget _pageStats() {
    return _buildPage(
      icon: Icon(
        Icons.insert_chart,
        size: 80,
        color: Theme.of(context).colorScheme.primary,
      ),
      title: 'Track Your Progress',
      body: Column(
        children: [
          Text(
            'View stats on your sents and training.\n\n'
            'See how you improve over time!\n\n'
            '¡Vamos! Allez! Ganbare! You got this!',
            style: Theme.of(context).textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 30),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.info_outline_rounded,
                  size: 28, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 12),
              const SizedBox(
                  width: 200,
                  child: Text('Last hint: Try those buttons to learn more!')),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Skip button
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: TextButton(
                  onPressed: _onComplete,
                  child: const Text('Skip'),
                ),
              ),
            ),
            // Pages
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() {
                    _currentPage = index;
                  });
                },
                children: [
                  _pageWelcome(),
                  OnboardingVideoPage(active: _currentPage == _videoPage),
                  _pageLocations(),
                  _pageSmartLogging(),
                  _pageSources(),
                  _pageStats(),
                ],
              ),
            ),
            // Dot indicators
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _buildDotIndicator(),
            ),
            // Next / Get Started button
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 0, 32, 32),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _nextPage,
                  child: Text(
                    _currentPage == _totalPages - 1 ? 'Get Started' : 'Next',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
