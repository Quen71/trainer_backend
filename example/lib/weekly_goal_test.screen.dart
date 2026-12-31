import 'dart:developer';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trainer_backend/trainer_backend.dart';

/// Test screen demonstrating [WeeklyGoalService] capabilities.
///
/// It reads the training week and the older ones page by page, saves an
/// Objectif de la semaine made of the sessions of the most recent program, puts
/// and removes a Joker, and shows what the server refuses.
class WeeklyGoalTestScreen extends StatefulWidget {
  const WeeklyGoalTestScreen({super.key});

  /// The name of its route, declared in `main.dart`.
  static const String routeName = '/weekly-goal';

  @override
  State<WeeklyGoalTestScreen> createState() => _WeeklyGoalTestScreenState();
}

class _WeeklyGoalTestScreenState extends State<WeeklyGoalTestScreen> {
  TrainingWeekOverview? _overview;

  /// The pages of older weeks read so far, the first one first.
  List<PastTrainingWeeks> _olderPages = const <PastTrainingWeeks>[];
  bool _isLoading = false;
  String? _errorMessage;

  /// The first weekday on the phone, from [DateTime.monday] to
  /// [DateTime.sunday]; Flutter counts from Sunday, 0.
  int get _firstWeekday {
    final int index = MaterialLocalizations.of(context).firstDayOfWeekIndex;
    return index == 0 ? DateTime.sunday : index;
  }

  Future<void> _testFetchTrainingWeek() => _run(
        () => WeeklyGoalService.fetchTrainingWeek(
          today: DateTime.now(),
          firstWeekday: _firstWeekday,
        ),
      );

  /// Reads the next page of the weeks older than those of the overview.
  Future<void> _testFetchPastWeeks() => _guarded(() async {
        final PastTrainingWeeks page = await WeeklyGoalService.fetchPastWeeks(
          page: _olderPages.length,
          today: DateTime.now(),
          firstWeekday: _firstWeekday,
        );
        if (!mounted) return;
        setState(() => _olderPages = <PastTrainingWeeks>[..._olderPages, page]);
      });

  /// Places the first three sessions of the most recent program on yesterday,
  /// today and tomorrow: that of yesterday only starts the next week, unless
  /// it is already done.
  Future<void> _testSetWeeklyGoal() => _run(() async {
        final List<Program> programs = await ProgramsService.fetchUserPrograms(page: 0);
        if (programs.isEmpty) throw StateError('Create a program first');
        final DateTime today = DateTime.now();
        return WeeklyGoalService.setWeeklyGoal(
          sessions: <WeeklyGoalPlacement>[
            for (final (int index, Session session) in programs.first.sessions.take(3).indexed)
              WeeklyGoalPlacement(
                weekday: DateTime(today.year, today.month, today.day - 1 + index).weekday,
                sessionId: session.id,
              ),
          ],
          today: today,
          firstWeekday: _firstWeekday,
        );
      });

  Future<void> _testSetMissingSession() => _run(
        () => WeeklyGoalService.setWeeklyGoal(
          sessions: const <WeeklyGoalPlacement>[
            WeeklyGoalPlacement(weekday: DateTime.monday, sessionId: 0),
          ],
          today: DateTime.now(),
          firstWeekday: _firstWeekday,
        ),
      );

  /// Puts a Joker with [reason] on the day [offset] days after today, or
  /// removes it without a reason.
  Future<void> _testSetJoker(JokerReason? reason, {int offset = 0}) => _run(() {
        final DateTime today = DateTime.now();
        return WeeklyGoalService.setJokers(
          days: <DateTime>[DateTime(today.year, today.month, today.day + offset)],
          reason: reason,
          today: today,
          firstWeekday: _firstWeekday,
        );
      });

  Future<void> _run(Future<TrainingWeekOverview> Function() apiCall) => _guarded(() async {
        final TrainingWeekOverview overview = await apiCall();
        if (!mounted) return;
        // The older weeks are to be read again: their runs may have changed.
        setState(() {
          _overview = overview;
          _olderPages = const <PastTrainingWeeks>[];
        });
      });

