import 'package:material_ui/material_ui.dart';

import '../../../state/qr_card.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../constants.dart';
import '../../../state/crash_recovery.dart';
import '../../../state/passcode_gate.dart';
import '../../../state/settings_state.dart';
import '../../../theme/colors.dart';
import '../../../theme/typography.dart';
import '../widgets.dart';
import '../../../ritdash/rit_glass.dart';

class AboutSection extends ConsumerStatefulWidget {
  static const authorUrl = 'https://github.com/RitwikDhawan';
  static const repoUrl = 'https://github.com/abhijithvijayan/opendash';
  const AboutSection({super.key});
  @override
  ConsumerState<AboutSection> createState() => _AboutSectionState();
}

class _AboutSectionState extends ConsumerState<AboutSection> {
  int _taps = 0;
  DateTime? _lastTap;
  void _titleTap() {
    final now = DateTime.now();
    if (_lastTap != null &&
        now.difference(_lastTap!) > const Duration(milliseconds: 600))
      _taps = 0;
    _lastTap = now;
    _taps++;
    if (_taps >= 3) {
      _taps = 0;
      ref
          .read(passcodeGateProvider.notifier)
          .request(
            purpose: 'Enter passcode for service mode',
            onSuccess: ref.read(serviceModeOpenProvider.notifier).open,
          );
    }
  }

