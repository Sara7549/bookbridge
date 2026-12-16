# BookBridge

A mobile marketplace for secondhand books, with book discovery and AI-assisted
book identification. Built with Flutter and Firebase for the CSEN1114 (Mobile
Application Development) course project.

Readers can search for books, list their own copies for sale, reserve a book from
another reader, chat to arrange the hand-over, and get notified when a book they
were looking for is listed.

## Features

- **Accounts:** registration, login, logout, persistent sessions, password reset,
  editable profile with a profile photo (Firebase Authentication, Cloud Firestore).
- **Discover:** search the Google Books catalogue by title, author or keyword,
  filter by language, open a book's details, and see live marketplace listings
  for that book.
- **Scan a book:** identify a book from its **barcode** (ML Kit via the camera) or
  from a photo of its **cover** (Gemini AI, with on-device ML Kit text
  recognition as a fallback). Available when creating a listing and in the
  Discover search bar. When a listing is created from a cover photo, that photo
  is added to the listing automatically.
- **For you (recommendations):** choose favourite genres and add a note about what
  you like; Gemini suggests books based on that and your recent searches. Every
  suggestion is checked against Google Books (so only real books are shown) and
  marked when copies are listed in the marketplace.
- **Marketplace:** create listings with up to 3 photos, browse a live feed
  (Firestore stream), search and filter, manage your own listings.
- **Reservations:** a buyer requests a book, the seller accepts or rejects it.
  Every state change is a Firestore transaction, so two buyers cannot reserve
  the same book.
- **Chat:** live chat between the buyer and seller of an accepted reservation.
- **Notifications (Firebase Cloud Messaging):** reservation requests and answers,
  cancellations, new chat messages, and "notify me" book alerts. Tapping a
  notification opens the right screen.
- **Book alerts:** search for a book that nobody has listed and ask to be told
  when a matching copy appears.
- **Local persistence:** recent searches and the last results are cached with
  SharedPreferences (separately for each account).
- **Responsive layout:** bottom navigation on phones, navigation rail on wide
  screens, grids that adapt to the width, loading/empty/error states.

## Technology

| Area | Choice |
| --- | --- |
| App | Flutter (Dart), Material 3, Android |
| State management | Provider: `ChangeNotifierProvider`, `StreamProvider`, `ChangeNotifierProxyProvider` |
| Backend | Firebase Authentication, Cloud Firestore (with security rules), Firebase Cloud Messaging |
| Images | Cloudinary (unsigned upload preset); only the image link is stored in Firestore |
| REST APIs | Google Books API, Cloudinary upload API, Gemini API |
| AI | Gemini for reading book covers (vision) and for recommendations; ML Kit text recognition and barcode scanning on the device |
| Notification sender | A small Node.js script (`notification-server/`) that uses the Firebase Admin SDK |

Code layout (`lib/`): `models/` (data classes), `services/` (Firebase and REST
access), `providers/` (state and actions), `screens/` and `widgets/` (UI). Screens
never talk to Firebase or the REST APIs directly.

## Setup

### Prerequisites

- Flutter SDK (stable) and the Android toolchain (Android Studio, an emulator or a phone)
- Node.js 18 or newer (only for the notification server)
- A Firebase project on the free Spark plan
- The Firebase CLI and FlutterFire CLI:
  `npm install -g firebase-tools`, then `dart pub global activate flutterfire_cli`

### 1. Get the code and packages

```
git clone <repository url>
cd bookbridge
flutter pub get
```

### 2. Firebase

1. In the Firebase console create a project and add an Android app
   (package name `com.sara.bookbridge`, or your own).
2. Turn on **Authentication > Sign-in method > Email/Password**.
3. Create a **Cloud Firestore** database (production mode).
4. Open **Firestore > Rules**, paste the contents of `firestore.rules` and publish.
5. Generate the Firebase configuration for the app:
   ```
   firebase login
   flutterfire configure
   ```
   Choose your project and Android. This creates `lib/firebase_options.dart`.
   That file is not committed to the repository.

To make someone a moderator (they may delete any listing), open their document in
`users/{uid}` in the Firebase console and set `role` to `moderator`.

### 3. Configuration file (`.env`)

Copy `.env.example` to `.env` and fill in your own values. The file is listed as
an app asset, so it must exist before the app is built. It is not committed.

