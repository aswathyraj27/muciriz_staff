class ApiConfig {
  static const String prodUrl = 'https://api.muciriz.in/v1';
  static const String localUrl = 'http://192.168.1.12:3000/v1';
  static const String emulatorUrl = 'http://10.0.2.2:3000/v1';

  // Flag to explicitly toggle local development when testing locally
  static const bool useLocalBackend = true;

  // Live production/dev API base URL
  // Default to prodUrl so physical devices connect seamlessly to the live server
  static String get baseUrl {
    if (useLocalBackend) {
      return localUrl;
    }
    return prodUrl;
  }
}

class AppUrls {
  static const String staffPrivacyPolicy = 'https://www.muciriz.in/#staff-privacy';
  static const String staffTermsAndConditions = 'https://www.muciriz.in/#staff-terms';
  static const String customerPrivacyPolicy = 'https://www.muciriz.in/#privacy-policy';
  static const String customerTermsAndConditions = 'https://www.muciriz.in/#terms-and-conditions';
  static const String website = 'https://www.muciriz.in';
}

