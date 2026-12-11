import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth/login.dart';
import 'navbar.dart';
import 'services/notification_service.dart';
import 'theme/savi_design_system.dart';
import 'viewmodels/savi_viewmodel.dart';
import 'widgets/common.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id');
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_ANON_KEY');
  SupabaseClient? client;
  if (url.isNotEmpty && key.isNotEmpty) {
    await Supabase.initialize(url: url, publishableKey: key);
    client = Supabase.instance.client;
  }
  final alerts = NotificationService();
  await alerts.init();
  final vm = SaviViewModel(
    client,
    await SharedPreferences.getInstance(),
    alerts,
  );
  await vm.initialize();
  runApp(SaviApp(vm));
}

class SaviApp extends StatelessWidget {
  final SaviViewModel model;
  const SaviApp(this.model, {super.key});
  @override
  Widget build(BuildContext c) => SaviScope(
    model: model,
    child: ListenableBuilder(
      listenable: model,
      builder: (_, child) => MaterialApp(
        title: 'Savi',
        debugShowCheckedModeBanner: false,
        locale: const Locale('id'),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('id')],
        theme: SaviDesignSystem.theme(Brightness.light),
        darkTheme: SaviDesignSystem.theme(Brightness.dark),
        themeMode: model.theme,
        home: model.uid == null ? const AuthPage() : const Navbar(),
      ),
    ),
  );
}
