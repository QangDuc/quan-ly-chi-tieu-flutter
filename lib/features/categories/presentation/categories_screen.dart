import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/state_widgets.dart';
import '../../../data/repositories/drift_finance_repository.dart';
import '../../../domain/models/domain_models.dart';
import '../../cloud_sync/services/supabase_sync_service.dart';

class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  static const List<IconData> _icons = [
    Icons.restaurant,
    Icons.directions_car,
    Icons.movie,
    Icons.receipt_long,
    Icons.shopping_bag,
    Icons.medical_services,
    Icons.school,
    Icons.payments,
    Icons.card_giftcard,
    Icons.trending_up,
    Icons.attach_money,
  ];

  IconData _iconFromCode(int code) {
    for (final icon in _icons) {
      if (icon.codePoint == code) {
        return icon;
      }
    }
    return Icons.category;
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  CategoryType get _currentTabType =>
      _tabController.index == 0 ? CategoryType.expense : CategoryType.income;

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(appLocaleProvider);
    final categoriesAsync = ref.watch(activeCategoriesStreamProvider);
    final archivedCategoriesAsync = ref.watch(archivedCategoriesStreamProvider);
    final archivedCategories =
        archivedCategoriesAsync.value ?? const <CategoryModel>[];

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.categoriesTitle(locale)),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Danh mục Chi'),
            Tab(text: 'Danh mục Thu'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_category_fab'),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        onPressed: () => _showCategoryDialog(context, null, _currentTabType),
        icon: const Icon(Icons.add),
        label: const Text('Thêm danh mục'),
      ),
      body: categoriesAsync.when(
        loading: () => const LoadingPlaceholder(),
        error: (err, _) => ErrorState(
          message: 'Lỗi tải danh mục: $err',
          onRetry: () => ref.invalidate(activeCategoriesStreamProvider),
        ),
        data: (allCategories) {
          final expenseCats = allCategories
              .where((c) => c.type == CategoryType.expense)
              .toList();
          final incomeCats = allCategories
              .where((c) => c.type == CategoryType.income)
              .toList();
          final archivedExpense = archivedCategories
              .where((c) => c.type == CategoryType.expense)
              .toList();
          final archivedIncome = archivedCategories
              .where((c) => c.type == CategoryType.income)
              .toList();

          return TabBarView(
            controller: _tabController,
            children: [
              _buildCategoryList(
                context,
                locale,
                expenseCats,
                archivedExpense,
                CategoryType.expense,
              ),
              _buildCategoryList(
                context,
                locale,
                incomeCats,
                archivedIncome,
                CategoryType.income,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCategoryList(
    BuildContext context,
    Locale locale,
    List<CategoryModel> items,
    List<CategoryModel> archivedItems,
    CategoryType type,
  ) {
    if (items.isEmpty && archivedItems.isEmpty) {
      return Padding(
        padding: AppSpacing.screenPadding,
        child: EmptyState(
          icon: Icons.category_outlined,
          message: 'Chưa có danh mục nào trong nhóm này.',
          actionLabel: 'Thêm danh mục',
          onActionPressed: () => _showCategoryDialog(context, null, type),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        88,
      ),
      children: [
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: EmptyState(
              icon: Icons.category_outlined,
              message: 'Chưa có danh mục hoạt động trong nhóm này.',
              actionLabel: 'Thêm danh mục',
              onActionPressed: () => _showCategoryDialog(context, null, type),
            ),
          )
        else
          ...items.map((cat) {
            final color = Color(cat.colorValue);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                padding: EdgeInsets.zero,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: color.withValues(alpha: 0.15),
                    foregroundColor: color,
                    child: Icon(_iconFromCode(cat.iconCode)),
                  ),
                  title: Text(
                    cat.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(type.label),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Tùy chọn danh mục',
                    onSelected: (val) async {
                      if (val == 'edit') {
                        await _showCategoryDialog(context, cat, cat.type);
                      } else if (val == 'delete') {
                        await _confirmDeleteOrArchiveCategory(context, cat);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'edit',
                        child: Text('Đổi tên / Sửa'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Xóa / Lưu trữ'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        if (archivedItems.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            '${AppStrings.archivedCategoriesTitle(locale)} (${archivedItems.length})',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.sm),
          ...archivedItems.map((cat) {
            final color = Color(cat.colorValue);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                padding: EdgeInsets.zero,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: color.withValues(alpha: 0.12),
                    foregroundColor: color,
                    child: Icon(_iconFromCode(cat.iconCode)),
                  ),
                  title: Text(cat.name),
                  subtitle: Text(type.label),
                  trailing: TextButton(
                    key: Key('restore_category_${cat.id}'),
                    onPressed: () async {
                      await ref
                          .read(financeRepositoryProvider)
                          .restoreCategory(cat.id);
                      await ref
                          .read(cloudSyncProvider.notifier)
                          .triggerAutoSyncIfEnabled();
                    },
                    child: Text(AppStrings.restoreLabel(locale)),
                  ),
                ),
              ),
            );
          }),
        ],
      ],
    );
  }

  Future<void> _confirmDeleteOrArchiveCategory(
    BuildContext context,
    CategoryModel category,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa / Lưu trữ danh mục'),
        content: Text(
          'Bạn có muốn xóa danh mục "${category.name}" không?\n'
          'Nếu danh mục đã có giao dịch, hệ thống sẽ chuyển vào lưu trữ thay vì xóa cứng.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.expenseFor(ctx),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Đồng ý'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await ref
          .read(financeRepositoryProvider)
          .deleteOrArchiveCategory(category.id);
      await ref.read(cloudSyncProvider.notifier).triggerAutoSyncIfEnabled();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã xóa / lưu trữ "${category.name}"')),
        );
      }
    }
  }

  Future<void> _showCategoryDialog(
    BuildContext context,
    CategoryModel? existing,
    CategoryType defaultType,
  ) async {
    final nameController = TextEditingController(text: existing?.name ?? '');
    var selectedType = existing?.type ?? defaultType;
    var selectedColor = existing?.colorValue ?? AppColors.categoryPalette.first;
    var selectedIconCode = existing?.iconCode ?? _icons.first.codePoint;
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setState) {
            return AlertDialog(
              title: Text(
                existing == null ? 'Thêm danh mục' : 'Chỉnh sửa danh mục',
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      key: const Key('category_name_input'),
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Tên danh mục',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<CategoryType>(
                      initialValue: selectedType,
                      decoration: const InputDecoration(
                        labelText: 'Nhóm danh mục',
                      ),
                      items: CategoryType.values
                          .map(
                            (t) => DropdownMenuItem(
                              value: t,
                              child: Text(t.label),
                            ),
                          )
                          .toList(),
                      onChanged: existing != null
                          ? null
                          : (val) {
                              if (val != null) {
                                setState(() => selectedType = val);
                              }
                            },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const Text('Màu sắc'),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      children: AppColors.categoryPalette.map((colorVal) {
                        final isSelected = selectedColor == colorVal;
                        return InkWell(
                          onTap: () => setState(() => selectedColor = colorVal),
                          child: CircleAvatar(
                            radius: 16,
                            backgroundColor: Color(colorVal),
                            child: isSelected
                                ? const Icon(
                                    Icons.check,
                                    size: 16,
                                    color: AppColors.onPrimary,
                                  )
                                : null,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const Text('Biểu tượng'),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      children: _icons.map((icon) {
                        final isSelected = selectedIconCode == icon.codePoint;
                        return IconButton.filledTonal(
                          tooltip: 'Chọn biểu tượng danh mục',
                          isSelected: isSelected,
                          onPressed: () =>
                              setState(() => selectedIconCode = icon.codePoint),
                          icon: Icon(icon),
                        );
                      }).toList(),
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        errorText!,
                        style: TextStyle(
                          color: Theme.of(ctx).colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  key: const Key('save_category_button'),
                  onPressed: () async {
                    final name = nameController.text.trim();
                    if (name.isEmpty) {
                      setState(() => errorText = 'Vui lòng nhập tên danh mục');
                      return;
                    }
                    final now = DateTime.now();
                    final model = CategoryModel(
                      id: existing?.id ?? const Uuid().v4(),
                      name: name,
                      type: selectedType,
                      colorValue: selectedColor,
                      iconCode: selectedIconCode,
                      isDefault: existing?.isDefault ?? false,
                      isArchived: existing?.isArchived ?? false,
                      createdAt: existing?.createdAt ?? now,
                      updatedAt: now,
                    );
                    await ref
                        .read(financeRepositoryProvider)
                        .saveCategory(model);
                    await ref
                        .read(cloudSyncProvider.notifier)
                        .triggerAutoSyncIfEnabled();
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                    }
                  },
                  child: const Text('Lưu'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
