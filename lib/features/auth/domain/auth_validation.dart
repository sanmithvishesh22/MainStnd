// Local form validation for authentication screens.
//
// Each function returns the rider-facing error message, or null when the
// value is acceptable. Firebase remains the authority on credentials —
// these checks only catch obvious mistakes before a network request.

/// Validates a rider-chosen MainStnd username: 3–20 characters,
/// letters/numbers/underscores, surrounding whitespace trimmed.
String? validateUsername(String value) {
  final username = value.trim();
  if (username.isEmpty) {
    return 'Choose a username to continue.';
  }
  if (username.length < 3) {
    return 'Usernames need at least 3 characters.';
  }
  if (username.length > 20) {
    return 'Usernames can be at most 20 characters.';
  }
  if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(username)) {
    return 'Use only letters, numbers and underscores.';
  }
  return null;
}

/// Validates an email address syntactically. Firebase decides whether an
/// account actually exists for it.
String? validateEmail(String value) {
  final email = value.trim();
  if (email.isEmpty) {
    return 'Enter your email address.';
  }
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
    return "That email address doesn't look valid.";
  }
  return null;
}

/// Validates a password for presence and Firebase's minimum length.
/// Anything subtler (breaches, strength) is Firebase's job.
String? validatePassword(String value) {
  if (value.isEmpty) {
    return 'Enter your password.';
  }
  if (value.length < 6) {
    return 'Passwords need at least 6 characters.';
  }
  return null;
}
