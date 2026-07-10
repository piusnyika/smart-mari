# SmartMari — Personal Finance Tracker

A Flutter-based personal finance app that helps you track expenses, manage wallets, plan budgets, and stay on top of your savings goals — backed by Firebase.

---

## Features

### Dashboard
- Real-time total balance across all wallets
- Monthly income vs spending summary
- Savings goal quick-view card
- Recent activity feed with category icons
- Rotating financial tips card

### Wallet Management
- Add multiple wallets (cash, bank accounts, mobile money, etc.)
- Top up wallets when you receive income
- View remaining balance and month-to-date spending per wallet
- Edit or delete wallets
- Wallets with zero balance are automatically disabled in the expense form

### Expense Tracking
- Log expenses against a specific wallet (atomically decrements balance)
- 11 spending categories with icons (Food, Transport, Bills, Entertainment, etc.)
- Optional description per expense
- Back-date expenses to any past date
- Wallet validation — cannot submit without selecting a wallet

### Budget Planner
- Set a monthly savings goal
- Reconstructs month-start balance for accurate budget math
- Per-category spending limits — tap any category to set a limit
- Live progress bars per category (green → orange at 80% → red when over)
- Overall budget progress bar in the header
- Currency-aware (uses your selected currency from Settings)
- Real-time updates via Firestore streams

### Analytics
- Visual spending breakdowns by category
- Historical transaction data

### All Transactions
- Search transactions by name or category
- Filter by category
- Live total for the current filter/search
- Pull-to-refresh

### Settings
- Currency picker (USD, ZAR, ZWL, GBP, EUR, KES, NGN, BWP)
- Push notification toggles:
  - Budget Alerts (morning + evening reminders with custom times)
  - Low Wallet Warnings (weekly spending review)
  - Savings Goal Updates (monthly check on the 25th)
- Notification times saved to Firestore and applied immediately

### Notifications
- Exact-alarm scheduling (fires even in Doze mode on Android 12+)
- Morning and evening daily expense reminders
- Monthly budget reset reminder (1st of month)
- Weekly spending review (Sundays)
- Savings goal check (25th of month)
- Welcome notification for first-time users

### Authentication
- Email / password sign-up and login
- Google Sign-In
- Forgot password via email reset

### Profile
- Display name and profile photo (Firebase Storage)
- Account details

---

## Tech Stack

| Layer | Technology |
|---|---|
| UI | Flutter (Dart) |
| Auth | Firebase Authentication |
| Database | Cloud Firestore |
| Storage | Firebase Storage |
| Crash Reporting | Firebase Crashlytics |
| Notifications | flutter_local_notifications + timezone |
| Charts | fl_chart |
| Social Sign-In | google_sign_in |
| Icons | font_awesome_flutter |
| Connectivity | connectivity_plus |

---

## Getting Started

### Prerequisites
- Flutter SDK >= 3.10.4
- A Firebase project with Android app configured
- Android device or emulator (Android 8.0+)

### Firebase Setup

1. Create a Firebase project at [console.firebase.google.com](https://console.firebase.google.com)
2. Add an Android app with package name `com.spectron.smartmari`
3. Download `google-services.json` and place it at `android/app/google-services.json`
4. Run the FlutterFire CLI to generate `lib/firebase_options.dart`:
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```
5. Enable the following in Firebase Console:
   - Authentication: Email/Password and Google providers
   - Cloud Firestore (create database)
   - Storage
   - Crashlytics

### Running the App

```bash
flutter pub get
flutter run
```

To build a debug APK for ARM64 (faster download):
```bash
flutter build apk --debug --target-platform android-arm64
```

---

## Project Structure

```
lib/
├── main.dart                         # App entry, Firebase + notification init
├── firebase_options.dart             # Generated Firebase config (git-ignored)
├── screens/
│   ├── auth.dart                     # Login / register / Google sign-in
│   ├── home_screen.dart              # Dashboard
│   ├── wallets_screen.dart           # Wallet list, add, top up, edit, delete
│   ├── add_expense_screen.dart       # Log a new expense
│   ├── budget_screen.dart            # Budget planner with per-category limits
│   ├── analytics_screen.dart         # Spending charts
│   ├── all_transactions_screen.dart  # Transaction history with search
│   ├── settings_screen.dart          # Currency, notifications, about
│   └── profile_screen.dart           # User profile and photo
├── services/
│   └── notification_service.dart     # Scheduled push notification logic
└── widgets/
    └── app_bottom_nav.dart           # Bottom navigation bar
```

---

## Firestore Data Model

```
users/{uid}
  savings_goal: number
  budget_limits: { category: number, ... }
  settings:
    currency_symbol: string
    currency_code: string
    budget_alerts: bool
    low_wallet_alerts: bool
    savings_alerts: bool
    morning_hour: int
    morning_minute: int
    evening_hour: int
    evening_minute: int

  income_sources/{walletId}
    name: string
    amount: number        <- current balance (decremented on each expense)
    created_at: timestamp

  transactions/{txId}
    name: string
    description: string
    amount: number
    category: string
    wallet_id: string
    type: "expense"
    created_at: timestamp
```

---

## Android Permissions

| Permission | Purpose |
|---|---|
| `POST_NOTIFICATIONS` | Show push notifications (Android 13+) |
| `SCHEDULE_EXACT_ALARM` | Fire notifications at exact times (Android 12+) |
| `RECEIVE_BOOT_COMPLETED` | Reschedule notifications after device reboot |
| `VIBRATE` | Notification vibration |

---

## Developer

**Pius Tafadzwa Nyika**
support@smartmari.app

---

## Version

1.0.0
