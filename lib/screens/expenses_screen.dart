import 'package:flutter/material.dart';

class ExpensesScreen extends StatelessWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Wydatki i rozliczenia')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Finanse podróży',
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          const Text(
            'Kontroluj koszty i rozliczaj wydatki '
            'ze wszystkimi uczestnikami wyjazdu.',
          ),
          const SizedBox(height: 24),

          _featureCard(
            Icons.receipt_long_outlined,
            'Wydatki',
            'Dodawanie kosztów i przypisywanie płatnika.',
          ),

          _featureCard(
            Icons.people_outline,
            'Podział kosztów',
            'Równy i indywidualny podział wydatków.',
          ),

          _featureCard(
            Icons.account_balance_wallet_outlined,
            'Salda uczestników',
            'Automatyczne obliczanie należności.',
          ),

          _featureCard(
            Icons.swap_horiz,
            'Rozliczenia',
            'Minimalizacja liczby przelewów.',
          ),

          _featureCard(
            Icons.place_outlined,
            'Kontekst wydatków',
            'Powiązanie kosztów z dniem i miejscem.',
          ),
        ],
      ),
    );
  }

  Widget _featureCard(IconData icon, String title, String description) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Icon(icon, size: 30, color: const Color(0xFFB85D85)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(description),
      ),
    );
  }
}
