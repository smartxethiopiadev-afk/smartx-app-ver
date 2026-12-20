# Changes (Video tab, menu, feedback, quiz, entrance exam)

- Video tab: new YouTube-style feed, tutorial cards without "Continue"/"Motivation", with Favorite + Like + Download icons
- Download: quality picker with MB sizes (Original / Balanced / Data saver / Smallest) + on-device compression (`video_compress`)
- Menu: Dark-mode card first, simple icon+text rows, Student Progress lives in menu (removed from Account tab)
- Feedback & Report: simplified pill tabs and cleaner forms
- Quiz: True/False -> Multiple choice -> Blank -> Matching; Flag + Report on every question
- Entrance exam (3 screens): FLAG_SECURE blocks screenshots and screen recording

New files: lib/widgets/video_download_sheet.dart, lib/widgets/question_flag_report.dart,
lib/services/video_compression_service.dart, lib/services/video_engagement_service.dart
After unzipping run: flutter pub get
