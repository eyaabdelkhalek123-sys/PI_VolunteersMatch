import 'package:flutter/material.dart';
import 'admin_associations_tab.dart';
import 'admin_dashboard_tab.dart';
import 'admin_more_tab.dart';
import 'admin_reviews_tab.dart';
import 'admin_users_tab.dart';

/// Espace administrateur : 5 onglets.
class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  int _index = 0;

  static const _titles = [
    'Tableau de bord',
    'Validation des associations',
    'Gestion des comptes',
    'Modération des avis',
    'Plus',
  ];

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      AdminDashboardTab(onGoTo: (i) => setState(() => _index = i)),
      const AdminAssociationsTab(),
      const AdminUsersTab(),
      const AdminReviewsTab(),
      const AdminMoreTab(),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(_titles[_index])),
      body: pages[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.insights_outlined),
              selectedIcon: Icon(Icons.insights_rounded),
              label: 'Stats'),
          NavigationDestination(
              icon: Icon(Icons.verified_outlined),
              selectedIcon: Icon(Icons.verified_rounded),
              label: 'Validation'),
          NavigationDestination(
              icon: Icon(Icons.people_outline_rounded),
              selectedIcon: Icon(Icons.people_rounded),
              label: 'Comptes'),
          NavigationDestination(
              icon: Icon(Icons.rate_review_outlined),
              selectedIcon: Icon(Icons.rate_review_rounded),
              label: 'Avis'),
          NavigationDestination(
              icon: Icon(Icons.more_horiz_rounded),
              selectedIcon: Icon(Icons.more_horiz_rounded),
              label: 'Plus'),
        ],
      ),
    );
  }
}
