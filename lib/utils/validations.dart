class Validations {
  // EMAIL VALIDATION
  static String? validateEmail(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your email';
    }

    if (!RegExp(r'^[\w\.-]+@([\w-]+\.)+[a-zA-Z]{2,}$').hasMatch(value.trim())) {
      return 'Please enter a valid email';
    }

    return null;
  }

  // PASSWORD VALIDATION
  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your password';
    }

    if (value.trim().length < 6) {
      return 'Password must be at least 6 characters';
    }

    return null;
  }

  // NAME VALIDATION — upgraded to prevent numbers-only or invalid characters
  static String? validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your name';
    }

    if (value.trim().length < 4) {
      return 'Name must be at least 4 characters';
    }

    // Prevent numbers-only names (e.g., "1234")
    if (RegExp(r'^[0-9]+$').hasMatch(value.trim())) {
      return 'Name cannot contain numbers only';
    }

    // Ensure at least one letter exists
    if (!RegExp(r'[a-zA-Z]').hasMatch(value)) {
      return 'Name must contain letters';
    }

    // Allowed: letters + spaces only
    if (!RegExp(r'^[a-zA-Z ]+$').hasMatch(value)) {
      return 'Name can only contain letters and spaces';
    }

    return null;
  }
}
