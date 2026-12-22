import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/animations/motion.dart';
import '../../../core/security/input_validator.dart';
import '../../../core/theme/app_theme.dart';
import '../../notes/domain/travel_note.dart';
import '../../notes/presentation/notes_controller.dart';

class _NearbyPlaceCategory {
  const _NearbyPlaceCategory({
    required this.label,
    required this.queryPrefix,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  final String label;
  final String queryPrefix;
  final String subtitle;
  final IconData icon;
  final Color color;
}

class _DestinationHighlight {
  const _DestinationHighlight({
    required this.city,
    required this.country,
    required this.tagline,
    required this.coordinates,
    required this.tip,
    required this.colorIndex,
  });

  final String city;
  final String country;
  final String tagline;
  final String coordinates;
  final String tip;
  final int colorIndex;
}

/// Explore & Places Around screen (major upgrade of legacy Maps.java).
///
/// Uses strictly URL-encoded, host- and scheme-allowlisted deep links to
/// Android Google Maps, iOS Apple Maps, and verified HTTPS fallback.
class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final _destinationController = TextEditingController(text: 'Kyoto');
  String _activeCity = 'Kyoto';

  static const List<String> _quickCities = <String>[
    'Kyoto',
    'Goa',
    'Zermatt',
    'Jaipur',
    'Bali',
    'Paris',
  ];

  static const List<_NearbyPlaceCategory> _categories = <_NearbyPlaceCategory>[
    _NearbyPlaceCategory(
      label: 'Hotels Nearby',
      queryPrefix: 'hotels nearby',
      subtitle: 'Stays & boutique inns',
      icon: Icons.hotel_rounded,
      color: Color(0xFF0B6E75),
    ),
    _NearbyPlaceCategory(
      label: 'Restaurants',
      queryPrefix: 'restaurants nearby',
      subtitle: 'Local dining & cafés',
      icon: Icons.restaurant_rounded,
      color: Color(0xFFE86A33),
    ),
    _NearbyPlaceCategory(
      label: 'Tourist Spots',
      queryPrefix: 'tourist attractions nearby',
      subtitle: 'Landmarks & culture',
      icon: Icons.photo_camera_rounded,
      color: Color(0xFFD69422),
    ),
    _NearbyPlaceCategory(
      label: 'Airports & Transit',
      queryPrefix: 'airport and transit nearby',
      subtitle: 'Flights, rail & metro',
      icon: Icons.flight_rounded,
      color: Color(0xFF2B7CD3),
    ),
    _NearbyPlaceCategory(
      label: 'Hospitals',
      queryPrefix: 'hospitals nearby',
      subtitle: '24/7 emergency care',
      icon: Icons.local_hospital_rounded,
      color: Color(0xFFD64545),
    ),
    _NearbyPlaceCategory(
      label: 'Cafés & Coffee',
      queryPrefix: 'coffee shops nearby',
      subtitle: 'Work-friendly cafés',
      icon: Icons.local_cafe_rounded,
      color: Color(0xFF6B5CE7),
    ),
  ];

  static const List<_DestinationHighlight> _highlights = <_DestinationHighlight>[
    _DestinationHighlight(
      city: 'Kyoto',
      country: 'Japan',
      tagline: 'Historic shrines, bamboo forests & matcha alleys',
      coordinates: '35.0116° N, 135.7681° E',
      tip: 'Visit Fushimi Inari before 7 AM and use an ICOCA card for buses and subways.',
      colorIndex: 0,
    ),
    _DestinationHighlight(
      city: 'Goa',
      country: 'India',
      tagline: 'Sunlit beaches, heritage forts & spice plantations',
      coordinates: '15.2993° N, 74.1240° E',
      tip: 'Explore Assagao cafés in the morning and catch sunset from Chapora Fort.',
      colorIndex: 1,
    ),
    _DestinationHighlight(
      city: 'Zermatt',
      country: 'Switzerland',
      tagline: 'Car-free Alpine village beneath the Matterhorn',
      coordinates: '46.0207° N, 7.7491° E',
      tip: 'Take the first Gornergrat railway train on clear mornings for mirror lake views.',
      colorIndex: 5,
    ),
  ];

  @override
  void dispose() {
    _destinationController.dispose();
    super.dispose();
  }

  Future<void> _launchMaps({String? categoryPrefix, String? overrideCity}) async {
    final city = (overrideCity ?? _destinationController.text).trim();
    final effectiveCity = city.isEmpty ? _activeCity : city;

    final Uri primaryUri;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      primaryUri = SafeUriBuilder.buildAppleMapsUri(
        query: effectiveCity,
        categoryPrefix: categoryPrefix,
      );
    } else if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      primaryUri = SafeUriBuilder.buildGeoMapsUri(
        query: effectiveCity,
        categoryPrefix: categoryPrefix,
      );
    } else {
      primaryUri = SafeUriBuilder.buildWebMapsSearchUri(
        query: effectiveCity,
        categoryPrefix: categoryPrefix,
      );
    }

    final fallbackUri = SafeUriBuilder.buildWebMapsSearchUri(
      query: effectiveCity,
      categoryPrefix: categoryPrefix,
    );

    if (!SafeUriBuilder.isSafeLaunchUri(primaryUri) ||
        !SafeUriBuilder.isSafeLaunchUri(fallbackUri)) {
      return;
    }

