import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../state/profile_state.dart';
import '../../../theme/colors.dart';
import '../../../theme/typography.dart';
import '../widgets.dart';

class ProfileSection extends ConsumerStatefulWidget {
  const ProfileSection({super.key});
  @override
  ConsumerState<ProfileSection> createState() => _ProfileSectionState();
}

class _ProfileSectionState extends ConsumerState<ProfileSection> {
  late final TextEditingController _c;
  late final TextEditingController _ownerName;
  late final TextEditingController _ownerPhone;
  @override
  void initState() {
    super.initState();
    _c = TextEditingController(text: ref.read(riderNameProvider));
    final owner = ref.read(ownerContactProvider);
    _ownerName = TextEditingController(text: owner.name);
    _ownerPhone = TextEditingController(text: owner.phone);
  }

  @override
  void dispose() {
    _c.dispose();
    _ownerName.dispose();
    _ownerPhone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(riderNameProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Rider Profile'),
        Text(
          'This name is shown in the RITDASH welcome animation on startup.',
          style: DashText.caption(20, color: DashColors.ash),
        ),
        const SizedBox(height: 16),
        Text('Rider Name', style: DashText.value(20)),
        const SizedBox(height: 8),
        Container(
          width: 420,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: DashColors.inkLift,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: DashColors.slate.withValues(alpha: 0.5)),
          ),
          child: TextField(
            key: const ValueKey('rider-name-input'),
            controller: _c,
            style: DashText.value(22),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: 'Enter rider name (e.g. Ritwik)',
              hintStyle: DashText.caption(20, color: DashColors.ash),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            PrimaryButton(
              'Save',
              key: const ValueKey('rider-name-save'),
              onTap: () async {
                final focus = FocusScope.of(context);
                try {
                  await ref.read(riderNameProvider.notifier).setName(_c.text);
                } catch (_) {
                  // Keep the screen alive; the notifier already holds the
                  // entered name in memory.
                }
                if (!mounted) return;
                focus.unfocus();
                setState(() {});
              },
            ),
            const SizedBox(width: 12),
            PrimaryButton(
              'Clear',
              key: const ValueKey('rider-name-clear'),
              onTap: () async {
                final focus = FocusScope.of(context);
                try {
                  await ref.read(riderNameProvider.notifier).clear();
                } catch (_) {}
                _c.clear();
                if (!mounted) return;
                focus.unfocus();
                setState(() {});
              },
            ),
          ],
        ),
        const SizedBox(height: 18),
        const SettingsDivider(),
        const SectionHeader('Owner contact'),
        Text(
          'Shown by CONTACT OWNER on the lock screen.',
          style: DashText.caption(20, color: DashColors.ash),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: 420,
          child: TextField(
            key: const ValueKey('owner-name-input'),
            controller: _ownerName,
            style: DashText.value(22),
            decoration: InputDecoration(
              labelText: 'Owner name',
              labelStyle: DashText.caption(20, color: DashColors.ash),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: 420,
          child: TextField(
            key: const ValueKey('owner-phone-input'),
            controller: _ownerPhone,
            keyboardType: TextInputType.phone,
            style: DashText.value(22),
            decoration: InputDecoration(
              labelText: 'Owner phone number',
              labelStyle: DashText.caption(20, color: DashColors.ash),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        PrimaryButton(
          'Save owner contact',
          key: const ValueKey('owner-contact-save'),
          onTap: () {
            FocusScope.of(context).unfocus();
            ref
                .read(ownerContactProvider.notifier)
                .set(name: _ownerName.text, phone: _ownerPhone.text);
            setState(() {});
          },
        ),
        const SizedBox(height: 18),
        Container(
          width: 520,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: DashColors.inkLift,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: DashColors.slate.withValues(alpha: 0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Preview',
                style: DashText.caption(18, color: DashColors.ash),
              ),
              const SizedBox(height: 8),
              Text(
                saved.trim().isEmpty
                    ? 'Welcome to RITDASH'
                    : 'Welcome, ${saved.trim()}!',
                key: const ValueKey('rider-name-preview'),
                style: DashText.title(28),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
