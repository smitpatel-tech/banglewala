import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/providers/theme_provider.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../providers/business_settings_provider.dart';

class SettingsHomeScreen extends ConsumerWidget {
  const SettingsHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(businessSettingsProvider);
    final profile       = ref.watch(currentProfileProvider);
    final themeMode     = ref.watch(themeProvider);
    final isDark        = Theme.of(context).brightness == Brightness.dark;

    final bgColor      = isDark ? const Color(0xFF121218) : const Color(0xFFF5F5F8);
    final surfaceColor = isDark ? const Color(0xFF1E1E26) : Colors.white;
    final borderColor  = isDark ? const Color(0xFF3A3A48) : AppColors.border;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => context.go('/manufacturing'),
        ),
        title: const Text('Settings'),
        titleTextStyle: AppTextStyles.headlineSmall,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: borderColor),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        children: [
          // ── Business Profile Banner ────────────────────────────────────
          _buildProfileBanner(context, settingsAsync, surfaceColor, borderColor, isDark),

          const SizedBox(height: 20),

          // ── Preferences Section ────────────────────────────────────────
          _SectionLabel(label: 'Preferences'),
          _SettingsTile(
            icon: Icons.dark_mode_rounded,
            iconColor: const Color(0xFF6366F1),
            iconBg: const Color(0xFFEEF2FF),
            title: 'Theme',
            subtitle: _themeModeLabel(themeMode),
            trailing: _ThemeDropdown(themeMode: themeMode),
          ),
          _SettingsTile(
            icon: Icons.language_rounded,
            iconColor: const Color(0xFF10B981),
            iconBg: const Color(0xFFD1FAE5),
            title: 'Language',
            subtitle: profile?.languagePref == 'gu' ? 'ગુજરાતી' : 'English',
            trailing: _LanguageDropdown(currentLang: profile?.languagePref ?? 'en'),
          ),

          const SizedBox(height: 20),

          // ── Account Section ────────────────────────────────────────────
          _SectionLabel(label: 'Account'),
          _SettingsTile(
            icon: Icons.logout_rounded,
            iconColor: AppColors.error,
            iconBg: AppColors.errorLight,
            title: 'Sign Out',
            subtitle: 'Log out of your account',
            onTap: () => _confirmSignOut(context, ref),
            showChevron: false,
          ),
        ],
      ),
    );
  }

  Widget _buildProfileBanner(
    BuildContext context,
    AsyncValue<BusinessSettings> settingsAsync,
    Color surfaceColor,
    Color borderColor,
    bool isDark,
  ) {
    return GestureDetector(
      onTap: () => context.push('/settings/profile'),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: settingsAsync.when(
          loading: () => const _ProfileBannerSkeleton(),
          error: (err, st) => _ProfileBannerContent(
            name: 'Business Profile',
            subtitle: 'Tap to edit',
            logoUrl: null,
          ),
          data: (settings) => _ProfileBannerContent(
            name: settings.businessName.isEmpty
                ? 'Business Profile'
                : settings.businessName,
            subtitle: settings.address ?? 'Tap to add details',
            logoUrl: settings.logoUrl,
          ),
        ),
      ),
    );
  }

  String _themeModeLabel(ThemeMode m) {
    switch (m) {
      case ThemeMode.dark:   return 'Dark';
      case ThemeMode.system: return 'System';
      default:               return 'Light';
    }
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Sign Out'),
        content: const Text('Are you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      ref.read(authProvider.notifier).signOut();
    }
  }
}

// ── Profile Banner Widgets ────────────────────────────────────────────────────

class _ProfileBannerContent extends StatelessWidget {
  final String name;
  final String? subtitle;
  final String? logoUrl;

  const _ProfileBannerContent({
    required this.name,
    required this.subtitle,
    required this.logoUrl,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Avatar
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.primaryContainer,
            border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.25), width: 2),
          ),
          child: ClipOval(
            child: logoUrl != null && logoUrl!.isNotEmpty
                ? CachedNetworkImage(
                    imageUrl: logoUrl!,
                    fit: BoxFit.cover,
                    errorWidget: (ctx, url, err) => _Initials(name),
                  )
                : _Initials(name),
          ),
        ),
        const SizedBox(width: 14),

        // Name & subtitle
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: AppTextStyles.titleMedium
                    .copyWith(fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),

        // Chevron
        const Icon(Icons.chevron_right_rounded,
            color: AppColors.textSecondary, size: 22),
      ],
    );
  }
}

class _ProfileBannerSkeleton extends StatelessWidget {
  const _ProfileBannerSkeleton();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.surfaceVariant,
          ),
        ),
        const SizedBox(width: 14),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
                width: 140, height: 14, color: AppColors.surfaceVariant),
            const SizedBox(height: 6),
            Container(width: 100, height: 10, color: AppColors.surfaceVariant),
          ],
        ),
      ],
    );
  }
}

class _Initials extends StatelessWidget {
  final String name;
  const _Initials(this.name);

  @override
  Widget build(BuildContext context) {
    final initials = name.isNotEmpty
        ? name.trim().split(' ').map((w) => w[0]).take(2).join().toUpperCase()
        : 'B';
    return Center(
      child: Text(
        initials,
        style: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.bold,
          color: AppColors.primary,
        ),
      ),
    );
  }
}

// ── Section Label ─────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 16, 8),
      child: Text(
        label.toUpperCase(),
        style: AppTextStyles.labelSmall.copyWith(
          color: AppColors.textSecondary,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

// ── Settings Tile ─────────────────────────────────────────────────────────────

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showChevron;

  const _SettingsTile({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
    this.showChevron = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? const Color(0xFF1E1E26) : Colors.white;
    final borderColor  = isDark ? const Color(0xFF3A3A48) : AppColors.border;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        onTap: onTap,
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: iconColor, size: 20),
        ),
        title: Text(title,
            style: const TextStyle(
                fontWeight: FontWeight.w600, fontSize: 15)),
        subtitle: Text(subtitle,
            style: const TextStyle(
                color: AppColors.textSecondary, fontSize: 12)),
        trailing: trailing ??
            (showChevron
                ? const Icon(Icons.chevron_right_rounded,
                    color: AppColors.textSecondary)
                : null),
      ),
    );
  }
}

// ── Theme Dropdown ────────────────────────────────────────────────────────────

class _ThemeDropdown extends ConsumerWidget {
  final ThemeMode themeMode;
  const _ThemeDropdown({required this.themeMode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DropdownButton<ThemeMode>(
      value: themeMode,
      underline: const SizedBox(),
      borderRadius: BorderRadius.circular(12),
      items: const [
        DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
        DropdownMenuItem(value: ThemeMode.dark,  child: Text('Dark')),
        DropdownMenuItem(value: ThemeMode.system, child: Text('System')),
      ],
      onChanged: (m) {
        if (m != null) ref.read(themeProvider.notifier).setTheme(m);
      },
    );
  }
}

// ── Language Dropdown ─────────────────────────────────────────────────────────

class _LanguageDropdown extends ConsumerWidget {
  final String currentLang;
  const _LanguageDropdown({required this.currentLang});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DropdownButton<String>(
      value: currentLang,
      underline: const SizedBox(),
      borderRadius: BorderRadius.circular(12),
      items: const [
        DropdownMenuItem(value: 'en', child: Text('English')),
        DropdownMenuItem(value: 'gu', child: Text('ગુજરાતી')),
      ],
      onChanged: (lang) {
        if (lang != null && lang != currentLang) {
          ref.read(authProvider.notifier).toggleLanguage();
        }
      },
    );
  }
}
