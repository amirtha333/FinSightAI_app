# Verification checklist

## Backend smoke test

```bash
cd backend
python -m py_compile app.py
pip install -r requirements.txt
python app.py
```

In another terminal:

```bash
curl http://127.0.0.1:8080/health
```

Then test signup, login, add transaction, dashboard and transaction list using the JSON examples in README.md.

## Web

- Open `web/index.html` in Chrome.
- Use **Explore demo dashboard** to inspect the UI without a server.
- Start the Flask API and create an account to verify shared database-backed data.
- Add a transaction in web, refresh the mobile app, and confirm the same entry appears.

## Android

- Run `flutter pub get` and `flutter analyze`.
- Run on Android emulator with `API_BASE_URL=http://10.0.2.2:8080`.
- Run on a phone with the computer's LAN IP.
- Confirm sign-up, sign-in, dashboard, transaction list, add transaction and sign-out.

# FinSight AI verification and testing

## Comprehensive GitHub Actions suite

The repository runs a comprehensive test workflow on every push and pull request. It includes:

- 300 parameterized transaction variations
- Invalid amount and edge-case validation
- Signup, login, user update and email checks
- Transaction create, update, delete and dashboard checks
- Goals, achievements, statistics, mood and AI insight checks
- Web label, JavaScript and stylesheet checks
- Flutter formatting, analyzer and widget tests
- A debug Android APK build
- JUnit XML report and APK artifacts

Run the workflow from GitHub: **Actions → FinSight Comprehensive Testing → Run workflow**.

## Local backend tests

```bash
cd backend
python -m pip install -r requirements.txt
pytest -q tests/test_api_comprehensive.py ../tests/test_web_assets.py --junitxml=test-results.xml
```

## Local Flutter tests

```bash
cd mobile
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze --no-fatal-infos
flutter test
flutter build apk --debug --dart-define=API_BASE_URL=http://10.0.2.2:8080
```
