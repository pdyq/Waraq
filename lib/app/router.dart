import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../mushaf/widgets/mushaf_screen.dart';
import '../navigation/settings_screen.dart';
import '../navigation/about_screen.dart';
import '../navigation/bookmarks_screen.dart';
import '../navigation/colour_guide_screen.dart';
import '../navigation/content_downloads_screen.dart';
import '../search/search_screen.dart';
import '../audio/downloads_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const MushafScreen(),
      ),
      GoRoute(
        path: '/search',
        builder: (context, state) => const SearchScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/about',
        builder: (context, state) => const AboutScreen(),
      ),
      GoRoute(
        path: '/content-downloads',
        builder: (context, state) => const ContentDownloadsScreen(),
      ),
      GoRoute(
        path: '/bookmarks',
        builder: (context, state) => const BookmarksScreen(),
      ),
      GoRoute(
        path: '/guide',
        builder: (context, state) => const ColourGuideScreen(),
      ),
      GoRoute(
        path: '/downloads',
        builder: (context, state) => const DownloadsScreen(),
      ),
    ],
  );
});
