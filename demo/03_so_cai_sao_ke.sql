-- ============================================================================
-- BANK_DB — Nhóm 3 (Câu 21 - 30) — Thành viên 3: Sổ cái & Sao kê tài khoản
-- Cách chạy trên MySQL local:
--   1) Chạy sql/install.sql
--   2) Chạy demo/seed_analytics.sql
--   3) Chạy demo/03_so_cai_sao_ke.sql
-- Lưu ý chuẩn kế toán: Mọi thống kê tiền tệ đều tách riêng VND và USD
-- ============================================================================

USE bank_db;

-- Câu 21: Xuất sao kê chi tiết của một tài khoản cụ thể (ví dụ 1000000001)
-- Tác dụng thực tế: In sao kê giao dịch chuẩn ngân hàng cho khách hàng (dùng xin visa, đối chiếu công nợ hoặc giải trình tài chính), sắp xếp chính xác theo thứ tự bút toán entry_no.
SELECT
    bh.entry_no,
    bh.changed_at,
    bh.entry_type,
    bh.change_amount,
    bh.balance_before,
    bh.balance_after,
    bh.transfer_id,
    COALESCE(t.description, CONCAT('Giao dich tai quay - ', bh.entry_type)) AS dien_giai
FROM BALANCE_HISTORY bh
LEFT JOIN TRANSFER t ON t.transfer_id = bh.transfer_id
WHERE bh.account_number = '1000000001'
ORDER BY bh.entry_no ASC;

-- Câu 22: Tổng hợp khối lượng biến động sổ cái theo loại bút toán và loại tiền tệ
-- Tác dụng thực tế: Kế toán trưởng xem bức tranh tổng hợp các kênh làm thay đổi số dư toàn ngân hàng (Nạp tiền, Rút tiền, Chuyển đi, Nhận chuyển khoản).
SELECT
    a.currency_code,
    bh.entry_type,
    COUNT(*) AS so_but_toan,
    SUM(
        CASE
            WHEN bh.entry_type IN ('CREDIT', 'DEPOSIT') THEN bh.change_amount
            ELSE -bh.change_amount
        END
    ) AS tong_bien_dong_co_dau,
    SUM(bh.change_amount) AS tong_gia_tri_tuyet_doi
FROM BALANCE_HISTORY bh
JOIN ACCOUNT a ON a.account_number = bh.account_number
GROUP BY a.currency_code, bh.entry_type
ORDER BY a.currency_code, bh.entry_type;

-- Câu 23: Lịch sử giao dịch nạp tiền (DEPOSIT) và rút tiền (WITHDRAW) tại quầy
-- Tác dụng thực tế: Kiểm soát viên cuối ngày đối chiếu toàn bộ chứng từ nộp/rút tiền mặt tại quầy với số liệu đã ghi vào sổ cái hệ thống.
SELECT
    bh.changed_at,
    bh.account_number,
    u.full_name AS chu_tai_khoan,
    a.currency_code,
    bh.entry_no,
    bh.entry_type,
    bh.change_amount,
    bh.balance_before,
    bh.balance_after
FROM BALANCE_HISTORY bh
JOIN ACCOUNT a ON a.account_number = bh.account_number
JOIN APP_USER u ON u.user_id = a.user_id
WHERE bh.entry_type IN ('DEPOSIT', 'WITHDRAW')
ORDER BY bh.changed_at DESC, bh.account_number, bh.entry_no DESC;

-- Câu 24: Xếp hạng các tài khoản có tần suất biến động số dư cao nhất
-- Tác dụng thực tế: Nhận biết các tài khoản hoạt động sôi nổi nhất để phân nhóm khách hàng giao dịch thường xuyên hoặc đánh giá điểm nóng ghi dữ liệu.
SELECT
    bh.account_number,
    u.full_name,
    a.currency_code,
    a.account_type,
    COUNT(*) AS tong_so_but_toan,
    MIN(bh.changed_at) AS giao_dich_dau_tien,
    MAX(bh.changed_at) AS giao_dich_gan_nhat
FROM BALANCE_HISTORY bh
JOIN ACCOUNT a ON a.account_number = bh.account_number
JOIN APP_USER u ON u.user_id = a.user_id
GROUP BY bh.account_number, u.full_name, a.currency_code, a.account_type
ORDER BY tong_so_but_toan DESC, bh.account_number
LIMIT 10;

