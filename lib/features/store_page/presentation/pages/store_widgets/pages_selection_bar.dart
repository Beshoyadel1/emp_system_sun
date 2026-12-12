import 'package:emp_system_sun/features/service_emp_view/presentation/cubit/employee_services_cubit/employee_services_cubit.dart';
import 'package:emp_system_sun/features/service_emp_view/presentation/cubit/employee_services_cubit/employee_services_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/cubit/app_cubit/app_cubit.dart';
import '../../../../../core/cubit/app_cubit/app_states.dart';
import '../../../../../core/setup_git_it.dart';
import '../../../../../core/utilies/map_of_all_app.dart';
import '../../../../../core/theming/assets.dart';
import '../../../../../core/theming/colors.dart';
import 'column_of_pages_widget.dart';

class PagesSelectionBar extends StatefulWidget {
  const PagesSelectionBar({super.key});

  static const double width = 256;

  @override
  State<PagesSelectionBar> createState() => _PagesSelectionBarState();
}

class _PagesSelectionBarState extends State<PagesSelectionBar> {
  final AppCubit _appCubit = getIt<AppCubit>();

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isMobile = size.width <= ValuesOfAllApp.mobileWidth;
    final compact = isMobile || size.height < 600;
    return SizedBox(
      width: PagesSelectionBar.width,
      child: ColoredBox(
        color: AppColors.seaBlueColor,
        child: SafeArea(
          child: BlocBuilder<EmployeeServicesCubit, EmployeeServicesState>(
            bloc: getIt<EmployeeServicesCubit>(),
            builder: (context, serviceState) {
              return BlocBuilder<AppCubit, AppStates>(
                buildWhen: (previous, current) {
                  return current is ChangeSelectedPageIndexState;
                },
                builder: (BuildContext context, AppStates state) {
                  return ListView(
                    padding: const EdgeInsets.all(8),
                    children: [
                      SizedBox(height: compact ? 12 : 92),
                      Center(
                        child: Image.asset(AppImageKeys.sarWhiteLogo,
                            height: compact ? 56 : 80),
                      ),
                      SizedBox(height: compact ? 16 : 60),
                      for (final page in appPages) ...[
                        ColumnOfPagesWidget(
                          pageNode: page,
                          appCubit: _appCubit,
                          isMobile: isMobile,
                        ),
                        if (_appCubit.selectedPageIndex != page.number)
                          const Divider(
                            thickness: 1,
                            color: AppColors.whiteColor,
                          )
                      ],
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
