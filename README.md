# Ứng dụng Quản lý Chi tiêu Cá nhân (Expense Manager)

Đồ án môn lập trình đa nền tảng **Flutter (Dart 3, Material 3, mục tiêu Android)** được thiết kế theo hướng **ưu tiên tính đúng đắn của nghiệp vụ tài chính**, lưu trữ cục bộ bằng **Drift (SQLite)** và quản lý trạng thái bằng **Flutter Riverpod**.

---

## 1. Công nghệ & Thư viện sử dụng

- **Nền tảng**: Flutter (Dart 3), Material 3, mục tiêu Android (`vn.edu.doan.expense_manager`).
- **State Management & Điều hướng**: `flutter_riverpod`, `go_router`.
- **Cơ sở dữ liệu**: `drift`, `sqlite3_flutter_libs`, `path_provider`, `path`.
- **Giao diện, Font & Biểu đồ**: `google_fonts` (Be Vietnam Pro), `fl_chart`, `intl` (`vi_VN`), `uuid`.
- **Thông báo, Bảo mật & Xuất báo cáo**: `flutter_local_notifications`, `local_auth`, `csv`, `share_plus`.
- **Nâng cao**: `google_mlkit_text_recognition`, `image_picker`, `workmanager`, và **Cloud Sync qua Supabase Auth + PostgreSQL REST API** (`supabase/schema.sql`).

---

## 2. Kiến trúc Feature-First

```text
lib/
├── core/
│   ├── constants/        # Bảng màu chuẩn (#F6F7F4, #0F7B5F, #0F3D31, #C2410C, #A16207, #1D4ED8)
│   ├── localization/     # Đa ngôn ngữ Tiếng Việt (vi_VN) / Tiếng Anh (en_US)
│   ├── providers/        # Riverpod StreamProviders kết nối dữ liệu thời gian thực
│   ├── router/           # Cấu hình GoRouter & StatefulShellRoute 5 mục
│   ├── services/         # Thông báo ngân sách (80%/100%) & Khóa ứng dụng (local_auth)
│   ├── theme/            # Material 3 Light / Dark Theme (Be Vietnam Pro, nút >= 48dp)
│   ├── utils/            # Định dạng tiền int -> 1.500.000 ₫ (CurrencyFormatter)
│   └── widgets/          # MainShellScaffold với nút [+] ở chính giữa
├── data/
│   ├── database/         # Bảng Drift (Accounts, Categories, Transactions, Budgets, RecurringRules), DAO, Migration, SeedData
│   └── repositories/     # DriftFinanceRepository
├── domain/
│   ├── models/           # Mô hình nghiệp vụ thuần
│   ├── repositories/     # FinanceRepository (Abstract interface)
│   └── services/         # FinanceCalculator (Bộ hàm thuần duy nhất dùng chung cho mọi màn hình)
└── features/
    ├── overview/         # Màn Tổng quan (Thẻ số dư, Thu/Chi tháng, Chip ví, PieChart, Giao dịch gần đây)
    ├── transactions/     # Thêm/Sửa giao dịch, Bàn phím tính (+ - =), Nhóm theo ngày, Vuốt xóa & Hoàn tác, Định kỳ & OCR Hóa đơn
    ├── categories/       # Quản lý Danh mục Chi / Thu riêng biệt
    ├── budgets/          # Quản lý Ngân sách, Thanh tiến độ (vàng 80%, đỏ 100%), Dự báo vượt ngân sách
    ├── reports/          # Báo cáo thống kê (Tuần/Tháng/Năm/Tùy chọn), PieChart, BarChart 6 tháng, Xuất CSV
    ├── accounts/         # Quản lý Tài khoản & Ví, Chuyển tiền nội bộ giữa các ví
    ├── cloud_sync/       # Đồng bộ đám mây Supabase (Auth + PostgreSQL Last-Write-Wins)
    └── settings/         # Cài đặt Dark Mode, Đa ngôn ngữ vi/en, Khóa ứng dụng local_auth, Cloud Sync
```

---

## 3. Quy tắc Nghiệp vụ Cốt lõi & Bộ số Kiểm thử Chuẩn

