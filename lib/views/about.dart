import 'dart:async';

import 'package:dio/dio.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/release_identity.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

@immutable
class Contributor {
  final String avatar;
  final String name;
  final String? link;

  const Contributor({required this.avatar, required this.name, this.link});
}

class AboutView extends ConsumerStatefulWidget {
  final Future<DateTime?> Function()? releaseDateLoader;

  const AboutView({super.key, this.releaseDateLoader});

  @override
  ConsumerState<AboutView> createState() => _AboutViewState();
}

class _AboutViewState extends ConsumerState<AboutView> {
  static const _maintainer = Contributor(
    avatar: 'assets/images/avatar/aharon.png',
    name: 'Aharon',
    link: 'https://github.com/initH271',
  );

  static const _contributors = [
    Contributor(avatar: 'assets/images/avatar/june2.jpg', name: 'June2'),
    Contributor(avatar: 'assets/images/avatar/arue.jpg', name: 'Arue'),
  ];

  final _dateToken = CancelToken();
  late final AppReleaseIdentity _identity;
  late final Future<DateTime?> _releaseDate;

  @override
  void initState() {
    super.initState();
    _identity = AppReleaseIdentity.installed(
      globalState.packageInfo.version,
      globalState.packageInfo.buildNumber,
    );
    _releaseDate =
        widget.releaseDateLoader?.call() ??
        request.releaseDates.lookup(_identity.releaseTag, _dateToken);
  }

  @override
  void dispose() {
    _dateToken.cancel('About page closed');
    super.dispose();
  }

  Future<void> _checkUpdate(BuildContext context, WidgetRef ref) async {
    if (ref.read(loadingProvider(LoadingTag.checkUpdate))) return;
    final commonAction = ref.read(commonActionProvider.notifier);
    final result = await globalState.loadingRun(
      () async {
        try {
          return (release: await request.checkForUpdate());
        } catch (error) {
          commonPrint.log('Update check failed: ${compactError(error)}');
          return (release: null);
        }
      },
      title: context.appLocalizations.checkUpdate,
      tag: LoadingTag.checkUpdate,
    );
    if (result == null) return;
    unawaited(
      commonAction.checkUpdateResultHandle(data: result.release, isUser: true),
    );
  }

  Widget _buildLinkItem({
    required Glyph glyph,
    required String title,
    required String url,
    required String label,
  }) {
    return ListItem(
      leading: _GlyphBadge(glyph: glyph),
      title: Text(title),
      subtitle: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: const GlyphIcon(AppGlyphs.openExternal),
      onTap: () {
        dialogs.openUrl(url);
      },
    );
  }

  Widget _buildContributor(Contributor contributor, String subtitle) {
    final link = contributor.link;
    return ListItem(
      leading: Container(
        width: 40,
        height: 40,
        foregroundDecoration: BoxDecoration(
          shape: BoxShape.circle,
          image: DecorationImage(
            image: AssetImage(contributor.avatar),
            fit: BoxFit.cover,
          ),
        ),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: context.colorScheme.primaryContainer,
        ),
      ),
      title: Text(contributor.name),
      subtitle: Text(subtitle),
      onTap: link == null ? null : () => dialogs.openUrl(link),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final isLoading = ref.watch(loadingProvider(LoadingTag.checkUpdate));
    final badgeRowHeight = _GlyphBadge.rowHeightOf(context);
    return Scaffold(
      isLoading: isLoading,
      title: appLocalizations.about,
      body: ListView(
        padding: context.listInsets.page().copyWith(
          top: context.contentTopPadding,
          bottom: 32 + context.bottomInset,
        ),
        children: [
          _AboutHero(
            identity: _identity,
            releaseDate: _releaseDate,
            isCheckingUpdate: isLoading,
            onCheckUpdate: () {
              _checkUpdate(context, ref);
            },
            onEnterDeveloperMode: () {
              ref
                  .read(appSettingProvider.notifier)
                  .update((state) => state.copyWith(developerMode: true));
              dialogs.showBanner(
                appLocalizations.developerModeEnableTip,
                level: BannerLevel.success,
              );
            },
          ),
          const SizedBox(height: 8),
          generateSection(
            title: appLocalizations.update,
            items: [
              ConfigToggleItem(
                leading: const _GlyphBadge(glyph: AppGlyphs.autoCheckUpdate),
                minHeight: badgeRowHeight,
                title: (l) => l.autoCheckUpdate,
                selector: appSettingProvider.select(
                  (state) => state.autoCheckUpdate,
                ),
                onChanged: (ref, value) => ref
                    .read(appSettingProvider.notifier)
                    .update((state) => state.copyWith(autoCheckUpdate: value)),
              ),
            ],
          ),
          generateSection(
            title: appLocalizations.more,
            items: [
              _buildLinkItem(
                glyph: AppGlyphs.code,
                title: '${appLocalizations.project} · GitHub',
                url: 'https://github.com/$repository',
                label: 'GitHub',
              ),
              _buildLinkItem(
                glyph: AppGlyphs.code,
                title: appLocalizations.upstreamProject,
                url: 'https://github.com/chen08209/FlClash',
                label: 'FlClash · chen08209',
              ),
              _buildLinkItem(
                glyph: AppGlyphs.cpu,
                title: appLocalizations.core,
                url: 'https://github.com/chen08209/Clash.Meta/tree/FlClash',
                label: 'github.com/chen08209/Clash.Meta',
              ),
            ],
          ),
          generateSection(
            title: appLocalizations.otherContributors,
            items: [
              _buildContributor(_maintainer, 'GitHub'),
              for (final contributor in _contributors)
                _buildContributor(contributor, appLocalizations.appIconDesign),
            ],
          ),
        ],
      ),
    );
  }
}

