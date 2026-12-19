import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'screens/trips_screen.dart';
import 'screens/itinerary_screen.dart';
import 'screens/expenses_screen.dart';
import 'screens/travel_design.dart';

void main() => runApp(const TravelPlannerApp());

class TravelPlannerApp extends StatelessWidget {
  const TravelPlannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(seedColor: coral).copyWith(
      primary: const Color(0xffb74738),
      onPrimary: Colors.white,
      surface: cream,
      onSurface: wine,
      onSurfaceVariant: const Color(0xff654b54),
      secondaryContainer: const Color(0xfffcebe6),
      onSecondaryContainer: wine,
    );
    return MaterialApp(
      title: 'Travel Planner',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: cream,
        appBarTheme: const AppBarTheme(
          backgroundColor: cream,
          foregroundColor: wine,
          centerTitle: false,
          scrolledUnderElevation: 0,
          titleTextStyle: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 21,
            color: wine,
          ),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xffeaeaea)),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(32),
            ),
          ),
        ),
        dividerTheme: const DividerThemeData(
          color: Color(0xffeaeaea),
          thickness: 1,
        ),
        listTileTheme: const ListTileThemeData(
          iconColor: Color(0xffb74738),
          textColor: wine,
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          elevation: 0,
          backgroundColor: Color(0xfffcebe6),
          foregroundColor: Color(0xff933e32),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 48),
            side: const BorderSide(color: Color(0xffdfb8b2)),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: cream,
          elevation: 0,
          height: 72,
          indicatorColor: const Color(0xfffcebe6),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: states.contains(WidgetState.selected)
                  ? scheme.primary
                  : wine,
            ),
          ),
        ),
      ),
      home: const MainNavigation(),
    );
  }
}

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});
  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int index = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(
      index: index,
      children: [
        HomeScreen(active: index == 0),
        TripsScreen(active: index == 1),
        ItineraryScreen(active: index == 2),
        ExpensesScreen(active: index == 3),
      ],
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: index,
      onDestinationSelected: (i) => setState(() => index = i),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home),
          label: 'Główna',
        ),
        NavigationDestination(
          icon: Icon(Icons.work_outline),
          selectedIcon: Icon(Icons.work),
          label: 'Podróże',
        ),
        NavigationDestination(
          icon: Icon(Icons.calendar_today_outlined),
          selectedIcon: Icon(Icons.calendar_month),
          label: 'Plan',
        ),
        NavigationDestination(
          icon: Icon(Icons.account_balance_wallet_outlined),
          selectedIcon: Icon(Icons.account_balance_wallet),
          label: 'Wydatki',
        ),
      ],
    ),
  );
}
