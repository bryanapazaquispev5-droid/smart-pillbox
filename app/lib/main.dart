import 'package:flutter/material.dart';

import 'core/health_theme.dart';
import 'core/pillbox_controller.dart';
import 'medication.dart';
import 'ui/capsule_bar.dart';
import 'ui/glass.dart';
import 'ui/pages/agenda_page.dart';
import 'ui/pages/assistant_page.dart';
import 'ui/pages/date_time_page.dart';
import 'ui/pages/home_page.dart';
import 'ui/pages/routine_form_page.dart';
import 'ui/pages/routines_page.dart';
import 'ui/pages/settings_page.dart';

void main() => runApp(CuraDiaApp(controller: PillboxController()));

class CuraDiaApp extends StatefulWidget {
  const CuraDiaApp({super.key, required this.controller});
  final PillboxController controller;
  @override
  State<CuraDiaApp> createState() => _CuraDiaAppState();
}

class _CuraDiaAppState extends State<CuraDiaApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.initialize();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !widget.controller.isConnected) {
      widget.controller.connect(automatic: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Smart Pillbox',
    theme: HealthTheme.data,
    home: AppShell(controller: widget.controller),
  );
}

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller});
  final PillboxController controller;
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int selected = 0;
  int? _programmaticPageTarget;
  late final PageController _pageController = PageController(initialPage: 0);
  bool formOpen = false, dateOpen = false;
  Medication? editing;
  DateTime dateInitial = DateTime.now();
  GlobalKey<RoutineFormPageState> formKey = GlobalKey<RoutineFormPageState>();
  GlobalKey<DateTimePageState> dateKey = GlobalKey<DateTimePageState>();
  PillboxController get c => widget.controller;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (selected == index) return;
    _programmaticPageTarget = index;
    setState(() => selected = index);
    _pageController
        .animateToPage(
          index,
          duration: const Duration(milliseconds: 340),
          curve: Curves.easeOutCubic,
        )
        .whenComplete(() {
          if (mounted && _programmaticPageTarget == index) {
            _programmaticPageTarget = null;
          }
        });
  }

  void _openForm({Medication? initial}) {
    setState(() {
      editing = initial;
      formOpen = true;
      dateOpen = false;
      formKey = GlobalKey<RoutineFormPageState>();
    });
  }

  void _closeForm() => setState(() {
    formOpen = false;
    dateOpen = false;
  });
  void _openDate(DateTime initial) => setState(() {
    dateInitial = initial;
    dateOpen = true;
    dateKey = GlobalKey<DateTimePageState>();
  });
  void _closeDate() => setState(() => dateOpen = false);
  void _useDate(DateTime date) {
    formKey.currentState?.setFirstDose(date);
    setState(() => dateOpen = false);
  }

  List<CapsuleAction> _actions() {
    if (dateOpen) {
      return [
        CapsuleAction(
          icon: Icons.close_rounded,
          label: c.text('cancel'),
          onPressed: _closeDate,
        ),
        CapsuleAction(
          icon: Icons.check_rounded,
          label: c.text('apply'),
          primary: true,
          onPressed: () => dateKey.currentState?.confirmDate(),
        ),
      ];
    }
    if (formOpen) {
      return [
        if (editing != null)
          CapsuleAction(
            icon: Icons.delete_outline_rounded,
            label: c.text('delete'),
            onPressed: () => formKey.currentState?.deleteRoutine(),
          ),
        CapsuleAction(
          icon: Icons.close_rounded,
          label: c.text('cancel'),
          onPressed: _closeForm,
        ),
        CapsuleAction(
          icon: Icons.check_rounded,
          label: c.text('save'),
          primary: true,
          enabled: !c.isSaving,
          busy: c.isSaving,
          onPressed: () => formKey.currentState?.submit(),
        ),
      ];
    }
    return const [];
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: c,
    builder: (context, _) {
      final tabs = [
        HomePage(
          controller: c,
          onOpenRoutines: () => _selectTab(1),
        ),
        RoutinesPage(
          controller: c,
          onAdd: () => _openForm(),
          onEdit: (med) => _openForm(initial: med),
        ),
        AgendaPage(controller: c),
        AssistantPage(controller: c),
        SettingsPage(controller: c),
      ];
      final tabItems = [
        CapsuleItem(Icons.wb_sunny_outlined, c.text('today')),
        CapsuleItem(Icons.medication_outlined, c.text('routines')),
        CapsuleItem(Icons.calendar_month_outlined, c.text('agenda')),
        CapsuleItem(Icons.chat_bubble_outline_rounded, c.text('liaTab')),
        CapsuleItem(Icons.tune_rounded, c.text('settings')),
      ];
      return LiquidBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 340),
                      curve: Curves.easeOutCubic,
                      left: formOpen ? -width * 0.28 : 0,
                      right: formOpen ? width * 0.28 : 0,
                      top: 0,
                      bottom: 0,
                      child: IgnorePointer(
                        ignoring: formOpen || dateOpen,
                        child: PageView(
                          controller: _pageController,
                          physics: const BouncingScrollPhysics(),
                          onPageChanged: (i) {
                            if (_programmaticPageTarget != null) {
                              if (i == _programmaticPageTarget) {
                                _programmaticPageTarget = null;
                              }
                              return;
                            }
                            if (selected != i) setState(() => selected = i);
                          },
                          children: tabs,
                        ),
                      ),
                    ),
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 340),
                      curve: Curves.easeOutCubic,
                      left: formOpen ? (dateOpen ? -width * 0.28 : 0) : width,
                      right: formOpen ? (dateOpen ? width * 0.28 : 0) : -width,
                      top: 0,
                      bottom: 0,
                      child: IgnorePointer(
                        ignoring: !formOpen || dateOpen,
                        child: ColoredBox(
                          color: HealthTheme.paper,
                          child: RoutineFormPage(
                            key: formKey,
                            controller: c,
                            initial: editing,
                            onCancel: _closeForm,
                            onPickDate: _openDate,
                            onDone: _closeForm,
                          ),
                        ),
                      ),
                    ),
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 340),
                      curve: Curves.easeOutCubic,
                      left: dateOpen ? 0 : width,
                      right: dateOpen ? 0 : -width,
                      top: 0,
                      bottom: 0,
                      child: IgnorePointer(
                        ignoring: !dateOpen,
                        child: ColoredBox(
                          color: HealthTheme.paper,
                          child: DateTimePage(
                            key: dateKey,
                            initial: dateInitial,
                            language: c.language,
                            onCancel: _closeDate,
                            onUse: _useDate,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          bottomNavigationBar: CapsuleBar(
            index: selected,
            items: tabItems,
            actions: formOpen || dateOpen ? _actions() : null,
            modeKey: dateOpen
                ? 'date'
                : formOpen
                ? 'form'
                : 'tabs',
            onSelect: _selectTab,
          ),
        ),
      );
    },
  );
}

String dateLabel(DateTime value, String language) {
  const es = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];
  const en = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return language == 'es'
      ? '${value.day} de ${es[value.month - 1]}'
      : '${en[value.month - 1]} ${value.day}';
}

String timeLabel(DateTime value) =>
    '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
