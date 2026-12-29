import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:vector_academy/views/home/home_dashboard.dart';
import 'package:vector_academy/views/exam/exam_page.dart';
import 'package:vector_academy/views/news/news_page.dart';
import 'package:vector_academy/views/leaderboard/leaderboard_page.dart';
import 'package:vector_academy/views/study_hub/study_hub_page.dart';
import 'package:vector_academy/views/parent/parent_dashboard.dart';
import 'package:vector_academy/views/parent/parent_shell.dart';
import 'package:vector_academy/views/parent/parent_request_sheet.dart';
import 'package:vector_academy/controllers/controllers.dart';

class Home extends StatelessWidget {
  const Home({super.key});

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      HomeDashboard(),
      ExamPage(),
      NewsPage(),
      LeaderboardPage(),
      const StudyHubPage(),
    ];

    return GetBuilder<ParentModeController>(
      builder: (parentMode) {
        if (parentMode.showDashboardLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (parentMode.showDashboard) {
          return const ParentDashboard();
        }
        if (parentMode.showParentShell) {
          return const ParentShell();
        }
        return ParentRequestResumeListener(
          child: GetBuilder<MainNavigationController>(
          builder: (controller) => PopScope(
            canPop: false,
            child: Scaffold(
              body: pages[controller.currentIndex],
              bottomNavigationBar: Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: 20,
                      offset: const Offset(0, -5),
                    ),
                  ],
                ),
                child: SafeArea(
                  child: Container(
                    height: 80,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildNavItem(
                          context: context,
                          controller: controller,
                          index: 0,
                          icon: Icons.home_rounded,
                          activeIcon: Icons.home_rounded,
                          label: 'Home',
                        ),
                        _buildNavItem(
                          context: context,
                          controller: controller,
                          index: 1,
                          icon: Icons.quiz_rounded,
                          activeIcon: Icons.quiz_rounded,
                          label: 'Exams',
                        ),
                        _buildNavItem(
                          context: context,
                          controller: controller,
                          index: 2,
                          icon: Icons.newspaper_rounded,
                          activeIcon: Icons.newspaper_rounded,
                          label: 'News',
                        ),
                        _buildNavItem(
                          context: context,
                          controller: controller,
                          index: 3,
                          icon: Icons.leaderboard_rounded,
                          activeIcon: Icons.leaderboard_rounded,
                          label: 'Leaderboard',
                        ),
                        _buildNavItem(
                          context: context,
                          controller: controller,
                          index: 4,
                          icon: Icons.event_note_outlined,
                          activeIcon: Icons.event_note_rounded,
                          label: 'Study',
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

  Widget _buildNavItem({
    required BuildContext context,
    required MainNavigationController controller,
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
  }) {
    final bool isSelected = controller.currentIndex == index;
    final Color primaryColor = Theme.of(context).colorScheme.primary;
    final Color surfaceColor = Theme.of(context).colorScheme.surface;
    final Color onSurfaceVariant = Theme.of(
      context,
    ).colorScheme.onSurfaceVariant;

    return Expanded(
      child: GestureDetector(
        onTap: () => controller.changeIndex(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? primaryColor.withValues(alpha: 0.1)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: isSelected ? primaryColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: primaryColor.withValues(alpha: 0.3),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Icon(
                  isSelected ? activeIcon : icon,
                  color: isSelected ? surfaceColor : onSurfaceVariant,
                  size: 22,
                ),
              ),
              const SizedBox(height: 3),
              Flexible(
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 300),
                  style: TextStyle(
                    color: isSelected ? primaryColor : onSurfaceVariant,
                    fontSize: isSelected ? 11 : 10,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ParentRequestResumeListener extends StatefulWidget {
  const ParentRequestResumeListener({super.key, required this.child});

  final Widget child;

  @override
  State<ParentRequestResumeListener> createState() =>
      _ParentRequestResumeListenerState();
}

class _ParentRequestResumeListenerState extends State<ParentRequestResumeListener>
    with WidgetsBindingObserver {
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
    if (state == AppLifecycleState.resumed) {
      maybePromptParentRequests(force: true);
      // Picks up a payment approved while the app was in the background.
      if (Get.isRegistered<NotificationsController>()) {
        Get.find<NotificationsController>().loadNotifications(silent: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
