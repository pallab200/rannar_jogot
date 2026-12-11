import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/admin_auth_provider.dart';
import 'screens/category_list_screen.dart';
import 'screens/video_list_screen.dart';

/// The admin panel: a bottom bar with Categories and Videos.
class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_index == 0 ? 'Admin: Categories' : 'Admin: Videos'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => context.read<AdminAuthProvider>().signOut(),
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: const [CategoryListScreen(), VideoListScreen()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.category_outlined),
            selectedIcon: Icon(Icons.category_rounded),
            label: 'Categories',
          ),
          NavigationDestination(
            icon: Icon(Icons.video_library_outlined),
            selectedIcon: Icon(Icons.video_library_rounded),
            label: 'Videos',
          ),
        ],
      ),
    );
  }
}
