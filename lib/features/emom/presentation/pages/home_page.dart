import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../app/localization/app_localizations.dart';
import '../../../../app/localization/locale_controller.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../data/workout_history_repository.dart';
import '../../domain/models/emom_movement.dart';
import '../controllers/emom_controller.dart';
import '../../../history/presentation/pages/history_page.dart';
import '../../../notifications/goal_notification_service.dart';
import '../../../stats/domain/models/goal.dart';
import '../../../stats/domain/stats_calculator.dart';
import '../../../stats/presentation/pages/stats_page.dart';
import '../../../stats/presentation/widgets/celebration_overlay.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.localeController});

  final LocaleController localeController;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  late final WorkoutHistoryRepository _repository;
  late final EmomController _controller;
  final GlobalKey<StatsTabState> _statsKey = GlobalKey<StatsTabState>();
  int _tabIndex = 0;
  bool _celebrationOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _repository = WorkoutHistoryRepository();
    _controller = EmomController(repository: _repository);
    _controller.addListener(_onControllerUpdate);
    _controller.initialize();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await GoalNotificationService.instance.init();
      await GoalNotificationService.instance.requestPermissions();
      await _refreshGoalNotifications();
    });
  }

  /// (Re)schedules "goal at risk" reminders based on the latest goals and
  /// workout history.
  Future<void> _refreshGoalNotifications() async {
    if (!mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final logs = await _repository.loadHistory();
    final goals = await _repository.loadGoals();
    if (!mounted) {
      return;
    }
    await GoalNotificationService.instance
        .scheduleGoalReminders(l10n, goals, logs);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onControllerUpdate);
    _controller.dispose();
    super.dispose();
  }

  void _onControllerUpdate() {
    if (_controller.consumeCelebration()) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showCelebration());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _controller.synchronize();
  }

  Future<void> _showCelebration() async {
    final log = _controller.lastCompletedLog;
    if (log == null || !mounted || _celebrationOpen) {
      return;
    }
    _celebrationOpen = true;

    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final logs = await _repository.loadHistory();
    final goals = await _repository.loadGoals();
    if (!mounted) {
      _celebrationOpen = false;
      return;
    }
    final reps = StatsCalculator.totalRepsInLog(log);

    // Surface the strongest goal streak the finished workout contributes to.
    var bestStreak = 0;
    GoalPeriod? bestPeriod;
    for (final goal in goals) {
      final streak = StatsCalculator.currentStreak(logs, goal, now);
      if (streak > bestStreak) {
        bestStreak = streak;
        bestPeriod = goal.period;
      }
    }
    final streakLabel =
        bestPeriod == null ? '' : _streakUnit(l10n, bestStreak, bestPeriod);

    // Keep the stats tab fresh for when the user opens it.
    _statsKey.currentState?.reload();

    // Goal progress just changed, so reminders may no longer be needed.
    await GoalNotificationService.instance
        .scheduleGoalReminders(l10n, goals, logs);

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'celebration',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 250),
      transitionBuilder: (context, animation, _, child) {
        return FadeTransition(opacity: animation, child: child);
      },
      pageBuilder: (dialogContext, _, __) {
        return CelebrationOverlay(
          title: l10n.workoutComplete,
          rounds: log.completedRounds,
          reps: reps,
          streak: bestStreak,
          streakLabel: streakLabel,
          roundsLabel: l10n.roundsDone,
          repsLabel: l10n.repsDone,
          tapToContinue: l10n.tapToContinue,
          onDismiss: () => Navigator.of(dialogContext).pop(),
        );
      },
    );
    _celebrationOpen = false;
  }

  /// The unit word ("days"/"weeks"/"months") for a streak of [n] in [period].
  String _streakUnit(AppLocalizations l10n, int n, GoalPeriod period) {
    switch (period) {
      case GoalPeriod.daily:
        return l10n.streakDays(n).split(' ').last;
      case GoalPeriod.weekly:
        return l10n.streakWeeks(n).split(' ').last;
      case GoalPeriod.monthly:
        return l10n.streakMonths(n).split(' ').last;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        if (_controller.isLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final progress = _controller.progress.clamp(0.0, 1.0);
        return Scaffold(
          appBar: AppBar(
            title: const Row(
              children: [
                SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'EMOM',
                      style: TextStyle(
                        color: AppTheme.atomicOrange,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.4,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            titleSpacing: 16,
            actions: [
              TextButton.icon(
                onPressed: _openDonateSheet,
                icon: const Icon(
                  Icons.payments_outlined,
                  color: AppTheme.atomicOrange,
                  size: 18,
                ),
                label: const Text(
                  'PayPal',
                  style: TextStyle(
                    color: AppTheme.atomicOrange,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                onPressed: _openInfoSheet,
                icon: const Icon(Icons.info_outline),
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: SafeArea(
            // AppBar and BottomNavigationBar already reserve vertical insets.
            top: false,
            bottom: false,
            child: IndexedStack(
              index: _tabIndex,
              children: [
                SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _TimerSection(
                          controller: _controller, progress: progress),
                      const SizedBox(height: 18),
                      _ActionButtons(controller: _controller),
                      if (_controller.playbackFailed)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(l10n.audioUnavailable,
                              style: const TextStyle(
                                  color: AppTheme.atomicOrange)),
                        ),
                      const SizedBox(height: 18),
                      AbsorbPointer(
                        absorbing: _controller.isStarting,
                        child: _ProtocolSetupCard(controller: _controller),
                      ),
                      const SizedBox(height: 18),
                      _WorkoutOptions(controller: _controller),
                      if (!_controller.hasStartedSession) ...[
                        const SizedBox(height: 18),
                        _MovementsSection(
                          controller: _controller,
                          onAddMovement: _openAddMovementSheet,
                        ),
                      ],
                    ],
                  ),
                ),
                StatsTab(key: _statsKey, repository: _repository),
                HistoryTab(
                  repository: _repository,
                  revision: _controller.historyRevision,
                  onLoadConfiguration: (log) async {
                    if (_controller.hasStartedSession) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l10n.endTrainingFirst)),
                      );
                      return;
                    }
                    await _controller.loadConfigurationFromLog(log);
                    if (!mounted) {
                      return;
                    }
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(l10n.configurationLoaded),
                      ),
                    );
                    setState(() => _tabIndex = 0);
                  },
                ),
              ],
            ),
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            bottom: false,
            child: BottomNavigationBar(
              currentIndex: _tabIndex,
              type: BottomNavigationBarType.fixed,
              onTap: (index) {
                setState(() => _tabIndex = index);
                if (index == 1) {
                  _statsKey.currentState?.reload();
                }
              },
              backgroundColor: Colors.black,
              selectedItemColor: AppTheme.atomicOrange,
              unselectedItemColor: AppTheme.onSurfaceVariant,
              selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700),
              items: [
                BottomNavigationBarItem(
                  icon: const Icon(Icons.timer),
                  label: l10n.training,
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.local_fire_department),
                  label: l10n.stats,
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.history),
                  label: l10n.history,
                ),
              ],
              selectedFontSize: 12,
              unselectedFontSize: 12,
            ),
          ),
        );
      },
    );
  }

  Future<void> _openAddMovementSheet() async {
    final l10n = AppLocalizations.of(context);
    final movementNames = _controller.movementLibrary.toSet().toList()..sort();
    movementNames.sort((a, b) => l10n
        .movementDisplayName(a)
        .toLowerCase()
        .compareTo(l10n.movementDisplayName(b).toLowerCase()));

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MovementSelectSheet(
        movementNames: movementNames,
        submitLabel: AppLocalizations.of(context).addMovement,
      ),
    );

    if (result != null) {
      await _controller.addMovement(
        result['name'] as String,
        reps: (result['reps'] as int?) ?? 10,
      );
    }
  }

  Future<void> _openInfoSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        final current = widget.localeController.currentLanguage;
        return SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.info,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.language),
                    title: Text(l10n.language),
                    subtitle: Text('${current.flag} ${current.nameNative}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).pop();
                      _openLanguageSheet();
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.privacy_tip_outlined),
                    title: Text(l10n.privacy),
                    subtitle: Text(l10n.openDetails),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).pop();
                      _openLegalSheet(
                        title: l10n.privacy,
                        content: l10n.privacyBody,
                      );
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.gavel_outlined),
                    title: Text(l10n.imprint),
                    subtitle: Text(l10n.openDetails),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).pop();
                      _openLegalSheet(
                        title: l10n.imprint,
                        content: l10n.imprintBody,
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _openDonateSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        return SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.favorite_rounded,
                          color: AppTheme.atomicOrange),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.donateTitle,
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.w800),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _DonateBadge(
                              icon: Icons.verified,
                              label: l10n.appFree,
                            ),
                            _DonateBadge(
                              icon: Icons.shield_outlined,
                              label: l10n.noAds,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.donationReason,
                          style: const TextStyle(
                            color: AppTheme.onSurface,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _openPaypalDonation,
                    icon: const Icon(Icons.volunteer_activism),
                    label: Text(l10n.donateNow),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                      backgroundColor: AppTheme.atomicOrange,
                      foregroundColor: Colors.black,
                      textStyle: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _openLanguageSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        final currentCode = widget.localeController.locale.languageCode;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.chooseLanguage,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: SizedBox(
                    height: MediaQuery.of(context).size.height * 0.6,
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: AppLocalizations.supportedLanguages.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 4),
                      itemBuilder: (context, index) {
                        final language =
                            AppLocalizations.supportedLanguages[index];
                        final selected =
                            language.locale.languageCode == currentCode;
                        return ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          tileColor: selected
                              ? AppTheme.surfaceContainerHigh
                              : AppTheme.surfaceContainerLow,
                          leading: Text(language.flag,
                              style: const TextStyle(fontSize: 22)),
                          title: Text(language.nameNative),
                          subtitle: Text(language.nameEnglish),
                          trailing: selected
                              ? const Icon(Icons.check_circle,
                                  color: AppTheme.atomicOrange)
                              : null,
                          onTap: () async {
                            await widget.localeController
                                .setLocale(language.locale);
                            if (!mounted) {
                              return;
                            }
                            Navigator.of(context).pop();
                          },
                        );
                      },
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

  Future<void> _openLegalSheet({
    required String title,
    required String content,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.82,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Text(
                        content,
                        style: const TextStyle(
                          color: AppTheme.onSurface,
                          fontSize: 14,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _openPaypalDonation() async {
    final uri = Uri.parse('https://www.paypal.me/emilharlan');
    final success = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!success && mounted) {
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.paypalOpenError)),
      );
    }
  }
}

