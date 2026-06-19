import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/supabase_constants.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/utils/error_formatter.dart';
import '../../../shared/models/business_info.dart';

// ── Model ─────────────────────────────────────────────────────────────────────

class BusinessSettings {
  final String? id;
  final String businessName;
  final String? address;
  final String? city;
  final String? state;
  final String? pincode;
  final String? phone;
  final String? email;
  final String? gstin;
  final String? logoUrl;
  final String? bankName;
  final String? bankBranch;
  final String? accountNumber;
  final String? ifscCode;

  const BusinessSettings({
    this.id,
    required this.businessName,
    this.address,
    this.city,
    this.state,
    this.pincode,
    this.phone,
    this.email,
    this.gstin,
    this.logoUrl,
    this.bankName,
    this.bankBranch,
    this.accountNumber,
    this.ifscCode,
  });

  factory BusinessSettings.fromMap(Map<String, dynamic> map) {
    return BusinessSettings(
      id:            map['id'] as String?,
      businessName:  (map['business_name'] as String?) ?? '',
      address:       map['address'] as String?,
      city:          map['city'] as String?,
      state:         map['state'] as String?,
      pincode:       map['pincode'] as String?,
      phone:         map['phone'] as String?,
      email:         map['email'] as String?,
      gstin:         map['gstin'] as String?,
      logoUrl:       map['logo_url'] as String?,
      bankName:      map['bank_name'] as String?,
      bankBranch:    map['bank_branch'] as String?,
      accountNumber: map['account_number'] as String?,
      ifscCode:      map['ifsc_code'] as String?,
    );
  }

  BusinessSettings copyWith({
    String? businessName,
    String? address,
    String? city,
    String? state,
    String? pincode,
    String? phone,
    String? email,
    String? gstin,
    String? logoUrl,
    String? bankName,
    String? bankBranch,
    String? accountNumber,
    String? ifscCode,
  }) {
    return BusinessSettings(
      id:            id,
      businessName:  businessName ?? this.businessName,
      address:       address ?? this.address,
      city:          city ?? this.city,
      state:         state ?? this.state,
      pincode:       pincode ?? this.pincode,
      phone:         phone ?? this.phone,
      email:         email ?? this.email,
      gstin:         gstin ?? this.gstin,
      logoUrl:       logoUrl ?? this.logoUrl,
      bankName:      bankName ?? this.bankName,
      bankBranch:    bankBranch ?? this.bankBranch,
      accountNumber: accountNumber ?? this.accountNumber,
      ifscCode:      ifscCode ?? this.ifscCode,
    );
  }

  Map<String, dynamic> toMap() => {
        'business_name':  businessName,
        'address':        address,
        'city':           city,
        'state':          state,
        'pincode':        pincode,
        'phone':          phone,
        'email':          email,
        'gstin':          gstin,
        'logo_url':       logoUrl,
        'bank_name':      bankName,
        'bank_branch':    bankBranch,
        'account_number': accountNumber,
        'ifsc_code':      ifscCode,
        'updated_at':     DateTime.now().toIso8601String(),
      };

  static const empty = BusinessSettings(businessName: '');
}

// ── Save State ────────────────────────────────────────────────────────────────

sealed class SaveState {
  const SaveState();
}

class SaveIdle extends SaveState {
  const SaveIdle();
}

class SaveLoading extends SaveState {
  const SaveLoading();
}

class SaveSuccess extends SaveState {
  const SaveSuccess();
}

class SaveError extends SaveState {
  final String message;
  const SaveError(this.message);
}

// ── Notifier ─────────────────────────────────────────────────────────────────

class BusinessSettingsNotifier
    extends Notifier<AsyncValue<BusinessSettings>> {
  @override
  AsyncValue<BusinessSettings> build() {
    _fetch();
    return const AsyncValue.loading();
  }

  Future<void> _fetch() async {
    try {
      final data = await SupabaseService.client
          .from(SupabaseConstants.businessSettingsTable)
          .select()
          .limit(1)
          .maybeSingle();

      if (data == null) {
        state = const AsyncValue.data(BusinessSettings.empty);
      } else {
        state = AsyncValue.data(BusinessSettings.fromMap(data));
      }
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> refresh() => _fetch();

  /// Pick a logo image and upload it to Supabase Storage.
  /// Returns the public URL on success, null on cancel/failure.
  Future<String?> pickAndUploadLogo() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (file == null) return null;

    final croppedFile = await ImageCropper().cropImage(
      sourcePath: file.path,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Crop Logo',
          toolbarColor: const Color(0xFF1E3A5F),
          toolbarWidgetColor: Colors.white,
          initAspectRatio: CropAspectRatioPreset.square,
          lockAspectRatio: true,
          hideBottomControls: true,
          cropStyle: CropStyle.circle,
          aspectRatioPresets: [CropAspectRatioPreset.square],
        ),
        IOSUiSettings(
          title: 'Crop Logo',
          aspectRatioLockEnabled: true,
          resetAspectRatioEnabled: false,
          cropStyle: CropStyle.circle,
          aspectRatioPresets: [CropAspectRatioPreset.square],
        ),
      ],
    );

    if (croppedFile == null) return null;

    final bytes = await croppedFile.readAsBytes();
    final ext = croppedFile.path.split('.').last.toLowerCase();
    final fileName = 'logo_${DateTime.now().millisecondsSinceEpoch}.$ext';

    await SupabaseService.client.storage
        .from(SupabaseConstants.businessLogosBucket)
        .uploadBinary(fileName, bytes,
            fileOptions: FileOptions(contentType: 'image/$ext', upsert: true));

    final url = SupabaseService.client.storage
        .from(SupabaseConstants.businessLogosBucket)
        .getPublicUrl(fileName);

    // Optimistically update state with new logo URL
    final current = state.value ?? BusinessSettings.empty;
    state = AsyncValue.data(current.copyWith(logoUrl: url));

    return url;
  }

  /// Save/upsert business settings to Supabase.
  Future<SaveState> save(BusinessSettings settings) async {
    try {
      final current = state.value;
      if (current?.id != null) {
        // Update existing row
        await SupabaseService.client
            .from(SupabaseConstants.businessSettingsTable)
            .update(settings.toMap())
            .eq('id', current!.id!);
      } else {
        // Insert first row
        await SupabaseService.client
            .from(SupabaseConstants.businessSettingsTable)
            .insert(settings.toMap());
      }
      await _fetch();
      return const SaveSuccess();
    } catch (e) {
      return SaveError(formatNetworkError(e));
    }
  }
}

final businessSettingsProvider = NotifierProvider<
    BusinessSettingsNotifier, AsyncValue<BusinessSettings>>(
  BusinessSettingsNotifier.new,
);

// ── Convenience: BusinessInfo derived from BusinessSettings ───────────────────

/// Converts the current [BusinessSettings] into a [BusinessInfo] used
/// by PDF generators and karigar hisab statements.
final businessInfoProvider = Provider<BusinessInfo>((ref) {
  final settings = ref.watch(businessSettingsProvider).value;
  if (settings == null) return const BusinessInfo(name: 'My Business');
  return BusinessInfo(
    businessName:  settings.businessName.isEmpty ? 'My Business' : settings.businessName,
    gstin:         settings.gstin,
    phone:         settings.phone,
    logoUrl:       settings.logoUrl,
    address:       settings.address,
    city:          settings.city,
    state:         settings.state,
    pincode:       settings.pincode,
    bankName:      settings.bankName,
    bankBranch:    settings.bankBranch,
    accountNumber: settings.accountNumber,
    ifscCode:      settings.ifscCode,
  );
});
