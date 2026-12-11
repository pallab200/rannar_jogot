# Admin panel setup

The app has a hidden admin area for managing categories and videos in
Firestore. `lib/firebase_options.dart` is already set up for the Firebase
project `rannar-jogot-2ebc7`. Until you publish the rules and import the
categories, users see the built-in categories and the automatic feed, exactly
as before.

You are the only admin. Admin access is your own Firebase uid, checked in two
places: `AppConstants.adminUid` decides whether the app shows the admin
screens, and `firestore.rules` is the real lock.

There are two ways to set it up: **A** needs only an Android phone and a
browser (steps in Bangla), **B** is the usual computer route.

## A. শুধু ফোন দিয়ে সেটআপ

কম্পিউটার লাগবে না। Firebase-এর কাজ ফোনের Chrome-এ হবে, আর অ্যাপের টেস্ট APK
GitHub নিজেই বানিয়ে দেবে। কোনো বাটন খুঁজে না পেলে Chrome-এর মেনু থেকে
**Desktop site** চালু করে দেখুন।

### ১. Firebase প্রজেক্ট

1. ফোনে https://console.firebase.google.com খুলুন, **Add project** (বা
   Create a project) চাপুন, একটা নাম দিন। Google Analytics লাগবে না।
2. **Build > Authentication > Get started > Sign-in method > Google**
   চাপুন, **Enable** করে আপনার ইমেইল বেছে **Save** দিন।
3. **Build > Firestore Database > Create database** চাপুন। লোকেশন
   `asia-south1 (Mumbai)` বেছে নিন (পরে বদলানো যায় না), **production mode**
   রেখে **Create** দিন।

### ২. অ্যান্ড্রয়েড অ্যাপ যোগ করা

1. **Project Overview**-এ **Add app > Android** চাপুন।
2. Package name: `com.rannarjogot.app`
3. Debug signing certificate SHA-1-এ এটা বসান (টেস্ট APK-এর চাবি, কখনো বদলায় না):
   `CC:98:8F:30:F2:42:63:3E:47:AE:CF:20:13:C4:26:97:DE:D7:2F:FD`
4. **Register app** চাপুন, তারপর **google-services.json** ডাউনলোড করুন।
   বাকি ধাপগুলো Next দিয়ে পার হয়ে যান।
5. **Project settings > Your apps > Add fingerprint**-এ এই SHA-256-টাও যোগ করুন:
   `90:CC:6B:EC:4D:79:26:ED:61:E2:76:AF:67:E3:C0:0D:08:65:81:BA:CD:BE:BE:62:E1:EE:2B:FC:79:BF:19:E6`
6. google-services.json ফাইলটা Claude-কে চ্যাটে পাঠান। Claude এটা থেকে
   `lib/firebase_options.dart` বানিয়ে PR-এ দেবে। ফাইলটা নিজে GitHub-এ তুলবেন
   না। (এই ধাপ হয়ে গেছে: প্রজেক্ট `rannar-jogot-2ebc7`।)

### ৩. টেস্ট APK নামানো

PR-এ নতুন কিছু যোগ হলেই GitHub নিজে একটা টেস্ট APK বানায় (১০–১৫ মিনিট লাগতে পারে)।

1. GitHub-এ রিপোর **Actions** ট্যাবে যান, **Build test APK**-এর সবচেয়ে নতুন
   সবুজ রানটা খুলুন।
2. নিচে **Artifacts**-এ **rannar-jogot-test-apk** চাপলে একটা zip নামবে।
3. Files অ্যাপে zip খুলে `app-profile.apk` চাপুন, Chrome বা Files-কে
   অ্যাপ ইনস্টলের অনুমতি দিন।

দুটো কথা মাথায় রাখুন:
- ফোনে Play Store থেকে রান্নার জগৎ ইনস্টল থাকলে আগে সেটা আনইনস্টল করতে হবে,
  কারণ দুটো আলাদা চাবিতে সাইন করা। তাতে ফোনে রাখা ফেভারিট আর হিস্ট্রি মুছে যাবে।
- টেস্ট APK-এ আসল বিজ্ঞাপন দেখায়। নিজের বিজ্ঞাপনে চাপবেন না, তাতে AdMob
  অ্যাকাউন্টে সমস্যা হতে পারে।

### ৪. নিজেকে অ্যাডমিন বানানো

