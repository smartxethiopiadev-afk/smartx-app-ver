# Ethio Concept Center (ኢትዮ ኮንሴፕት ሴንተር) 🇪🇹

Ethio Concept Center — **Learn • Practice • Excel** is a high-performance Flutter mobile application tailored for Ethiopian high school students (Grades 9–12), offering curriculum video lessons, interactive quizzes, chapter-by-chapter summaries, formula cheat sheets, offline study hub, and matric exam preparation aligned with the Ethiopian National Curriculum.

## 🚀 Key Features

- **Grades 9–12 Curriculum**: Comprehensive coverage of Mathematics, Biology, Physics, Chemistry, English, History, Geography, Civics, Economics, and Agriculture.
- **Brand Identity**: Authentic Ethio Concept Center emerald green & Ethiopian national colors branding (`Learn • Practice • Excel`).
- **Interactive Quizzes**: Instant answer validation, detailed Amharic & English explanations, and score breakdowns.
- **High-Yield Short Notes**: Chapter summary notes, essential formulas, and trap-avoidance exam tips.
- **Offline Mode**: Study anytime without internet connection.
- **Bilingual Support**: Seamless switching between English and Amharic (አማርኛ).
- **CI/CD Pipeline**: GitHub Actions workflow (`.github/workflows/build.yml`) for automated 15-gate quality verification, APK generation with ABI splitting (`arm64-v8a`, `armeabi-v7a`, `x86_64`), Universal APK, Google Play Store AAB, and automated GitHub Releases.

## 🛠️ Build and Run

```bash
# Get dependencies
flutter pub get

# Run tests
flutter test

# Run the app
flutter run

# Build release APK
flutter build apk --release --split-per-abi
```

## 📦 CI/CD Workflow

The GitHub Actions workflow in `.github/workflows/build.yml` automatically:
1. Runs 15 code quality and anti-crash verification gates.
2. Generates Android launcher icons using `flutter_launcher_icons`.
3. Injects signing keystores securely from GitHub Secrets.
4. Generates split-per-ABI production release APKs (`Ethio-Concept-Center-Phone-arm64-v8a.apk`, `Ethio-Concept-Center-Phone-armeabi-v7a.apk`, `Ethio-Concept-Center-Computer-x86_64.apk`), Universal APK, and Google Play Store App Bundle (`Ethio-Concept-Center-PlayStore-release.aab`).
5. Publishes an automated GitHub Release with cryptographic SHA-256 checksums.

