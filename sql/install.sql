-- Script cài đặt toàn bộ CSDL bank_db theo đúng thứ tự phụ thuộc.
-- Cách chạy từ thư mục gốc của repository:
--   1) Chạy trực tiếp bằng dòng lệnh (trên MySQL 9.x cần thêm --commands để bật lệnh source khi chuyển hướng):
--        mysql -u root -p --commands --force < sql/install.sql
--   2) Hoặc mở mysql client tại thư mục gốc rồi gõ:
--        source sql/install.sql
-- Lưu ý: Lệnh source trong file này chỉ dùng được với mysql client dòng lệnh,
-- không dùng được trong một số công cụ đồ họa (như MySQL Workbench).

source sql/01_schema.sql
source sql/06_seed.sql
source sql/02_functions.sql
source sql/02_triggers.sql
source sql/03_procedures_admin.sql
source sql/03_procedures_money.sql
source sql/03_procedures_transfer.sql
source sql/04_reports.sql
source sql/05_security.sql
