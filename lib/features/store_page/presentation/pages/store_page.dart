import 'package:emp_system_sun/core/language/language_constant.dart';
import 'package:emp_system_sun/core/theming/text_styles.dart';
import 'package:emp_system_sun/features/petrol/attendant_fill_cubit.dart';
import 'package:emp_system_sun/features/petrol/attendant_fill_page.dart';
import 'package:emp_system_sun/features/petrol/core/petrol_api.dart';
import 'package:emp_system_sun/features/service_emp_view/presentation/cubit/employee_services_cubit/employee_services_cubit.dart';
import 'package:emp_system_sun/features/service_emp_view/presentation/cubit/employee_services_cubit/employee_services_state.dart';
import 'package:emp_system_sun/features/store_page/presentation/pages/store_widgets/app_bar_for_page.dart';
import 'package:emp_system_sun/features/store_page/presentation/pages/store_widgets/dialog_for_back.dart';
import 'package:emp_system_sun/features/store_page/presentation/pages/store_widgets/page_name_function.dart';
import 'package:emp_system_sun/features/store_page/presentation/pages/store_widgets/pages_selection_bar.dart';
import 'package:emp_system_sun/features/store_page/presentation/pages/store_widgets/selected_screen_widget.dart';

import 'package:flutter/material.dart';
import 'dart:async';
import 'package:emp_system_sun/features/technical_support/presentation/bloc/employee_chat_cubit/employee_chat_cubit.dart';
import 'package:emp_system_sun/features/notifications/presentation/bloc/notification_cubit/notification_cubit.dart';
import 'package:emp_system_sun/core/services/fcm_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../../core/setup_git_it.dart';
import '../../../../../../core/cubit/app_cubit/app_cubit.dart';
import '../../../../../../core/cubit/app_cubit/app_states.dart';
import '../../../../../../core/utilies/map_of_all_app.dart';
import '../../../../../../core/theming/colors.dart';

class StorePage extends StatefulWidget {
  const StorePage({
    super.key,
  });

  @override
  State<StorePage> createState() => _StorePageState();
}

class _StorePageState extends State<StorePage> {
  final GlobalKey<ScaffoldState> _scaffoldKeyDrawer =
      GlobalKey<ScaffoldState>();

  final AppCubit _appCubit = getIt<AppCubit>();

  final EmployeeServicesCubit _employeeServicesCubit =
      getIt<EmployeeServicesCubit>();

  bool _isLoadingPages = true;
  bool _contentHandlesBack = false;
  int? _contentBackPageIndex;
  int? _contentBackOpenedPageIndex;
  AttendantFillCubit? _fuelFill;
  late final AppLifecycleListener _lifecycle;

  Widget _fuelFillPage(int employeeId) {
    if (_fuelFill?.employeeId != employeeId) {
      _disposeFuelFill();
      _fuelFill = AttendantFillCubit(api: PetrolApi(), employeeId: employeeId);
    }
    return AttendantFillPage(
      key: ValueKey('fill-$employeeId'),
      employeeId: employeeId,
      sessionCubit: _fuelFill,
    );
  }

  void _disposeFuelFill() {
    final cubit = _fuelFill;
    _fuelFill = null;
    if (cubit != null) unawaited(cubit.close());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _disposeFuelFill();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () {
      if (!_isLoadingPages &&
          _employeeServicesCubit.state is! EmployeeServicesLoading) {
        unawaited(_employeeServicesCubit.getEmployeeServices(
            refreshPermissions: true));
      }
    });
    unawaited(getIt<EmployeeChatCubit>().ensureLoaded());
    unawaited(context.read<NotificationCubit>().ensureLoaded());

