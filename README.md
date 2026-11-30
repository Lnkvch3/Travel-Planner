# Travel Planner

## O projekcie

Projekt realizowany w ramach pracy inżynierskiej na kierunku Informatyka na Wydziale Matematyki i Informatyki Uniwersytetu Mikołaja Kopernika w Toruniu.

**Temat pracy:** Aplikacja mobilna do planowania podróży i rozliczania wydatków grupowych.

## Cel projektu

Celem projektu jest stworzenie aplikacji wspomagającej organizację podróży indywidualnych i grupowych, planowanie zwiedzania, optymalizację tras oraz rozliczanie wspólnych wydatków.

Istotnym elementem projektu jest implementacja własnych algorytmów optymalizacyjnych i grafowych, wspierających proces planowania podróży.

## Zakres funkcjonalny

- Tworzenie i zarządzanie podróżami.
- Zarządzanie uczestnikami podróży.
- Dodawanie i wyszukiwanie atrakcji turystycznych.
- Wizualizacja atrakcji na mapie.
- Planowanie harmonogramu zwiedzania.
- Optymalizacja kolejności odwiedzania atrakcji.
- Wyznaczanie tras z wykorzystaniem grafu sieci drogowej.
- Uwzględnianie czasu zwiedzania i priorytetów atrakcji.
- Rejestrowanie wydatków grupowych.
- Optymalizacja rozliczeń pomiędzy uczestnikami.
- Zapisywanie danych w relacyjnej bazie danych.

## Algorytmy

W projekcie rozwijane są następujące algorytmy:

| Algorytm | Zastosowanie |
|---|---|
| Haversine | Obliczanie odległości geograficznych |
| Nearest Neighbor | Wyznaczanie początkowej kolejności zwiedzania |
| 2-opt | Poprawa jakości wyznaczonej trasy |
| Dijkstra | Wyznaczanie najkrótszych ścieżek w grafie |
| A* | Wyznaczanie ścieżek z wykorzystaniem heurystyki |
| Knapsack | Dobór atrakcji przy ograniczonym czasie |
| Minimum Cash Flow | Optymalizacja rozliczeń grupowych |

Implementacje algorytmów znajdują się w katalogu `lib/algorithms`.

## Technologie

### Frontend

- Flutter
- Dart
- Material Design 3
- flutter_map
- latlong2

### Backend

- Python
- FastAPI
- SQLAlchemy
- Pydantic

### Baza danych

- PostgreSQL

### Dane przestrzenne i integracje

- OpenStreetMap
- Overpass API
- OpenTripMap API

## Architektura

Aplikacja wykorzystuje architekturę klient-serwer.

Frontend komunikuje się z backendem za pomocą REST API. Backend odpowiada za obsługę danych, komunikację z bazą danych oraz integrację z zewnętrznymi źródłami danych.

Algorytmy optymalizacyjne implementowane są w języku Dart.

## Struktura projektu

    travel_planner/
    |-- android/
    |-- ios/
    |-- backend/
    |   |-- main.py
    |   |-- database.py
    |   |-- models.py
    |   |-- schemas.py
    |   |-- road_network.py
    |   |-- requirements.txt
    |   |-- .env.example
    |-- lib/
    |   |-- algorithms/
    |   |-- models/
    |   |-- screens/
    |   |-- services/
    |   |-- main.dart
    |-- test/
    |   |-- fixtures/
    |-- pubspec.yaml
    |-- README.md

## Uruchomienie projektu

### Wymagania

- Flutter SDK
- Dart SDK
- Python
- PostgreSQL
- Emulator Android lub kompatybilne urządzenie

### Konfiguracja backendu

Przejdź do katalogu backend:

    cd backend

Utwórz środowisko wirtualne:

    python -m venv .venv

Aktywuj środowisko w systemie Windows:

    .\.venv\Scripts\Activate.ps1

Zainstaluj zależności:

    python -m pip install -r requirements.txt

Utwórz plik konfiguracyjny:

    Copy-Item .env.example .env

Utwórz bazę danych PostgreSQL i uzupełnij dane dostępowe w pliku .env.

Utwórz tabele:

    python create_tables.py

Uruchom serwer:

    python -m uvicorn main:app --reload --port 8001

Dokumentacja REST API:

    http://localhost:8001/docs

### Uruchomienie frontendu

W głównym katalogu projektu wykonaj:

    flutter pub get
    flutter run

W przypadku emulatora Android adres lokalnego backendu to:

    http://10.0.2.2:8001

## Testowanie

Projekt zawiera testy jednostkowe algorytmów, testy usług oraz testy interfejsu użytkownika.

Uruchomienie testów:

    flutter test

Dane testowe sieci drogowej Pragi znajdują się w katalogu `test/fixtures`.

## Status projektu

Projekt jest w trakcie realizacji.

Trwają prace nad integracją algorytmów grafowych z procesem planowania podróży, rozbudową funkcjonalności aplikacji oraz testowaniem.

Mechanizm uwierzytelniania użytkowników pozostaje w fazie rozwoju.

## Informacje akademickie

- Uczelnia: Uniwersytet Mikołaja Kopernika w Toruniu
- Wydział: Matematyki i Informatyki
- Kierunek: Informatyka
- Rodzaj pracy: Praca inżynierska
- Promotor: Jakub Narębski

Repozytorium dokumentuje bieżący stan realizacji pracy inżynierskiej.
