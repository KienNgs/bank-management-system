-- ============================================================================
-- BANK_DB — Nhóm 2 (Câu 11 - 20) — Thành viên 2: Chuyển tiền & Dòng tiền
-- Cách chạy trên MySQL local:
--   1) Chạy sql/install.sql
--   2) Chạy demo/seed_analytics.sql
--   3) Chạy demo/02_chuyen_tien_dong_tien.sql
-- Lưu ý chuẩn kế toán: Mọi thống kê tiền tệ đều tách riêng VND và USD
-- ============================================================================

USE bank_db;

-- Câu 11: Nhật ký chuyển tiền thành công kèm tên chủ tài khoản gửi và nhận
-- Tác dụng thực tế: Bộ phận tra soát giao dịch xem chi tiết từng lệnh chuyển khoản hoàn tất để giải đáp khách hàng khi đối chiếu mã giao dịch và nội dung chuyển khoản.
SELECT
    t.transfer_id,
    t.created_at,
    t.from_account,
    uf.full_name AS nguoi_gui,
    t.to_account,
    ut.full_name AS nguoi_nhan,
    af.currency_code,
    t.amount,
    t.description
FROM TRANSFER t
JOIN ACCOUNT af ON af.account_number = t.from_account
JOIN APP_USER uf ON uf.user_id = af.user_id
JOIN ACCOUNT at_acc ON at_acc.account_number = t.to_account
JOIN APP_USER ut ON ut.user_id = at_acc.user_id
WHERE t.status = 'SUCCESS'
ORDER BY t.created_at DESC, t.transfer_id DESC;

-- Câu 12: Thống kê tỷ lệ giao dịch chuyển tiền thành công và thất bại toàn hệ thống
-- Tác dụng thực tế: Đội ngũ vận hành (Operations/SRE) theo dõi chỉ số sức khỏe hệ thống thanh toán; tỷ lệ FAILED tăng đột biến là dấu hiệu lỗi kết nối hoặc người dùng thao tác sai nhiều.
SELECT
    COUNT(*) AS tong_lenh_chuyen,
    SUM(CASE WHEN status = 'SUCCESS' THEN 1 ELSE 0 END) AS so_lenh_thanh_cong,
    SUM(CASE WHEN status = 'FAILED' THEN 1 ELSE 0 END) AS so_lenh_that_bai,
    ROUND(100.0 * SUM(CASE WHEN status = 'SUCCESS' THEN 1 ELSE 0 END) / COUNT(*), 2) AS ty_le_thanh_cong_pct,
    ROUND(100.0 * SUM(CASE WHEN status = 'FAILED' THEN 1 ELSE 0 END) / COUNT(*), 2) AS ty_le_that_bai_pct
FROM TRANSFER;

-- Câu 13: Lưu lượng và giá trị chuyển tiền thành công theo từng tháng và loại tiền tệ
-- Tác dụng thực tế: Ban lãnh đạo phân tích xu hướng tăng trưởng giao dịch theo tháng (ví dụ cao điểm cuối năm) để hoạch định hạ tầng và thanh khoản.
SELECT
    DATE_FORMAT(t.created_at, '%Y-%m') AS thang,
    af.currency_code,
    COUNT(*) AS so_giao_dich_thanh_cong,
    SUM(t.amount) AS tong_gia_tri_chuyen,
    ROUND(AVG(t.amount), 2) AS gia_tri_trung_binh
FROM TRANSFER t
JOIN ACCOUNT af ON af.account_number = t.from_account
WHERE t.status = 'SUCCESS'
GROUP BY DATE_FORMAT(t.created_at, '%Y-%m'), af.currency_code
ORDER BY thang, af.currency_code;

-- Câu 14: Top 5 tài khoản chuyển tiền đi nhiều nhất (theo giá trị SUCCESS)
-- Tác dụng thực tế: Nhận diện các tài khoản có nhu cầu chi tiêu/thanh toán đi lớn nhất (ví dụ doanh nghiệp trả lương, khách hàng thương mại) để thiết kế gói miễn phí chuyển khoản.
SELECT
    t.from_account,
    u.full_name AS chu_tai_khoan,
    a.currency_code,
    COUNT(*) AS so_lan_chuyen_di,
    SUM(t.amount) AS tong_tien_chuyen_di
