-- ============================================================================
-- BANK_DB — Nhóm 5 (Câu 41 - 50) — Thành viên 5: Phân quyền RBAC & Quản trị ngân hàng
-- Cách chạy trên MySQL local:
--   1) Chạy sql/install.sql
--   2) Chạy demo/seed_analytics.sql
--   3) Chạy demo/05_phan_quyen_quan_tri.sql
-- Lưu ý chuẩn kế toán: Mọi thống kê tiền tệ đều tách riêng VND và USD
-- ============================================================================

USE bank_db;

-- Câu 41: Thống kê số lượng người dùng đang nắm giữ từng vai trò (ROLE)
-- Tác dụng thực tế: Quản trị viên nhân sự và bảo mật nắm được cơ cấu phân bổ người dùng theo vai trò CUSTOMER, TELLER, AUDITOR và ADMIN trong toàn hệ thống.
SELECT
    r.role_id,
    r.role_name,
    r.description,
    COUNT(ur.user_id) AS so_luong_nguoi_dung
FROM ROLE r
LEFT JOIN USER_ROLE ur ON ur.role_id = r.role_id
GROUP BY r.role_id, r.role_name, r.description
ORDER BY r.role_id;

-- Câu 42: Danh sách người dùng kiêm nhiệm từ 2 vai trò trở lên
-- Tác dụng thực tế: Chứng minh quan hệ N-N giữa APP_USER và ROLE đồng thời giúp bộ phận quản trị theo dõi những nhân sự/tài khoản đang có nhiều vai trò cùng lúc.
SELECT
    u.user_id,
    u.full_name,
    u.email,
    COUNT(ur.role_id) AS so_vai_tro,
    GROUP_CONCAT(r.role_name ORDER BY r.role_id SEPARATOR ', ') AS danh_sach_vai_tro
FROM APP_USER u
JOIN USER_ROLE ur ON ur.user_id = u.user_id
JOIN ROLE r ON r.role_id = ur.role_id
GROUP BY u.user_id, u.full_name, u.email
HAVING COUNT(ur.role_id) >= 2
ORDER BY so_vai_tro DESC, u.user_id;

-- Câu 43: Ma trận phân quyền chi tiết giữa Vai trò (ROLE) và Quyền hạn (PERMISSION)
-- Tác dụng thực tế: Tài liệu rà soát quyền định kỳ (Access Review) cho kiểm toán nội bộ: từng vai trò được thao tác trên tài nguyên (resource) và hành động (action) nào.
SELECT
    r.role_name,
    p.resource,
    p.action,
    CONCAT(p.resource, ':', p.action) AS ma_quyen
FROM ROLE r
JOIN ROLE_PERMISSION rp ON rp.role_id = r.role_id
JOIN PERMISSION p ON p.permission_id = rp.permission_id
ORDER BY r.role_id, p.resource, p.action;

-- Câu 44: Liệt kê những người dùng có quyền thực hiện chuyển tiền ('TRANSFER', 'EXECUTE')
-- Tác dụng thực tế: Mô phỏng cách ứng dụng hoặc thủ tục kiểm tra quyền thực tế đi xuyên qua 5 bảng (APP_USER -> USER_ROLE -> ROLE_PERMISSION -> PERMISSION).
SELECT DISTINCT
    u.user_id,
    u.full_name,
    u.email,
    p.resource,
    p.action
FROM APP_USER u
JOIN USER_ROLE ur ON ur.user_id = u.user_id
JOIN ROLE_PERMISSION rp ON rp.role_id = ur.role_id
JOIN PERMISSION p ON p.permission_id = rp.permission_id
WHERE p.resource = 'TRANSFER'
  AND p.action = 'EXECUTE'
ORDER BY u.user_id;

-- Câu 45: Tìm người dùng chưa được gán bất kỳ vai trò nào
-- Tác dụng thực tế: Kiểm tra lỗ hổng cấp quyền — phát hiện các tài khoản người dùng bị tạo sót vai trò (không thể thực hiện bất kỳ thao tác RBAC nào) để admin xử lý kịp thời.
SELECT
    u.user_id,
    u.full_name,
    u.email,
    u.created_at
FROM APP_USER u
LEFT JOIN USER_ROLE ur ON ur.user_id = u.user_id
WHERE ur.role_id IS NULL
ORDER BY u.user_id;

-- Câu 46: Kiểm tra nguyên tắc phân tách nhiệm vụ (Segregation of Duties - SoD)
-- Tác dụng thực tế: Kiểm toán bảo mật phát hiện người vừa có vai trò tác nghiệp (CUSTOMER hoặc TELLER) vừa có vai trò kiểm tra/quản trị (AUDITOR hoặc ADMIN) để kiểm soát rủi ro xung đột lợi ích.
SELECT
    u.user_id,
    u.full_name,
    u.email,
    GROUP_CONCAT(r.role_name ORDER BY r.role_id SEPARATOR ' + ') AS cap_vai_tro_kiem_nhiem
FROM APP_USER u
JOIN USER_ROLE ur ON ur.user_id = u.user_id
JOIN ROLE r ON r.role_id = ur.role_id
GROUP BY u.user_id, u.full_name, u.email
HAVING SUM(CASE WHEN r.role_name IN ('CUSTOMER', 'TELLER') THEN 1 ELSE 0 END) >= 1
   AND SUM(CASE WHEN r.role_name IN ('AUDITOR', 'ADMIN') THEN 1 ELSE 0 END) >= 1
ORDER BY u.user_id;

