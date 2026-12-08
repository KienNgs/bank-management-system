-- Thứ tự nạp: sau 01_schema.sql, 06_seed.sql, 02_functions.sql, 02_triggers.sql,
-- 03_procedures_admin.sql, 03_procedures_money.sql, 03_procedures_transfer.sql và 04_reports.sql.
-- Phân quyền mức MySQL (NFR3): người dùng ứng dụng không thao tác trực tiếp lên bảng,
-- mọi thay đổi dữ liệu đi qua thủ tục lưu trữ được cấp EXECUTE theo nguyên tắc tối thiểu.
-- File này cần chạy bằng tài khoản có quyền quản trị (root) và chạy lại được nhiều lần.

USE bank_db;

-- 1) Tạo 4 MySQL role (tên khác với bảng ROLE của CSDL)
CREATE ROLE IF NOT EXISTS 'role_customer', 'role_teller', 'role_auditor', 'role_admin';

-- 2) Không cấp quyền SELECT/INSERT/UPDATE/DELETE nào trên bảng của bank_db cho các role.
-- Ý đồ này được thể hiện bằng việc chỉ cấp EXECUTE theo từng thủ tục ở mục 3 (không có GRANT ... ON bank_db.*).
-- Lưu ý: không dùng REVOKE ALL ... ON bank_db.* vì MySQL báo lỗi 1141 khi chưa có quyền nào được cấp ở mức CSDL.

-- 3) Cấp EXECUTE trên từng thủ tục theo vai trò
-- CUSTOMER: chuyển tiền và xem báo cáo của mình
GRANT EXECUTE ON PROCEDURE bank_db.sp_transfer          TO 'role_customer';
GRANT EXECUTE ON PROCEDURE bank_db.sp_account_statement TO 'role_customer';
GRANT EXECUTE ON PROCEDURE bank_db.sp_search_transfers  TO 'role_customer';

-- TELLER: mở tài khoản, nạp, rút và xem báo cáo
GRANT EXECUTE ON PROCEDURE bank_db.sp_open_account      TO 'role_teller';
GRANT EXECUTE ON PROCEDURE bank_db.sp_deposit           TO 'role_teller';
GRANT EXECUTE ON PROCEDURE bank_db.sp_withdraw          TO 'role_teller';
GRANT EXECUTE ON PROCEDURE bank_db.sp_account_statement TO 'role_teller';
GRANT EXECUTE ON PROCEDURE bank_db.sp_search_transfers  TO 'role_teller';

-- AUDITOR: chỉ đọc (báo cáo và view đối soát), tuyệt đối không có quyền ghi
GRANT EXECUTE ON PROCEDURE bank_db.sp_account_statement TO 'role_auditor';
GRANT EXECUTE ON PROCEDURE bank_db.sp_search_transfers  TO 'role_auditor';
GRANT SELECT  ON bank_db.v_balance_mismatch             TO 'role_auditor';

-- ADMIN: quản lý người dùng, tài khoản và vai trò
GRANT EXECUTE ON PROCEDURE bank_db.sp_register_user      TO 'role_admin';
GRANT EXECUTE ON PROCEDURE bank_db.sp_open_account       TO 'role_admin';
GRANT EXECUTE ON PROCEDURE bank_db.sp_set_account_status TO 'role_admin';
GRANT EXECUTE ON PROCEDURE bank_db.sp_assign_role        TO 'role_admin';

-- 4) Tài khoản demo (chỉ dùng cho demo, đổi mật khẩu khi triển khai thật)
CREATE USER IF NOT EXISTS 'app_customer'@'localhost' IDENTIFIED BY 'Demo_only_1';
CREATE USER IF NOT EXISTS 'app_teller'@'localhost'   IDENTIFIED BY 'Demo_only_2';
CREATE USER IF NOT EXISTS 'app_auditor'@'localhost'  IDENTIFIED BY 'Demo_only_3';
CREATE USER IF NOT EXISTS 'app_admin'@'localhost'    IDENTIFIED BY 'Demo_only_4';

-- Gán role cho từng tài khoản (không cấp quyền trực tiếp cho tài khoản)
GRANT 'role_customer' TO 'app_customer'@'localhost';
GRANT 'role_teller'   TO 'app_teller'@'localhost';
GRANT 'role_auditor'  TO 'app_auditor'@'localhost';
GRANT 'role_admin'    TO 'app_admin'@'localhost';

-- Bắt buộc đặt role mặc định, nếu không role không được kích hoạt khi đăng nhập
SET DEFAULT ROLE 'role_customer' TO 'app_customer'@'localhost';
SET DEFAULT ROLE 'role_teller'   TO 'app_teller'@'localhost';
SET DEFAULT ROLE 'role_auditor'  TO 'app_auditor'@'localhost';
SET DEFAULT ROLE 'role_admin'    TO 'app_admin'@'localhost';

-- 5) Ghi chú về SQL SECURITY: các thủ tục và view trong dự án không khai báo SQL SECURITY INVOKER,
-- nên chạy theo SQL SECURITY DEFINER (mặc định); người gọi chỉ cần EXECUTE (hoặc SELECT trên view),
-- không cần quyền trên bảng hay trên hàm fn_has_permission / fn_owns_account.

-- 6) Giới hạn đã biết: p_actor_id do tầng ứng dụng đã xác thực người dùng cuối truyền vào; tầng cơ sở dữ liệu
-- không xác thực người dùng cuối (đăng nhập/phiên nằm ngoài phạm vi theo đề). Trong triển khai thật, mỗi tài khoản
-- MySQL ở trên là tài khoản dịch vụ của backend, không phải tài khoản của từng khách hàng.
