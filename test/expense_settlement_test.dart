import 'package:flutter_test/flutter_test.dart';
import 'package:travel_planner/algorithms/expense_settlement.dart';

void main() {
  test('Rozliczenie trzech uczestników', () {
    final result = ExpenseSettlement.calculate(
      members: ['Anna', 'Szymon', 'Kasia'],
      expenses: [
        Expense(
          title: 'Hotel',
          amountInCents: 30000,
          paidBy: 'Anna',
          participants: ['Anna', 'Szymon', 'Kasia'],
        ),
        Expense(
          title: 'Jedzenie',
          amountInCents: 15000,
          paidBy: 'Szymon',
          participants: ['Anna', 'Szymon', 'Kasia'],
        ),
      ],
    );

    expect(result.balances['Anna'], 15000);
    expect(result.balances['Szymon'], 0);
    expect(result.balances['Kasia'], -15000);

    expect(result.transfers.length, 1);

    expect(result.transfers.first.from, 'Kasia');
    expect(result.transfers.first.to, 'Anna');
    expect(result.transfers.first.amountInCents, 15000);
  });

  test('Podział kwoty 10 zł na trzy osoby', () {
    final result = ExpenseSettlement.calculate(
      members: ['Anna', 'Szymon', 'Kasia'],
      expenses: [
        Expense(
          title: 'Bilety',
          amountInCents: 1000,
          paidBy: 'Anna',
          participants: ['Anna', 'Szymon', 'Kasia'],
        ),
      ],
    );

    final sum = result.balances.values.reduce((a, b) => a + b);

    expect(sum, 0);

    final totalTransfers = result.transfers.fold<int>(
      0,
      (sum, transfer) => sum + transfer.amountInCents,
    );

    expect(totalTransfers, 666);
  });
}