-- Câu 47: Bảng điều khiển tổng quan toàn ngân hàng theo từng loại tiền tệ (Executive Dashboard)
-- Tác dụng thực tế: Cung cấp góc nhìn nhanh cho Giám đốc ngân hàng: số tài khoản ACTIVE, tổng số dư huy động, tổng khối lượng chuyển khoản SUCCESS và số lệnh FAILED theo VND/USD.
WITH account_kpi AS (
    SELECT
        a.currency_code,
        COUNT(*) AS tong_tai_khoan,
        SUM(CASE WHEN a.status = 'ACTIVE' THEN 1 ELSE 0 END) AS tai_khoan_active,
        SUM(a.balance) AS tong_huy_dong
    FROM ACCOUNT a
    GROUP BY a.currency_code
),
transfer_kpi AS (
    SELECT
        af.currency_code,
        SUM(CASE WHEN t.status = 'SUCCESS' THEN 1 ELSE 0 END) AS so_lenh_success,
        SUM(CASE WHEN t.status = 'FAILED' THEN 1 ELSE 0 END) AS so_lenh_failed,
        SUM(CASE WHEN t.status = 'SUCCESS' THEN t.amount ELSE 0 END) AS khoi_luong_chuyen_thanh_cong
    FROM TRANSFER t
    JOIN ACCOUNT af ON af.account_number = t.from_account
    GROUP BY af.currency_code
)
SELECT
    ak.currency_code,
    ak.tong_tai_khoan,
    ak.tai_khoan_active,
    ak.tong_huy_dong,
    COALESCE(tk.so_lenh_success, 0) AS so_lenh_transfer_success,
    COALESCE(tk.so_lenh_failed, 0) AS so_lenh_transfer_failed,
    COALESCE(tk.khoi_luong_chuyen_thanh_cong, 0) AS tong_gia_tri_chuyen_thanh_cong
FROM account_kpi ak
LEFT JOIN transfer_kpi tk ON tk.currency_code = ak.currency_code
ORDER BY ak.currency_code;

-- Câu 48: Phân khúc khách hàng dựa trên tổng số dư VND
-- Tác dụng thực tế: Bộ phận kinh doanh chia tệp khách hàng thành 3 phân khúc (VIP >= 50 triệu, Tiềm năng 10 - <50 triệu, Phổ thông < 10 triệu) để phân bổ chính sách chăm sóc.
WITH customer_vnd AS (
    SELECT
        u.user_id,
        u.full_name,
        SUM(a.balance) AS tong_so_du_vnd
    FROM APP_USER u
    JOIN ACCOUNT a ON a.user_id = u.user_id
    WHERE a.currency_code = 'VND'
    GROUP BY u.user_id, u.full_name
)
SELECT
    CASE
        WHEN tong_so_du_vnd >= 50000000 THEN '1. VIP (>= 50M VND)'
        WHEN tong_so_du_vnd >= 10000000 THEN '2. Tiem nang (10M - <50M VND)'
        ELSE '3. Pho thong (< 10M VND)'
    END AS phan_khuc,
    COUNT(*) AS so_khach_hang,
    SUM(tong_so_du_vnd) AS tong_so_du_phan_khuc,
    ROUND(AVG(tong_so_du_vnd), 0) AS so_du_trung_binh
FROM customer_vnd
GROUP BY phan_khuc
ORDER BY phan_khuc;

-- Câu 49: Đánh giá mức độ tập trung tiền gửi của từng khách hàng so với tổng huy động từng loại tiền
-- Tác dụng thực tế: Bộ phận quản trị rủi ro thanh khoản đo xem có khách hàng nào đang nắm tỷ trọng quá lớn (>20-30%) tổng lượng tiền gửi của ngân hàng hay không.
WITH customer_balance AS (
    SELECT
        a.currency_code,
        u.user_id,
        u.full_name,
        SUM(a.balance) AS tong_so_du_khach_hang
    FROM ACCOUNT a
    JOIN APP_USER u ON u.user_id = a.user_id
    GROUP BY a.currency_code, u.user_id, u.full_name
)
SELECT
    cb.currency_code,
    cb.user_id,
    cb.full_name,
    cb.tong_so_du_khach_hang,
    SUM(cb.tong_so_du_khach_hang) OVER (PARTITION BY cb.currency_code) AS tong_huy_dong_toan_ngan_hang,
    ROUND(
        100.0 * cb.tong_so_du_khach_hang
        / NULLIF(SUM(cb.tong_so_du_khach_hang) OVER (PARTITION BY cb.currency_code), 0),
        2
    ) AS ty_trong_tap_trung_pct
FROM customer_balance cb
ORDER BY cb.currency_code, ty_trong_tap_trung_pct DESC;

-- Câu 50: Báo cáo tăng trưởng mở mới tài khoản theo tháng và loại tài khoản (kèm lũy kế)
-- Tác dụng thực tế: Ban giám đốc theo dõi tốc độ phát triển khách hàng mới theo từng tháng và số lượng tài khoản tích lũy qua thời gian của toàn ngân hàng.
WITH monthly_opened AS (
    SELECT
        DATE_FORMAT(a.opened_at, '%Y-%m') AS thang_mo,
        SUM(CASE WHEN a.account_type = 'CHECKING' THEN 1 ELSE 0 END) AS mo_moi_checking,
        SUM(CASE WHEN a.account_type = 'SAVINGS' THEN 1 ELSE 0 END) AS mo_moi_savings,
        COUNT(*) AS tong_mo_moi_thang
    FROM ACCOUNT a
    GROUP BY DATE_FORMAT(a.opened_at, '%Y-%m')
)
SELECT
    thang_mo,
    mo_moi_checking,
    mo_moi_savings,
    tong_mo_moi_thang,
    SUM(tong_mo_moi_thang) OVER (ORDER BY thang_mo) AS luy_ke_tai_khoan
FROM monthly_opened
ORDER BY thang_mo;
