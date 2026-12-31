import 'package:material_ui/material_ui.dart';

import 'data/expense_repository.dart';
import 'screens/ledger_home_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(SimpleLedgerApp(repository: SqliteExpenseRepository()));
}

class SimpleLedgerApp extends StatelessWidget {
  const SimpleLedgerApp({
    super.key,
    required this.repository,
    this.clock,
  });

  final ExpenseRepository repository;
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    const seedColor = Color(0xFF0F766E);

    return MaterialApp(
      title: '简记',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: seedColor,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: seedColor,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: LedgerHomePage(
        repository: repository,
        clock: clock,
      ),
    );
  }
}
