import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/app_settings_storage_service.dart';
import '../../../data/repositories/drift_finance_repository.dart';
import '../../../domain/models/domain_models.dart';
import '../../../domain/repositories/finance_repository.dart';

class SupabaseSyncException implements Exception {
  final String message;

  const SupabaseSyncException(this.message);

  @override
  String toString() => message;
}

class SupabaseSession {
  final String userId;
  final String email;
  final String accessToken;
  final String? refreshToken;

  const SupabaseSession({
    required this.userId,
    required this.email,
    required this.accessToken,
    this.refreshToken,
  });
}

class CloudSyncResult {
  final int pushedCount;
  final int pulledCount;
  final DateTime syncedAt;
  final String message;

  const CloudSyncResult({
    required this.pushedCount,
    required this.pulledCount,
    required this.syncedAt,
    required this.message,
  });
}

/// Ánh xạ 2 chiều giữa Domain Models (int tiền tệ) và JSON snake_case chuẩn Supabase PostgreSQL.
class SupabaseRecordMapper {
  SupabaseRecordMapper._();

  static String _toIsoUtc(DateTime dt) => dt.toUtc().toIso8601String();

  static DateTime _parseDateTime(dynamic raw) {
    return DateTime.parse(raw as String).toLocal();
  }

  static DateTime? _parseNullableDateTime(dynamic raw) {
    if (raw == null) return null;
    return DateTime.parse(raw as String).toLocal();
  }

  static int _toInt(dynamic raw) => (raw as num).toInt();

  static Map<String, dynamic> accountToJson(AccountModel a, String userId) {
    return {
      'id': a.id,
      'user_id': userId,
      'name': a.name,
      'type': a.type.value,
      'initial_balance': a.initialBalance,
      'color_value': a.colorValue,
      'icon_code': a.iconCode,
      'is_archived': a.isArchived,
      'created_at': _toIsoUtc(a.createdAt),
      'updated_at': _toIsoUtc(a.updatedAt),
      'deleted_at': a.deletedAt != null ? _toIsoUtc(a.deletedAt!) : null,
    };
  }

  static AccountModel accountFromJson(Map<String, dynamic> json) {
    return AccountModel(
      id: json['id'] as String,
      name: json['name'] as String,
      type: AccountType.fromValue(json['type'] as String),
      initialBalance: _toInt(json['initial_balance']),
      colorValue: _toInt(json['color_value']),
      iconCode: _toInt(json['icon_code']),
      isArchived: json['is_archived'] as bool? ?? false,
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: _parseDateTime(json['updated_at']),
      deletedAt: _parseNullableDateTime(json['deleted_at']),
    );
  }

  static Map<String, dynamic> categoryToJson(CategoryModel c, String userId) {
    return {
      'id': c.id,
      'user_id': userId,
      'name': c.name,
      'type': c.type.value,
      'color_value': c.colorValue,
      'icon_code': c.iconCode,
      'is_default': c.isDefault,
      'is_archived': c.isArchived,
      'created_at': _toIsoUtc(c.createdAt),
      'updated_at': _toIsoUtc(c.updatedAt),
      'deleted_at': c.deletedAt != null ? _toIsoUtc(c.deletedAt!) : null,
    };
  }

