# FinEase — Flutter Fintech MVP

A functional multi-currency fintech mobile application built in Flutter from the **FinEase** Figma design system (via Figma MCP).

## Download Android APK (Latest: v1.1.0)

- **Modern Android phones (64-bit, recommended):** [Download FinEase-v1.1.0-arm64.apk](https://github.com/Lamarimohamed/Finease-ui-app/raw/main/releases/FinEase-v1.1.0-arm64.apk)
- **Older Android phones (32-bit):** [Download FinEase-v1.1.0-armeabi-v7a.apk](https://github.com/Lamarimohamed/Finease-ui-app/raw/main/releases/FinEase-v1.1.0-armeabi-v7a.apk)
- **All Releases:** [GitHub Releases](https://github.com/Lamarimohamed/Finease-ui-app/releases)

## Implemented Flows

- **Splash & 3-Slide Onboarding**: FinEase brand splash animation, interactive onboarding carousel with Figma illustrations, and stepper indicators.
- **Authentication & Registration Wizard**:
  - 2-step **Log in** with email/password validation plus **Quick Demo Access** (`john.doe@finease.com` / `Password123!`, passcode `1234`).
  - Full **Sign up** wizard: email, 6-digit OTP confirmation, Personal vs. Business account selection, country & phone, password rules, personal details, 4-digit passcode creation, and Welcome screen.
- **Home Dashboard**:
  - Multi-currency balance switcher (`USD`, `EUR`, `GBP`, `JPY`, `CHF`, `CAD`) with country flags.
  - Quick actions (**Add**, **Transfer**, **Send**, **Exchange**), live transaction feed & search, notifications center, **My cards** promo with mini Visa card, **Automate Your Savings** scheduler, **Invite friends** referral sheet, and an inline **Convert money** calculator.
- **Top-Up Account**: Add funds via Debit/Credit card, Open banking transfer, or Manual bank transfer with instant balance & ledger updates.
- **Transfers**:
  - **Transfer Hub** with contact search, Standard vs. Own transfer picker, quick contacts carousel, and transfer history.
  - **Transfer Form** with contact picker, real-time balance validation, confirmation summary, 4-digit passcode authorization, and receipt modal.
- **Currency Exchange**: Live FX conversion between all 6 supported currencies with currency swap, "Use Max", and dual-leg ledger recording.
- **Cards Management**:
  - **Virtual** & **Physical** card tabs, card carousel, spending limit slider, instant Freeze/Unfreeze, passcode-protected **Show details** (with copyable card number/CVV), payment security toggles, reissue/delete card, and **Order physical card** flow.
- **Spending Insights**: Interactive monthly Expenses/Income bar chart (`fl_chart`), average & current-month KPIs, and live category spending breakdown.
- **Profile & Settings**: Editable personal details, copyable account/IBAN details, full transaction history, notification/biometric toggles, reset demo data, and log out.

## Architecture & Persistence

- **Design System**: `lib/core/theme/` implements FinEase Figma color tokens (`#2E8B8B` teal primary, `#0C2527` heading, `#637477` body, `#F8F9FA` background, `#E7EBEB` stroke) and bundled **General Sans** + **Satoshi** fonts.
- **State & Local Persistence**: `lib/data/app_store.dart` (`Provider` + `SharedPreferences`) persists user accounts, multi-currency balances, transactions, cards, contacts, scheduled savings, and notifications locally on-device.

## Running Locally

```bash
flutter pub get
flutter run
```

To run tests and static analysis:

```bash
flutter analyze
flutter test
```