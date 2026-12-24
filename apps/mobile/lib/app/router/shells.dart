import 'package:go_router/go_router.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class CustomerShell extends StatelessWidget {
  const CustomerShell({required this.shell, super.key});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return _ShellScaffold(
      shell: shell,
      destinations: <NavigationDestination>[
        _destination(Icons.home_outlined, Icons.home, l10n.navHome),
        _destination(
          Icons.receipt_long_outlined,
          Icons.receipt_long,
          l10n.navJobs,
        ),
        _destination(Icons.bookmark_border, Icons.bookmark, l10n.navSaved),
        _destination(Icons.person_outline, Icons.person, l10n.navProfile),
      ],
    );
  }
}

class WorkerShell extends StatelessWidget {
  const WorkerShell({required this.shell, super.key});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return _ShellScaffold(
      shell: shell,
      destinations: <NavigationDestination>[
        _destination(
          Icons.dashboard_outlined,
          Icons.dashboard,
          l10n.navDashboard,
        ),
        _destination(
          Icons.receipt_long_outlined,
          Icons.receipt_long,
          l10n.navJobs,
        ),
        _destination(Icons.person_outline, Icons.person, l10n.navProfile),
        _destination(Icons.menu, Icons.menu_open, l10n.navMore),
      ],
    );
  }
}

NavigationDestination _destination(
  IconData icon,
  IconData selectedIcon,
  String label,
) {
  return NavigationDestination(
    icon: Icon(icon),
    selectedIcon: Icon(selectedIcon),
    label: label,
  );
}

class _ShellScaffold extends StatelessWidget {
  const _ShellScaffold({required this.shell, required this.destinations});

  final StatefulNavigationShell shell;
  final List<NavigationDestination> destinations;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        position: DecorationPosition.foreground,
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          // Tapping the open tab again returns to its first page.
          onDestinationSelected: (int index) => shell.goBranch(
            index,
            initialLocation: index == shell.currentIndex,
          ),
          destinations: destinations,
        ),
      ),
    );
  }
}