  static CategoryModel categoryFromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: json['id'] as String,
      name: json['name'] as String,
      type: CategoryType.fromValue(json['type'] as String),
      colorValue: _toInt(json['color_value']),
      iconCode: _toInt(json['icon_code']),
      isDefault: json['is_default'] as bool? ?? false,
      isArchived: json['is_archived'] as bool? ?? false,
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: _parseDateTime(json['updated_at']),
      deletedAt: _parseNullableDateTime(json['deleted_at']),
    );
  }

  static Map<String, dynamic> recurringRuleToJson(
    RecurringRuleModel r,
    String userId,
  ) {
    return {
      'id': r.id,
      'user_id': userId,
      'type': r.type.value,
      'amount': r.amount,
      'account_id': r.accountId,
      'category_id': r.categoryId,
      'note': r.note,
      'frequency': r.frequency.value,
      'anchor_day': r.anchorDay,
      'next_run_date': _toIsoUtc(r.nextRunDate),
      'is_active': r.isActive,
      'created_at': _toIsoUtc(r.createdAt),
      'updated_at': _toIsoUtc(r.updatedAt),
      'deleted_at': r.deletedAt != null ? _toIsoUtc(r.deletedAt!) : null,
    };
  }

  static RecurringRuleModel recurringRuleFromJson(Map<String, dynamic> json) {
    return RecurringRuleModel(
      id: json['id'] as String,
      type: TransactionType.fromValue(json['type'] as String),
      amount: _toInt(json['amount']),
      accountId: json['account_id'] as String,
      categoryId: json['category_id'] as String?,
      note: json['note'] as String?,
      frequency: RecurringFrequency.fromValue(json['frequency'] as String),
      anchorDay: _toInt(json['anchor_day']),
      nextRunDate: _parseDateTime(json['next_run_date']),
      isActive: json['is_active'] as bool? ?? true,
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: _parseDateTime(json['updated_at']),
      deletedAt: _parseNullableDateTime(json['deleted_at']),
    );
  }

  static Map<String, dynamic> budgetToJson(BudgetModel b, String userId) {
    return {
      'id': b.id,
      'user_id': userId,
      'category_id': b.categoryId,
      'amount_limit': b.amountLimit,
      'month': b.month,
      'year': b.year,
      'notified_80': b.notified80,
      'notified_100': b.notified100,
      'created_at': _toIsoUtc(b.createdAt),
      'updated_at': _toIsoUtc(b.updatedAt),
      'deleted_at': b.deletedAt != null ? _toIsoUtc(b.deletedAt!) : null,
    };
  }

  static BudgetModel budgetFromJson(Map<String, dynamic> json) {
    return BudgetModel(
      id: json['id'] as String,
      categoryId: json['category_id'] as String,
      amountLimit: _toInt(json['amount_limit']),
      month: _toInt(json['month']),
      year: _toInt(json['year']),
      notified80: json['notified_80'] as bool? ?? false,
      notified100: json['notified_100'] as bool? ?? false,
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: _parseDateTime(json['updated_at']),
      deletedAt: _parseNullableDateTime(json['deleted_at']),
    );
  }

  static Map<String, dynamic> transactionToJson(
    TransactionModel t,
    String userId,
  ) {
    return {
      'id': t.id,
      'user_id': userId,
      'type': t.type.value,
      'amount': t.amount,
      'account_id': t.accountId,
      'to_account_id': t.toAccountId,
      'category_id': t.categoryId,
      'transaction_date': _toIsoUtc(t.transactionDate),
      'note': t.note,
      'recurring_rule_id': t.recurringRuleId,
      'created_at': _toIsoUtc(t.createdAt),
      'updated_at': _toIsoUtc(t.updatedAt),
      'deleted_at': t.deletedAt != null ? _toIsoUtc(t.deletedAt!) : null,
    };
  }

  static TransactionModel transactionFromJson(Map<String, dynamic> json) {
    return TransactionModel(
      id: json['id'] as String,
      type: TransactionType.fromValue(json['type'] as String),
      amount: _toInt(json['amount']),
      accountId: json['account_id'] as String,
      toAccountId: json['to_account_id'] as String?,
      categoryId: json['category_id'] as String?,
      transactionDate: _parseDateTime(json['transaction_date']),
      note: json['note'] as String?,
      recurringRuleId: json['recurring_rule_id'] as String?,
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: _parseDateTime(json['updated_at']),
      deletedAt: _parseNullableDateTime(json['deleted_at']),
    );
  }
}

/// Giao diện giao tiếp Supabase Auth (/auth/v1/*) và PostgreSQL REST (/rest/v1/*).
abstract class SupabaseRemoteGateway {
  Future<SupabaseSession> signUp({
    required String email,
    required String password,
  });

  Future<SupabaseSession> signIn({
    required String email,
    required String password,
  });

  Future<void> signOut(String accessToken);

  Future<void> updatePassword({
    required SupabaseSession session,
    required String currentPassword,
    required String newPassword,
  });

  Future<String> sendPasswordResetEmail({required String email});

  Future<List<Map<String, dynamic>>> fetchTable({
    required SupabaseSession session,
    required String table,
  });

  Future<void> upsertRows({
    required SupabaseSession session,
    required String table,
    required List<Map<String, dynamic>> rows,
    String onConflict = 'user_id,id',
  });
}

/// Cài đặt gọi trực tiếp Supabase Auth & PostgREST API bằng dart:io HttpClient.
class HttpSupabaseRemoteGateway implements SupabaseRemoteGateway {
  final String baseUrl;
  final String anonKey;
  final HttpClient? httpClient;

