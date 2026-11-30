from sqlalchemy import text
from sqlalchemy.orm import configure_mappers

from database import engine
from models import DayPlan, DayPlanItem


def migrate():
    configure_mappers()

    with engine.begin() as connection:

        print("Połączono z PostgreSQL")

        # 1. Dodanie czasu zwiedzania
        connection.execute(text("""
            ALTER TABLE attractions
            ADD COLUMN IF NOT EXISTS duration_minutes
            INTEGER NOT NULL DEFAULT 60;
        """))

        print("OK: duration_minutes")

        # 2. Dodanie priorytetu atrakcji
        connection.execute(text("""
            ALTER TABLE attractions
            ADD COLUMN IF NOT EXISTS priority
            INTEGER NOT NULL DEFAULT 3;
        """))

        print("OK: priority")

        # 3. Ograniczenia poprawności danych
        connection.execute(text("""
            DO $$
            BEGIN
                IF NOT EXISTS (
                    SELECT 1
                    FROM pg_constraint
                    WHERE conname = 'ck_attraction_duration'
                    AND conrelid = 'attractions'::regclass
                ) THEN
                    ALTER TABLE attractions
                    ADD CONSTRAINT ck_attraction_duration
                    CHECK (duration_minutes BETWEEN 1 AND 1440);
                END IF;
            END $$;
        """))

        connection.execute(text("""
            DO $$
            BEGIN
                IF NOT EXISTS (
                    SELECT 1
                    FROM pg_constraint
                    WHERE conname = 'ck_attraction_priority'
                    AND conrelid = 'attractions'::regclass
                ) THEN
                    ALTER TABLE attractions
                    ADD CONSTRAINT ck_attraction_priority
                    CHECK (priority BETWEEN 1 AND 5);
                END IF;
            END $$;
        """))

        print("OK: ograniczenia CHECK")

        # 4. Utworzenie tabeli planów dnia
        DayPlan.__table__.create(
            bind=connection,
            checkfirst=True
        )

        print("OK: day_plans")

        # 5. Utworzenie tabeli elementów planu
        DayPlanItem.__table__.create(
            bind=connection,
            checkfirst=True
        )

        print("OK: day_plan_items")

    print("Migracja zakończona pomyślnie!")


if __name__ == "__main__":
    migrate()