FROM TRANSFER t
JOIN ACCOUNT a ON a.account_number = t.from_account
JOIN APP_USER u ON u.user_id = a.user_id
WHERE t.status = 'SUCCESS'
GROUP BY t.from_account, u.full_name, a.currency_code
ORDER BY a.currency_code, tong_tien_chuyen_di DESC
LIMIT 5;

-- Câu 15: Phân khúc giá trị giao dịch chuyển tiền thành công (Nhỏ / Trung bình / Lớn) theo loại tiền tệ
-- Tác dụng thực tế: Giúp ngân hàng nắm cơ cấu giá trị giao dịch (chi tiêu lẻ hay thanh toán lớn) để thiết kế hạn mức xác thực OTP và chính sách phí chuyển khoản phù hợp.
SELECT
    af.currency_code,
    CASE
        WHEN af.currency_code = 'VND' AND t.amount < 1000000 THEN 'Nho (< 1 trieu VND)'
        WHEN af.currency_code = 'VND' AND t.amount < 5000000 THEN 'Trung binh (1 - <5 trieu VND)'
        WHEN af.currency_code = 'VND' THEN 'Lon (>= 5 trieu VND)'
        WHEN af.currency_code = 'USD' AND t.amount < 20000 THEN 'Nho (< 200 USD)'
        WHEN af.currency_code = 'USD' AND t.amount < 100000 THEN 'Trung binh (200 - <1.000 USD)'
        ELSE 'Lon (>= 1.000 USD)'
    END AS phan_khuc_gia_tri,
    COUNT(*) AS so_giao_dich,
    SUM(t.amount) AS tong_gia_tri
FROM TRANSFER t
JOIN ACCOUNT af ON af.account_number = t.from_account
WHERE t.status = 'SUCCESS'
GROUP BY af.currency_code, phan_khuc_gia_tri
ORDER BY af.currency_code, tong_gia_tri DESC;

-- Câu 16: Báo cáo dòng tiền chuyển khoản ròng (Tổng nhận - Tổng chuyển) của từng tài khoản
-- Tác dụng thực tế: Đánh giá tài khoản nào đang là nguồn hút tiền ròng (Net Inflow > 0) và tài khoản nào chi ròng (Net Inflow < 0) qua kênh chuyển khoản.
WITH out_flow AS (
    SELECT from_account AS account_number, SUM(amount) AS tong_chuyen_di
    FROM TRANSFER
    WHERE status = 'SUCCESS'
    GROUP BY from_account
),
in_flow AS (
    SELECT to_account AS account_number, SUM(amount) AS tong_nhan_ve
    FROM TRANSFER
    WHERE status = 'SUCCESS'
    GROUP BY to_account
)
SELECT
    a.account_number,
    u.full_name,
    a.currency_code,
    COALESCE(i.tong_nhan_ve, 0) AS tong_nhan_chuyen_khoan,
    COALESCE(o.tong_chuyen_di, 0) AS tong_chuyen_di,
    COALESCE(i.tong_nhan_ve, 0) - COALESCE(o.tong_chuyen_di, 0) AS dong_tien_rong_chuyen_khoan
FROM ACCOUNT a
JOIN APP_USER u ON u.user_id = a.user_id
LEFT JOIN in_flow i ON i.account_number = a.account_number
LEFT JOIN out_flow o ON o.account_number = a.account_number
WHERE COALESCE(i.tong_nhan_ve, 0) > 0 OR COALESCE(o.tong_chuyen_di, 0) > 0
ORDER BY a.currency_code, dong_tien_rong_chuyen_khoan DESC;

