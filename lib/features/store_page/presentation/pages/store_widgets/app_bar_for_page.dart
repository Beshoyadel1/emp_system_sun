import 'package:emp_system_sun/features/notifications/presentation/pages/notification_bell/notification_bell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/language/language.dart';
import '../../../../../core/cubit/app_cubit/app_cubit.dart';
import '../../../../../core/cubit/app_cubit/app_states.dart';
import '../../../../../core/pages_widgets/general_widgets/change_language_button.dart';
import '../../../../../core/setup_git_it.dart';
import '../../../../../core/theming/colors.dart';
import '../../../../../core/theming/fonts.dart';
import '../../../../../core/theming/text_styles.dart';
import '../../../../../core/utilies/map_of_all_app.dart';

class AppBarForPage extends StatefulWidget {
  final GlobalKey<ScaffoldState> scaffoldKey;

  const AppBarForPage({
    super.key,
    required this.scaffoldKey,
  });

  @override
  State<AppBarForPage> createState() => _AppBarForPageState();
}

class _AppBarForPageState extends State<AppBarForPage> {
  final AppCubit _appCubit = getIt<AppCubit>();

  bool? _previousIsMobile;

  String _getPageTitle() {
    final selectedIndex = _appCubit.selectedPageIndex;

    // Search main pages
    final page = appPages.where((e) => e.number == selectedIndex).firstOrNull;

    if (page != null) {
      return page.name;
    }

    // Search children pages
    for (final parent in appPages) {
      final child =
          parent.children.where((e) => e.number == selectedIndex).firstOrNull;

      if (child != null) {
        return child.name;
      }
    }

    return 'Page Not Found';
  }

  void _handleResponsiveMenu(bool isMobile) {
    if (_previousIsMobile == null) {
      _previousIsMobile = isMobile;
      return;
    }

    final wasMobile = _previousIsMobile!;

    // Mobile -> Desktop
    if (wasMobile && !isMobile) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        // Close mobile drawer
        if (widget.scaffoldKey.currentState?.isDrawerOpen ?? false) {
          widget.scaffoldKey.currentState?.closeDrawer();
        }

        // Show desktop menu
        _appCubit.showMenu();
      });
    }

    _previousIsMobile = isMobile;
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;

    final isMobile = width <= ValuesOfAllApp.mobileWidth;

    _handleResponsiveMenu(isMobile);

    return BlocBuilder<AppCubit, AppStates>(
      bloc: _appCubit,
      buildWhen: (previous, current) {
        return current is ChangeSelectedPageIndexState ||
            current is HideMenuState ||
            current is DropDownState;
      },
      builder: (context, state) {
        final title = _getPageTitle();
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.whiteColor,
            border: Border(
              bottom: BorderSide(
                color: AppColors.scaffoldColor,
                width: 2,
              ),
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 420;
                final actionWidth = (constraints.maxWidth / 4)
                    .clamp(0.0, compact ? 44.0 : 48.0);
                return ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: compact ? 0 : 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: actionWidth,
                          child: IconButton(
                            tooltip: MaterialLocalizations.of(context)
                                .openAppDrawerTooltip,
                            icon: Icon(isMobile
                                ? Icons.menu_outlined
                                : _appCubit.isMenuOpen
                                    ? Icons.menu_outlined
                                    : Icons.menu_open),
                            color: AppColors.darkColor,
                            iconSize: compact ? 22 : 25,
                            padding: EdgeInsets.zero,
                            onPressed: () {
                              if (isMobile) {
                                widget.scaffoldKey.currentState?.openDrawer();
                                return;
                              }

                              _appCubit.toggleMenu();
                            },
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: compact ? 4 : 10),
                            child: Tooltip(
                              message:
                                  AppLocalizations.of(context).translate(title),
                              excludeFromSemantics: true,
                              child: TextInAppWidget(
                                text: title,
                                textSize: (constraints.maxWidth / 24)
                                    .clamp(16.0, 20.0),
                                maxLines: 1,
                                isEllipsisTextOverflow: true,
                                textColor: AppColors.darkColor,
                                fontWeightIndex:
                                    FontSelectionData.mediumFontFamily,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                            width: actionWidth,
                            child: const NotificationBell()),
                        if (!compact) const SizedBox(width: 4),
                        SizedBox(
                          width: actionWidth,
                          child:
                              ChangeLanguageButton(iconSize: compact ? 22 : 25),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
