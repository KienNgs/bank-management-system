-- ============================================================================
-- BANK_DB — Nhóm 1 (Câu 01 - 10) — Thành viên 1: Khách hàng & Tài khoản
-- Cách chạy trên MySQL local:
--   1) Chạy sql/install.sql
--   2) Chạy demo/seed_analytics.sql
--   3) Chạy demo/01_khach_hang_tai_khoan.sql
-- Lưu ý chuẩn kế toán: Mọi thống kê tiền tệ đều tách riêng VND và USD
-- ============================================================================

USE bank_db;

-- Câu 01: Danh sách toàn bộ tài khoản kèm thông tin chủ sở hữu và đơn vị tiền tệ
-- Tác dụng thực tế: Giao dịch viên hoặc bộ phận CSKH tra cứu nhanh số tài khoản, loại tài khoản, trạng thái và thông tin liên hệ khách hàng khi hỗ trợ tại quầy hoặc tổng đài.
SELECT
    a.account_number,
    u.user_id,
    u.full_name,
    u.email,
    u.phone,
    a.account_type,
    a.currency_code,
    c.symbol,
    a.balance,
    a.status,
    a.opened_at
FROM ACCOUNT a
JOIN APP_USER u ON u.user_id = a.user_id
JOIN CURRENCY c ON c.currency_code = a.currency_code
ORDER BY a.account_number;

-- Câu 02: Tổng số dư của từng khách hàng theo từng loại tiền tệ
-- Tác dụng thực tế: Nhân viên tư vấn tài chính xem tổng tài sản mà mỗi khách hàng đang nắm giữ tại ngân hàng, tách bạch giữa VND và USD để không cộng nhầm đơn vị tiền.
SELECT
    u.user_id,
    u.full_name,
    a.currency_code,
    COUNT(a.account_number) AS so_tai_khoan,
    SUM(a.balance) AS tong_so_du
FROM APP_USER u
JOIN ACCOUNT a ON a.user_id = u.user_id
GROUP BY u.user_id, u.full_name, a.currency_code
ORDER BY a.currency_code, tong_so_du DESC;

-- Câu 03: Top 5 khách hàng VIP có tổng số dư VND cao nhất
-- Tác dụng thực tế: Bộ phận Khách hàng ưu tiên (Priority Banking) xác định nhóm khách hàng nắm giữ tiền gửi VND lớn nhất để chăm sóc và đề xuất gói ưu đãi riêng.
SELECT
    u.user_id,
    u.full_name,
    u.email,
    COUNT(a.account_number) AS so_tai_khoan_vnd,
    SUM(a.balance) AS tong_so_du_vnd
FROM APP_USER u
JOIN ACCOUNT a ON a.user_id = u.user_id
WHERE a.currency_code = 'VND'
GROUP BY u.user_id, u.full_name, u.email
ORDER BY tong_so_du_vnd DESC
LIMIT 5;

-- Câu 04: Danh sách khách hàng sở hữu từ 2 tài khoản trở lên
-- Tác dụng thực tế: Phân tích hành vi khách hàng sử dụng nhiều sản phẩm cùng lúc (ví dụ vừa có tài khoản thanh toán CHECKING, vừa mở sổ tiết kiệm SAVINGS hoặc tài khoản USD).
SELECT
    u.user_id,
    u.full_name,
    COUNT(a.account_number) AS tong_tai_khoan,
    GROUP_CONCAT(
        CONCAT(a.account_number, ' (', a.account_type, '-', a.currency_code, ')')
        ORDER BY a.account_number SEPARATOR '; '
    ) AS chi_tiet_tai_khoan
FROM APP_USER u
JOIN ACCOUNT a ON a.user_id = u.user_id
GROUP BY u.user_id, u.full_name
HAVING COUNT(a.account_number) >= 2
ORDER BY tong_tai_khoan DESC, u.user_id;

-- Câu 05: Khách hàng đã đăng ký hồ sơ nhưng chưa mở tài khoản nào
-- Tác dụng thực tế: Bộ phận marketing và kích hoạt người dùng mới (Onboarding) tìm các hồ sơ chưa phát sinh tài khoản để gửi nhắc nhở hoàn tất thủ tục mở thẻ/tài khoản.
SELECT
    u.user_id,
    u.full_name,
    u.email,
    u.phone,
    u.created_at
