import 'package:flutter/material.dart';
import 'package:number_pagination/number_pagination.dart';
import '../../../../../../../../core/theming/colors.dart';

class AppPagination extends StatelessWidget {
  final int currentPage;
  final int totalPages;
  final Function(int page) onPageChanged;

  const AppPagination({
    super.key,
    required this.currentPage,
    required this.totalPages,
    required this.onPageChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (totalPages <= 1) return const SizedBox();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const buttonSize = 36.0;
          const controlSpacing = 4.0;
          const sectionSpacing = 4.0;
          const numberSpacing = 3.0;
          // NumberPagination adds 1.5 logical pixels on each side of a number.
          const numberWidth = buttonSize + 3;
          const navigationWidth =
              4 * buttonSize + 2 * controlSpacing + 2 * sectionSpacing;
          final visiblePages =
              ((constraints.maxWidth - navigationWidth + numberSpacing) /
                      (numberWidth + numberSpacing))
                  .clamp(1, 10)
                  .floor();
          return Center(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: navigationWidth +
                    visiblePages * (numberWidth + numberSpacing) -
                    numberSpacing,
                child: Theme(
                  data: Theme.of(context).copyWith(
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: NumberPagination(
                    totalPages: totalPages,
                    currentPage: currentPage,
                    visiblePagesCount: visiblePages,
                    buttonRadius: 25,
                    controlButtonSize: const Size.square(buttonSize),
                    numberButtonSize: const Size.square(buttonSize),
                    navigationButtonSpacing: controlSpacing,
                    sectionSpacing: sectionSpacing,
                    betweenNumberButtonSpacing: numberSpacing,
                    unSelectedButtonColor: AppColors.greyColor,
                    selectedButtonColor: AppColors.orangeColor,
                    selectedNumberColor: AppColors.whiteColor,
                    unSelectedNumberColor: AppColors.whiteColor,
                    onPageChanged: onPageChanged,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
