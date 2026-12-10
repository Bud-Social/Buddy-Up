const int feedPageSize = 20;

const List<String> reactionTypes = [
  'pump',
  'fire',
  'respect',
  'grind',
  'lets_go',
  'haha',
  'too_hard',
];

const List<String> postTypes = [
  'text',
  'photo',
  'short_video',
  'long_video',
  'workout_log',
  'moment',
  'poll',
];

const List<String> feedTabs = ['for_you', 'following', 'videos'];

/// Offline/loading fallback for `GET /lives/categories/` — the server list
/// (value/label/icon/color) replaces these when it loads.
const List<String> liveCategories = [
  'strength',
  'cardio',
  'hiit',
  'yoga',
  'pilates',
  'stretching',
  'nutrition_talk',
  'q&a',
  'challenge',
  'other',
];

const List<String> visibilityOptions = [
  'public',
  'followers',
  'buddies',
  'gym_members',
  'private',
];

const int maxPostBodyLength = 2200;
const int maxCommentBodyLength = 500;
const int maxPollOptions = 10;
const int minPollOptions = 2;
