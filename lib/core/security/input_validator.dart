/// Password strength evaluation result for real-time UX guidance.
class PasswordStrength {
  const PasswordStrength({
    required this.score,
    required this.hasMinLength,
    required this.hasUppercase,
    required this.hasLowercase,
    required this.hasDigit,
    required this.hasSpecialChar,
  });

  /// Score from 0 (empty/very weak) to 4 (strong).
  final int score;
  final bool hasMinLength;
  final bool hasUppercase;
  final bool hasLowercase;
  final bool hasDigit;
  final bool hasSpecialChar;

  bool get isAcceptable =>
      hasMinLength && hasUppercase && hasLowercase && hasDigit && hasSpecialChar;

  String get label {
    switch (score) {
      case 0:
      case 1:
        return 'Weak';
      case 2:
        return 'Fair';
      case 3:
        return 'Good';
      default:
        return 'Strong';
    }
  }
}

/// Centralized input validation enforcing OWASP mobile security guidelines.
class InputValidator {
  static const int minPasswordLength = 10;
  static const int maxPasswordLength = 128;
  static const int maxEmailLength = 254;

  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
  );
  static final RegExp _phoneRegex = RegExp(r'^\+?[0-9\s\-()]{7,20}$');
  static final RegExp _upperRegex = RegExp(r'[A-Z]');
  static final RegExp _lowerRegex = RegExp(r'[a-z]');
  static final RegExp _digitRegex = RegExp(r'[0-9]');
  static final RegExp _specialRegex = RegExp(r'[!@#$%^&*(),.?":{}|<>_\-+=\[\]\\/;`~]');

  static String? validateName(String? value) {
    final cleaned = InputSanitizer.sanitizeSingleLine(value ?? '');
    if (cleaned.isEmpty) {
      return 'Full name is required.';
    }
    if (cleaned.length < 2) {
      return 'Name must be at least 2 characters.';
    }
    if (cleaned.length > 80) {
      return 'Name must be 80 characters or fewer.';
    }
    return null;
  }

  static String? validateEmail(String? value) {
    final cleaned = (value ?? '').trim();
    if (cleaned.isEmpty) {
      return 'Email address is required.';
    }
    if (cleaned.length > maxEmailLength || !_emailRegex.hasMatch(cleaned)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? validatePhone(String? value) {
    final cleaned = (value ?? '').trim();
    if (cleaned.isEmpty) {
      return 'Phone number is required.';
    }
    if (!_phoneRegex.hasMatch(cleaned)) {
      return 'Enter a valid phone number (7-20 digits).';
    }
    final digitsOnly = cleaned.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.length < 7 || digitsOnly.length > 15) {
      return 'Phone number must contain 7 to 15 digits.';
    }
    return null;
  }

  static PasswordStrength evaluatePasswordStrength(String password) {
    final hasMinLength = password.length >= minPasswordLength;
    final hasUppercase = _upperRegex.hasMatch(password);
    final hasLowercase = _lowerRegex.hasMatch(password);
    final hasDigit = _digitRegex.hasMatch(password);
    final hasSpecialChar = _specialRegex.hasMatch(password);

    var points = 0;
    if (hasMinLength) points++;
    if (hasUppercase && hasLowercase) points++;
    if (hasDigit) points++;
    if (hasSpecialChar) points++;
    if (password.length >= 14) points++;

    final score = points > 4 ? 4 : points;
    return PasswordStrength(
      score: password.isEmpty ? 0 : score,
      hasMinLength: hasMinLength,
      hasUppercase: hasUppercase,
      hasLowercase: hasLowercase,
      hasDigit: hasDigit,
      hasSpecialChar: hasSpecialChar,
    );
  }

  static String? validateStrongPassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) {
      return 'Password is required.';
    }
    if (password.length > maxPasswordLength) {
      return 'Password must be $maxPasswordLength characters or fewer.';
    }
    final strength = evaluatePasswordStrength(password);
    if (!strength.hasMinLength) {
      return 'Use at least $minPasswordLength characters.';
    }
    if (!strength.hasUppercase || !strength.hasLowercase) {
      return 'Include both uppercase and lowercase letters.';
    }
    if (!strength.hasDigit) {
      return 'Include at least one number.';
    }
    if (!strength.hasSpecialChar) {
      return 'Include at least one special character.';
    }
    return null;
  }

  static String? validateLoginPassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) {
      return 'Password is required.';
    }
    if (password.length > maxPasswordLength) {
      return 'Invalid credentials.';
    }
    return null;
  }

  static String? validatePin(String? value) {
    final pin = (value ?? '').trim();
    if (!RegExp(r'^[0-9]{4,6}$').hasMatch(pin)) {
      return 'PIN must be 4 to 6 digits.';
    }
    return null;
  }

  static String? validateNoteTitle(String? value) {
    final cleaned = InputSanitizer.sanitizeSingleLine(value ?? '');
    if (cleaned.isEmpty) {
      return 'Note title is required.';
    }
    if (cleaned.length > 120) {
      return 'Title must be 120 characters or fewer.';
    }
    return null;
  }

  static String? validateExpenseDescription(String? value) {
    final cleaned = InputSanitizer.sanitizeSingleLine(value ?? '');
    if (cleaned.isEmpty) {
      return 'Expense description is required.';
    }
    if (cleaned.length > 100) {
      return 'Description must be 100 characters or fewer.';
    }
    return null;
  }

  static String? validateAmount(String? value) {
    final cleaned = (value ?? '').trim().replaceAll(',', '');
    if (cleaned.isEmpty) {
      return 'Amount is required.';
    }
    final amount = double.tryParse(cleaned);
    if (amount == null || !amount.isFinite || amount <= 0) {
      return 'Enter a valid positive amount.';
    }
    if (amount > 100000000) {
      return 'Amount exceeds supported limit.';
    }
    return null;
  }
}