class _AboutHero extends StatelessWidget {
  final AppReleaseIdentity identity;
  final Future<DateTime?> releaseDate;
  final bool isCheckingUpdate;
  final VoidCallback onCheckUpdate;
  final VoidCallback onEnterDeveloperMode;

  const _AboutHero({
    required this.identity,
    required this.releaseDate,
    required this.isCheckingUpdate,
    required this.onCheckUpdate,
    required this.onEnterDeveloperMode,
  });

  static const _logoSize = 96.0;
  static const _logoInset = 14.0;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final appLocalizations = context.appLocalizations;
    return Padding(
      padding: context.listInsets.page(top: infoSectionSpacing),
      child: Column(
        children: [
          _DeveloperModeDetector(
            onEnterDeveloperMode: onEnterDeveloperMode,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: context.raisedSurfaceLevel.colorOf(colorScheme),
                shape: AppShape.all(AppCorner.fit(_logoSize)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(_logoInset),
                child: Image.asset(
                  'assets/images/icon.png',
                  width: _logoSize - _logoInset * 2,
                  height: _logoSize - _logoInset * 2,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'FlClash-alpha',
            style: AppTextStyle.title2.of(context, emphasized: true),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _Pill(
                label: identity.displayVersion,
                color: colorScheme.primary,
                foregroundColor: colorScheme.onPrimary,
              ),
              _Pill(
                label: 'GPL-3.0',
                color: context.raisedSurfaceLevel.colorOf(colorScheme),
                foregroundColor: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              appLocalizations.personalForkDescription,
              textAlign: TextAlign.center,
              style: AppTextStyle.subheadline
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant, height: 1.5),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '${appLocalizations.upstreamVersion}: ${identity.upstreamVersion}',
            style: AppTextStyle.caption1.of(context),
          ),
          FutureBuilder<DateTime?>(
            future: releaseDate,
            builder: (context, snapshot) {
              final date = snapshot.data;
              final value = date == null
                  ? appLocalizations.unknown
                  : formatReleaseDate(date);
              return Text(
                '${appLocalizations.releaseDate}: $value',
                style: AppTextStyle.caption1.of(context),
              );
            },
          ),
          const _VersionDetails(),
          const SizedBox(height: 20),
          TonalButton(
            size: TonalButtonSize.bar,
            glyph: AppGlyphs.sync,
            label: appLocalizations.checkUpdate,
            onPressed: isCheckingUpdate ? null : onCheckUpdate,
          ),
        ],
      ),
    );
  }
}

class _VersionDetails extends StatefulWidget {
  const _VersionDetails();

  @override
  State<_VersionDetails> createState() => _VersionDetailsState();
}

class _VersionDetailsState extends State<_VersionDetails> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextButton.icon(
          onPressed: () => setState(() => _expanded = !_expanded),
          icon: GlyphIcon(
            _expanded ? AppGlyphs.chevronUp : AppGlyphs.chevronDown,
          ),
          label: Text(appLocalizations.versionDetails),
        ),
        if (_expanded) ...[
          Text(
            appLocalizations.buildNumber,
            style: AppTextStyle.caption1.of(context),
          ),
          Text(globalState.packageInfo.buildNumber),
        ],
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  final Color color;
  final Color foregroundColor;

  const _Pill({
    required this.label,
    required this.color,
    required this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(color: color, shape: AppShape.full),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Text(
          label,
          style: AppTextStyle.caption1
              .of(context, emphasized: true)
              .copyWith(color: foregroundColor),
        ),
      ),
    );
  }
}

class _GlyphBadge extends StatelessWidget {
  final Glyph glyph;

  const _GlyphBadge({required this.glyph});

  /// A row with a subtitle stands this tall around the badge, so a row
  /// without one takes the height too to keep the same margins.
  static double rowHeightOf(BuildContext context) =>
      MeasureScope.of(context).listTwoLineRowHeight(ListTextScope.of(context));

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: context.raisedSurfaceLevel.colorOf(colorScheme),
        shape: AppShape.md,
      ),
      child: SizedBox.square(
        dimension: 40,
        child: Center(
          child: GlyphIcon(
            glyph,
            size: 20,
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _DeveloperModeDetector extends StatefulWidget {
  final Widget child;
  final VoidCallback onEnterDeveloperMode;

  const _DeveloperModeDetector({
    required this.child,
    required this.onEnterDeveloperMode,
  });

  @override
  State<_DeveloperModeDetector> createState() => _DeveloperModeDetectorState();
}

class _DeveloperModeDetectorState extends State<_DeveloperModeDetector> {
  int _counter = 0;
  Timer? _timer;

  void _handleTap() {
    _counter++;
    if (_counter >= 5) {
      widget.onEnterDeveloperMode();
      _resetCounter();
    } else {
      _timer?.cancel();
      _timer = Timer(const Duration(seconds: 1), _resetCounter);
    }
  }

  void _resetCounter() {
    _counter = 0;
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(onTap: _handleTap, child: widget.child);
  }
}