class _DonateBadge extends StatelessWidget {
  const _DonateBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppTheme.atomicOrange),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _MovementSelectSheet extends StatefulWidget {
  const _MovementSelectSheet({
    required this.movementNames,
    this.initialName,
    this.initialReps = 10,
    this.submitLabel,
    this.submitIcon = Icons.add,
  });

  final List<String> movementNames;
  final String? initialName;
  final int initialReps;
  final String? submitLabel;
  final IconData submitIcon;

  @override
  State<_MovementSelectSheet> createState() => _MovementSelectSheetState();
}

class _MovementSelectSheetState extends State<_MovementSelectSheet> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _customNameController = TextEditingController();
  late final TextEditingController _repsController;

  String _search = '';
  String? _selectedMovement;

  @override
  void initState() {
    super.initState();
    final initialName = widget.initialName?.trim() ?? '';
    final initialReps = widget.initialReps.clamp(1, 999);
    _customNameController.text = initialName;
    _repsController = TextEditingController(text: initialReps.toString());
    if (initialName.isNotEmpty && widget.movementNames.contains(initialName)) {
      _selectedMovement = initialName;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _customNameController.dispose();
    _repsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final filtered = widget.movementNames.where((name) {
      final lowerSearch = _search.toLowerCase();
      return name.toLowerCase().contains(lowerSearch) ||
          l10n.movementDisplayName(name).toLowerCase().contains(lowerSearch);
    }).toList();

    return SafeArea(
      child: Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Container(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.9),
          decoration: const BoxDecoration(
            color: AppTheme.surfaceContainerLow,
            borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              // Scroll the whole sheet when a keyboard leaves too little room
              // for the movement list and the fixed-size editing form.
              child: SizedBox(
                height:
                    constraints.maxHeight < 520 ? 520 : constraints.maxHeight,
                child: Stack(
                  children: [
                    Column(
                      children: [
                        const SizedBox(height: 14),
                        Container(
                          width: 48,
                          height: 5,
                          decoration: BoxDecoration(
                            color: AppTheme.onSurfaceVariant.withOpacity(0.4),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 300),
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      l10n.selectMovement,
                                      style: const TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.2,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () =>
                                        Navigator.of(context).pop(),
                                    icon: const Icon(Icons.close),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _searchController,
                                onChanged: (value) =>
                                    setState(() => _search = value),
                                decoration: InputDecoration(
                                  hintText: l10n.searchMovements,
                                  prefixIcon: const Icon(Icons.search),
                                  filled: true,
                                  fillColor: AppTheme.surfaceContainerHigh,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(
                                        color: Colors.white.withOpacity(0.08)),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(
                                        color: Colors.white.withOpacity(0.08)),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                l10n.standard,
                                style: const TextStyle(
                                  color: AppTheme.onSurfaceVariant,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.6,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ...filtered.map((movementName) {
                                final selected =
                                    _selectedMovement == movementName;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () => setState(() {
                                      _selectedMovement = movementName;
                                      _customNameController.text = l10n
                                          .movementDisplayName(movementName);
                                    }),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 12),
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? AppTheme.surfaceContainerHighest
                                            : AppTheme.surfaceContainerHigh,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: selected
                                              ? AppTheme.atomicOrange
                                                  .withOpacity(0.35)
                                              : Colors.transparent,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              l10n.movementDisplayName(
                                                  movementName),
                                              style: TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.w700,
                                                color: selected
                                                    ? AppTheme.atomicOrange
                                                    : AppTheme.onSurface,
                                              ),
                                            ),
                                          ),
                                          Icon(
                                            selected
                                                ? Icons.check_circle
                                                : Icons.add,
                                            color: selected
                                                ? AppTheme.atomicOrange
                                                : AppTheme.onSurfaceVariant,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceContainerLow.withOpacity(0.95),
                          border: Border(
                            top: BorderSide(
                                color: Colors.white.withOpacity(0.08)),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              l10n.movement,
                              style: const TextStyle(
                                color: AppTheme.onSurfaceVariant,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.6,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppTheme.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: Colors.white.withOpacity(0.08)),
                              ),
                              child: Column(
                                children: [
                                  TextField(
                                    controller: _customNameController,
                                    decoration: InputDecoration(
                                      labelText: l10n.name,
                                      hintText: l10n.nameExample,
                                      filled: true,
                                      fillColor: AppTheme.surfaceContainerLow,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          l10n.reps,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                      Container(
                                        decoration: BoxDecoration(
                                          color: AppTheme.surfaceContainerLow,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                              color: Colors.white
                                                  .withOpacity(0.08)),
                                        ),
                                        child: Row(
                                          children: [
                                            IconButton(
                                              onPressed: _decrementReps,
                                              icon: const Icon(Icons.remove,
                                                  size: 18),
                                              color: AppTheme.onSurfaceVariant,
                                            ),
                                            SizedBox(
                                              width: 52,
                                              child: TextFormField(
                                                controller: _repsController,
                                                keyboardType:
                                                    TextInputType.number,
                                                textAlign: TextAlign.center,
                                                onFieldSubmitted: (raw) {
                                                  final parsed =
                                                      int.tryParse(raw);
                                                  if (parsed != null) {
                                                    _repsController.text =
                                                        parsed
                                                            .clamp(1, 999)
                                                            .toString();
                                                  }
                                                },
                                                style: const TextStyle(
                                                    fontWeight:
                                                        FontWeight.w700),
                                              ),
                                            ),
                                            IconButton(
                                              onPressed: _incrementReps,
                                              icon: const Icon(Icons.add,
                                                  size: 18),
                                              color: AppTheme.atomicOrange,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            FilledButton.icon(
                              onPressed: () {
                                final movementNameRaw =
                                    _customNameController.text.trim();
                                final movementName =
                                    l10n.canonicalMovementName(movementNameRaw);
                                final reps =
                                    int.tryParse(_repsController.text.trim()) ??
                                        10;
                                if (movementName.isEmpty) {
                                  return;
                                }
                                Navigator.of(context).pop({
                                  'name': movementName,
                                  'reps': reps.clamp(1, 999),
                                });
                              },
                              icon: Icon(widget.submitIcon),
                              label:
                                  Text(widget.submitLabel ?? l10n.addMovement),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.atomicOrange,
                                foregroundColor: Colors.black,
                                minimumSize: const Size.fromHeight(56),
                                textStyle: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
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
            ),
          ),
        ),
      ),
    );
  }

  void _incrementReps() {
    final value = int.tryParse(_repsController.text) ?? 10;
    _repsController.text = (value + 1).clamp(1, 999).toString();
  }

  void _decrementReps() {
    final value = int.tryParse(_repsController.text) ?? 10;
    _repsController.text = (value - 1).clamp(1, 999).toString();
  }
}

class _TimerSection extends StatelessWidget {
  const _TimerSection({required this.controller, required this.progress});

  final EmomController controller;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final displayMovements = controller.currentMovements;

    return Center(
      child: Column(
        children: [
          SizedBox(
            width: 260,
            height: 260,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 250,
                  height: 250,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 4,
                    backgroundColor: AppTheme.surfaceContainerHighest,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                        AppTheme.atomicOrange),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      controller.isCountingDown
                          ? '${controller.countdownSeconds}'
                          : TimeFormatter.mmSs(controller.remainingSeconds),
                      style: const TextStyle(
                        fontSize: 56,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.atomicOrange,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      controller.isCountingDown
                          ? l10n.getReady
                          : l10n.roundLabel(
                              controller.currentRound, controller.totalRounds),
                      style: const TextStyle(
                        color: AppTheme.onSurfaceVariant,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (displayMovements.isEmpty)
            Text(
              controller.currentMovement.toUpperCase(),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
              textAlign: TextAlign.center,
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Column(
                children: [
                  for (final movement in displayMovements)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.movementDisplayName(movement.name),
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            l10n.repsValue(movement.reps),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.atomicOrange,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _WorkoutOptions extends StatelessWidget {
  const _WorkoutOptions({required this.controller});

  final EmomController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          SwitchListTile(
            secondary: Icon(controller.soundsEnabled
                ? Icons.volume_up_outlined
                : Icons.volume_off_outlined),
            title: Text(l10n.workoutSounds),
            subtitle: Text(l10n.workoutSoundsHint),
            value: controller.soundsEnabled,
            onChanged:
                controller.isStarting ? null : controller.setSoundsEnabled,
          ),
          SwitchListTile(
            secondary: const Icon(Icons.stay_current_portrait),
            title: Text(l10n.keepScreenOn),
            subtitle: Text(l10n.keepScreenOnHint),
            value: controller.keepScreenOn,
            onChanged:
                controller.isStarting ? null : controller.setKeepScreenOn,
          ),
        ],
      ),
    );
  }
}

class _ProtocolSetupCard extends StatelessWidget {
  const _ProtocolSetupCard({required this.controller});

  final EmomController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            controller.hasStartedSession
                ? l10n.adjustWorkout
                : l10n.protocolSetup,
            style: const TextStyle(
              color: AppTheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
              fontSize: 11,
            ),
          ),
        ),
        const SizedBox(height: 8),
        DecoratedBox(
          decoration: BoxDecoration(
            color: AppTheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withOpacity(0.08)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                if (controller.hasStartedSession) ...[
                  Text(l10n.liveAdjustmentHint,
                      style: const TextStyle(
                          color: AppTheme.onSurfaceVariant, fontSize: 12)),
                  const SizedBox(height: 16),
                ],
                _ProtocolStepperRow(
                  title: l10n.emomDuration,
                  subtitle: controller.hasStartedSession
                      ? l10n.fromNextRound
                      : l10n.secondsPerInterval,
                  value: controller.roundDurationSeconds,
                  onIncrement: () => controller
                      .setRoundDuration(controller.roundDurationSeconds + 5),
                  onDecrement: () => controller
                      .setRoundDuration(controller.roundDurationSeconds - 5),
                  onSubmitted: controller.setRoundDuration,
                ),
                const SizedBox(height: 12),
                _ProtocolStepperRow(
                  title: l10n.totalRounds,
                  subtitle: l10n.numberOfIntervals,
                  value: controller.totalRounds,
                  onIncrement: () =>
                      controller.setTotalRounds(controller.totalRounds + 1),
                  onDecrement: () =>
                      controller.setTotalRounds(controller.totalRounds - 1),
                  onSubmitted: controller.setTotalRounds,
                ),
                if (controller.hasStartedSession)
                  for (var index = 0;
                      index < controller.movements.length;
                      index++) ...[
                    const SizedBox(height: 12),
                    _ProtocolStepperRow(
                      key: ValueKey('live-reps-$index'),
                      title: l10n.movementDisplayName(
                          controller.movements[index].name),
                      subtitle: l10n.repsCurrentAndNext,
                      value: controller.movements[index].reps,
                      onIncrement: () => controller.updateMovementReps(
                          index, controller.movements[index].reps + 1),
                      onDecrement: () => controller.updateMovementReps(
                          index, controller.movements[index].reps - 1),
                      onSubmitted: (value) =>
                          controller.updateMovementReps(index, value),
                    ),
                  ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ActionButtons extends StatelessWidget {
  const _ActionButtons({required this.controller});

  final EmomController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (controller.isStarting) {
      return const SizedBox(
          height: 56, child: Center(child: CircularProgressIndicator()));
    }
    if (!controller.hasStartedSession) {
      return FilledButton(
        onPressed: controller.start,
        style: FilledButton.styleFrom(
          backgroundColor: AppTheme.atomicOrange,
          foregroundColor: Colors.black,
          minimumSize: const Size.fromHeight(56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Text(
          l10n.start,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: FilledButton(
            onPressed:
                controller.isRunning ? controller.pause : controller.start,
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.atomicOrange,
              foregroundColor: Colors.black,
              minimumSize: const Size.fromHeight(56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              controller.isRunning ? l10n.pause : l10n.start,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton(
            onPressed: () async => controller.endSession(),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.surfaceContainerHigh,
              foregroundColor: AppTheme.onSurface,
              minimumSize: const Size.fromHeight(56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              l10n.end,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}

class _MovementsSection extends StatelessWidget {
  const _MovementsSection({
    required this.controller,
    required this.onAddMovement,
  });

  final EmomController controller;
  final Future<void> Function() onAddMovement;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                l10n.movements,
                style: const TextStyle(
                  color: AppTheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                  fontSize: 11,
                ),
              ),
            ),
            InkWell(
              onTap: controller.toggleProtocol,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.atomicOrange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  controller.alternating ? l10n.alternating : l10n.straight,
                  style: const TextStyle(
                    color: AppTheme.atomicOrange,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _MovementReorderList(controller: controller),
        OutlinedButton.icon(
          onPressed: onAddMovement,
          icon: const Icon(Icons.add),
          label: Text(l10n.addMovement),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTheme.onSurfaceVariant,
            side: BorderSide(color: AppTheme.surfaceContainerHigh),
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
  }
}

class _ProtocolStepperRow extends StatefulWidget {
  const _ProtocolStepperRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onIncrement,
    required this.onDecrement,
    required this.onSubmitted,
  });

  final String title;
  final String subtitle;
  final int value;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final ValueChanged<int> onSubmitted;

  @override
  State<_ProtocolStepperRow> createState() => _ProtocolStepperRowState();
}

class _ProtocolStepperRowState extends State<_ProtocolStepperRow> {
  late final TextEditingController _textController;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.value.toString());
  }

  @override
  void didUpdateWidget(covariant _ProtocolStepperRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _textController.text = widget.value.toString();
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(
                widget.subtitle,
                style: const TextStyle(
                  color: AppTheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          decoration: BoxDecoration(
            color: AppTheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white.withOpacity(0.08)),
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: widget.onDecrement,
                icon: const Icon(Icons.remove, size: 18),
                color: AppTheme.onSurfaceVariant,
              ),
              SizedBox(
                width: 52,
                child: TextFormField(
                  controller: _textController,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    hintText: '${widget.value}',
                    semanticCounterText: widget.title,
                  ),
                  textAlign: TextAlign.center,
                  onFieldSubmitted: (raw) {
                    final parsed = int.tryParse(raw);
                    if (parsed != null) {
                      widget.onSubmitted(parsed);
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted)
                          _textController.text = widget.value.toString();
                      });
                    }
                  },
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                onPressed: widget.onIncrement,
                icon: const Icon(Icons.add, size: 18),
                color: AppTheme.atomicOrange,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MovementTile extends StatelessWidget {
  const _MovementTile({
    required this.controller,
    required this.index,
    required this.movement,
    required this.onTap,
  });

  final EmomController controller;
  final int index;
  final EmomMovement movement;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withOpacity(0.06), width: 1),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: AppTheme.surfaceContainerHigh,
              child: Text(
                'M${index + 1}',
                style:
                    const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.movementDisplayName(movement.name),
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              l10n.repsValue(movement.reps),
              style: const TextStyle(
                color: AppTheme.atomicOrange,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              onPressed: () => controller.removeMovement(index),
              icon: const Icon(Icons.delete_outline),
              color: AppTheme.onSurfaceVariant,
            ),
            const Icon(Icons.drag_indicator, color: AppTheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _MovementReorderList extends StatefulWidget {
  const _MovementReorderList({required this.controller});

  final EmomController controller;

  @override
  State<_MovementReorderList> createState() => _MovementReorderListState();
}

class _MovementReorderListState extends State<_MovementReorderList> {
  @override
  Widget build(BuildContext context) {
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: widget.controller.movements.length,
      onReorder: widget.controller.reorderMovements,
      itemBuilder: (context, index) {
        final movement = widget.controller.movements[index];
        return Padding(
          key: ValueKey('movement-${movement.name}-$index'),
          padding: const EdgeInsets.only(bottom: 10),
          child: _MovementTile(
            controller: widget.controller,
            index: index,
            movement: movement,
            onTap: () => _openMovementEditor(index),
          ),
        );
      },
    );
  }

  Future<void> _openMovementEditor(int index) async {
    if (index < 0 || index >= widget.controller.movements.length) {
      return;
    }

    final movement = widget.controller.movements[index];
    final movementNames = widget.controller.movementLibrary.toSet().toList()
      ..sort();
    final l10n = AppLocalizations.of(context);
    movementNames.sort((a, b) => l10n
        .movementDisplayName(a)
        .toLowerCase()
        .compareTo(l10n.movementDisplayName(b).toLowerCase()));

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MovementSelectSheet(
        movementNames: movementNames,
        initialName: movement.name,
        initialReps: movement.reps,
        submitLabel: AppLocalizations.of(context).saveMovement,
        submitIcon: Icons.save,
      ),
    );

    if (result == null) {
      return;
    }

    widget.controller.updateMovementName(index, result['name'] as String);
    widget.controller.updateMovementReps(index, result['reps'] as int);
    await widget.controller.commitMovementNameToLibrary(index);
  }
}