1. **Tiền tệ**: Lưu hoàn toàn bằng `int` (đơn vị đồng), **không dùng `double`**. Hiển thị chuẩn `1.500.000 ₫` (`intl`, locale `vi_VN`).
2. **Hàm thuần tập trung (`FinanceCalculator`)**: Toàn bộ số dư ví, tổng tài sản, thu/chi tháng, tiến độ ngân sách, dự báo cuối tháng và tỷ lệ tiết kiệm đều tính từ một bộ hàm thuần duy nhất.
3. **Số dư ví động**: Không lưu cứng; luôn tính `= initialBalance + thu − chi + chuyển vào − chuyển ra` (bỏ qua bản ghi đã xóa mềm `deleted_at != null`).
4. **Chuyển khoản nội bộ**: `ví nguồn != ví đích`, không gắn danh mục, **không tính vào thu hay chi**.
5. **Bảo toàn lịch sử**: Danh mục hoặc ví đã có giao dịch phát sinh khi xóa sẽ tự động chuyển sang trạng thái lưu trữ (`isArchived = true`), không xóa cứng.
6. **Cảnh báo số dư âm**: Giao dịch chi hoặc chuyển khoản làm số dư ví âm sẽ hiển thị hộp thoại cảnh báo xác nhận, ngoại trừ ví loại **Thẻ tín dụng (`credit`)**.
7. **Ngân sách & Dự báo**:
   - Ràng buộc duy nhất `(category_id, month, year)`, chỉ tính giao dịch **Chi**.
   - Cảnh báo vàng từ `80%`, đỏ từ `100%`; thanh tiến độ giới hạn ở `100%` nhưng hiển thị rõ số tiền vượt.
   - Dự báo cuối tháng `= chi đến nay ÷ số ngày đã qua × số ngày trong tháng` (ẩn khi mới qua dưới 4 ngày).
8. **Tỷ lệ tiết kiệm**: `= (thu − chi) ÷ thu`; khi `thu = 0` hiển thị `"—"`, không chia cho 0.
9. **Bộ số kiểm thử tự động trong Unit & Widget Test**:
   - 3 ví: `1.200.000 + 15.450.000 + 8.200.000 = 24.850.000 ₫`
   - Chi tháng: `6.420.000 ₫` (Ăn uống `2.568.000 ₫`, Di chuyển `1.605.000 ₫`, Giải trí `1.284.000 ₫`, Hóa đơn `963.000 ₫`)
   - Ngân sách: `3.000.000 / 2.000.000 / 1.000.000 / 2.000.000` (Tổng `8.000.000 ₫`, còn lại `1.580.000 ₫`)
   - Thu tháng: `18.000.000 ₫` → Tỷ lệ tiết kiệm `64%`
   - Dự báo tại ngày 16 chạm hạn mức `8.000.000 ₫` vào ngày `20`.

---

## 4. Hướng dẫn Chạy Ứng dụng & Kiểm thử

```bash
# 1. Cài đặt các package
flutter pub get

# 2. Sinh mã Drift Database (nếu sửa bảng/DAO)
dart run build_runner build --delete-conflicting-outputs

# 3. Kiểm tra định dạng và phân tích tĩnh
dart format .
flutter analyze

# 4. Chạy toàn bộ Unit Test & Widget Test (Giai đoạn 0 -> Giai đoạn 13: 52 bài test)
flutter test --concurrency=1

# 5. Chạy ứng dụng trên thiết bị / máy ảo Android
flutter run
```

---

## 5. Thiết lập Cloud Sync với Supabase (Auth + PostgreSQL)

1. Tạo một Project miễn phí trên [Supabase](https://supabase.com/).
2. Mở **SQL Editor** trên Supabase Dashboard và chạy toàn bộ nội dung file `supabase/schema.sql` để tạo 5 bảng (`accounts`, `categories`, `recurring_rules`, `budgets`, `transactions`) cùng **Row Level Security (RLS)**.
3. Trong ứng dụng: vào **Cài đặt → Đồng bộ đám mây (Supabase)** → bấm icon cấu hình (góc phải trên) để nhập `Supabase Project URL` và `Supabase Anon Key` (hoặc giữ chế độ **Demo Cloud nội bộ** khi chạy thử offline/bảo vệ đồ án).
4. Đăng ký hoặc đăng nhập tài khoản và bấm **Đồng bộ ngay (Push & Pull)** để đồng bộ 2 chiều (Last-Write-Wins theo `updated_at`).
