-- =============================================================
-- Lab3 Aurora: Tạo dữ liệu ban đầu (chạy trên Cluster Endpoint)
-- Chạy file này TRƯỚC khi chạy test-backtrack.sh
-- =============================================================

USE company;

-- Tạo bảng employees
CREATE TABLE employees (
    id INT NOT NULL PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL,
    department VARCHAR(100) NOT NULL,
    address VARCHAR(255) NOT NULL,
    salary INT(10) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Insert 5 records
INSERT INTO employees (name, department, address, salary)
VALUES
('Linh', 'Engineering', 'Quan 12, TPHCM', 15000000),
('Chien', 'Marketing', 'Quan 1, TPHCM', 12000000),
('Thong', 'Engineering', 'Quan 9, TPHCM', 20000000),
('Hai Huy', 'Sales', 'Quan 7, TPHCM', 10000000),
('Minh', 'Engineering', 'Quan 2, TPHCM', 18000000);

-- Verify: phải thấy 5 records
SELECT '--- Dữ liệu ban đầu (5 records) ---' as info;
SELECT COUNT(*) as total FROM employees;
SELECT * FROM employees ORDER BY id;

-- ⚠️ SAU KHI CHẠY FILE NÀY:
-- Quay lại terminal chạy: bash test-backtrack.sh