    _initialize();
  }

  Future<void> _initialize() async {
    await _employeeServicesCubit.getEmployeeServices();

    if (!mounted) return;

    await _initializePages();
  }

  Future<void> _initializePages() async {
    if (!mounted) return;

    await getPages(context, fuelFillPage: _fuelFillPage);

    if (!mounted) return;

    if (appPages.isEmpty) {
      setState(() {
        _isLoadingPages = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) FcmService.instance.markUiReady();
      });
      return;
    }

    // ----------------------------------------------------------
    // FIND DASHBOARD
    // ----------------------------------------------------------

    final dashboardPages = appPages.where(
      (page) => page.number == PagesOfAllApp.dashboardPageNumber,
    );

    final selectedPage =
        dashboardPages.isNotEmpty ? dashboardPages.first : appPages.first;

    // ----------------------------------------------------------
    // SET SELECTED PAGE
    // ----------------------------------------------------------

    _appCubit.navigateToPage(selectedPage.number);

    if (!mounted) return;

    setState(() {
      _isLoadingPages = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) FcmService.instance.markUiReady();
    });
  }

  Future<void> _refreshPages() async {
    if (!mounted) return;

    await getPages(context, fuelFillPage: _fuelFillPage);

    if (!mounted) return;

    if (findPageByNumber(PagesOfAllApp.fuelFillPageNumber, appPages) == null) {
      _disposeFuelFill();
    }
    _appCubit.openedPages.removeWhere(
      (page) => findPageByNumber(page.number, appPages)?.page == null,
    );
    if (findPageByNumber(_appCubit.selectedPageIndex, appPages)?.page == null &&
        appPages.isNotEmpty) {
      _appCubit.navigateToPage(appPages.first.number);
    } else {
      _appCubit.changeSelectedPageIndex();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;

    final isMobile = width <= ValuesOfAllApp.mobileWidth;

    // ==========================================================
    // LOADING
    // ==========================================================

    if (_isLoadingPages) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    // ==========================================================
    // NO PAGES
    // ==========================================================

    if (appPages.isEmpty) {
      return const Scaffold(
        body: Center(
          child: TextInAppWidget(
              text: AppLanguageKeys.noPagesAvailable, textSize: 16),
        ),
      );
    }

    return BlocListener<EmployeeServicesCubit, EmployeeServicesState>(
      bloc: _employeeServicesCubit,
      listener: (
        context,
        state,
      ) {
        if (state is EmployeeServicesSuccess ||
            state is EmployeeServicesError) {
          _refreshPages();
        }
      },
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (
          bool didPop,
          Object? result,
        ) async {
          if (didPop ||
              (_contentHandlesBack &&
                  _contentBackPageIndex == _appCubit.selectedPageIndex &&
                  _contentBackOpenedPageIndex ==
                      _appCubit.selectedPageFromOpenedPagesIndex)) {
            return;
          }

          final shouldPop = await showBackDialog(
                context: context,
              ) ??
              false;

          if (shouldPop && context.mounted) {
            Navigator.of(context).pop();
          }
        },
        child: Scaffold(
          key: _scaffoldKeyDrawer,

          backgroundColor: AppColors.whiteGreyColor,

          // ====================================================
          // MOBILE DRAWER
          // ====================================================

          drawer: isMobile
              ? Drawer(
                  width: (width * 0.9).clamp(0.0, PagesSelectionBar.width),
                  child: const PagesSelectionBar(),
                )
              : null,

          // ====================================================
          // BODY
          // ====================================================

          body: Row(
            children: [
              // ==================================================
              // DESKTOP SIDEBAR
              // ==================================================

              if (!isMobile)
                BlocBuilder<AppCubit, AppStates>(
                  bloc: _appCubit,
                  buildWhen: (
                    previous,
                    current,
                  ) {
                    return current is HideMenuState;
                  },
                  builder: (
                    context,
                    state,
                  ) {
                    if (!_appCubit.isMenuOpen) {
                      return const SizedBox.shrink();
                    }

                    return const PagesSelectionBar();
                  },
                ),

              // ==================================================
              // CONTENT
              // ==================================================

              Expanded(
                child: Column(
                  children: [
                    AppBarForPage(
                      scaffoldKey: _scaffoldKeyDrawer,
                    ),
                    Expanded(
                      child: NotificationListener<NavigationNotification>(
                        onNotification: (notification) {
                          _contentHandlesBack = notification.canHandlePop;
                          _contentBackPageIndex = _appCubit.selectedPageIndex;
                          _contentBackOpenedPageIndex =
                              _appCubit.selectedPageFromOpenedPagesIndex;
                          return false;
                        },
                        child: const SelectedScreenWidget(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