  Widget _qrBlock({
    required String keyName,
    required String title,
    required String asset,
    required String url,
    required String shown,
  }) {
    return Column(
      children: [
        Text(
          title,
          key: ValueKey('about-$keyName-title'),
          style: DashText.value(20),
        ),
        const SizedBox(height: 10),
        GestureDetector(
          key: ValueKey('about-$keyName-qr'),
          behavior: HitTestBehavior.opaque,
          onTap: () => ref
              .read(qrCardProvider.notifier)
              .show(
                QrCard(
                  id: keyName,
                  title: title,
                  caption: 'Scan with your phone camera.',
                  url: url,
                  shown: shown,
                ),
                from: 'about',
              ),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Image.asset(
              asset,
              width: 150,
              height: 150,
              fit: BoxFit.contain,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Scan with phone camera',
          style: DashText.caption(16, color: DashColors.ash),
        ),
      ],
    );
  }

  Widget _creditsPage(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    insetPadding: const EdgeInsets.all(32),
    child: RitGlass(
      width: 820,
      padding: const EdgeInsets.all(28),
      radius: 28,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const RitLogo(size: 48, showWord: true, showTagline: true),
            const SizedBox(height: 18),
            Text('Credits & attribution', style: DashText.title(32)),
            const SizedBox(height: 14),
            Text('RITDASH HMI', style: DashText.value(24, color: RitColors.pink)),
            const SizedBox(height: 6),
            Text('Designed and developed by Ritwik Dhawan.', style: DashText.caption(20)),
            Text('Brand: RITDASH · Version: $appVersionLabel', style: DashText.caption(19, color: DashColors.ash)),
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: kRitGlassGradient,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: RitColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('OpenDash ? original open-source foundation', style: DashText.value(21, color: RitColors.bone)),
                  const SizedBox(height: 8),
                  Text(
                    'Built on OpenDash. Original open-source foundation and development by the OpenDash contributors. '
                    'RITDASH HMI keeps supported OpenDash scooter functionality and preserves OpenDash attribution. '
                    'OpenDash is distributed under GPL-3.0-or-later; the full licence and third-party notices are available under Licences.',
                    style: DashText.caption(19, color: RitColors.ash),
                  ),
                  const SizedBox(height: 10),
                  Text('OpenDash source: ${AboutSection.repoUrl}', style: DashText.caption(18, color: RitColors.pink)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text('No separate RITDASH software licence is claimed', style: DashText.value(20)),
            const SizedBox(height: 6),
            Text(
              'RITDASH-specific branding, logo, redesigned interface, offline themes and RITDASH-specific features are part of the RITDASH project by Ritwik Dhawan. '
              'Original OpenDash code, theme layouts derived from upstream open-source work, and third-party components remain under their respective licences and retain required attribution. '
              'Nothing here replaces or overrides the OpenDash or third-party licences.',
              style: DashText.caption(18, color: DashColors.ash),
            ),
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerRight,
              child: PrimaryButton('Close', onTap: () => Navigator.of(context).pop()),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            const RitLogo(size: 118, showWord: false),
            const SizedBox(height: 14),
            GestureDetector(
              key: const ValueKey('about-title'),
              behavior: HitTestBehavior.opaque,
              onTap: _titleTap,
              child: Text(appName, style: DashText.title(34)),
            ),
            const SizedBox(height: 6),
            Text(
              appVersionLabel,
              key: const ValueKey('about-version'),
              style: DashText.caption(22, color: RitColors.pink),
            ),
            const SizedBox(height: 10),
            Text(
              'Developer: Ritwik Dhawan',
              key: const ValueKey('about-developer'),
              style: DashText.caption(20, color: RitColors.bone),
            ),
            const SizedBox(height: 3),
            Text('Developed by Ritwik.', style: DashText.caption(20, color: RitColors.ash)),
            const SizedBox(height: 3),
            Text('Brand: $appBrand', style: DashText.caption(20, color: RitColors.ash)),
            const SizedBox(height: 14),
            PrimaryButton(
              'Credits',
              key: const ValueKey('about-credits'),
              icon: const Icon(Icons.favorite_rounded, color: RitColors.pink, size: 20),
              onTap: () => showDialog<void>(
                context: context,
                builder: (context) => _creditsPage(context),
              ),
            ),
            const SizedBox(height: 20),
            RitGlass(
              width: 680,
              radius: 22,
              padding: const EdgeInsets.all(20),
              child: Text(
                'RITDASH HMI is a lightweight, glass-styled electric scooter HMI redesigned for a modern riding experience. '
                'It keeps supported OpenDash scooter functionality while delivering a new RITDASH identity, offline themes, RIT Player and Document Vault.',
                style: DashText.caption(20, color: RitColors.bone),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 40,
              runSpacing: 24,
              alignment: WrapAlignment.center,
              children: [
                _qrBlock(
                  keyName: 'telegram',
                  title: 'Join RITDASH Community',
                  asset: 'assets/logo/ritdash_telegram_qr.png',
                  url: telegramUrl,
                  shown: 't.me/+iMRSQNriWHYzOWE9',
                ),
                _qrBlock(
                  keyName: 'instagram',
                  title: 'Follow RITDASH on Instagram',
                  asset: 'assets/logo/ritdash_instagram_qr.png',
                  url: instagramUrl,
                  shown: 'instagram.com/ritdash.app',
                ),
              ],
            ),
            const SizedBox(height: 26),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                PrimaryButton(
                  'Credits',
                  key: const ValueKey('about-credits-bottom'),
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (context) => _creditsPage(context),
                  ),
                ),
                PrimaryButton(
                  'Licences',
                  key: const ValueKey('about-licenses'),
                  onTap: ref.read(licensesScreenOpenProvider.notifier).open,
                ),
              ],
            ),
            const SizedBox(height: 14),
            GestureDetector(
              key: const ValueKey('about-report-bug'),
              behavior: HitTestBehavior.opaque,
              onTap: () => ref.read(qrCardProvider.notifier).companionApp(from: 'about'),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                child: Text('RITDASH support & community', style: DashText.value(20, color: RitColors.pink)),
              ),
            ),
            const SizedBox(height: 22),
            // OpenDash credit kept in a small section at the end of About.
            Container(
              key: const ValueKey('about-opendash-credit'),
              width: 700,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0x33160D22),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0x55C084FC)),
              ),
              child: Column(
                children: [
                  Text(
                    'OPEN SOURCE CREDIT',
                    style: DashText.caption(15, color: RitColors.pink).copyWith(letterSpacing: 1.8, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Built on OpenDash ? Original open-source foundation and development by the OpenDash contributors.',
                    style: DashText.caption(18, color: DashColors.ash),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    AboutSection.repoUrl,
                    style: DashText.caption(16, color: RitColors.ash),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: 700,
              child: Text(
                'Original OpenDash code and third-party components remain under their respective licences and retain required attribution. '
                'RITDASH does not claim a separate software licence over OpenDash or third-party work.',
                key: const ValueKey('about-license'),
                style: DashText.caption(16, color: DashColors.ash),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Open-source project. Source code intended to remain publicly available.',
              style: DashText.caption(16, color: DashColors.ash),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