| Key | Where to get it |
| --- | --- |
| `GOOGLE_BOOKS_API_KEY` | Google Cloud console: enable the **Books API**, create an API key and restrict it to that API |
| `CLOUDINARY_CLOUD_NAME` | Cloudinary dashboard |
| `CLOUDINARY_UPLOAD_PRESET` | Cloudinary > Settings > Upload > Upload presets: add a preset with signing mode **Unsigned** |
| `GEMINI_API_KEY` | Google AI Studio (free tier) |
| `GEMINI_MODEL` | A Flash model your key can use (see below) |
| `GEMINI_FALLBACK_MODELS` | Optional. Other model names, separated by commas, tried when the first is busy or missing |

To list the Gemini models your key can call (PowerShell):

```
$key = (Select-String -Path .env -Pattern '^GEMINI_API_KEY=').Line.Split('=',2)[1]
Invoke-RestMethod "https://generativelanguage.googleapis.com/v1beta/models?pageSize=100" -Headers @{ "x-goog-api-key" = $key } | Select-Object -ExpandProperty models | Where-Object { $_.supportedGenerationMethods -contains "generateContent" -and $_.name -like "*flash*" } | Select-Object name
```

Model names are retired from time to time, and a retired model is still listed but
answers 404, so check that the one you choose really answers. Without
`GEMINI_API_KEY` the app still works: cover scanning falls back to on-device text
recognition, and the **For you** tab says that recommendations are switched off. After editing `.env`, stop the app and run it again;
hot reload does not reload it.

### 4. Run the app

```
flutter run
```

Use a **physical phone** for the camera features (barcode, cover photos) and for
notifications. On the emulator, push notifications only work if it has Google Play
services and a signed-in Google account.

### 5. Notification server (optional, needed for notifications)

Sending a push notification needs code running on a server. Firebase Cloud
Functions would normally do this but require the paid Blaze plan, so this project
uses a small Node.js script instead.

1. Firebase console > Project settings > Service accounts > **Generate new private key**.
   Save the file as `notification-server/serviceAccountKey.json`.
   **Never commit this file**; it gives full access to the project.
2. ```
   cd notification-server
   npm install firebase-admin
   npm start
   ```
3. Keep it running while testing. Notifications are only sent while it runs, and
   events that happened while it was stopped are not sent later.

## Testing

### Automated tests

```
flutter test
```

The unit tests cover ISBN validation (check digits), parsing of Google Books
records, the marketplace and reservation models, the cover search queries, the
parsing of the AI's recommendations, and the matching of listings to books.

### Manual test with two accounts

Use two accounts (A and B), for example the emulator and a phone.

1. Register A and B. Log out and back in; edit a profile name and photo.
2. A: **Market > Sell a book**. Scan a barcode (or type an ISBN), check the filled
   fields, add a photo, publish.
3. B: open the listing, tap **Request to reserve**. A gets a notification.
4. A: accept the request. B gets a notification. Open the chat on both sides and
   exchange messages (notifications arrive when the app is in the background).
5. A: **Mark as sold**. The listing leaves the feed; the chat history stays readable.
6. B: search the marketplace for a book nobody has listed and tap **Notify me**.
   A lists that book: B gets a notification.
7. Open **For you**, choose a few genres and get suggestions; open one and check
   that listed copies are shown.
8. Log out and use **Forgot password?** to receive a reset email.

## Security and privacy notes

- Firestore security rules (`firestore.rules`) enforce who can read and change
  each document: users edit only their own profile, sellers edit only their own
  listings, reservations and chats are visible only to the two people involved,
  and alerts and device tokens are private to their owner.
- The public profile stores a display name and photo link, not the email address.
  The listing location is an approximate area typed by the seller, never an
  exact address.
- Cover photos sent to Gemini leave the phone, and so do the genres, the note and
  the recent search words used for recommendations (the screens say so). On the
  free tier, Google may use the content to improve its products. Barcode scanning
  and the fallback text recognition run entirely on the phone.
- API keys in `.env` are bundled into the app, so they can be extracted from an
  installed APK. This is acceptable for a course prototype; a production app
  would route AI calls through a server. Do not publish `.env`, the service
  account key or `lib/firebase_options.dart`.

## Known limitations

- Android only (not tested on iOS).
- The notification server must be running for notifications to be delivered.
- Reservations and chat need an internet connection (transactions cannot run offline).
- The on-device cover reader supports Latin letters only (English); Arabic covers
  need Gemini or a typed title. Barcode scanning works for any language.
- Listings cannot be edited after publishing (they can be marked sold or deleted).
- Recommendations and cover reading share the free Gemini quota; when it is used up
  the app says so (cover reading falls back to the phone, recommendations wait).
- Not implemented: an AI reading assistant for PDFs, ratings, and map/GPS features.
