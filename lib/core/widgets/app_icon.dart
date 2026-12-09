// Outline icons drawn from the exact SVG paths in the design canvas.
//
//   AppIcon(AppIcons.flame, size: 13, color: AppColors.streak, strokeWidth: 2)

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// SVG bodies (24×24 viewBox, stroked, no fill).
class AppIcons {
  AppIcons._();

  // Navigation
  static const sun =
      '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/>';
  static const habits =
      '<rect x="3" y="3" width="18" height="18" rx="5"/><path d="M8 12.5l2.5 2.5L16 9.5"/>';
  static const plus = '<path d="M12 5v14M5 12h14"/>';
  static const minus = '<path d="M5 12h14"/>';
  static const sparkles =
      '<path d="M12 3l2 5.5 5.5 2-5.5 2L12 18l-2-5.5-5.5-2 5.5-2z"/><path d="M19 3v4M17 5h4"/>';
  static const sparkle = '<path d="M12 3l2 5.5 5.5 2-5.5 2L12 18l-2-5.5-5.5-2 5.5-2z"/>';
  static const user = '<circle cx="12" cy="8" r="4"/><path d="M4 20c0-3.5 3.5-6 8-6s8 2.5 8 6"/>';
  static const users =
      '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20c.8-3.6 3.3-5.5 6.5-5.5s5.7 1.9 6.5 5.5"/><path d="M16 4.6a3.5 3.5 0 0 1 0 6.8M18 14.8c1.9.7 3.1 2.4 3.5 5.2"/>';

  // Habits
  static const book =
      '<path d="M4 4h6a3 3 0 0 1 2 1 3 3 0 0 1 2-1h6v15h-6a2 2 0 0 0-2 1 2 2 0 0 0-2-1H4zM12 5v15"/>';
  static const droplet = '<path d="M12 3s6 6.5 6 11a6 6 0 0 1-12 0c0-4.5 6-11 6-11z"/>';
  static const walk =
      '<path d="M13 2.8a1.8 1.8 0 1 0 0 3.6 1.8 1.8 0 1 0 0-3.6zM10 21l2-6 3 3v3M8 12l2-4 4 1 2 3 3 1"/>';
  static const phoneOff =
      '<path d="M9.5 2.5h5A2.5 2.5 0 0 1 17 5v14a2.5 2.5 0 0 1-2.5 2.5h-5A2.5 2.5 0 0 1 7 19V5a2.5 2.5 0 0 1 2.5-2.5zM4 4l16 16"/>';
  static const leaf = '<path d="M5 19c0-8 6-14 14-14 0 8-6 14-14 14zM5 19l7-7"/>';
  static const dumbbell = '<path d="M6 7v10M18 7v10M3 10v4M21 10v4M6 12h12"/>';

  // Misc
  static const flame =
      '<path d="M12 3c1 3 5 5 5 10a5 5 0 0 1-10 0c0-2.5 1.5-4 2.5-5 0 2 1 3 2 3 0-3-1-5.5.5-8z"/>';
  static const check = '<path d="M5 12.5l4.5 4.5L19 7"/>';
  static const moon = '<path d="M20 14.5A8 8 0 0 1 9.5 4a8 8 0 1 0 10.5 10.5z"/>';
  static const heart = '<path d="M12 20s-7-4.5-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.5-7 10-7 10z"/>';
  static const bell = '<path d="M6 9a6 6 0 0 1 12 0c0 6 2.5 7.5 2.5 7.5h-17S6 15 6 9zM10 20a2 2 0 0 0 4 0"/>';
  static const refresh = '<path d="M20 11a8 8 0 1 0-2.3 5.7"/><path d="M20 4v7h-7"/>';
  static const image =
      '<rect x="3" y="4" width="18" height="16" rx="3"/><circle cx="9" cy="10" r="2"/><path d="M21 16l-5-5-9 9"/>';
  static const userPlus =
      '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20c.8-3.6 3.3-5.5 6.5-5.5s5.7 1.9 6.5 5.5"/><path d="M19 8v6M16 11h6"/>';
  static const close = '<path d="M6 6l12 12M18 6L6 18"/>';
  static const chevronLeft = '<path d="M15 6l-6 6 6 6"/>';
  static const chevronRight = '<path d="M9 6l6 6-6 6"/>';
  static const wallet =
      '<rect x="3" y="6" width="18" height="14" rx="3"/><path d="M3 10h18"/><circle cx="16.5" cy="15" r="1.2"/>';
  static const copy =
      '<rect x="8" y="8" width="12" height="12" rx="3"/><path d="M16 8V6a2 2 0 0 0-2-2H6a2 2 0 0 0-2 2v8a2 2 0 0 0 2 2h2"/>';
  static const trophy =
      '<path d="M8 4h8v5a4 4 0 0 1-8 0zM8 6H5a3 3 0 0 0 3 4M16 6h3a3 3 0 0 1-3 4M12 13v4M8 20h8"/>';
  static const archive = '<rect x="3" y="4" width="18" height="5" rx="1.5"/><path d="M5 9v9a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V9M10 13h4"/>';
  static const mail = '<rect x="3" y="5" width="18" height="14" rx="3"/><path d="M4 7l8 6 8-6"/>';
  static const lock = '<rect x="5" y="11" width="14" height="10" rx="2.5"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/>';
  static const eye = '<path d="M2 12s3.5-6 10-6 10 6 10 6-3.5 6-10 6-10-6-10-6z"/><circle cx="12" cy="12" r="2.5"/>';
  static const eyeOff = '<path d="M3 3l18 18M10.6 10.6a2.5 2.5 0 0 0 2.8 2.8M9.9 5.2A10.7 10.7 0 0 1 12 5c6.5 0 10 7 10 7a17 17 0 0 1-3.4 4.2M6.5 6.5A17 17 0 0 0 2 12s3.5 7 10 7c1.6 0 3-.4 4.3-1"/>';
  static const logOut = '<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4M16 17l5-5-5-5M21 12H9"/>';
  static const logIn = '<path d="M15 3h4a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2h-4M10 17l5-5-5-5M15 12H3"/>';
  static const search = '<circle cx="11" cy="11" r="7"/><path d="M20 20l-3.5-3.5"/>';

  /// Habit icon keys used by the API (`icon` field) → SVG body.
  static const byKey = <String, String>{
    'book': book,
    'droplet': droplet,
    'walk': walk,
    'phone-off': phoneOff,
    'leaf': leaf,
    'dumbbell': dumbbell,
    'moon': moon,
    'heart': heart,
    'sun': sun,
    'flame': flame,
  };

  static String forKey(String key) => byKey[key] ?? habits;
}

class AppIcon extends StatelessWidget {
  const AppIcon(
    this.svgBody, {
    super.key,
    this.size = 20,
    this.color,
    this.strokeWidth = 1.9,
  });

  final String svgBody;
  final double size;
  final Color? color;
  final double strokeWidth;

  static String _hex(Color c) {
    final argb = c.toARGB32();
    return '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? Colors.black;
    final svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" '
        'stroke="${_hex(c)}" stroke-opacity="${c.a.toStringAsFixed(3)}" '
        'stroke-width="$strokeWidth" stroke-linecap="round" stroke-linejoin="round">$svgBody</svg>';
    return ExcludeSemantics(
      child: SvgPicture.string(svg, width: size, height: size),
    );
  }
}
