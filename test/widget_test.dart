import 'package:emp_system_sun/core/language/language_cubit/language_cubit.dart';
import 'package:emp_system_sun/core/setup_git_it.dart';
import 'package:emp_system_sun/core/theming/auth_local_storage.dart';
import 'package:emp_system_sun/core/utilies/map_of_all_app.dart';
import 'package:emp_system_sun/core/services/auth_session.dart';
import 'package:emp_system_sun/features/auth_page/data/model/create_user_model/create_user_request.dart';
import 'package:emp_system_sun/features/auth_page/presentation/bloc/auth_cubit/auth_cubit.dart';
import 'package:emp_system_sun/features/auth_page/presentation/pages/login_page/login_widgets/login_language_button_widget.dart';
import 'package:emp_system_sun/features/petrol/attendant_history_page.dart';
import 'package:emp_system_sun/features/internal_services/data/request/get_provider_orders_request/get_provider_orders_request.dart';
import 'package:emp_system_sun/main.dart';
import 'package:emp_system_sun/features/store_page/presentation/pages/store_widgets/page_name_function.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'sidebar uses the effective permissions returned for the employee',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    await getIt.reset();
    setupGetIt();
    final user = CreateUserRequest.fromJson({
      'userid': 42,
      'type': 5,
      'employeeDetails': {
        'employeeDetails': {'Id': 6, 'ProvId': 4, 'BranchId': 1},
        'permissions': {
          'AcceptAllOrders': 1,
          'Petrol': 1,
          'CancelPetrolFill': 0,
          'MaintenanceAndInternalServices': 0,
          'SpareParts': true,
        },
      },
    });
    await tester.runAsync(
      () => AuthLocalStorage.saveSession(
        user: user,
        password: 'test',
        version: AuthSession.version,
      ),
    );
    addTearDown(() async {
      appPages.clear();
      await AuthLocalStorage.clearSession();
    });

    late BuildContext pageContext;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) {
      pageContext = context;
      return const SizedBox();
    })));
    int? fuelEmployeeId;
    await tester.runAsync(
      () => getPages(pageContext, fuelFillPage: (employeeId) {
        fuelEmployeeId = employeeId;
        return const SizedBox();
      }),
    );

    expect(fuelEmployeeId, 6);
    expect(
        findPageByNumber(PagesOfAllApp.sparePageNumber, appPages), isNotNull);
    expect(findPageByNumber(PagesOfAllApp.internalServicesPageNumber, appPages),
        isNull);
    final history =
        findPageByNumber(PagesOfAllApp.fuelHistoryPageNumber, appPages);
    expect((history!.page as AttendantHistoryPage).canCancel, isFalse);
    final orders = GetProviderOrdersRequest.forEmployee(
      employee: user.employeeDetails!,
      pageNumber: 1,
    );
    expect(orders.toJson(), containsPair('branchId', 1));
    expect(orders.toJson(), isNot(contains('employeeId')));
  });

  testWidgets('app renders the auth screen with its required providers',
      (tester) async {
    SharedPreferences.setMockInitialValues({'language': 1});
    await getIt.reset();
    setupGetIt();

    final languageCubit = getIt<LanguageCubit>();
    await languageCubit.getLanguageFromSharedPreference();
    final authCubit = AuthCubit();

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<LanguageCubit>.value(value: languageCubit),
          BlocProvider<AuthCubit>.value(value: authCubit),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pump();

    expect(find.byType(LoginLanguageButtonWidget), findsOneWidget);

    await authCubit.close();
  });
}
