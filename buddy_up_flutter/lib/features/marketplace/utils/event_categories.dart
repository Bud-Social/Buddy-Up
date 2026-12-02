import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class EventCategory {
  final String key;
  final String label;
  final String section;
  final IconData icon;

  const EventCategory({
    required this.key,
    required this.label,
    required this.section,
    required this.icon,
  });
}

const List<EventCategory> kEventCategories = [
  // Fitness & Gym
  EventCategory(
    key: 'fitness',
    label: 'Fitness',
    section: 'Fitness & Gym',
    icon: LucideIcons.dumbbell,
  ),
  EventCategory(
    key: 'weightlifting',
    label: 'Weightlifting',
    section: 'Fitness & Gym',
    icon: LucideIcons.dumbbell,
  ),
  EventCategory(
    key: 'hiit',
    label: 'HIIT',
    section: 'Fitness & Gym',
    icon: LucideIcons.bolt,
  ),
  EventCategory(
    key: 'crossfit',
    label: 'CrossFit',
    section: 'Fitness & Gym',
    icon: LucideIcons.activity,
  ),
  EventCategory(
    key: 'calisthenics',
    label: 'Calisthenics',
    section: 'Fitness & Gym',
    icon: LucideIcons.accessibility,
  ),
  EventCategory(
    key: 'bodybuilding',
    label: 'Bodybuilding',
    section: 'Fitness & Gym',
    icon: LucideIcons.dumbbell,
  ),

  // Outdoor & Cardio
  EventCategory(
    key: 'running',
    label: 'Running',
    section: 'Outdoor & Cardio',
    icon: LucideIcons.footprints,
  ),
  EventCategory(
    key: 'cycling',
    label: 'Cycling',
    section: 'Outdoor & Cardio',
    icon: LucideIcons.bike,
  ),
  EventCategory(
    key: 'hiking',
    label: 'Hiking',
    section: 'Outdoor & Cardio',
    icon: LucideIcons.navigation,
  ),
  EventCategory(
    key: 'climbing',
    label: 'Climbing',
    section: 'Outdoor & Cardio',
    icon: LucideIcons.mountain,
  ),
  EventCategory(
    key: 'water_sports',
    label: 'Water Sports',
    section: 'Outdoor & Cardio',
    icon: LucideIcons.waves,
  ),
  EventCategory(
    key: 'swimming',
    label: 'Swimming',
    section: 'Outdoor & Cardio',
    icon: LucideIcons.waves,
  ),
  EventCategory(
    key: 'outdoor',
    label: 'Outdoor Adventure',
    section: 'Outdoor & Cardio',
    icon: LucideIcons.map,
  ),

  // Mind & Body
  EventCategory(
    key: 'yoga',
    label: 'Yoga',
    section: 'Mind & Body',
    icon: LucideIcons.accessibility,
  ),
  EventCategory(
    key: 'pilates',
    label: 'Pilates',
    section: 'Mind & Body',
    icon: LucideIcons.activity,
  ),
  EventCategory(
    key: 'meditation',
    label: 'Meditation',
    section: 'Mind & Body',
    icon: LucideIcons.bedDouble,
  ),
  EventCategory(
    key: 'wellness',
    label: 'Wellness & Recovery',
    section: 'Mind & Body',
    icon: LucideIcons.heart,
  ),
  EventCategory(
    key: 'mental_health',
    label: 'Mental Health',
    section: 'Mind & Body',
    icon: LucideIcons.brain,
  ),

  // Competitions & Sports
  EventCategory(
    key: 'competition',
    label: 'Competition',
    section: 'Sports & Competition',
    icon: LucideIcons.trophy,
  ),
  EventCategory(
    key: 'tournament',
    label: 'Tournament',
    section: 'Sports & Competition',
    icon: LucideIcons.trophy,
  ),
  EventCategory(
    key: 'race',
    label: 'Race & Marathon',
    section: 'Sports & Competition',
    icon: LucideIcons.flag,
  ),
  EventCategory(
    key: 'boxing',
    label: 'Boxing & MMA',
    section: 'Sports & Competition',
    icon: LucideIcons.activity,
  ),
  EventCategory(
    key: 'football',
    label: 'Football / Soccer',
    section: 'Sports & Competition',
    icon: LucideIcons.activity,
  ),
  EventCategory(
    key: 'basketball',
    label: 'Basketball',
    section: 'Sports & Competition',
    icon: LucideIcons.activity,
  ),

  // Social & Learning
  EventCategory(
    key: 'social',
    label: 'Social Meetup',
    section: 'Social & Workshops',
    icon: LucideIcons.users,
  ),
  EventCategory(
    key: 'networking',
    label: 'Networking',
    section: 'Social & Workshops',
    icon: LucideIcons.handshake,
  ),
  EventCategory(
    key: 'nutrition',
    label: 'Nutrition & Cooking',
    section: 'Social & Workshops',
    icon: LucideIcons.utensils,
  ),
  EventCategory(
    key: 'workshop',
    label: 'Workshop & Clinic',
    section: 'Social & Workshops',
    icon: LucideIcons.graduationCap,
  ),
  EventCategory(
    key: 'seminar',
    label: 'Seminar',
    section: 'Social & Workshops',
    icon: LucideIcons.mic,
  ),
  EventCategory(
    key: 'party',
    label: 'Fitness Party / Rave',
    section: 'Social & Workshops',
    icon: LucideIcons.partyPopper,
  ),
  EventCategory(
    key: 'other',
    label: 'Other',
    section: 'Other',
    icon: LucideIcons.ellipsis,
  ),
];
