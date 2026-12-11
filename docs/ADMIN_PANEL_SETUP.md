# Admin panel setup

The app has a hidden admin area for managing categories and videos in
Firestore. Until you finish these steps the app works exactly as before:
Firebase stays off, users see the built-in categories and the automatic feed.

You are the only admin. Admin access is your own Firebase uid, checked in two
places: `AppConstants.adminUid` decides whether the app shows the admin
screens, and `firestore.rules` is the real lock.

## 1. Create the Firebase project and connect the app

1. In the [Firebase console](https://console.firebase.google.com), create a
   project (or pick an existing one).
2. Install the CLIs once:
   `npm install -g firebase-tools` and `dart pub global activate flutterfire_cli`.
3. In the project root run `firebase login`, then `flutterfire configure` and
   choose the project and the Android app (`com.rannarjogot.app`).
   This replaces the placeholder `lib/firebase_options.dart`.
4. If `flutterfire configure` also writes `android/app/google-services.json`,
   keep it local: it is listed in `.gitignore` because this repo is public.
   `lib/firebase_options.dart` is safe to commit (Firebase config values
   aren't secrets; the rules protect the data). You can also restrict the API
   key to the Android app in Google Cloud console > Credentials.
5. Run `flutter pub get`. `pubspec.lock` already includes the Firebase
   packages (resolved with Flutter 3.41.5), so there is nothing to commit
   unless your Flutter changes it.

## 2. Turn on Google sign-in

1. Firebase console > Authentication > Sign-in method > enable **Google**.
2. Project settings > your Android app > **Add fingerprint**: add the SHA-1 of
   your debug key (`cd android && ./gradlew signingReport`) and the SHA-1 of
   the **Play App Signing** key (Play Console > Setup > App integrity).
   Without the Play key's SHA-1, sign-in fails in the Play Store build.

## 3. Find your uid and make yourself admin

1. Run a debug build, open **About**, and **long-press the "Version" line**.
2. Sign in with your Google account. The app says the account isn't an admin
   yet and shows your **uid** with a Copy button.
3. Put that uid in two places:
   - `lib/utils/constants.dart`: set the `defaultValue` of `adminUid`
     (or build with `--dart-define=ADMIN_UID=<uid>`).
   - `firestore.rules`: replace `YOUR_UID` in `isAdmin()`.

## 4. Deploy the rules and index

```
firebase use <your-project-id>
firebase deploy --only firestore:rules,firestore:indexes
```

Check the rules in the console's Rules Playground: a signed-out read of an
inactive category, a write from another account, and a write from your
account with a missing field should all be denied.

## 5. First run as admin

1. Build again, long-press the version line, sign in.
2. **Categories** tab > **Import built-in categories** copies the 10
   categories from `CategoryData` into Firestore. From then on users see the
   Firestore list (the built-in list stays as the offline fallback).
3. **Videos** tab > **+** adds a YouTube video by link. Anywhere in the app,
   long-press a video card to pin it, move it to another category, or hide it.

## How it behaves

- Categories: drag to reorder, switch to hide (soft delete), tap to edit
  names, emoji, colours and keywords. Changing keywords asks first, because
  they decide where new videos land. Hard delete is blocked while admin
  videos still use the category.
- Videos: the `videos` collection only holds your changes. Pinned videos show
  first in their category, then videos you added or moved there, then the
  automatic feed. Hidden videos disappear from every list in the app.
- If Firestore can't be reached, the app keeps working with the built-in
  categories and the plain feed.
- The 6-hour feed job (`tool/prefetch_feeds.dart`) still uses the built-in
  `CategoryData` keywords, and hidden videos are only hidden in the app, not
  in the prefetched JSON.