  Future<void> _guarded(Future<void> Function() body) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await body();
    } on TrainerBackendWeeklyGoalException catch (e) {
      _showError('${e.code.name}: sessions ${e.sessionIds}');
    } on TrainerBackendJokerException catch (e) {
      _showError('${e.code.name}: days ${e.days.map(_dayFormat.format).join(', ')}');
    } catch (e) {
      _showError('$e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String message) {
    log(name: 'WeeklyGoal', 'Error: $message');
    if (mounted) setState(() => _errorMessage = 'Error: $message');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Weekly Goal Test')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            ElevatedButton(
              onPressed: _isLoading ? null : _testFetchTrainingWeek,
              child: const Text('Fetch Training Week'),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: _isLoading || (_olderPages.lastOrNull?.isLastPage ?? false) ? null : _testFetchPastWeeks,
              child: Text('Fetch Older Weeks (page ${_olderPages.length})'),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: _isLoading ? null : _testSetWeeklyGoal,
              child: const Text('Set Weekly Goal (replaces the current one)'),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: _isLoading ? null : _testSetMissingSession,
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
              child: const Text('Set a Missing Session (should fail)'),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: _isLoading ? null : () => _testSetJoker(JokerReason.vacation),
              child: const Text('Put a Joker on Today'),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: _isLoading ? null : () => _testSetJoker(null),
              child: const Text("Remove Today's Joker"),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: _isLoading ? null : () => _testSetJoker(JokerReason.vacation, offset: -60),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
              child: const Text('Put a Joker 60 Days Ago (should fail)'),
            ),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(8.0),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_errorMessage != null) ...<Widget>[
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(12),
                color: Colors.red.shade100,
                child: Text(
                  _errorMessage!,
                  style: TextStyle(color: Colors.red.shade900),
                ),
              ),
            ],
            if (_overview case final TrainingWeekOverview overview) ...<Widget>[
              const SizedBox(height: 20),
              _OverviewCard(overview: overview),
              _WeekCard(title: 'Current week', week: overview.currentWeek),
              for (final TrainingWeek week in overview.pastWeeks) _WeekCard(title: 'Past week', week: week),
            ],
            for (final PastTrainingWeeks page in _olderPages)
              for (final TrainingWeek week in page.weeks) _WeekCard(title: 'Older week', week: week),
          ],
        ),
      );
}

final DateFormat _dayFormat = DateFormat('EEE d MMM');

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({required this.overview});

  final TrainingWeekOverview overview;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          title: Text('Today: ${_dayFormat.format(overview.today)}'),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('Has a program: ${overview.hasProgram}'),
              Text('Streak: ${overview.streak ?? 'no goal'}'),
              if (overview.nextSessions.isEmpty) const Text('Next session: none'),
              for (final NextSession next in overview.nextSessions)
                Text('Next session: ${next.sessionName} (${next.programName}), ${_dayFormat.format(next.day)}'),
              if (overview.goal case final WeeklyGoal goal)
                for (final WeeklyGoalSession session in goal.sessions)
                  Text(
                    'Goal: ${session.sessionName} (${session.programName}), weekday ${session.weekday}, '
                    'placed on ${_dayFormat.format(session.placedOn)}',
                  )
              else
                const Text('Goal: none'),
            ],
          ),
        ),
      );
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.title, required this.week});

  final String title;
  final TrainingWeek week;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          title: Text('$title: ${week.verdict?.name ?? 'unknown verdict'}'),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${week.doneCount} of ${week.targetCount}, ${week.extraCount} extra, '
                'streak of ${week.streakLength}',
              ),
              if (week.startsNextWeek) const Text('The goal starts next week'),
              for (final TrainingWeekDay day in week.days) ...<Widget>[
                Text(
                  _dayFormat.format(day.day) +
                      (day.isRestDay ? ': rest day' : '') +
                      (day.joker != null ? ' (Joker: ${day.joker!.name})' : ''),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                for (final TrainingWeekSession session in day.sessions) Text('  ${_describe(session)}'),
              ],
            ],
          ),
        ),
      );

  String _describe(TrainingWeekSession session) => <String>[
        if (session.isHidden) 'Hidden by the offer' else '${session.sessionName} (${session.programName})',
        session.state.name,
        if (session.plannedDay case final DateTime day) 'planned ${_dayFormat.format(day)}' else 'extra',
        if (session.doneDay case final DateTime day) 'done ${_dayFormat.format(day)}',
        if (session.sessionLogId case final int id) 'note $id',
      ].join(', ');
}
