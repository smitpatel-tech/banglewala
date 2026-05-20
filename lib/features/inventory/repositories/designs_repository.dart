import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../../shared/models/design_model.dart';

// ── Repository ───────────────────────────────────────────────────────────────

final designsRepositoryProvider = Provider<DesignsRepository>((ref) {
  return DesignsRepository(Supabase.instance.client);
});

class DesignsRepository {
  final SupabaseClient _supabase;
  static const String _cacheKey = 'cached_designs';

  DesignsRepository(this._supabase);

  /// Returns designs from SharedPreferences cache (empty list if none).
  Future<List<DesignModel>> getCachedDesigns() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cacheKey);
    if (raw == null) return [];
    final List<dynamic> decoded = jsonDecode(raw);
    return decoded.map((e) => DesignModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Fetches from Supabase, writes to cache, and returns fresh list.
  Future<List<DesignModel>> fetchAndCacheDesigns() async {
    final response = await _supabase
        .from('designs')
        .select()
        .order('created_at', ascending: false);

    final designs = (response as List<dynamic>)
        .map((e) => DesignModel.fromJson(e as Map<String, dynamic>))
        .toList();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _cacheKey,
      jsonEncode(designs.map((d) => d.toJson()).toList()),
    );
    return designs;
  }

  /// Inserts a new design, updates the cache, and returns the created model.
  Future<DesignModel> addDesign(Map<String, dynamic> data) async {
    final response = await _supabase
        .from('designs')
        .insert(data)
        .select()
        .single();

    final newDesign = DesignModel.fromJson(response);

    // Prepend to cache
    final existing = await getCachedDesigns();
    existing.insert(0, newDesign);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _cacheKey,
      jsonEncode(existing.map((d) => d.toJson()).toList()),
    );

    return newDesign;
  }

  /// Uploads a photo to Supabase Storage and returns the public URL.
  Future<String> uploadDesignPhoto(String filePath) async {
    final file = File(filePath);
    final ext = filePath.split('.').last.toLowerCase();
    final mimeExt = ext == 'jpg' ? 'jpeg' : ext;
    final fileName = '${const Uuid().v4()}.$ext';
    const bucket = 'design-photos';

    await _supabase.storage.from(bucket).upload(
      fileName,
      file,
      fileOptions: FileOptions(contentType: 'image/$mimeExt', upsert: false),
    );

    return _supabase.storage.from(bucket).getPublicUrl(fileName);
  }
  /// Checks if a design with the given number already exists.
  Future<bool> checkDesignExists(String designNumber) async {
    final response = await _supabase
        .from('designs')
        .select('id')
        .eq('design_number', designNumber)
        .limit(1);
    return (response as List).isNotEmpty;
  }

  /// Updates an existing design and refreshes the cache.
  Future<DesignModel> updateDesign(String id, Map<String, dynamic> data) async {
    final response = await _supabase
        .from('designs')
        .update(data)
        .eq('id', id)
        .select()
        .single();

    final updated = DesignModel.fromJson(response);

    // Refresh full cache
    final existing = await getCachedDesigns();
    final idx = existing.indexWhere((d) => d.id == id);
    if (idx != -1) {
      existing[idx] = updated;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _cacheKey,
      jsonEncode(existing.map((d) => d.toJson()).toList()),
    );

    return updated;
  }
}


// ── Notifier (Riverpod 3.x) ──────────────────────────────────────────────────

final designsProvider =
    AsyncNotifierProvider<DesignsNotifier, List<DesignModel>>(
  DesignsNotifier.new,
);

class DesignsNotifier extends AsyncNotifier<List<DesignModel>> {
  late final DesignsRepository _repo;

  @override
  Future<List<DesignModel>> build() async {
    _repo = ref.read(designsRepositoryProvider);

    // 1. Serve cache immediately, then hydrate from remote in background.
    final cached = await _repo.getCachedDesigns();

    // Kick off background refresh without blocking the first emission.
    Future.microtask(() async {
      try {
        final fresh = await _repo.fetchAndCacheDesigns();
        state = AsyncData(fresh);
      } catch (_) {
        // Silently ignore if we already have data from cache.
      }
    });

    return cached;
  }

  /// Force a full remote refresh (e.g. pull-to-refresh).
  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _repo.fetchAndCacheDesigns());
  }

  /// Adds a design and prepends it to the current list optimistically.
  Future<void> addDesign(Map<String, dynamic> data) async {
    final newDesign = await _repo.addDesign(data);
    final current = state.value ?? [];
    state = AsyncData([newDesign, ...current]);
  }

  /// Updates an existing design and refreshes state.
  Future<void> updateDesign(String id, Map<String, dynamic> data) async {
    final updated = await _repo.updateDesign(id, data);
    final current = state.value ?? [];
    state = AsyncData(current.map((d) => d.id == id ? updated : d).toList());
  }
}
