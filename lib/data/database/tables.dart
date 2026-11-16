import 'package:drift/drift.dart';

/// Bảng Tài khoản / Ví (accounts)
/// Số dư ví KHÔNG lưu cứng, luôn tính từ initialBalance + thu - chi + chuyển vào - chuyển ra
class Accounts extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// Loại ví: 'cash' (Tiền mặt), 'bank' (Ngân hàng), 'ewallet' (Ví điện tử), 'credit' (Thẻ tín dụng)
  TextColumn get type => text()();
  IntColumn get initialBalance => integer().withDefault(const Constant(0))();
  IntColumn get colorValue => integer()();
  IntColumn get iconCode => integer()();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Bảng Danh mục Thu / Chi (categories)
/// Danh mục thu ('income') và chi ('expense') là hai danh sách riêng
class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// Loại danh mục: 'income' hoặc 'expense'
  TextColumn get type => text()();
  IntColumn get colorValue => integer()();
  IntColumn get iconCode => integer()();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Bảng Giao dịch (transactions)
/// Số tiền amount luôn > 0 (đơn vị đồng, kiểu int). Dấu do type quyết định.
class Transactions extends Table {
  TextColumn get id => text()();

  /// Loại giao dịch: 'expense' (Chi), 'income' (Thu), 'transfer' (Chuyển khoản)
  TextColumn get type => text()();
  IntColumn get amount => integer()();
  TextColumn get accountId => text().references(Accounts, #id)();

  /// Ví đích khi type == 'transfer' (ví nguồn != ví đích)
  TextColumn get toAccountId => text().nullable()();

  /// Danh mục khi type == 'expense' hoặc 'income' (null khi type == 'transfer')
  TextColumn get categoryId => text().nullable().references(Categories, #id)();
  DateTimeColumn get transactionDate => dateTime()();
  TextColumn get note => text().nullable()();
  TextColumn get recurringRuleId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Bảng Ngân sách (budgets)
/// Ràng buộc duy nhất theo (categoryId, month, year)
class Budgets extends Table {
  TextColumn get id => text()();
  TextColumn get categoryId => text().references(Categories, #id)();
  IntColumn get amountLimit => integer()();
  IntColumn get month => integer()();
  IntColumn get year => integer()();
  BoolColumn get notified80 => boolean().withDefault(const Constant(false))();
  BoolColumn get notified100 => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {categoryId, month, year},
  ];
}

/// Bảng Quy tắc giao dịch định kỳ (recurring_rules)
class RecurringRules extends Table {
  TextColumn get id => text()();

  /// Loại giao dịch định kỳ: 'expense' hoặc 'income'
  TextColumn get type => text()();
  IntColumn get amount => integer()();
  TextColumn get accountId => text().references(Accounts, #id)();
  TextColumn get categoryId => text().nullable().references(Categories, #id)();
  TextColumn get note => text().nullable()();

  /// Chu kỳ: 'daily', 'weekly', 'monthly'
  TextColumn get frequency => text()();

  /// Ngày gốc trong tháng (1..31) để không bị lệch khi qua tháng 28/29/30 ngày
  IntColumn get anchorDay => integer().withDefault(const Constant(1))();
  DateTimeColumn get nextRunDate => dateTime()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
