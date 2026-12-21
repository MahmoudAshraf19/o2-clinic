import 'package:flutter/material.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../../common/widgets/common_text_field.dart';
import '../../../../core/theme/app_colors.dart';

class SearchBarWidget extends StatelessWidget {
  const SearchBarWidget({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);

    return CommonTextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        hint: AppLocalizations.of(context)!.searchDoctorSpecialty,
        type: CommonTextFieldType.search,
        prefixIcon: Icons.search_rounded,
        suffixWidget: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) {
            final hasText = value.text.isNotEmpty;

            return AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (child, anim) =>
                  ScaleTransition(scale: anim, child: child),
              child: InkWell(
                key: ValueKey(hasText),
                borderRadius: BorderRadius.circular(12),
                onTap: hasText
                    ? () {
                        controller.clear();
                        onChanged('');
                        FocusScope.of(context).unfocus();
                      }
                    : null,
                child: Container(
                  margin: const EdgeInsets.all(8),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    hasText ? Icons.close_rounded : Icons.tune_rounded,
                    color: accent,
                    size: 20,
                  ),
                ),
              ),
            );
          },
        ),
      );
  }
}