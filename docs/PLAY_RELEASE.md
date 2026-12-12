# Play Store রিলিজ (শুধু ফোন দিয়ে)

রিলিজের `.aab` ফাইল GitHub Actions-এর **Build release AAB** ওয়ার্কফ্লো বানায়,
আপনার upload keystore দিয়ে সাইন করে। keystore রিপোতে থাকে না, থাকে GitHub-এর
গোপন secret-এ।

## ১. ভার্সন

`pubspec.yaml`-এ `version: 1.0.1+5` (Play-এ ছিল 1.0.0+4)। `+`-এর পরের সংখ্যাটা version code, সেটা
Play-এ এখন যা আছে তার চেয়ে বড় হতে হবে। Play Console > আপনার অ্যাপ >
**Test and release** (বা Release) > **App bundle explorer**-এ এখনকার version
code দেখা যায়। ওয়ার্কফ্লো চালানোর সময় **Version code** ঘরে অন্য সংখ্যা দিলে
সেটাই ব্যবহার হয়, কমিট লাগে না।

## ২. চারটা secret

GitHub (Chrome-এ desktop site চালু করে) > রিপো > **Settings > Secrets and
variables > Actions > New repository secret**:

| নাম | কী দেবেন |
|---|---|
| `UPLOAD_KEYSTORE_BASE64` | keystore ফাইলের base64 লেখা |
| `UPLOAD_STORE_PASSWORD` | keystore-এর পাসওয়ার্ড |
| `UPLOAD_KEY_ALIAS` | key alias (প্রায়ই `upload`) |
| `UPLOAD_KEY_PASSWORD` | key-এর পাসওয়ার্ড (খালি রাখলে store-এর পাসওয়ার্ড ধরা হয়) |

ফোনে keystore থেকে base64 বানানোর দুই উপায়, দুটোতেই ফাইল ফোনের বাইরে যায় না:

- একটা অফলাইন পাতা, যেটা ফাইল বেছে নিয়ে লেখাটা কপি করতে দেয়।
- Termux অ্যাপ: `termux-setup-storage`, তারপর
  `base64 -w 0 ~/storage/downloads/upload-keystore.jks > ~/storage/downloads/ks.txt`,
  লেখাটা কপি করে secret-এ দিন, তারপর `ks.txt` মুছে দিন।

পাসওয়ার্ড বা base64 লেখা কখনো চ্যাট, মেইল বা ইস্যুতে দেবেন না। পেস্টের পর
কিবোর্ডের ক্লিপবোর্ড ইতিহাস থেকেও মুছে দিন।

keystore হারিয়ে গেলে: Play Console > **App integrity > App signing > Request
upload key reset**। নতুন upload key-এর সার্টিফিকেট (.pem) দিতে হয়, আর Play
নতুন key চালু করতে কয়েক দিন নেয়। আপনার অ্যাপের আসল সাইনিং চাবি Play-এর কাছে
থাকে, তাই ব্যবহারকারীদের আপডেট পেতে সমস্যা হয় না।

## ৩. Firebase-এ Play-এর SHA-1

Play থেকে ইনস্টল করা অ্যাপে অ্যাডমিন সাইন-ইনের জন্য:

1. Play Console > আপনার অ্যাপ > **App integrity > App signing**। সেখানে
   **App signing key certificate** আর **Upload key certificate**, দুটোর SHA-1 আর
   SHA-256 কপি করুন।
2. Firebase console > প্রজেক্ট `rannar-jogot-2ebc7` > ⚙ **Project settings** >
   **Your apps** > Android অ্যাপ `com.rannarjogot.app` > **Add fingerprint**,
   চারটা একে একে যোগ করুন।

অ্যাপ Firebase চালু করে `lib/firebase_options.dart` দিয়ে, তাই নতুন
`google-services.json` লাগে না।

## ৪. বিল্ড আর ডাউনলোড

GitHub > **Actions > Build release AAB > Run workflow**। শেষ হলে রানের পাতায়
**Artifacts > rannar-jogot-release-aab** থেকে zip নামবে, ভেতরে
`app-release.aab`। রানের Summary-তে upload key-এর SHA-1 দেখায়, সেটা Play
Console-এর Upload key certificate-এর সাথে মিলতে হবে।

তারপর Play Console > **Test and release > Production** (বা Internal testing) >
**Create new release**-এ `.aab` আপলোড করবেন।
