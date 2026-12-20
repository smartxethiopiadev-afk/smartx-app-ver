# Ethio Concept Center (ኢትዮ ኮንሰፕት ሴንተር) 🇪🇹

Ethio Concept Center is an offline-first Flutter learning application designed for Ethiopian high school students (Grades 9–12), offering curriculum video lessons, chapter-by-chapter short notes, interactive practice quizzes, Grade 12 entrance exam preparation, and real-time progress tracking.

## 🚀 Features

- **Grades 9–12 Curriculum**: Comprehensive coverage of Mathematics, Biology, Physics, Chemistry, English, History, Geography, Civics, Economics, and Agriculture.
- **Video Lessons & YouTube In-App Player**: Unit-by-unit lessons and study guides played directly inside the app.
- **High-Yield Short Notes**: Chapter summary PDFs, essential formulas, and exam preparation sheets.
- **Interactive Practice & Entrance Exam Prep**: Instant answer checking, detailed explanations, and Grade 12 stream-based mock exams.
- **Offline Hub**: Save notes and practice questions locally to study without internet access.
- **Bilingual UI**: Seamless switching between English and Amharic (አማርኛ).
- **CI/CD Pipeline**: GitHub Actions workflow (`.github/workflows/ethio-concept-center.yml`) for 15-gate verification, split-per-ABI APKs (`arm64-v8a`, `armeabi-v7a`, `x86_64`), Universal APK, Google Play Store AAB, and automated GitHub Releases.

## 🛠️ Build and Run

```bash
# Get dependencies
flutter pub get

# Run tests
flutter test

# Run the app
flutter run

# Build release APKs
flutter build apk --release --split-per-abi
```

## 📦 GitHub Actions & Release Deliverables

The workflow in `.github/workflows/ethio-concept-center.yml` automatically:
1. Runs 15 static analysis, security, asset, and unit test verification gates.
2. Generates launcher icons from `assets/images/app_logo_512.png`.
3. Injects signing credentials securely from GitHub Secrets.
4. Builds `Ethio-Concept-Center-Phone-arm64-v8a.apk`, `Ethio-Concept-Center-Phone-armeabi-v7a.apk`, `Ethio-Concept-Center-Computer-x86_64.apk`, `Ethio-Concept-Center-Universal.apk`, and `Ethio-Concept-Center-PlayStore-release.aab`.
5. Publishes an automated GitHub Release (`Ethio Concept Center Official Release`) with SHA-256 checksums.