-- Câu 17: Lọc các giao dịch chuyển tiền giá trị lớn để giám sát vận hành
-- Tác dụng thực tế: Bộ phận phòng chống rửa tiền (AML) và quản lý rủi ro theo dõi các lệnh chuyển từ 5.000.000 VND hoặc từ 1.000 USD (100.000 cents) trở lên.
SELECT
    t.transfer_id,
    t.created_at,
    af.currency_code,
    t.amount,
    t.from_account,
    uf.full_name AS nguoi_gui,
    t.to_account,
    ut.full_name AS nguoi_nhan,
    t.description
FROM TRANSFER t
JOIN ACCOUNT af ON af.account_number = t.from_account
JOIN APP_USER uf ON uf.user_id = af.user_id
JOIN ACCOUNT at_acc ON at_acc.account_number = t.to_account
JOIN APP_USER ut ON ut.user_id = at_acc.user_id
WHERE t.status = 'SUCCESS'
  AND (
      (af.currency_code = 'VND' AND t.amount >= 5000000)
      OR (af.currency_code = 'USD' AND t.amount >= 100000)
  )
ORDER BY af.currency_code, t.amount DESC;

-- Câu 18: Tìm các cặp tài khoản có giao dịch chuyển tiền qua lại 2 chiều (A -> B và B -> A)
-- Tác dụng thực tế: Hỗ trợ vừa phát hiện mối quan hệ giao dịch thân thiết (bạn bè/đối tác thanh toán qua lại), vừa hỗ trợ kiểm toán rà soát dấu hiệu luân chuyển tiền vòng tròn.
SELECT
    t1.from_account AS tai_khoan_a,
    t1.to_account AS tai_khoan_b,
    a.currency_code,
    COUNT(*) AS so_lenh_a_sang_b,
    SUM(t1.amount) AS tong_tien_a_sang_b
FROM TRANSFER t1
JOIN ACCOUNT a ON a.account_number = t1.from_account
WHERE t1.status = 'SUCCESS'
  AND EXISTS (
      SELECT 1
      FROM TRANSFER t2
      WHERE t2.status = 'SUCCESS'
        AND t2.from_account = t1.to_account
        AND t2.to_account = t1.from_account
  )
GROUP BY t1.from_account, t1.to_account, a.currency_code
ORDER BY t1.from_account, t1.to_account;

-- Câu 19: Phân tích lưu lượng chuyển tiền theo khung giờ trong ngày
-- Tác dụng thực tế: Xác định giờ cao điểm (Peak Hours) trong ngày để đội kỹ thuật tối ưu tài nguyên DB và lên lịch bảo trì vào khung giờ thấp điểm.
SELECT
    HOUR(t.created_at) AS khung_gio,
    COUNT(*) AS tong_giao_dich,
    SUM(CASE WHEN t.status = 'SUCCESS' THEN 1 ELSE 0 END) AS giao_dich_thanh_cong,
    SUM(CASE WHEN t.status = 'FAILED' THEN 1 ELSE 0 END) AS giao_dich_that_bai
FROM TRANSFER t
GROUP BY HOUR(t.created_at)
ORDER BY khung_gio;

-- Câu 20: Lấy giao dịch chuyển tiền đi gần nhất của từng tài khoản
-- Tác dụng thực tế: Hiển thị trạng thái giao dịch mới nhất ngay trên màn hình lịch sử nhanh của khách hàng hoặc tổng đài viên khi khách hàng vừa bấm chuyển tiền xong.
WITH ranked_transfers AS (
    SELECT
        t.transfer_id,
        t.from_account,
        t.to_account,
        t.amount,
        t.status,
        t.description,
        t.created_at,
        ROW_NUMBER() OVER (
            PARTITION BY t.from_account
            ORDER BY t.created_at DESC, t.transfer_id DESC
        ) AS rn
    FROM TRANSFER t
)
SELECT
    rt.from_account,
    uf.full_name AS nguoi_gui,
    rt.transfer_id,
    rt.to_account,
    rt.amount,
    af.currency_code,
    rt.status,
    rt.description,
    rt.created_at
FROM ranked_transfers rt
JOIN ACCOUNT af ON af.account_number = rt.from_account
JOIN APP_USER uf ON uf.user_id = af.user_id
WHERE rt.rn = 1
ORDER BY rt.created_at DESC;