1. অ্যাপে **About** খুলে **Version** লেখাটায় লম্বা করে চাপুন, Google দিয়ে সাইন-ইন করুন।
2. অ্যাপ বলবে আপনি এখনো অ্যাডমিন নন, আর আপনার **uid** দেখাবে। Copy চেপে সেটা
   Claude-কে পাঠান। (Firebase console-এ **Authentication > Users**-এও uid দেখা যায়।)
3. Claude uid-টা `lib/utils/constants.dart` আর `firestore.rules`-এ বসাবে।
   GitHub তখন নতুন APK বানাবে। সেটা আগেরটার ওপরেই ইনস্টল করুন, কিছু মুছবে না।

### ৫. রুলস চালু করা

1. GitHub-এ PR-এর ব্রাঞ্চে `firestore.rules` ফাইলটা খুলে **Raw** চাপুন,
   পুরোটা সিলেক্ট করে কপি করুন।
2. Firebase console-এ **Firestore Database > Rules**-এ আগের লেখা মুছে
   পেস্ট করুন, **Publish** চাপুন।

কোনো ইনডেক্স বানাতে হবে না: অ্যাপ ক্যাটাগরি নিজেই সাজিয়ে নেয়।

### ৬. প্রথমবার অ্যাডমিন হিসেবে

Version-এ লম্বা চাপ দিয়ে ঢুকুন, **Categories** ট্যাবে **Import built-in
categories** চাপুন। তারপর ভিডিও যোগ, পিন, সরানো বা লুকানো যাবে (নিচের
"How it behaves" দেখুন)।

### Play Store-এ ছাড়ার আগে

Play থেকে ইনস্টল করা অ্যাপে সাইন-ইন কাজ করার জন্য Play-এর চাবির আঙুলছাপও
Firebase-এ লাগবে। **Play Console > আপনার অ্যাপ > App integrity > App signing**-এ
SHA-1 আর SHA-256 দেখা যায়। দুটোই Firebase-এর **Add fingerprint**-এ যোগ করুন।
এটা ফোন থেকেই করা যায়।

### কোন ফাইল পাবলিক রিপোতে রাখা নিরাপদ

- `lib/firebase_options.dart`: রাখা যায়। এর মানগুলো গোপন চাবি নয়, শুধু
  প্রজেক্ট চেনায়। ডেটা রক্ষা করে Firestore রুলস।
- `google-services.json`: রিপোতে বা CI-তে লাগে না। অ্যাপ Firebase চালু করে
  `firebase_options.dart` দিয়ে, আর Google সাইন-ইন ব্রাউজারের মাধ্যমে হয়, তাই
  google-services Gradle প্লাগইন ব্যবহার হয় না। ফাইলটা `.gitignore`-এ আছে।
- `.github/ci/debug.keystore`: শুধু টেস্ট APK-এর চাবি, পাসওয়ার্ড `android`।
  এটা জানলেও কেউ আপনার ডেটা বদলাতে পারবে না, কারণ লেখার অনুমতি শুধু আপনার
  uid-এর। Play Store-এর চাবি এটা নয়।

## B. Setup with a computer

### 1. Create the Firebase project and connect the app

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
   aren't secrets; the rules protect the data).
5. Run `flutter pub get`. `pubspec.lock` already includes the Firebase
   packages (resolved with Flutter 3.41.5), so there is nothing to commit
   unless your Flutter changes it.

### 2. Turn on Google sign-in

1. Firebase console > Authentication > Sign-in method > enable **Google**.
2. Project settings > your Android app > **Add fingerprint**: add the SHA-1 of
   your debug key (`cd android && ./gradlew signingReport`), the test APK key
   (see A.2 above, or the "Build test APK" workflow log) and the SHA-1 of
   the **Play App Signing** key (Play Console > App integrity).
   Without the Play key's SHA-1, sign-in fails in the Play Store build.

### 3. Find your uid and make yourself admin

1. Run a debug build, open **About**, and **long-press the "Version" line**.
2. Sign in with your Google account. The app says the account isn't an admin
   yet and shows your **uid** with a Copy button.
3. Put that uid in two places:
   - `lib/utils/constants.dart`: set the `defaultValue` of `adminUid`
     (or build with `--dart-define=ADMIN_UID=<uid>`).
   - `firestore.rules`: replace `YOUR_UID` in `isAdmin()`.

### 4. Deploy the rules

```
firebase use <your-project-id>
firebase deploy --only firestore:rules
```

Check the rules in the console's Rules Playground: a signed-out read of an
inactive category, a write from another account, and a write from your
account with a missing field should all be denied.

### 5. First run as admin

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
