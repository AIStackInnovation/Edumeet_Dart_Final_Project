import 'package:flutter/material.dart';

class EduIcons {
  static const school       = Icons.school_rounded;         // logo / courses
  static const live         = Icons.sensors_rounded;        // live class
  static const stream       = Icons.podcasts_rounded;       // stream
  static const video        = Icons.play_circle_fill_rounded;
  static const doc          = Icons.description_rounded;
  static const quiz         = Icons.quiz_rounded;           // assignments
  static const certificate  = Icons.workspace_premium_rounded;
  static const trophy       = Icons.emoji_events_rounded;
  static const progress     = Icons.trending_up_rounded;
  static const calendar     = Icons.calendar_month_rounded;
  static const bookmark     = Icons.bookmark_rounded;
  static const lightbulb    = Icons.lightbulb_rounded;      // tips
  static const science      = Icons.science_rounded;        // physics/chem
  static const code         = Icons.code_rounded;           // programming
  static const functions    = Icons.functions_rounded;      // maths
  static const language     = Icons.translate_rounded;
  static const group        = Icons.groups_rounded;         // students
  static const teacher      = Icons.co_present_rounded;
  static const rocket       = Icons.rocket_launch_rounded;  // "Get started"
  static const star         = Icons.auto_awesome_rounded;   // premium sparkle
}

// map a course category to a themed icon
IconData eduIconForCategory(String c) {
  final k = c.toLowerCase();
  if (k.contains('math')) return EduIcons.functions;
  if (k.contains('program') || k.contains('code') || k.contains('web')) return EduIcons.code;
  if (k.contains('phys') || k.contains('sci') || k.contains('chem')) return EduIcons.science;
  if (k.contains('lang') || k.contains('english')) return EduIcons.language;
  return EduIcons.school;
}
