import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Typography tokens mirroring the parent storefront (`variables.css`):
/// Playfair Display for editorial headings and Inter for UI/form copy.
class AuthTextStyles {
  AuthTextStyles._();

  static TextStyle heroTitle(BuildContext context) {
    return GoogleFonts.playfairDisplay(
      fontSize: 30,
      fontWeight: FontWeight.w600,
      height: 1.12,
      letterSpacing: 0.3,
      color: Colors.white,
    );
  }

  static TextStyle heroTitleWide(BuildContext context) {
    return GoogleFonts.playfairDisplay(
      fontSize: 42,
      fontWeight: FontWeight.w600,
      height: 1.08,
      letterSpacing: 0.4,
      color: Colors.white,
    );
  }

  static TextStyle heroSubtitle(BuildContext context, {bool wide = false}) {
    return GoogleFonts.inter(
      fontSize: wide ? 15.5 : 13.5,
      fontWeight: FontWeight.w400,
      height: 1.45,
      color: Colors.white.withOpacity(0.9),
    );
  }

  static TextStyle pageTitle(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return GoogleFonts.playfairDisplay(
      fontSize: 27,
      fontWeight: FontWeight.w600,
      height: 1.2,
      color: colorScheme.primary,
    );
  }

  static TextStyle pageSubtitle(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return GoogleFonts.inter(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 1.45,
      color: colorScheme.onSurfaceVariant,
    );
  }

  static TextStyle label(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return GoogleFonts.inter(
      fontSize: 13.5,
      fontWeight: FontWeight.w500,
      height: 1.3,
      color: colorScheme.onSurface,
    );
  }

  static TextStyle input(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return GoogleFonts.inter(
      fontSize: 15,
      fontWeight: FontWeight.w400,
      height: 1.35,
      color: colorScheme.onSurface,
    );
  }

  static TextStyle hint(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return GoogleFonts.inter(
      fontSize: 14.5,
      fontWeight: FontWeight.w400,
      color: colorScheme.onSurfaceVariant.withOpacity(0.65),
    );
  }

  static TextStyle helper(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return GoogleFonts.inter(
      fontSize: 12.5,
      fontWeight: FontWeight.w400,
      height: 1.4,
      color: colorScheme.onSurfaceVariant,
    );
  }

  static TextStyle error(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return GoogleFonts.inter(
      fontSize: 12.5,
      fontWeight: FontWeight.w500,
      height: 1.35,
      color: colorScheme.error,
    );
  }

  static TextStyle button(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return GoogleFonts.inter(
      fontSize: 14.5,
      fontWeight: FontWeight.w600,
      letterSpacing: 1.2,
      color: colorScheme.onPrimary,
    );
  }

  static TextStyle link(BuildContext context, {FontWeight weight = FontWeight.w600}) {
    final colorScheme = Theme.of(context).colorScheme;
    return GoogleFonts.inter(
      fontSize: 14,
      fontWeight: weight,
      color: colorScheme.primary,
    );
  }

  static TextStyle body(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return GoogleFonts.inter(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 1.45,
      color: colorScheme.onSurfaceVariant,
    );
  }

  static TextStyle actionPill(BuildContext context) {
    return GoogleFonts.inter(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      letterSpacing: 1.1,
      color: Colors.white,
    );
  }
}