  HttpSupabaseRemoteGateway({
    required String baseUrl,
    required this.anonKey,
    this.httpClient,
  }) : baseUrl = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  void _validateConfig() {
    if (baseUrl.isEmpty || anonKey.trim().isEmpty) {
      throw const SupabaseSyncException(
        'Vui lòng nhập Supabase URL và Anon Key trước khi kết nối.',
      );
    }
    final uri = Uri.tryParse(baseUrl);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
      throw const SupabaseSyncException('Supabase URL không hợp lệ.');
    }
  }

  Future<({int statusCode, String body})> _sendRequest({
    required String method,
    required Uri uri,
    Map<String, String>? headers,
    Object? jsonBody,
  }) async {
    final client = httpClient ?? HttpClient();
    client.connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.openUrl(method, uri);
      request.headers.set('apikey', anonKey.trim());
      request.headers.set('Accept', 'application/json');
      if (headers != null) {
        headers.forEach(request.headers.set);
      }
      if (jsonBody != null) {
        request.headers.set('Content-Type', 'application/json; charset=utf-8');
        request.add(utf8.encode(jsonEncode(jsonBody)));
      }
      final response = await request.close();
      final body = await utf8.decodeStream(response);
      return (statusCode: response.statusCode, body: body);
    } on SocketException catch (e) {
      throw SupabaseSyncException(
        'Không thể kết nối tới máy chủ Supabase: ${e.message}',
      );
    } finally {
      if (httpClient == null) {
        client.close();
      }
    }
  }

  String _extractErrorMessage(String body, int statusCode) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final msg =
            decoded['error_description'] ??
            decoded['msg'] ??
            decoded['message'] ??
            decoded['error'];
        if (msg is String && msg.trim().isNotEmpty) {
          return msg.trim();
        }
      }
    } catch (_) {
      // Bỏ qua lỗi parse JSON
    }
    return 'Lỗi Supabase (HTTP $statusCode)';
  }

  SupabaseSession _parseSession(String body, String fallbackEmail) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const SupabaseSyncException('Phản hồi Supabase Auth không hợp lệ.');
    }
    final accessToken = decoded['access_token'] as String?;
    final user = decoded['user'] as Map<String, dynamic>?;
    final userId = user?['id'] as String?;
    final email = (user?['email'] as String?) ?? fallbackEmail;

    if (accessToken == null || userId == null) {
      throw const SupabaseSyncException(
        'Tài khoản chưa kích hoạt phiên đăng nhập (có thể cần xác nhận email trong Supabase Auth).',
      );
    }

    return SupabaseSession(
      userId: userId,
      email: email,
      accessToken: accessToken,
      refreshToken: decoded['refresh_token'] as String?,
    );
  }

  @override
  Future<SupabaseSession> signUp({
    required String email,
    required String password,
  }) async {
    _validateConfig();
    final res = await _sendRequest(
      method: 'POST',
      uri: Uri.parse('$baseUrl/auth/v1/signup'),
      jsonBody: {'email': email.trim(), 'password': password},
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw SupabaseSyncException(
        _extractErrorMessage(res.body, res.statusCode),
      );
    }
    return _parseSession(res.body, email.trim());
  }

  @override
  Future<SupabaseSession> signIn({
    required String email,
    required String password,
  }) async {
    _validateConfig();
    final res = await _sendRequest(
      method: 'POST',
      uri: Uri.parse('$baseUrl/auth/v1/token?grant_type=password'),
      jsonBody: {'email': email.trim(), 'password': password},
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw SupabaseSyncException(
        _extractErrorMessage(res.body, res.statusCode),
      );
    }
    return _parseSession(res.body, email.trim());
  }

  @override
  Future<void> signOut(String accessToken) async {
    if (baseUrl.isEmpty || anonKey.trim().isEmpty) return;
    await _sendRequest(
      method: 'POST',
      uri: Uri.parse('$baseUrl/auth/v1/logout'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
  }

  @override
  Future<void> updatePassword({
    required SupabaseSession session,
    required String currentPassword,
    required String newPassword,
  }) async {
    _validateConfig();
    if (newPassword.length < 6) {
      throw const SupabaseSyncException(
        'Mật khẩu mới phải có ít nhất 6 ký tự.',
      );
    }
    final res = await _sendRequest(
      method: 'PUT',
      uri: Uri.parse('$baseUrl/auth/v1/user'),
      headers: {'Authorization': 'Bearer ${session.accessToken}'},
      jsonBody: {'password': newPassword},
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw SupabaseSyncException(
        _extractErrorMessage(res.body, res.statusCode),
      );
    }
  }

  @override
  Future<String> sendPasswordResetEmail({required String email}) async {
    _validateConfig();
    final cleanEmail = email.trim();
    if (!cleanEmail.contains('@') || !cleanEmail.contains('.')) {
      throw const SupabaseSyncException('Email không đúng định dạng.');
    }
    final res = await _sendRequest(
      method: 'POST',
      uri: Uri.parse('$baseUrl/auth/v1/recover'),
      jsonBody: {'email': cleanEmail},
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw SupabaseSyncException(
        _extractErrorMessage(res.body, res.statusCode),
      );
    }
    return 'Đã gửi hướng dẫn đặt lại mật khẩu tới $cleanEmail.';
  }

  @override
  Future<List<Map<String, dynamic>>> fetchTable({
    required SupabaseSession session,
    required String table,
  }) async {
    _validateConfig();
    final uri = Uri.parse('$baseUrl/rest/v1/$table').replace(
      queryParameters: {'user_id': 'eq.${session.userId}', 'select': '*'},
    );
    final res = await _sendRequest(
      method: 'GET',
      uri: uri,
      headers: {'Authorization': 'Bearer ${session.accessToken}'},
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw SupabaseSyncException(
        _extractErrorMessage(res.body, res.statusCode),
      );
    }
    final decoded = jsonDecode(res.body);
    if (decoded is! List) {
      throw const SupabaseSyncException(
        'Dữ liệu trả về từ bảng PostgreSQL không hợp lệ.',
      );
    }
    return decoded.whereType<Map<String, dynamic>>().toList();
  }

  @override
  Future<void> upsertRows({
    required SupabaseSession session,
    required String table,
    required List<Map<String, dynamic>> rows,
    String onConflict = 'user_id,id',
  }) async {
    if (rows.isEmpty) return;
    _validateConfig();
    final uri = Uri.parse('$baseUrl/rest/v1/$table')
        .replace(queryParameters: {'on_conflict': onConflict});
    final res = await _sendRequest(
      method: 'POST',
      uri: uri,
      headers: {
        'Authorization': 'Bearer ${session.accessToken}',
        'Prefer': 'resolution=merge-duplicates,return=minimal',
      },
      jsonBody: rows,
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw SupabaseSyncException(
        _extractErrorMessage(res.body, res.statusCode),
      );
    }
  }
}

/// Bộ lưu trữ PostgreSQL/Auth mô phỏng trong bộ nhớ dùng cho chế độ Demo Cloud và Unit/Widget Test.
class InMemorySupabaseStore {
  final Map<String, ({String userId, String password})> _usersByEmail = {};
  final Map<String, String> _tokensToEmail = {};

  /// userId -> tableName -> rowId -> jsonRow
  final Map<String, Map<String, Map<String, Map<String, dynamic>>>> _tables =
      {};
  int _counter = 0;

  Map<String, Map<String, dynamic>> tableForUser(String userId, String table) {
    final userTables = _tables.putIfAbsent(userId, () => {});
    return userTables.putIfAbsent(table, () => {});
  }
}

class InMemorySupabaseRemoteGateway implements SupabaseRemoteGateway {
  final InMemorySupabaseStore store;

  InMemorySupabaseRemoteGateway(this.store);

  void _validateCredentials(String email, String password) {
    final cleanEmail = email.trim().toLowerCase();
    if (!cleanEmail.contains('@') || !cleanEmail.contains('.')) {
      throw const SupabaseSyncException('Email không đúng định dạng.');
    }
    if (password.length < 6) {
      throw const SupabaseSyncException('Mật khẩu phải có ít nhất 6 ký tự.');
    }
  }

  @override
  Future<SupabaseSession> signUp({
    required String email,
    required String password,
  }) async {
    _validateCredentials(email, password);
    final key = email.trim().toLowerCase();
    if (store._usersByEmail.containsKey(key)) {
      throw const SupabaseSyncException('Email này đã được đăng ký trước đó.');
    }
    store._counter++;
    final userId = 'supa-user-${store._counter}';
    final token = 'supa-token-${store._counter}';
    store._usersByEmail[key] = (userId: userId, password: password);
    store._tokensToEmail[token] = key;
    return SupabaseSession(userId: userId, email: key, accessToken: token);
  }

  @override
  Future<SupabaseSession> signIn({
    required String email,
    required String password,
  }) async {
    _validateCredentials(email, password);
    final key = email.trim().toLowerCase();
    final record = store._usersByEmail[key];
    if (record == null || record.password != password) {
      throw const SupabaseSyncException(
        'Email hoặc mật khẩu Supabase không đúng.',
      );
    }
    store._counter++;
    final token = 'supa-token-${store._counter}';
    store._tokensToEmail[token] = key;
    return SupabaseSession(
      userId: record.userId,
      email: key,
      accessToken: token,
    );
  }

  @override
  Future<void> signOut(String accessToken) async {
    store._tokensToEmail.remove(accessToken);
  }

  @override
  Future<void> updatePassword({
    required SupabaseSession session,
    required String currentPassword,
    required String newPassword,
  }) async {
    if (newPassword.length < 6) {
      throw const SupabaseSyncException(
        'Mật khẩu mới phải có ít nhất 6 ký tự.',
      );
    }
    final key = session.email.trim().toLowerCase();
    final record = store._usersByEmail[key];
    if (record != null) {
      if (record.password != currentPassword) {
        throw const SupabaseSyncException('Mật khẩu hiện tại không chính xác.');
      }
      store._usersByEmail[key] = (userId: record.userId, password: newPassword);
    } else {
      // Phiên khôi phục từ app_settings.json khi app khởi động lại ở chế độ Demo
      store._usersByEmail[key] = (
        userId: session.userId,
        password: newPassword,
      );
    }
  }

  @override
  Future<String> sendPasswordResetEmail({required String email}) async {
    final cleanEmail = email.trim().toLowerCase();
    if (!cleanEmail.contains('@') || !cleanEmail.contains('.')) {
      throw const SupabaseSyncException('Email không đúng định dạng.');
    }
    return 'Đã gửi email hướng dẫn đặt lại mật khẩu tới $cleanEmail (Demo).';
  }

  @override
  Future<List<Map<String, dynamic>>> fetchTable({
    required SupabaseSession session,
    required String table,
  }) async {
    final userTable = store.tableForUser(session.userId, table);
    return userTable.values
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  @override
  Future<void> upsertRows({
    required SupabaseSession session,
    required String table,
    required List<Map<String, dynamic>> rows,
    String onConflict = 'user_id,id',
  }) async {
    final userTable = store.tableForUser(session.userId, table);
    for (final row in rows) {
      final copy = Map<String, dynamic>.from(row);
      copy['user_id'] = session.userId;

      if (table == 'budgets') {
        final existingByPeriod = userTable.entries
            .where(
              (e) =>
                  e.value['category_id'] == copy['category_id'] &&
                  e.value['month'] == copy['month'] &&
                  e.value['year'] == copy['year'],
            )
            .firstOrNull;
        if (existingByPeriod != null && existingByPeriod.key != copy['id']) {
          copy['id'] = existingByPeriod.key;
        }
      }

      final rowId = copy['id'] as String;
      userTable[rowId] = copy;
    }
  }
}

/// Bộ máy đồng bộ 2 chiều Last-Write-Wins (theo updatedAt) giữa Drift cục bộ và Supabase PostgreSQL.
class SupabaseSyncService {
  final FinanceRepository repository;
  final SupabaseRemoteGateway gateway;

  const SupabaseSyncService({required this.repository, required this.gateway});

  int _epochSeconds(DateTime dt) => dt.toUtc().millisecondsSinceEpoch ~/ 1000;

  Future<({int pushed, int pulled})> _syncTable<T>({
    required SupabaseSession session,
    required String tableName,
    required List<T> localItems,
    required List<Map<String, dynamic>> remoteRows,
    required String Function(T item) keyOf,
    required DateTime Function(T item) updatedAtOf,
    required T Function(Map<String, dynamic> json) fromJson,
    required Map<String, dynamic> Function(T item, String userId) toJson,
    required Future<void> Function(T item) saveToLocal,
    String onConflict = 'user_id,id',
  }) async {
    final localMap = <String, T>{
      for (final item in localItems) keyOf(item): item,
    };
    final remoteMap = <String, T>{};
    for (final row in remoteRows) {
      final item = fromJson(row);
      remoteMap[keyOf(item)] = item;
    }

    final toPush = <Map<String, dynamic>>[];
    var pulled = 0;

    for (final entry in localMap.entries) {
      final local = entry.value;
      final remote = remoteMap[entry.key];
      if (remote == null) {
        toPush.add(toJson(local, session.userId));
      } else {
        final localSec = _epochSeconds(updatedAtOf(local));
        final remoteSec = _epochSeconds(updatedAtOf(remote));
        if (localSec > remoteSec) {
          toPush.add(toJson(local, session.userId));
        }
      }
    }

    for (final entry in remoteMap.entries) {
      final remote = entry.value;
      final local = localMap[entry.key];
      if (local == null) {
        await saveToLocal(remote);
        pulled++;
      } else {
        final localSec = _epochSeconds(updatedAtOf(local));
        final remoteSec = _epochSeconds(updatedAtOf(remote));
        if (remoteSec > localSec) {
          await saveToLocal(remote);
          pulled++;
        }
      }
    }

    if (toPush.isNotEmpty) {
      await gateway.upsertRows(
        session: session,
        table: tableName,
        rows: toPush,
        onConflict: onConflict,
      );
    }

    return (pushed: toPush.length, pulled: pulled);
  }

  /// Đồng bộ toàn bộ 5 bảng theo thứ tự khóa ngoại:
  /// accounts -> categories -> recurring_rules -> budgets -> transactions.
  Future<CloudSyncResult> syncAll({
    required SupabaseSession session,
    DateTime? now,
  }) async {
    var totalPushed = 0;
    var totalPulled = 0;

    // 1. Accounts
    final accRes = await _syncTable<AccountModel>(
      session: session,
      tableName: 'accounts',
      localItems: await repository.getAllAccountsForSync(),
      remoteRows: await gateway.fetchTable(session: session, table: 'accounts'),
      keyOf: (a) => a.id,
      updatedAtOf: (a) => a.updatedAt,
      fromJson: SupabaseRecordMapper.accountFromJson,
      toJson: SupabaseRecordMapper.accountToJson,
      saveToLocal: repository.upsertAccountFromSync,
    );
    totalPushed += accRes.pushed;
    totalPulled += accRes.pulled;

    // 2. Categories
    final catRes = await _syncTable<CategoryModel>(
      session: session,
      tableName: 'categories',
      localItems: await repository.getAllCategoriesForSync(),
      remoteRows: await gateway.fetchTable(
        session: session,
        table: 'categories',
      ),
      keyOf: (c) => c.id,
      updatedAtOf: (c) => c.updatedAt,
      fromJson: SupabaseRecordMapper.categoryFromJson,
      toJson: SupabaseRecordMapper.categoryToJson,
      saveToLocal: repository.upsertCategoryFromSync,
    );
    totalPushed += catRes.pushed;
    totalPulled += catRes.pulled;

    // 3. Recurring Rules
    final ruleRes = await _syncTable<RecurringRuleModel>(
      session: session,
      tableName: 'recurring_rules',
      localItems: await repository.getAllRecurringRulesForSync(),
      remoteRows: await gateway.fetchTable(
        session: session,
        table: 'recurring_rules',
      ),
      keyOf: (r) => r.id,
      updatedAtOf: (r) => r.updatedAt,
      fromJson: SupabaseRecordMapper.recurringRuleFromJson,
      toJson: SupabaseRecordMapper.recurringRuleToJson,
      saveToLocal: repository.upsertRecurringRuleFromSync,
    );
    totalPushed += ruleRes.pushed;
    totalPulled += ruleRes.pulled;

    // 4. Budgets (khớp theo khóa duy nhất categoryId + month + year)
    final budgetRes = await _syncTable<BudgetModel>(
      session: session,
      tableName: 'budgets',
      localItems: await repository.getAllBudgetsForSync(),
      remoteRows: await gateway.fetchTable(session: session, table: 'budgets'),
      keyOf: (b) => '${b.categoryId}_${b.month}_${b.year}',
      updatedAtOf: (b) => b.updatedAt,
      fromJson: SupabaseRecordMapper.budgetFromJson,
      toJson: SupabaseRecordMapper.budgetToJson,
      saveToLocal: repository.upsertBudgetFromSync,
      onConflict: 'user_id,category_id,month,year',
    );
    totalPushed += budgetRes.pushed;
    totalPulled += budgetRes.pulled;

    // 5. Transactions
    final txRes = await _syncTable<TransactionModel>(
      session: session,
      tableName: 'transactions',
      localItems: await repository.getAllTransactionsForSync(),
      remoteRows: await gateway.fetchTable(
        session: session,
        table: 'transactions',
      ),
      keyOf: (t) => t.id,
      updatedAtOf: (t) => t.updatedAt,
      fromJson: SupabaseRecordMapper.transactionFromJson,
      toJson: SupabaseRecordMapper.transactionToJson,
      saveToLocal: repository.upsertTransactionFromSync,
    );
    totalPushed += txRes.pushed;
    totalPulled += txRes.pulled;

    final syncedAt = now ?? DateTime.now();
    final msg = totalPushed == 0 && totalPulled == 0
        ? 'Dữ liệu cục bộ và Supabase đã khớp hoàn toàn.'
        : 'Đồng bộ hoàn tất: đẩy lên $totalPushed, tải về $totalPulled bản ghi.';

    return CloudSyncResult(
      pushedCount: totalPushed,
      pulledCount: totalPulled,
      syncedAt: syncedAt,
      message: msg,
    );
  }
}

class CloudSyncState {
  final String supabaseUrl;
  final String supabaseAnonKey;
  final bool useDemoBackend;
  final bool autoSyncEnabled;
  final SupabaseSession? session;
  final bool isLoading;
  final bool isSyncing;
  final DateTime? lastSyncedAt;
  final CloudSyncResult? lastResult;
  final String? errorMessage;

  const CloudSyncState({
    this.supabaseUrl = '',
    this.supabaseAnonKey = '',
    this.useDemoBackend = true,
    this.autoSyncEnabled = true,
    this.session,
    this.isLoading = false,
    this.isSyncing = false,
    this.lastSyncedAt,
    this.lastResult,
    this.errorMessage,
  });

  bool get isAuthenticated => session != null;

  CloudSyncState copyWith({
    String? supabaseUrl,
    String? supabaseAnonKey,
    bool? useDemoBackend,
    bool? autoSyncEnabled,
    SupabaseSession? session,
    bool clearSession = false,
    bool? isLoading,
    bool? isSyncing,
    DateTime? lastSyncedAt,
    CloudSyncResult? lastResult,
    bool clearLastResult = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CloudSyncState(
      supabaseUrl: supabaseUrl ?? this.supabaseUrl,
      supabaseAnonKey: supabaseAnonKey ?? this.supabaseAnonKey,
      useDemoBackend: useDemoBackend ?? this.useDemoBackend,
      autoSyncEnabled: autoSyncEnabled ?? this.autoSyncEnabled,
      session: clearSession ? null : (session ?? this.session),
      isLoading: isLoading ?? this.isLoading,
      isSyncing: isSyncing ?? this.isSyncing,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastResult: clearLastResult ? null : (lastResult ?? this.lastResult),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final defaultDemoSupabaseStoreProvider = Provider<InMemorySupabaseStore>((ref) {
  return InMemorySupabaseStore();
});

final supabaseGatewayOverrideProvider = Provider<SupabaseRemoteGateway?>((ref) {
  return null;
});

class CloudSyncNotifier extends Notifier<CloudSyncState> {
  static const String _envUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _envAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  @override
  CloudSyncState build() {
    final persisted = ref.read(persistedAppSettingsProvider);
    final hasEnvConfig =
        _envUrl.trim().isNotEmpty && _envAnonKey.trim().isNotEmpty;
    final resolvedUrl = _envUrl.trim().isNotEmpty
        ? _envUrl.trim()
        : persisted.supabaseUrl;
    final resolvedAnonKey = _envAnonKey.trim().isNotEmpty
        ? _envAnonKey.trim()
        : persisted.supabaseAnonKey;
    final resolvedDemo = hasEnvConfig ? false : persisted.useDemoBackend;
    final restoredSession = persisted.session != null
        ? SupabaseSession(
            userId: persisted.session!.userId,
            email: persisted.session!.email,
            accessToken: persisted.session!.accessToken,
            refreshToken: persisted.session!.refreshToken,
          )
        : null;

    return CloudSyncState(
      supabaseUrl: resolvedUrl,
      supabaseAnonKey: resolvedAnonKey,
      useDemoBackend: resolvedDemo,
      autoSyncEnabled: persisted.autoSyncEnabled,
      session: restoredSession,
    );
  }

  void _persistCloudState(CloudSyncState nextState) {
    final s = nextState.session;
    AppSettingsStorageService.update(
      (current) => current.copyWith(
        supabaseUrl: nextState.supabaseUrl,
        supabaseAnonKey: nextState.supabaseAnonKey,
        useDemoBackend: nextState.useDemoBackend,
        autoSyncEnabled: nextState.autoSyncEnabled,
        session: s != null
            ? PersistedSupabaseSession(
                userId: s.userId,
                email: s.email,
                accessToken: s.accessToken,
                refreshToken: s.refreshToken,
              )
            : null,
        clearSession: s == null,
      ),
    );
  }

  SupabaseRemoteGateway _resolveGateway() {
    final override = ref.read(supabaseGatewayOverrideProvider);
    if (override != null) return override;

    if (!state.useDemoBackend &&
        state.supabaseUrl.trim().isNotEmpty &&
        state.supabaseAnonKey.trim().isNotEmpty) {
      return HttpSupabaseRemoteGateway(
        baseUrl: state.supabaseUrl,
        anonKey: state.supabaseAnonKey,
      );
    }
    return InMemorySupabaseRemoteGateway(
      ref.read(defaultDemoSupabaseStoreProvider),
    );
  }

  void configureEndpoint({
    required String url,
    required String anonKey,
    required bool useDemoBackend,
  }) {
    final nextState = state.copyWith(
      supabaseUrl: url.trim(),
      supabaseAnonKey: anonKey.trim(),
      useDemoBackend: useDemoBackend,
      clearSession: true,
      clearLastResult: true,
      clearError: true,
    );
    state = nextState;
    _persistCloudState(nextState);
  }

  void setAutoSyncEnabled(bool enabled) {
    final nextState = state.copyWith(autoSyncEnabled: enabled);
    state = nextState;
    _persistCloudState(nextState);
  }

  Future<bool> signUp({required String email, required String password}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final session = await _resolveGateway().signUp(
        email: email,
        password: password,
      );
      final nextState = state.copyWith(
        isLoading: false,
        session: session,
        clearError: true,
      );
      state = nextState;
      _persistCloudState(nextState);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> signIn({required String email, required String password}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final session = await _resolveGateway().signIn(
        email: email,
        password: password,
      );
      final nextState = state.copyWith(
        isLoading: false,
        session: session,
        clearError: true,
      );
      state = nextState;
      _persistCloudState(nextState);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<void> signOut() async {
    final current = state.session;
    if (current != null) {
      try {
        await _resolveGateway().signOut(current.accessToken);
      } catch (_) {
        // Bỏ qua lỗi mạng khi đăng xuất cục bộ
      }
    }
    final nextState = state.copyWith(
      clearSession: true,
      clearLastResult: true,
      clearError: true,
    );
    state = nextState;
    _persistCloudState(nextState);
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final current = state.session;
    if (current == null) {
      state = state.copyWith(
        errorMessage: 'Vui lòng đăng nhập trước khi đổi mật khẩu.',
      );
      return false;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _resolveGateway().updatePassword(
        session: current,
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      state = state.copyWith(isLoading: false, clearError: true);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<String?> requestPasswordReset({required String email}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final msg = await _resolveGateway().sendPasswordResetEmail(email: email);
      state = state.copyWith(isLoading: false, clearError: true);
      return msg;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return null;
    }
  }

  Future<CloudSyncResult?> syncNow() async {
    final current = state.session;
    if (current == null) {
      state = state.copyWith(
        errorMessage: 'Vui lòng đăng nhập Supabase trước khi đồng bộ.',
      );
      return null;
    }

    state = state.copyWith(isSyncing: true, clearError: true);
    try {
      final repo = ref.read(financeRepositoryProvider);
      final service = SupabaseSyncService(
        repository: repo,
        gateway: _resolveGateway(),
      );
      final result = await service.syncAll(session: current);
      state = state.copyWith(
        isSyncing: false,
        lastSyncedAt: result.syncedAt,
        lastResult: result,
        clearError: true,
      );
      return result;
    } catch (e) {
      state = state.copyWith(isSyncing: false, errorMessage: e.toString());
      return null;
    }
  }

  Future<void> triggerAutoSyncIfEnabled() async {
    if (!state.autoSyncEnabled || !state.isAuthenticated || state.isSyncing) {
      return;
    }
    try {
      await syncNow();
    } catch (_) {
      // Bỏ qua lỗi đồng bộ nền tự động để không gián đoạn thao tác cục bộ
    }
  }
}

final cloudSyncProvider = NotifierProvider<CloudSyncNotifier, CloudSyncState>(
  CloudSyncNotifier.new,
);
