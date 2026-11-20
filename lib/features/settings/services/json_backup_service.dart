import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../domain/repositories/finance_repository.dart';
import '../../cloud_sync/services/supabase_sync_service.dart';

class JsonBackupService {
  JsonBackupService._();

  static const int currentBackupVersion = 1;

  /// Xuất toàn bộ 5 bảng dữ liệu (kể cả đã lưu trữ / xóa mềm) ra JSON.
  static Future<String> generateBackupJson(FinanceRepository repository) async {
    const localUser = 'local_backup';
    final accounts = await repository.getAllAccountsForSync();
    final categories = await repository.getAllCategoriesForSync();
    final rules = await repository.getAllRecurringRulesForSync();
    final budgets = await repository.getAllBudgetsForSync();
    final transactions = await repository.getAllTransactionsForSync();

    final payload = {
      'version': currentBackupVersion,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'accounts': accounts
          .map((a) => SupabaseRecordMapper.accountToJson(a, localUser))
          .toList(),
      'categories': categories
          .map((c) => SupabaseRecordMapper.categoryToJson(c, localUser))
          .toList(),
      'recurring_rules': rules
          .map((r) => SupabaseRecordMapper.recurringRuleToJson(r, localUser))
          .toList(),
      'budgets': budgets
          .map((b) => SupabaseRecordMapper.budgetToJson(b, localUser))
          .toList(),
      'transactions': transactions
          .map((t) => SupabaseRecordMapper.transactionToJson(t, localUser))
          .toList(),
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Khôi phục dữ liệu từ chuỗi JSON theo đúng thứ tự khóa ngoại:
  /// accounts -> categories -> recurring_rules -> budgets -> transactions.
  static Future<int> restoreFromBackupJson(
    FinanceRepository repository,
    String rawJson,
  ) async {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('File sao lưu JSON không đúng định dạng.');
    }

    var count = 0;
    final accounts = decoded['accounts'];
    if (accounts is List) {
      for (final row in accounts.whereType<Map<String, dynamic>>()) {
        await repository.upsertAccountFromSync(
          SupabaseRecordMapper.accountFromJson(row),
        );
        count++;
      }
    }

    final categories = decoded['categories'];
    if (categories is List) {
      for (final row in categories.whereType<Map<String, dynamic>>()) {
        await repository.upsertCategoryFromSync(
          SupabaseRecordMapper.categoryFromJson(row),
        );
        count++;
      }
    }

    final rules = decoded['recurring_rules'];
    if (rules is List) {
      for (final row in rules.whereType<Map<String, dynamic>>()) {
        await repository.upsertRecurringRuleFromSync(
          SupabaseRecordMapper.recurringRuleFromJson(row),
        );
        count++;
      }
    }

    final budgets = decoded['budgets'];
    if (budgets is List) {
      for (final row in budgets.whereType<Map<String, dynamic>>()) {
        await repository.upsertBudgetFromSync(
          SupabaseRecordMapper.budgetFromJson(row),
        );
        count++;
      }
    }

    final transactions = decoded['transactions'];
    if (transactions is List) {
      for (final row in transactions.whereType<Map<String, dynamic>>()) {
        await repository.upsertTransactionFromSync(
          SupabaseRecordMapper.transactionFromJson(row),
        );
        count++;
      }
    }

    return count;
  }

  /// Ghi file JSON và chia sẻ qua SharePlus.
  static Future<File> exportAndShareBackup(
    FinanceRepository repository, {
    Directory? directoryOverride,
    bool shareFile = true,
  }) async {
    final jsonContent = await generateBackupJson(repository);
    final dir = directoryOverride ?? await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'expense_manager_backup.json'));
    await file.writeAsString(jsonContent);

    if (shareFile) {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: 'Bản sao lưu dữ liệu Quản lý chi tiêu (JSON)',
        ),
      );
    }
    return file;
  }
}
