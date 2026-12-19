from sqlalchemy.orm import configure_mappers

from database import engine
from models import Expense, ExpenseShare


def migrate():
    configure_mappers()

    with engine.begin() as connection:
        Expense.__table__.create(
            bind=connection,
            checkfirst=True
        )

        print("OK: expenses")

        ExpenseShare.__table__.create(
            bind=connection,
            checkfirst=True
        )

        print("OK: expense_shares")

    print("Migracja wydatków zakończona pomyślnie!")


if __name__ == "__main__":
    migrate()