-- =============================================================
-- Lab1 RDS: Test Read Replica (Read Only)
-- Kết nối MySQL Workbench tới Replica endpoint rồi chạy file này
-- =============================================================

-- ✅ CÁC LỆNH NÀY SẼ HOẠT ĐỘNG (READ)
USE company;

SELECT * FROM employees;

SELECT COUNT(*) as total_employees FROM employees;

SELECT name, salary FROM employees WHERE salary > 5000000;

SELECT AVG(salary) as avg_salary FROM employees;

-- ❌ CÁC LỆNH NÀY SẼ BỊ LỖI (WRITE → Read Only)
-- Bỏ comment từng dòng để test, mỗi dòng sẽ báo lỗi:
-- Error: The MySQL server is running with the --read-only option

-- INSERT INTO employees (name, address, salary)
-- VALUES ('Test User', 'Test Address', 1000000);

-- UPDATE employees SET salary = 99999999 WHERE id = 1;

-- DELETE FROM employees WHERE id = 1;

-- CREATE TABLE test_table (id INT);

-- DROP TABLE employees;
