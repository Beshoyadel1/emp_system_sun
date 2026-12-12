import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../../core/language/language_cubit/language_cubit.dart';
import '../../../core/theming/colors.dart';

class ChangeLanguageButton extends StatelessWidget {
  const ChangeLanguageButton({super.key, this.iconSize = 25});

  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<LanguageCubit>();
    return IconButton(
      tooltip: cubit.isAllAppLanguageArabic ? 'English' : 'العربية',
      icon: const Icon(Icons.language),
      color: AppColors.darkColor,
      iconSize: iconSize,
      padding: EdgeInsets.zero,
      onPressed: () => cubit.changeAllAppLanguage(
        cubit.isAllAppLanguageArabic ? 2 : 1,
      ),
    );
  }
}
