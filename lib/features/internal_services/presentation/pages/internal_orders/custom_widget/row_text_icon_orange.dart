import 'package:flutter/material.dart';
import '../../../../../../core/theming/colors.dart';
import '../../../../../../core/theming/fonts.dart';
import '../../../../../../core/theming/text_styles.dart';

class RowTextIconOrange extends StatelessWidget {
  final String text, imagePath;
  final bool isMap;
  final double? textSize;
  final Color? textColor;

  const RowTextIconOrange(
      {super.key,
      required this.text,
      required this.imagePath,
      this.isMap = false,
      this.textSize,
      this.textColor});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: isMap
          ? [
              Image.asset(
                imagePath,
                height: 23,
              ),
              InkWell(
                onTap: () {
                  // Navigator.of(context).push(
                  //   NavigateToPageWidget(
                  //       MapBackgroundInServiceRequest()
                  //   ),
                  // );
                },
                child: TextInAppWidget(
                  text: text,
                  textSize: textSize ?? 9,
                  fontWeightIndex: FontSelectionData.regularFontFamily,
                  textColor: textColor ?? AppColors.orangeColor,
                  decorationText: TextDecoration.underline,
                  decorationTextColor: AppColors.orangeColor,
                ),
              ),
            ]
          : [
              Flexible(
                  child: TextInAppWidget(
                text: text,
                textSize: textSize ?? 12,
                maxLines: 1,
                isEllipsisTextOverflow: true,
                fontWeightIndex: FontSelectionData.mediumFontFamily,
                textColor: textColor ?? AppColors.darkColor,
              )),
              Image.asset(imagePath, width: 16, height: 16),
            ],
    );
  }
}
