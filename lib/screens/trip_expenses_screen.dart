import 'package:flutter/material.dart';

import '../algorithms/expense_settlement.dart';
import '../services/api_service.dart';

class TripExpensesScreen extends StatefulWidget {
  final Map<String, dynamic> trip;

  const TripExpensesScreen({super.key, required this.trip});

  @override
  State<TripExpensesScreen> createState() => _TripExpensesScreenState();
}

class _TripExpensesScreenState extends State<TripExpensesScreen> {
  List<Map<String, dynamic>> members = [];
  List<Map<String, dynamic>> expenses = [];

  bool isLoading = true;
  String? error;

  int get tripId => (widget.trip['id'] as num).toInt();

  @override
  void initState() {
    super.initState();
    loadData();
  }

  String formatMoney(int cents) {
    final absolute = cents.abs();
    final whole = absolute ~/ 100;
    final fraction = (absolute % 100).toString().padLeft(2, '0');

    return '${cents < 0 ? '-' : ''}$whole,$fraction zł';
  }

  String memberName(String id) {
    for (final member in members) {
      if (member['id'].toString() == id) {
        final name = member['username'].toString();

        final duplicates = members.where(
          (item) => item['username'].toString() == name,
        );

        if (duplicates.length > 1) {
          return '$name (${member['email']})';
        }

        return name;
      }
    }

    return 'Uczestnik $id';
  }

  List<Expense> toAlgorithmExpenses(List<Map<String, dynamic>> source) {
    return source.map((expense) {
      return Expense(
        title: expense['title'].toString(),
        amountInCents: (expense['amount_in_cents'] as num).toInt(),
        paidBy: expense['paid_by_participant_id'].toString(),
        participants: (expense['participant_ids'] as List)
            .map((id) => id.toString())
            .toList(),
      );
    }).toList();
  }