-- Câu 25: Tính lại số dư lũy kế từng bước bằng Window Function để kiểm chứng sao kê
-- Tác dụng thực tế: Chứng minh tính chính xác toán học của sổ cái bất biến (Append-only Ledger): tổng lũy kế theo chiều tăng/giảm từ bút toán đầu luôn khớp với balance_after.
SELECT
    bh.account_number,
    bh.entry_no,
    bh.entry_type,
    bh.change_amount,
    bh.balance_after AS so_du_ghi_nhan,
    SUM(
        CASE
            WHEN bh.entry_type IN ('CREDIT', 'DEPOSIT') THEN bh.change_amount
            ELSE -bh.change_amount
        END
    ) OVER (
        PARTITION BY bh.account_number
        ORDER BY bh.entry_no
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS so_du_tinh_lai_luy_ke
FROM BALANCE_HISTORY bh
WHERE bh.account_number IN ('1000000001', '1000000007')
ORDER BY bh.account_number, bh.entry_no;

-- Câu 26: Đối chiếu tổng nạp tiền so với tổng rút tiền tại quầy theo tháng và loại tiền
-- Tác dụng thực tế: Bộ phận ngân quỹ (Treasury) theo dõi lượng tiền mặt nạp vào ròng tại quầy hàng tháng để dự trữ tiền mặt tại chi nhánh.
SELECT
    DATE_FORMAT(bh.changed_at, '%Y-%m') AS thang,
    a.currency_code,
    SUM(CASE WHEN bh.entry_type = 'DEPOSIT' THEN bh.change_amount ELSE 0 END) AS tong_nap_tai_quay,
    SUM(CASE WHEN bh.entry_type = 'WITHDRAW' THEN bh.change_amount ELSE 0 END) AS tong_rut_tai_quay,
    SUM(
        CASE
            WHEN bh.entry_type = 'DEPOSIT' THEN bh.change_amount
            WHEN bh.entry_type = 'WITHDRAW' THEN -bh.change_amount
            ELSE 0
        END
    ) AS nap_rut_rong
FROM BALANCE_HISTORY bh
JOIN ACCOUNT a ON a.account_number = bh.account_number
WHERE bh.entry_type IN ('DEPOSIT', 'WITHDRAW')
GROUP BY DATE_FORMAT(bh.changed_at, '%Y-%m'), a.currency_code
ORDER BY thang, a.currency_code;

-- Câu 27: Tìm tài khoản chỉ có dòng tiền vào (chưa từng rút tiền hay chuyển tiền đi)
-- Tác dụng thực tế: Xác định các tài khoản giữ tiền thuần (ví dụ tài khoản tiết kiệm chỉ nạp/nhận lãi, hoặc tài khoản nhận tiền mới mở chưa phát sinh chi tiêu).
SELECT
    a.account_number,
    u.full_name,
    a.account_type,
    a.currency_code,
    a.balance,
    COUNT(bh.entry_no) AS so_but_toan_vao
FROM ACCOUNT a
JOIN APP_USER u ON u.user_id = a.user_id
JOIN BALANCE_HISTORY bh ON bh.account_number = a.account_number
GROUP BY a.account_number, u.full_name, a.account_type, a.currency_code, a.balance
HAVING SUM(CASE WHEN bh.entry_type IN ('DEBIT', 'WITHDRAW') THEN 1 ELSE 0 END) = 0
ORDER BY a.currency_code, a.balance DESC;

-- Câu 28: Tìm biến động tăng lớn nhất và giảm lớn nhất của mỗi tài khoản
-- Tác dụng thực tế: Hỗ trợ bộ phận phân tích hành vi khách hàng nắm được ngưỡng giao dịch bất thường của từng tài khoản (khi có giao dịch vượt xa mức lịch sử).
SELECT
    bh.account_number,
    u.full_name,
    a.currency_code,
    MAX(CASE WHEN bh.entry_type IN ('CREDIT', 'DEPOSIT') THEN bh.change_amount ELSE 0 END) AS bien_dong_tang_lon_nhat,
    MAX(CASE WHEN bh.entry_type IN ('DEBIT', 'WITHDRAW') THEN bh.change_amount ELSE 0 END) AS bien_dong_giam_lon_nhat
FROM BALANCE_HISTORY bh
JOIN ACCOUNT a ON a.account_number = bh.account_number
JOIN APP_USER u ON u.user_id = a.user_id
GROUP BY bh.account_number, u.full_name, a.currency_code
ORDER BY bh.account_number;

-- Câu 29: Tính khoảng thời gian giữa hai lần biến động số dư liên tiếp của mỗi tài khoản
-- Tác dụng thực tế: Phân tích nhịp độ sử dụng tài khoản của khách hàng (tài khoản giao dịch liên tục theo phút/giờ hay vài tuần mới phát sinh một lệnh).
WITH step_time AS (
    SELECT
        bh.account_number,
        bh.entry_no,
        bh.entry_type,
        bh.change_amount,
        bh.changed_at,
        LAG(bh.changed_at) OVER (
            PARTITION BY bh.account_number
            ORDER BY bh.entry_no
        ) AS thoi_diem_truoc
    FROM BALANCE_HISTORY bh
)
SELECT
    st.account_number,
    st.entry_no,
    st.entry_type,
    st.change_amount,
    st.thoi_diem_truoc,
    st.changed_at,
    TIMESTAMPDIFF(MINUTE, st.thoi_diem_truoc, st.changed_at) AS khoang_cach_phut
FROM step_time st
WHERE st.thoi_diem_truoc IS NOT NULL
ORDER BY st.account_number, st.entry_no;

-- Câu 30: Đối chiếu bút toán mới nhất trên sổ cái với số dư hiện tại trong bảng ACCOUNT
-- Tác dụng thực tế: Chốt số dư cuối kỳ (End-of-Day Reconciliation) bằng cách lấy dòng entry_no lớn nhất của mỗi tài khoản so với cột balance hiện hành.
WITH latest_entry AS (
    SELECT
        bh.account_number,
        bh.entry_no,
        bh.balance_after,
        bh.changed_at,
        ROW_NUMBER() OVER (
            PARTITION BY bh.account_number
            ORDER BY bh.entry_no DESC
        ) AS rn
    FROM BALANCE_HISTORY bh
)
SELECT
    a.account_number,
    u.full_name,
    a.currency_code,
    a.balance AS so_du_bang_account,
    COALESCE(le.entry_no, 0) AS but_toan_cuoi,
    COALESCE(le.balance_after, 0) AS so_du_cuoi_so_cai,
    (a.balance - COALESCE(le.balance_after, 0)) AS chenh_lech
FROM ACCOUNT a
JOIN APP_USER u ON u.user_id = a.user_id
LEFT JOIN latest_entry le ON le.account_number = a.account_number AND le.rn = 1
ORDER BY a.account_number;
