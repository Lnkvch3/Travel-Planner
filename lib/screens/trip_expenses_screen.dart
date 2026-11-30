import 'package:flutter/material.dart';
import '../algorithms/expense_settlement.dart';

class TripExpensesScreen extends StatefulWidget {
  final Map<String, dynamic> trip;

  const TripExpensesScreen({super.key, required this.trip});

  @override
  State<TripExpensesScreen> createState() => _TripExpensesScreenState();
}

class _TripExpensesScreenState extends State<TripExpensesScreen> {
  final List<String> members = ['Anna', 'Szymon', 'Kasia'];

  final List<Expense> expenses = [];

  String formatMoney(int cents) {
    return '${(cents / 100).toStringAsFixed(2)} zł';
  }

  Future<void> addExpense() async {
    final titleController = TextEditingController();
    final amountController = TextEditingController();

    String paidBy = members.first;
    final selectedParticipants = members.toSet();

    final newExpense = await showDialog<Expense>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Dodaj wydatek'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleController,
                      decoration: const InputDecoration(
                        labelText: 'Nazwa wydatku',
                        hintText: 'Np. Hotel',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Kwota w zł',
                        hintText: 'Np. 150,50',
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: paidBy,
                      decoration: const InputDecoration(
                        labelText: 'Kto zapłacił?',
                      ),
                      items: members.map((member) {
                        return DropdownMenuItem(
                          value: member,
                          child: Text(member),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            paidBy = value;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Kogo dotyczy wydatek?',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    ...members.map((member) {
                      return CheckboxListTile(
                        title: Text(member),
                        value: selectedParticipants.contains(member),
                        onChanged: (checked) {
                          setDialogState(() {
                            if (checked == true) {
                              selectedParticipants.add(member);
                            } else {
                              selectedParticipants.remove(member);
                            }
                          });
                        },
                      );
                    }),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Anuluj'),
                ),
                FilledButton(
                  onPressed: () {
                    final title = titleController.text.trim();

                    final amount = double.tryParse(
                      amountController.text.trim().replaceAll(',', '.'),
                    );

                    if (title.isEmpty ||
                        amount == null ||
                        !amount.isFinite ||
                        amount <= 0 ||
                        selectedParticipants.isEmpty) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Wpisz poprawną nazwę, kwotę '
                            'i wybierz uczestników.',
                          ),
                        ),
                      );
                      return;
                    }

                    final cents = (amount * 100).round();

                    if (cents <= 0) return;

                    Navigator.pop(
                      dialogContext,
                      Expense(
                        title: title,
                        amountInCents: cents,
                        paidBy: paidBy,
                        participants: selectedParticipants.toList(),
                      ),
                    );
                  },
                  child: const Text('Zapisz'),
                ),
              ],
            );
          },
        );
      },
    );

    if (!mounted || newExpense == null) return;

    setState(() {
      expenses.add(newExpense);
    });
  }

  @override
  Widget build(BuildContext context) {
    final result = ExpenseSettlement.calculate(
      members: members,
      expenses: expenses,
    );

    final total = expenses.fold<int>(
      0,
      (sum, expense) => sum + expense.amountInCents,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Wydatki i rozliczenia')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: addExpense,
        icon: const Icon(Icons.add),
        label: const Text('Dodaj wydatek'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
        children: [
          Text(
            widget.trip['title']?.toString() ?? 'Podróż',
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),

          Card(
            color: const Color(0xFFFCE8F0),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Text('Łączne wydatki'),
                  const SizedBox(height: 8),
                  Text(
                    formatMoney(total),
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),
          const Text(
            'Lista wydatków',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          if (expenses.isEmpty)
            const Card(
              child: ListTile(
                leading: Icon(Icons.receipt_long_outlined),
                title: Text('Brak wydatków'),
                subtitle: Text('Dodaj pierwszy koszt podróży.'),
              ),
            ),

          ...expenses.map((expense) {
            return Card(
              child: ListTile(
                leading: const Icon(
                  Icons.receipt_long_outlined,
                  color: Color(0xFFB85D85),
                ),
                title: Text(expense.title),
                subtitle: Text(
                  'Zapłacił(a): ${expense.paidBy}\n'
                  'Uczestnicy: '
                  '${expense.participants.join(", ")}',
                ),
                isThreeLine: true,
                trailing: Text(
                  formatMoney(expense.amountInCents),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            );
          }),

          const SizedBox(height: 28),
          const Text(
            'Salda uczestników',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          ...result.balances.entries.map((entry) {
            final balance = entry.value;

            return Card(
              child: ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(entry.key),
                trailing: Text(
                  balance > 0
                      ? '+${formatMoney(balance)}'
                      : formatMoney(balance),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: balance > 0
                        ? Colors.green
                        : balance < 0
                        ? Colors.red
                        : Colors.grey,
                  ),
                ),
              ),
            );
          }),

          const SizedBox(height: 28),
          const Text(
            'Proponowane przelewy',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          if (result.transfers.isEmpty)
            const Card(
              child: ListTile(
                leading: Icon(Icons.check_circle_outline),
                title: Text('Brak przelewów do wykonania'),
              ),
            ),

          ...result.transfers.map((transfer) {
            return Card(
              child: ListTile(
                leading: const Icon(Icons.swap_horiz, color: Color(0xFFB85D85)),
                title: Text('${transfer.from} → ${transfer.to}'),
                subtitle: const Text('Proponowany przelew'),
                trailing: Text(
                  formatMoney(transfer.amountInCents),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
