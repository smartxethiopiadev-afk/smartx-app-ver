import '../models/package_model.dart';

class PackageService {
  static List<PackageModel> getFallbackPackages(int grade, {String? subject}) {
    return PackageModel.getPackagesForGrade(grade, subject: subject);
  }

  static Future<List<PackageModel>> getAvailablePackages({int grade = 12, String? subject}) async {
    return fetchPackagesForGrade(grade, subject: subject);
  }

  static Future<List<PackageModel>> fetchPackagesForGrade(int grade, {String? subject}) async {
    // Packages are consolidated directly onto PackageModel and students table
    return getFallbackPackages(grade, subject: subject);
  }
}
