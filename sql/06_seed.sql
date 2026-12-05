USE bank_db;

START TRANSACTION;

-- 1) CURRENCY (2 dòng)
INSERT INTO CURRENCY (currency_code, name, symbol) VALUES
    ('VND', 'Viet Nam Dong', '₫'),
    ('USD', 'US Dollar', '$');

-- 2) ROLE (4 dòng, theo mục 1.2 của đặc tả)
INSERT INTO ROLE (role_id, role_name, description) VALUES
    (1, 'CUSTOMER', 'Khách hàng: xem tài khoản và giao dịch của mình, chuyển tiền'),
    (2, 'TELLER',   'Giao dịch viên: xem nhiều tài khoản, hỗ trợ khách hàng, nạp/rút tiền'),
    (3, 'AUDITOR',  'Kiểm toán viên: chỉ đọc toàn bộ dữ liệu để kiểm tra'),
    (4, 'ADMIN',    'Quản trị viên: quản lý người dùng, khóa hoặc đóng tài khoản, gán vai trò');

-- 3) PERMISSION (14 dòng)
INSERT INTO PERMISSION (permission_id, resource, action) VALUES
    (1,  'ACCOUNT',  'READ_OWN'),
    (2,  'ACCOUNT',  'READ_ALL'),
    (3,  'ACCOUNT',  'OPEN'),
    (4,  'ACCOUNT',  'FREEZE'),
    (5,  'ACCOUNT',  'CLOSE'),
    (6,  'TRANSFER', 'CREATE'),
    (7,  'TRANSFER', 'READ_OWN'),
    (8,  'TRANSFER', 'READ_ALL'),
    (9,  'DEPOSIT',  'CREATE'),
    (10, 'WITHDRAW', 'CREATE'),
    (11, 'USER',     'MANAGE'),
    (12, 'ROLE',     'ASSIGN'),
    (13, 'HISTORY',  'READ_OWN'),
    (14, 'HISTORY',  'READ_ALL');

-- 4) ROLE_PERMISSION (19 dòng, phân quyền theo FR6)
INSERT INTO ROLE_PERMISSION (role_id, permission_id) VALUES
    -- CUSTOMER (1): chỉ xem tài khoản/lịch sử/giao dịch của mình và tạo lệnh chuyển tiền
    (1, 1), (1, 6), (1, 7), (1, 13),
    -- TELLER (2): xem toàn bộ tài khoản/giao dịch/lịch sử, mở tài khoản, nạp và rút tiền
    (2, 2), (2, 3), (2, 8), (2, 9), (2, 10), (2, 14),
    -- AUDITOR (3): chỉ đọc toàn bộ dữ liệu, không có quyền ghi nào
    (3, 2), (3, 8), (3, 14),
    -- ADMIN (4): quản lý người dùng, gán vai trò, mở tài khoản; chỉ ADMIN được FREEZE và CLOSE
    (4, 2), (4, 3), (4, 4), (4, 5), (4, 11), (4, 12);

-- 5) APP_USER (6 dòng)
-- Lưu ý: password_hash dưới đây là chuỗi giả đúng định dạng bcrypt (60 ký tự, bắt đầu bằng '$2b$12$'), không phải mật khẩu thật.
INSERT INTO APP_USER (user_id, full_name, email, phone, password_hash) VALUES
    (1, 'Nguyễn Văn An',  'an.nguyen@example.com', '0901000001', '$2b$12$DemoHashOnlyNotRealPassword12345678901234567890123456'),
    (2, 'Trần Thị Bình',  'binh.tran@example.com', '0901000002', '$2b$12$DemoHashOnlyNotRealPassword12345678901234567890123456'),
    (3, 'Lê Minh Châu',   'chau.le@example.com',   '0901000003', '$2b$12$DemoHashOnlyNotRealPassword12345678901234567890123456'),
    (4, 'Phạm Quốc Dũng', 'dung.pham@example.com', '0902000001', '$2b$12$DemoHashOnlyNotRealPassword12345678901234567890123456'),
    (5, 'Hoàng Thu Hà',   'ha.hoang@example.com',  '0903000001', '$2b$12$DemoHashOnlyNotRealPassword12345678901234567890123456'),
    (6, 'Vũ Đức Khang',   'khang.vu@example.com',  '0904000001', '$2b$12$DemoHashOnlyNotRealPassword12345678901234567890123456');

-- 6) USER_ROLE (6 dòng)
INSERT INTO USER_ROLE (user_id, role_id) VALUES
    (1, 1), -- Nguyễn Văn An -> CUSTOMER
    (2, 1), -- Trần Thị Bình -> CUSTOMER
    (3, 1), -- Lê Minh Châu -> CUSTOMER
    (4, 2), -- Phạm Quốc Dũng -> TELLER
    (5, 3), -- Hoàng Thu Hà -> AUDITOR
    (6, 4); -- Vũ Đức Khang -> ADMIN

-- 7) ACCOUNT (6 dòng; VND lưu theo đồng, USD lưu theo cent)
INSERT INTO ACCOUNT (account_number, user_id, currency_code, account_type, balance, status) VALUES
    ('1000000001', 1, 'VND', 'CHECKING', 50000000, 'ACTIVE'),
    ('1000000002', 1, 'USD', 'SAVINGS',    200000, 'ACTIVE'), -- 2.000 USD
    ('1000000003', 2, 'VND', 'CHECKING', 20000000, 'ACTIVE'),
    ('1000000004', 2, 'USD', 'CHECKING',        0, 'ACTIVE'), -- số dư 0, để demo BR12 (đóng tài khoản)
    ('1000000005', 3, 'VND', 'SAVINGS',   5000000, 'ACTIVE'),
    ('1000000006', 3, 'USD', 'CHECKING',    50000, 'FROZEN'); -- để demo từ chối giao dịch (BR4)

-- 8) BALANCE_HISTORY (5 dòng khởi tạo cho các tài khoản số dư > 0, đảm bảo BR8 ngay từ đầu)
INSERT INTO BALANCE_HISTORY (account_number, entry_no, entry_type, change_amount, balance_before, balance_after, transfer_id) VALUES
    ('1000000001', 1, 'DEPOSIT', 50000000, 0, 50000000, NULL),
    ('1000000002', 1, 'DEPOSIT',   200000, 0,   200000, NULL),
    ('1000000003', 1, 'DEPOSIT', 20000000, 0, 20000000, NULL),
    ('1000000005', 1, 'DEPOSIT',  5000000, 0,  5000000, NULL),
    ('1000000006', 1, 'DEPOSIT',    50000, 0,    50000, NULL);

COMMIT;
