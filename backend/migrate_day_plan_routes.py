from sqlalchemy import text
from sqlalchemy.orm import configure_mappers

from database import engine
from models import DayPlan


def migrate():
    configure_mappers()

    columns = {
        "include_travel_time":
            "BOOLEAN NOT NULL DEFAULT FALSE",

        "transport_profile":
            "VARCHAR(30)",

        "return_to_start":
            "BOOLEAN NOT NULL DEFAULT TRUE",

        "start_attraction_id":
            "INTEGER REFERENCES attractions(id) ON DELETE SET NULL",

        "end_attraction_id":
            "INTEGER REFERENCES attractions(id) ON DELETE SET NULL",

        "travel_seconds":
            "DOUBLE PRECISION NOT NULL DEFAULT 0",

        "distance_km":
            "DOUBLE PRECISION NOT NULL DEFAULT 0",
    }

    with engine.begin() as connection:

        print("Polaczono z PostgreSQL")

        for name, definition in columns.items():
            connection.execute(text(
                f"""
                ALTER TABLE day_plans
                ADD COLUMN IF NOT EXISTS {name} {definition};
                """
            ))

            print(f"OK: {name}")

        result = connection.execute(text("""
            SELECT
                column_name,
                data_type,
                is_nullable
            FROM information_schema.columns
            WHERE table_schema = current_schema()
              AND table_name = 'day_plans'
            ORDER BY ordinal_position;
        """))

        print("\nAktualna struktura tabeli day_plans:")

        for row in result:
            print(
                f"{row.column_name}: "
                f"{row.data_type}, "
                f"nullable={row.is_nullable}"
            )

    print("\nMigracja zakonczona pomyslnie!")


if __name__ == "__main__":
    migrate()