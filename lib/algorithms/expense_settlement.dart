class Expense {
  final String title;
  final int amountInCents;
  final String paidBy;
  final List<String> participants;

  Expense({
    required this.title,
    required this.amountInCents,
    required this.paidBy,
    required this.participants,
  });
}

class Transfer {
  final String from;
  final String to;
  final int amountInCents;

  Transfer({required this.from, required this.to, required this.amountInCents});
}

class SettlementResult {
  final Map<String, int> balances;
  final List<Transfer> transfers;

  SettlementResult({required this.balances, required this.transfers});
}

class ExpenseSettlement {
  static SettlementResult calculate({
    required List<String> members,
    required List<Expense> expenses,
  }) {
    final balances = <String, int>{for (final member in members) member: 0};

    for (final expense in expenses) {
      if (expense.amountInCents <= 0) {
        throw ArgumentError('Kwota musi być dodatnia.');
      }

      if (!balances.containsKey(expense.paidBy)) {
        throw ArgumentError('Płatnik nie należy do grupy.');
      }

      final participants = expense.participants.toSet().toList();

      if (participants.isEmpty) {
        throw ArgumentError('Wydatek nie ma uczestników.');
      }

      for (final person in participants) {
        if (!balances.containsKey(person)) {
          throw ArgumentError('Uczestnik nie należy do grupy: $person');
        }
      }

      // Płatnik wyłożył pieniądze za cały wydatek.
      balances[expense.paidBy] =
          balances[expense.paidBy]! + expense.amountInCents;

      // Podział na grosze, bez błędów zaokrągleń.
      final baseShare = expense.amountInCents ~/ participants.length;

      final remainder = expense.amountInCents % participants.length;

      for (var i = 0; i < participants.length; i++) {
        final share = baseShare + (i < remainder ? 1 : 0);

        balances[participants[i]] = balances[participants[i]]! - share;
      }
    }

    final debtors = <MapEntry<String, int>>[];
    final creditors = <MapEntry<String, int>>[];

    for (final entry in balances.entries) {
      if (entry.value < 0) {
        debtors.add(MapEntry(entry.key, -entry.value));
      } else if (entry.value > 0) {
        creditors.add(entry);
      }
    }

    // Największe należności i długi obsługujemy najpierw.
    debtors.sort((a, b) => b.value.compareTo(a.value));
    creditors.sort((a, b) => b.value.compareTo(a.value));

    final transfers = <Transfer>[];

    var debtorIndex = 0;
    var creditorIndex = 0;

    while (debtorIndex < debtors.length && creditorIndex < creditors.length) {
      final debtor = debtors[debtorIndex];
      final creditor = creditors[creditorIndex];

      final amount = debtor.value < creditor.value
          ? debtor.value
          : creditor.value;

      transfers.add(
        Transfer(from: debtor.key, to: creditor.key, amountInCents: amount),
      );

      final remainingDebt = debtor.value - amount;
      final remainingCredit = creditor.value - amount;

      debtors[debtorIndex] = MapEntry(debtor.key, remainingDebt);

      creditors[creditorIndex] = MapEntry(creditor.key, remainingCredit);

      if (remainingDebt == 0) debtorIndex++;
      if (remainingCredit == 0) creditorIndex++;
    }

    return SettlementResult(balances: balances, transfers: transfers);
  }
}