FROM APP_USER u
LEFT JOIN ACCOUNT a ON a.user_id = u.user_id
WHERE a.account_number IS NULL
ORDER BY u.created_at DESC;

-- Câu 06: Thống kê số lượng tài khoản và tổng số dư theo trạng thái và loại tiền tệ
-- Tác dụng thực tế: Ban điều hành theo dõi tỷ trọng tài khoản đang hoạt động (ACTIVE), đang bị phong tỏa (FROZEN) hoặc đã đóng (CLOSED) và lượng tiền tương ứng.
SELECT
    a.currency_code,
    a.status,
    COUNT(*) AS so_tai_khoan,
    SUM(a.balance) AS tong_so_du
FROM ACCOUNT a
GROUP BY a.currency_code, a.status
ORDER BY a.currency_code, a.status;

-- Câu 07: Cơ cấu tài khoản thanh toán (CHECKING) và tiết kiệm (SAVINGS) theo từng loại tiền
-- Tác dụng thực tế: Bộ phận quản lý sản phẩm đánh giá tỷ lệ vốn không kỳ hạn (CASA - CHECKING) so với tiền gửi tiết kiệm (SAVINGS) trên tổng huy động từng loại tiền.
SELECT
    a.currency_code,
    a.account_type,
    COUNT(*) AS so_tai_khoan,
    SUM(a.balance) AS tong_so_du,
    ROUND(
        100.0 * SUM(a.balance) / NULLIF(SUM(SUM(a.balance)) OVER (PARTITION BY a.currency_code), 0),
        2
    ) AS ty_trong_phan_tram
FROM ACCOUNT a
GROUP BY a.currency_code, a.account_type
ORDER BY a.currency_code, a.account_type;

-- Câu 08: Danh sách tài khoản đang bị đóng băng (FROZEN) hoặc đã đóng (CLOSED)
-- Tác dụng thực tế: Giao dịch viên và bộ phận tuân thủ rà soát các tài khoản bị hạn chế giao dịch để xử lý yêu cầu mở khóa, tất toán hoặc kiểm tra hồ sơ khiếu nại.
SELECT
    a.account_number,
    u.full_name,
    u.phone,
    a.account_type,
    a.currency_code,
    a.balance,
    a.status,
    a.opened_at
FROM ACCOUNT a
JOIN APP_USER u ON u.user_id = a.user_id
WHERE a.status IN ('FROZEN', 'CLOSED')
ORDER BY a.status, a.account_number;

-- Câu 09: Tìm tài khoản "ngủ đông" (số dư bằng 0 hoặc chưa từng phát sinh biến động sổ cái)
-- Tác dụng thực tế: Ngân hàng rà soát các tài khoản không hoạt động (Dormant Accounts) để thông báo khách hàng, thu phí duy trì hoặc thực hiện đóng tài khoản rác định kỳ.
SELECT
    a.account_number,
    u.full_name,
    a.currency_code,
    a.account_type,
    a.balance,
    a.status,
    a.opened_at
FROM ACCOUNT a
JOIN APP_USER u ON u.user_id = a.user_id
WHERE a.balance = 0
   OR NOT EXISTS (
       SELECT 1
       FROM BALANCE_HISTORY bh
       WHERE bh.account_number = a.account_number
   )
ORDER BY a.account_number;

-- Câu 10: Xếp hạng số dư tài khoản trong từng loại tiền tệ
-- Tác dụng thực tế: Lập bảng xếp hạng giá trị tài khoản tách riêng theo từng đơn vị tiền tệ (VND riêng, USD riêng) phục vụ báo cáo phân tầng tài sản.
SELECT
    a.currency_code,
    DENSE_RANK() OVER (PARTITION BY a.currency_code ORDER BY a.balance DESC) AS thu_hang,
    a.account_number,
    u.full_name,
    a.account_type,
    a.balance,
    a.status
FROM ACCOUNT a
JOIN APP_USER u ON u.user_id = a.user_id
ORDER BY a.currency_code, thu_hang, a.account_number;