  Future<void> loadData([Future<void> Function()? mutation]) async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      error = null;
    });

    try {
      if (mutation != null) {
        await mutation();
      }

      final loadedExpenses = await ApiService.getExpenses(tripId);
      final loadedMembers = await ApiService.getExpenseMembers(tripId);

      // Sprawdzenie spójności danych przed wyświetleniem.
      ExpenseSettlement.calculate(
        members: loadedMembers
            .map((member) => member['id'].toString())
            .toList(),
        expenses: toAlgorithmExpenses(loadedExpenses),
      );

      if (!mounted) return;

      setState(() {
        members = loadedMembers;
        expenses = loadedExpenses;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        error = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // =====================================
  // DODAWANIE UCZESTNIKA
  // =====================================

  Future<void> addMember() async {
    String username = '';
    String email = '';
    String? validationError;

    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Dodaj uczestnika'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    onChanged: (value) => username = value.trim(),
                    decoration: const InputDecoration(
                      labelText: 'Imię i nazwisko',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    onChanged: (value) => email = value.trim(),
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Adres e-mail',
                    ),
                  ),
                  if (validationError != null)
                    Text(
                      validationError!,
                      style: const TextStyle(color: Colors.red),
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Anuluj'),
                ),
                FilledButton(
                  onPressed: () {
                    if (username.isEmpty ||
                        username.length > 100 ||
                        email.length > 255 ||
                        !email.contains('@')) {
                      setDialogState(() {
                        validationError = 'Podaj poprawne dane.';
                      });
                      return;
                    }

                    Navigator.pop(dialogContext, {
                      'username': username,
                      'email': email,
                    });
                  },
                  child: const Text('Dodaj'),
                ),
              ],
            );
          },
        );
      },
    );

    if (!mounted || result == null) return;

    await loadData(
      () => ApiService.addExpenseMember(
        tripId: tripId,
        username: result['username']!,
        email: result['email']!,
      ),
    );
  }

  // =====================================
  // POTWIERDZENIE USUWANIA
  // =====================================

  Future<bool> confirmDelete(String message) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Potwierdź usunięcie'),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Anuluj'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Usuń'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> removeMember(int id) async {
    final confirmed = await confirmDelete('Czy usunąć uczestnika podróży?');

    if (!mounted || !confirmed) return;

    await loadData(
      () => ApiService.deleteExpenseMember(tripId: tripId, participantId: id),
    );
  }

  Future<void> removeExpense(int id) async {
    final confirmed = await confirmDelete('Czy usunąć ten wydatek?');

    if (!mounted || !confirmed) return;

    await loadData(
      () => ApiService.deleteExpense(tripId: tripId, expenseId: id),
    );
  }

  // =====================================
  // DODAWANIE WYDATKU
  // =====================================

  Future<void> addExpense() async {
    if (members.isEmpty || isLoading) return;

    String title = '';
    String amount = '';
    String? validationError;

    int paidBy = (members.first['id'] as num).toInt();

    final selected = members
        .map((member) => (member['id'] as num).toInt())
        .toSet();

    final result = await showDialog<Map<String, dynamic>>(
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
                      onChanged: (value) => title = value.trim(),
                      decoration: const InputDecoration(
                        labelText: 'Nazwa wydatku',
                        hintText: 'Np. Hotel',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      onChanged: (value) => amount = value.trim(),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Kwota w zł',
                        hintText: '150,50',
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<int>(
                      initialValue: paidBy,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Kto zapłacił?',
                      ),
                      items: members.map((member) {
                        final id = (member['id'] as num).toInt();

                        return DropdownMenuItem(
                          value: id,
                          child: Text(memberName(id.toString())),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => paidBy = value);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Kogo dotyczy wydatek?',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    ...members.map((member) {
                      final id = (member['id'] as num).toInt();

                      return CheckboxListTile(
                        title: Text(memberName(id.toString())),
                        value: selected.contains(id),
                        onChanged: (checked) {
                          setDialogState(() {
                            if (checked == true) {
                              selected.add(id);
                            } else {
                              selected.remove(id);
                            }
                          });
                        },
                      );
                    }),
                    if (validationError != null)
                      Text(
                        validationError!,
                        style: const TextStyle(color: Colors.red),
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Anuluj'),
                ),
                FilledButton(
                  onPressed: () {
                    final normalized = amount.replaceAll(',', '.');

                    if (title.isEmpty ||
                        title.length > 200 ||
                        selected.isEmpty ||
                        !RegExp(
                          r'^\d{1,8}(\.\d{1,2})?$',
                        ).hasMatch(normalized)) {
                      setDialogState(() {
                        validationError =
                            'Podaj nazwę, poprawną kwotę '
                            'i wybierz uczestników.';
                      });

                      return;
                    }

                    final parts = normalized.split('.');

                    final cents =
                        int.parse(parts.first) * 100 +
                        (parts.length == 2
                            ? int.parse(parts[1].padRight(2, '0'))
                            : 0);

                    if (cents <= 0 || cents > 1000000000) {
                      setDialogState(() {
                        validationError = 'Niepoprawna kwota.';
                      });

                      return;
                    }

                    Navigator.pop(dialogContext, {
                      'title': title,
                      'amount': cents,
                      'paidBy': paidBy,
                      'participants': selected.toList()..sort(),
                    });
                  },
                  child: const Text('Zapisz'),
                ),
              ],
            );
          },
        );
      },
    );

    if (!mounted || result == null) return;

    await loadData(
      () => ApiService.createExpense(
        tripId: tripId,
        title: result['title'] as String,
        amountInCents: result['amount'] as int,
        paidByParticipantId: result['paidBy'] as int,
        participantIds: result['participants'] as List<int>,
      ),
    );
  }

  // =====================================
  // INTERFEJS
  // =====================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Wydatki i rozliczenia'),
        actions: [
          IconButton(
            tooltip: 'Odśwież',
            onPressed: isLoading ? null : () => loadData(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: isLoading || error != null || members.isEmpty
            ? null
            : addExpense,
        icon: const Icon(Icons.add),
        label: const Text('Dodaj wydatek'),
      ),
      body: buildBody(),
    );
  }

  Widget buildBody() {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.red),
              const SizedBox(height: 12),
              Text(error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => loadData(),
                child: const Text('Spróbuj ponownie'),
              ),
            ],
          ),
        ),
      );
    }

    final result = ExpenseSettlement.calculate(
      members: members.map((member) => member['id'].toString()).toList(),
      expenses: toAlgorithmExpenses(expenses),
    );

    final total = expenses.fold<int>(
      0,
      (sum, expense) => sum + (expense['amount_in_cents'] as num).toInt(),
    );

    return ListView(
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
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Text('Łączne wydatki'),
                const SizedBox(height: 8),
                Text(
                  formatMoney(total),
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text('${expenses.length} wydatków'),
              ],
            ),
          ),
        ),

        const SizedBox(height: 24),

        Row(
          children: [
            Expanded(child: sectionTitle('Uczestnicy')),
            IconButton(
              tooltip: 'Dodaj uczestnika',
              onPressed: addMember,
              icon: const Icon(Icons.person_add_alt_1),
            ),
          ],
        ),

        if (members.isEmpty)
          const Card(
            child: ListTile(
              title: Text('Brak uczestników'),
              subtitle: Text('Dodaj uczestników przed zapisaniem wydatku.'),
            ),
          ),

        ...members.map((member) {
          final id = (member['id'] as num).toInt();

          return Card(
            child: ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(member['username'].toString()),
              subtitle: Text(member['email'].toString()),
              trailing: IconButton(
                tooltip: 'Usuń uczestnika',
                onPressed: () => removeMember(id),
                icon: const Icon(Icons.delete_outline),
              ),
            ),
          );
        }),

        const SizedBox(height: 24),

        sectionTitle('Lista wydatków'),

        if (expenses.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.receipt_long_outlined),
              title: Text('Brak wydatków'),
              subtitle: Text('Dodaj pierwszy koszt podróży.'),
            ),
          ),

        ...expenses.map((expense) {
          final participantNames = (expense['participant_ids'] as List)
              .map((id) => memberName(id.toString()))
              .join(', ');

          return Card(
            child: ListTile(
              leading: const Icon(
                Icons.receipt_long_outlined,
                color: Color(0xFFB85D85),
              ),
              title: Text(expense['title'].toString()),
              subtitle: Text(
                '${formatMoney((expense['amount_in_cents'] as num).toInt())}\n'
                'Zapłacił(a): ${memberName(expense['paid_by_participant_id'].toString())}\n'
                'Uczestnicy: $participantNames',
              ),
              trailing: IconButton(
                tooltip: 'Usuń wydatek',
                onPressed: () => removeExpense((expense['id'] as num).toInt()),
                icon: const Icon(Icons.delete_outline),
              ),
            ),
          );
        }),

        const SizedBox(height: 24),

        sectionTitle('Salda uczestników'),

        ...result.balances.entries.map((entry) {
          final balance = entry.value;

          return Card(
            child: ListTile(
              leading: const Icon(Icons.account_balance_wallet_outlined),
              title: Text(memberName(entry.key)),
              subtitle: Text(
                balance > 0
                    ? 'Do otrzymania'
                    : balance < 0
                    ? 'Do oddania'
                    : 'Rozliczono',
              ),
              trailing: Text(
                balance > 0 ? '+${formatMoney(balance)}' : formatMoney(balance),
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

        const SizedBox(height: 24),

        sectionTitle('Proponowane przelewy'),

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
              title: Text(
                '${memberName(transfer.from)} → '
                '${memberName(transfer.to)}',
              ),
              trailing: Text(
                formatMoney(transfer.amountInCents),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget sectionTitle(String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        value,
        style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
      ),
    );
  }
}
