import 'package:flutter/material.dart';

// ── Brand colour constants ────────────────────────────────────────────────────
const Color kPrimary      = Color(0xFF1A7FD4); // primary blue
const Color kTeal         = Color(0xFF2BC0A0); // secondary teal
const Color kNavy         = Color(0xFF1A2A6C); // dark navy
const Color kStatusGreen  = Color(0xFF2E7D32); // normal
const Color kStatusAmber  = Color(0xFFF57F17); // caution / needs review
const Color kStatusRed    = Color(0xFFC62828); // high
const Color kStatusLow    = Color(0xFF1565C0); // low

// ── Theme ─────────────────────────────────────────────────────────────────────
final myHealthTheme = ThemeData(
  useMaterial3: true,

  // Colour scheme
  colorScheme: ColorScheme.fromSeed(
    seedColor: kPrimary,
    brightness: Brightness.light,
  ).copyWith(
    primary: kPrimary,
    onPrimary: Colors.white,
    secondary: kTeal,
    onSecondary: Colors.white,
    surface: Colors.white,
    onSurface: kNavy,
    outline: kTeal,
  ),

  scaffoldBackgroundColor: const Color(0xFFF5F7FA),

  // AppBar: white background, navy title, no elevation, bottom divider
  appBarTheme: AppBarTheme(
    backgroundColor: Colors.white,
    foregroundColor: kNavy,
    elevation: 0,
    centerTitle: false,
    titleTextStyle: const TextStyle(
      color: kNavy,
      fontSize: 20,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.2,
    ),
    shape: Border(
      bottom: BorderSide(color: Colors.grey.shade200, width: 1),
    ),
    iconTheme: const IconThemeData(color: kNavy),
    actionsIconTheme: const IconThemeData(color: kNavy),
  ),

  // Card: white, radius 12, slight shadow
  cardTheme: CardThemeData(
    color: Colors.white,
    elevation: 2,
    shadowColor: Colors.black12,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    ),
    margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 0),
  ),

  // ElevatedButton: filled primary blue, radius 10, white text
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: kPrimary,
      foregroundColor: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
      ),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
      textStyle: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.3,
      ),
    ),
  ),

  // OutlinedButton: primary border, primary text
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: kPrimary,
      side: const BorderSide(color: kPrimary),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
      ),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
    ),
  ),

  // TextButton
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      foregroundColor: kPrimary,
    ),
  ),

  // InputDecoration: outlined with teal focus border
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: Colors.grey.shade300),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: Colors.grey.shade300),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: kTeal, width: 2),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: kStatusRed),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: kStatusRed, width: 2),
    ),
    labelStyle: TextStyle(color: Colors.grey.shade600),
    hintStyle: TextStyle(color: Colors.grey.shade400),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  ),

  // BottomNavigationBar: white background, primary selected
  bottomNavigationBarTheme: const BottomNavigationBarThemeData(
    backgroundColor: Colors.white,
    selectedItemColor: kPrimary,
    unselectedItemColor: Color(0xFF9E9E9E),
    showSelectedLabels: true,
    showUnselectedLabels: true,
    type: BottomNavigationBarType.fixed,
    elevation: 8,
    selectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
    unselectedLabelStyle: TextStyle(fontSize: 11),
  ),

  // Chip
  chipTheme: ChipThemeData(
    backgroundColor: Colors.grey.shade100,
    labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    side: BorderSide.none,
  ),

  // Divider
  dividerTheme: DividerThemeData(
    color: Colors.grey.shade200,
    thickness: 1,
    space: 1,
  ),

  // ListTile
  listTileTheme: const ListTileThemeData(
    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
  ),

  // Typography
  textTheme: const TextTheme(
    displayLarge: TextStyle(color: kNavy, fontWeight: FontWeight.w700),
    displayMedium: TextStyle(color: kNavy, fontWeight: FontWeight.w700),
    headlineLarge: TextStyle(color: kNavy, fontWeight: FontWeight.w700),
    headlineMedium: TextStyle(color: kNavy, fontWeight: FontWeight.w600),
    headlineSmall: TextStyle(color: kNavy, fontWeight: FontWeight.w600),
    titleLarge: TextStyle(color: kNavy, fontWeight: FontWeight.w600),
    titleMedium: TextStyle(color: kNavy, fontWeight: FontWeight.w500),
    titleSmall: TextStyle(color: kNavy, fontWeight: FontWeight.w500),
    bodyLarge: TextStyle(color: Color(0xFF2D3748)),
    bodyMedium: TextStyle(color: Color(0xFF4A5568)),
    bodySmall: TextStyle(color: Color(0xFF718096)),
    labelLarge: TextStyle(fontWeight: FontWeight.w600),
  ),
);
