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
