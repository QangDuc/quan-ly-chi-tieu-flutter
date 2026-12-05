/// Cấu hình mặc định cho Supabase Project thật (URL & Anon Public Key).
/// Lưu ý bảo mật: chỉ chứa Publishable/Anon Key công khai (bảo vệ bằng RLS trên PostgreSQL),
/// tuyệt đối KHÔNG lưu service_role key hay Database Password trong mã nguồn ứng dụng.
class SupabaseConfig {
  SupabaseConfig._();

  static const String defaultUrl = 'https://maonlsmvppgoyhazhsrq.supabase.co';
  static const String defaultAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im1hb25sc212cHBnb3loYXpoc3JxIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTY0ODg1NDcsImV4cCI6MjExMjA2NDU0N30.R-54PofClBUy3AcjwJ7totzT5zZPESNbZGp-dbjo5z8';
}