/// Sanitizes untrusted user text and constructs strictly allowlisted URIs.
class InputSanitizer {
  static final RegExp _controlChars = RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]');
  static final RegExp _multiSpaces = RegExp(r'\s+');

  /// Strips control characters and collapses whitespace for single-line fields.
  static String sanitizeSingleLine(String input, {int maxLength = 200}) {
    final stripped = input
        .replaceAll(_controlChars, '')
        .replaceAll('\r', ' ')
        .replaceAll('\n', ' ')
        .replaceAll(_multiSpaces, ' ')
        .trim();
    if (stripped.length > maxLength) {
      return stripped.substring(0, maxLength);
    }
    return stripped;
  }

  /// Strips control characters while preserving intentional line breaks.
  static String sanitizeMultiline(String input, {int maxLength = 5000}) {
    final stripped = input
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll(_controlChars, '')
        .trim();
    if (stripped.length > maxLength) {
      return stripped.substring(0, maxLength);
    }
    return stripped;
  }
}

/// Constructs properly encoded, host- and scheme-allowlisted URIs for Maps.
class SafeUriBuilder {
  static const Set<String> _allowedSchemes = <String>{'https', 'geo', 'maps'};
  static const Set<String> _allowedHttpsHosts = <String>{
    'www.google.com',
    'maps.google.com',
    'maps.apple.com',
  };

  /// Builds an HTTPS Google Maps search URI with strict query encoding.
  static Uri buildWebMapsSearchUri({
    required String query,
    String? categoryPrefix,
  }) {
    final combined = _buildSafeQuery(query: query, categoryPrefix: categoryPrefix);
    return Uri.https(
      'www.google.com',
      '/maps/search/',
      <String, String>{
        'api': '1',
        'query': combined,
      },
    );
  }

  /// Builds an Android `geo:` URI with strict URL encoding.
  static Uri buildGeoMapsUri({
    required String query,
    String? categoryPrefix,
  }) {
    final combined = _buildSafeQuery(query: query, categoryPrefix: categoryPrefix);
    return Uri(
      scheme: 'geo',
      path: '0,0',
      queryParameters: <String, String>{'q': combined},
    );
  }

  /// Builds an iOS Apple Maps HTTPS URI (`maps.apple.com`).
  static Uri buildAppleMapsUri({
    required String query,
    String? categoryPrefix,
  }) {
    final combined = _buildSafeQuery(query: query, categoryPrefix: categoryPrefix);
    return Uri.https(
      'maps.apple.com',
      '/',
      <String, String>{'q': combined},
    );
  }

  /// Validates that an outbound [uri] uses only an allowlisted scheme,
  /// rejects embedded userInfo credentials, and pins HTTPS destinations
  /// to trusted Maps hosts.
  static bool isSafeLaunchUri(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    if (!_allowedSchemes.contains(scheme)) {
      return false;
    }
    if (uri.userInfo.isNotEmpty) {
      return false;
    }
    if (scheme == 'https') {
      final host = uri.host.toLowerCase();
      if (host.isEmpty || !_allowedHttpsHosts.contains(host)) {
        return false;
      }
    }
    return true;
  }

  static String _buildSafeQuery({
    required String query,
    String? categoryPrefix,
  }) {
    final cleanQuery = InputSanitizer.sanitizeSingleLine(query, maxLength: 100);
    final cleanCategory = categoryPrefix == null
        ? ''
        : InputSanitizer.sanitizeSingleLine(categoryPrefix, maxLength: 60);
    if (cleanCategory.isEmpty && cleanQuery.isEmpty) {
      return 'tourist attractions nearby';
    }
    if (cleanCategory.isEmpty) {
      return cleanQuery;
    }
    if (cleanQuery.isEmpty) {
      return cleanCategory;
    }
    return '$cleanCategory in $cleanQuery';
  }
}
