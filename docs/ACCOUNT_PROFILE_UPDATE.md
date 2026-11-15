# Account and profile update

Date: 2026-11-14

## Repository behavior

`[IMPLEMENTED]` The account entry gate distinguishes guest mode from a registered
traveller session. Create account links open signup directly. Sign in remains optional.
The online sign in form offers an administrator choice and rejects a traveller account
before storing a session when that choice is used. Public signup cannot request ADMIN.
Offline admin remains a separate device workspace without server authority.

`[IMPLEMENTED]` Profiles retain the app's blue accent, existing travel artwork and
rounded surfaces, with a clearer page heading, visible guest account actions and an
edit action for registered travellers. Settings links registered users to the same
profile editor. Guest preferred name editing remains local to the session.

`[IMPLEMENTED]` The profile editor saves a name through `PATCH /api/auth/me`, updates
the secure session snapshot and presentation state without resetting navigation or
trip state. Failure leaves the previous account visible and offers another save attempt.
The server accepts only the existing name field, validates live account activity and
never trusts a client supplied identity or role. The email is displayed read only.

`[PARTIAL]` Travel pace remains session state. Email changes, photo uploads, password
reset delivery, token revocation and full production identity lifecycle are outside this
slice. `[UNKNOWN]` Hosted endpoint parity is unverified; these changes need deployment
before the existing release app can use the new endpoint.

## Verification

`[IMPLEMENTED]` 30 backend authentication/admin integration checks pass against an
isolated SQLite test database. Coverage includes signup, duplicate signup, password login,
persisted profile reads, role escalation rejection, account isolation, deactivation and
existing role/ownership guards. An existing upcoming trip fixture now uses relative dates.
An additional 18 admin API and documentation consistency checks pass.

`[IMPLEMENTED]` 33 focused Flutter checks pass for the controller, role gate, account
screens, profile form, guest entry and offline admin login. The profile golden was updated
and visually inspected. Layout tests cover a 320 pixel phone with 1.6 text scaling.
Targeted static analysis reports no issues. No production database or migration was used.

`[IMPLEMENTED]` Android debug APK build passes. On the existing Android emulator,
guest Profile opens signup directly; signup against a disposable local SQLite server
opens traveller Home; editing the account name returns to Profile with the saved name
and success feedback. A status bar overlap found on the embedded profile was corrected,
rebuilt and checked again. The profile and editor screenshots were visually inspected:
[profile](visual_checks/account_profile_20261114/profile.png),
[editor](visual_checks/account_profile_20261114/edit_profile.png).

`[IMPLEMENTED]` After restarting the emulator, the app restored the traveller session
and displayed the saved name in Home. Signing out returned to guest Home.
The explicit online administrator form authenticated the synthetic ADMIN account and
opened the backend populated dashboard, showing the two local test accounts. See the
[admin capture](visual_checks/account_profile_20261114/admin.png).

`[PARTIAL]` Full motion, performance, physical device and hosted deployment acceptance
remain open. Emulator and automated restoration/role routing checks do not establish
physical device behavior. All runtime accounts used here were synthetic and local to
the test process.