    var launched = false;
    try {
      if (await canLaunchUrl(primaryUri)) {
        launched = await launchUrl(
          primaryUri,
          mode: LaunchMode.externalApplication,
        );
      }
      if (!launched && await canLaunchUrl(fallbackUri)) {
        launched = await launchUrl(
          fallbackUri,
          mode: LaunchMode.externalApplication,
        );
      }
    } catch (_) {
      launched = false;
    }

    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Prepared safe map search for "${categoryPrefix ?? 'Explore'} in $effectiveCity".',
          ),
        ),
      );
    }
  }

  Future<void> _saveGuideToNotes(_DestinationHighlight guide) async {
    await ref.read(notesControllerProvider.notifier).saveNote(
          title: '${guide.city} Explorer Guide',
          subtitle: guide.tagline,
          city: guide.city,
          body: 'Coordinates: ${guide.coordinates}\n\nInsider Tip: ${guide.tip}',
          category: NoteCategory.tips,
          colorIndex: guide.colorIndex,
        );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved ${guide.city} guide to Travel Notes.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5);
    final bottomClearance = MediaQuery.paddingOf(context).bottom + 116;

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: EdgeInsets.fromLTRB(18, 12, 18, bottomClearance),
      children: <Widget>[
        StaggeredEntrance(
          index: 0,
          child: TopographicHeroBackdrop(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.explore_rounded,
                                size: 14,
                                color: AppColors.amberSand,
                              ),
                              SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  'PLACES AROUND',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Ubuntu',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.8,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Flexible(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.security_rounded,
                              size: 16,
                              color: Colors.white70,
                            ),
                            SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Verified Map Links',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Ubuntu',
                                  fontSize: 11,
                                  color: Colors.white70,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Discover $_activeCity',
                    style: const TextStyle(
                      fontFamily: 'Ubuntu',
                      fontSize: 25,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Search any destination and launch native Google Maps or Apple Maps safely.',
                    style: TextStyle(
                      fontFamily: 'Ubuntu',
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.84),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          key: const Key('explore_city_field'),
                          controller: _destinationController,
                          textInputAction: TextInputAction.search,
                          style: const TextStyle(
                            color: AppColors.lightInk,
                            fontWeight: FontWeight.w600,
                          ),
                          onChanged: (v) {
                            setState(() {
                              if (v.trim().isNotEmpty) {
                                _activeCity = v.trim();
                              }
                            });
                          },
                          onSubmitted: (_) => _launchMaps(),
                          decoration: InputDecoration(
                            hintText: 'Enter destination city...',
                            filled: true,
                            fillColor: Colors.white,
                            prefixIcon: const Icon(
                              Icons.place_rounded,
                              color: AppColors.primaryTeal,
                            ),
                            suffixIcon: _destinationController.text.isNotEmpty
                                ? IconButton(
                                    tooltip: 'Clear destination',
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: AppColors.lightMuted,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        _destinationController.clear();
                                      });
                                    },
                                  )
                                : null,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ScaleBounceTap(
                        semanticLabel: 'Open $_activeCity in Maps',
                        excludeSemantics: true,
                        onTap: () => _launchMaps(),
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: AppColors.sunsetCoral,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Row(
                            children: <Widget>[
                              Icon(Icons.map_rounded, color: Colors.white, size: 19),
                              SizedBox(width: 6),
                              Text(
                                'Map',
                                style: TextStyle(
                                  fontFamily: 'Ubuntu',
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 42,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _quickCities.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (ctx, i) {
              final city = _quickCities[i];
              final selected = _activeCity.toLowerCase() == city.toLowerCase();
              return ChoiceChip(
                label: Text(city),
                selected: selected,
                labelStyle: TextStyle(
                  fontFamily: 'Ubuntu',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.onSurface,
                ),
                onSelected: (_) {
                  setState(() {
                    _activeCity = city;
                    _destinationController.text = city;
                  });
                },
              );
            },
          ),
        ),
        const SizedBox(height: 18),
        Text('Nearby Essentials', style: theme.textTheme.titleMedium),
        const SizedBox(height: 10),
        GridView.builder(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _categories.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent: 112 * textScale,
          ),
          itemBuilder: (ctx, idx) {
            final item = _categories[idx];
            return StaggeredEntrance(
              index: idx + 1,
              child: ScaleBounceTap(
                semanticLabel:
                    'Search ${item.label} in $_activeCity, opens external Maps',
                excludeSemantics: true,
                onTap: () => _launchMaps(categoryPrefix: item.queryPrefix),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: item.color.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(item.icon, color: item.color, size: 20),
                            ),
                            const Spacer(),
                            Icon(
                              Icons.open_in_new_rounded,
                              size: 15,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(
                              item.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 20),
        Text('Curated City Guides', style: theme.textTheme.titleMedium),
        const SizedBox(height: 10),
        ..._highlights.asMap().entries.map((entry) {
          final guide = entry.value;
          final accent = AppColors.noteAccent(guide.colorIndex);
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: StaggeredEntrance(
              index: entry.key + 3,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${guide.city}, ${guide.country}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Ubuntu',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: accent,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              guide.coordinates,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                              style: theme.textTheme.labelSmall,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(guide.tagline, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(guide.tip, style: theme.textTheme.bodySmall),
                      const SizedBox(height: 12),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _launchMaps(overrideCity: guide.city),
                              icon: const Icon(Icons.navigation_outlined, size: 16),
                              label: const Text('Open Maps'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed: () => _saveGuideToNotes(guide),
                              icon: const Icon(Icons.bookmark_add_outlined, size: 16),
                              label: const Text('Save Note'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}
