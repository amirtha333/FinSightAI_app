# FinSight AI — Complete Web + Android + Flask API Project

This package contains a replacement, integrated source project based on the uploaded FinSight AI Flask API and Flutter dependency file. It preserves the core idea and data fields: user profile, income, expense/income transactions, categories, moods, savings, goals and AI-style financial suggestions.

## Project structure

- `backend/` — Flask REST API, SQLAlchemy models, SQLite default, optional MySQL configuration.
- `web/` — responsive browser dashboard (HTML/CSS/JavaScript), sign-in/sign-up, demo mode, transaction CRUD, analytics and insights.
- `mobile/` — Flutter Android source (`lib/main.dart`), API client, authentication, dashboard, transactions, insights and profile.
- `mobile/existing_app-release.apk` — your original uploaded APK, kept unchanged for reference.
- `backend/original_backend_backup.py` and `mobile/pubspec_original.yaml` — original uploaded sources retained for comparison.

## 1. Run the backend (Windows)

1. Install Python 3.10+.
2. Open `backend` in Command Prompt.
3. Run `run_windows.bat` (or execute these commands):

```bat
py -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
copy .env.example .env
python app.py
```

The API starts at `http://127.0.0.1:8080`. SQLite database `finsightai.db` is created automatically. Check `http://127.0.0.1:8080/health`.

### Optional MySQL

Create a database named `finsightai`, then set `DATABASE_URL` in `backend/.env` to:

```text
mysql+pymysql://YOUR_USER:YOUR_PASSWORD@127.0.0.1:3306/finsightai
```

Use a strong random `SECRET_KEY` for any deployed environment. Do not expose a development server directly to the public internet.

## 2. Run the website

Start the backend first. Then open `web/index.html` in Chrome. The default API URL is `http://127.0.0.1:8080`.

If the backend is hosted elsewhere, use the website Settings (bottom-left) to enter the API base URL. The website includes a demo dashboard that does not write demo data to the database.

## 3. Run the Flutter Android app

Install Flutter SDK and Android Studio. In a terminal:

```bash
cd mobile
flutter create . --platforms=android
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

`10.0.2.2` is the Android emulator's alias for the host computer's `localhost`. For a physical Android phone, connect the phone and PC to the same Wi-Fi and use the PC's LAN IPv4 address, e.g.:

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8080
```

Replace the example IP with the actual PC address. Ensure Windows Firewall allows the backend port on your private network. The manifest includes Internet permission and cleartext HTTP for local development; use HTTPS and disable cleartext for production.

To build a release APK after configuring the Android project:

```bash
flutter build apk --release --dart-define=API_BASE_URL=https://YOUR_API_HOST
```

Output: `build/app/outputs/flutter-apk/app-release.apk`.

## API endpoints

| Method | Endpoint | Purpose |
|---|---|---|
| GET | `/health` | API health |
| POST | `/signup` | Create account |
| POST | `/login` | Sign in |
| GET | `/user/<email>` | Get profile |
| PUT | `/update_user_by_email` | Update profile |
| POST | `/add_transaction` | Add expense/income |
| GET | `/user_transactions/<email>` | List transactions |
| GET | `/user_dashboard/<email>` | Dashboard totals + recent transactions |
| GET | `/transaction_stats/<email>` | Category/mood summary |
| PUT | `/update_transaction/<id>` | Edit transaction |
| DELETE | `/delete_transaction/<id>` | Delete transaction |
| GET | `/ai_suggestions/<email>` | Rule-based financial suggestions |
| GET/POST | `/goals/<email>` and `/goals` | List/create savings goals |
| GET | `/achievements/<email>` | Basic achievements |
| GET | `/moods_transactions/<email>?days=30` | Mood spending summary |

### Example signup

```json
{
  "name": "Kishore",
  "email": "kishore@example.com",
  "password": "change-this-password",
  "phone_number": "9876543210",
  "occupation": "Student",
  "income": 30000,
  "financial_goal": "Build savings",
  "risk": "Moderate",
  "location": "Chennai"
}
```

### Example transaction

```json
{
  "user_email": "kishore@example.com",
  "amount": 450,
  "description": "Lunch",
  "category": "Food & Dining",
  "mood": "Neutral",
  "location": "Chennai",
  "transaction_type": "expense"
}
```

## Notes and limitations

- The supplied backend had an incomplete OTP email block and an `Active` model field mismatch. This clean API replaces that broken OTP flow with password-based sign-up/login. Email OTP has intentionally not been advertised as working.
- Passwords are hashed. The starter API does not yet implement token-based authorization, password reset, rate limiting, email verification, or production-grade account security. Add those before real deployment.
- The AI suggestions in this build are transparent rule-based financial tips, not a trained machine-learning model and not investment recommendations.
- Goals can be listed and created through the API. A full goal-editing interface, push notifications, live bank integration, and real market/investment data are not included.
- The original APK is copied unchanged. A new APK must be built from the included Flutter source using Flutter/Android SDK on your machine.
- A successful Python syntax check does not guarantee that dependencies, database credentials, network configuration, or a local Android build are correct. Run the steps above and verify on your target machine.
