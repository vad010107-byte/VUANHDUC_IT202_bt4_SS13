-- Phần 1: Phân tích kỹ thuật
-- 1. Cần bao nhiêu Trigger?

-- Cần tạo 2 Trigger:

-- Trigger	Sự kiện	Mục đích
-- BEFORE INSERT	Khi thêm lịch mới	Chặn tạo lịch trùng giờ
-- BEFORE UPDATE	Khi dời lịch/cập nhật lịch	Chặn cập nhật gây trùng giờ
-- 2. Vì sao dùng BEFORE?

-- Dùng BEFORE vì:

-- Có thể kiểm tra trước khi dữ liệu ghi xuống DB
-- Có thể SIGNAL để chặn giao dịch ngay lập tức
-- 3. Điều kiện kiểm tra trùng lịch
-- Logic kiểm tra

-- Một lịch bị xem là trùng khi:

-- Cùng bác sĩ
-- Cùng thời gian khám
-- Và lịch cũ chưa bị Cancelled
-- 4. Xử lý Ngoại lệ 1
-- Yêu cầu

-- Ca khám Cancelled phải được xem là khung giờ trống.

-- Điều kiện WHERE
-- status <> 'Cancelled'
-- 5. Xử lý Ngoại lệ 2
-- Yêu cầu

-- Khi UPDATE chính bản ghi đó, không được tự đếm chính nó là lịch trùng.

-- Điều kiện WHERE
-- appointment_id <> NEW.appointment_id
-- 6. Mệnh đề WHERE hoàn chỉnh
Trigger INSERT
WHERE doctor_id = NEW.doctor_id
AND appointment_date = NEW.appointment_date
AND status <> 'Cancelled'
Trigger UPDATE
WHERE doctor_id = NEW.doctor_id
AND appointment_date = NEW.appointment_date
AND status <> 'Cancelled'
AND appointment_id <> NEW.appointment_id
-- Phần 2: Triển khai mã nguồn
-- 1. Trigger chống trùng khi INSERT
DELIMITER $$

CREATE TRIGGER trg_PreventDoctorDoubleBooking_Insert
BEFORE INSERT ON Appointments
FOR EACH ROW
BEGIN

    DECLARE v_count INT;

    SELECT COUNT(*)
    INTO v_count
    FROM Appointments
    WHERE doctor_id = NEW.doctor_id
      AND appointment_date = NEW.appointment_date
      AND status <> 'Cancelled';

    IF v_count > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Loi: Bac si da co lich hen vao khung gio nay';
    END IF;

END $$

DELIMITER ;
-- 2. Trigger chống trùng khi UPDATE
DELIMITER $$

CREATE TRIGGER trg_PreventDoctorDoubleBooking_Update
BEFORE UPDATE ON Appointments
FOR EACH ROW
BEGIN

    DECLARE v_count INT;

    SELECT COUNT(*)
    INTO v_count
    FROM Appointments
    WHERE doctor_id = NEW.doctor_id
      AND appointment_date = NEW.appointment_date
      AND status <> 'Cancelled'
      AND appointment_id <> NEW.appointment_id;

    IF v_count > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Loi: Bac si da co lich hen vao khung gio nay';
    END IF;

END $$

DELIMITER ;
-- Phần 3: Kiểm thử nghiệm thu
-- Kịch bản 1
-- Lịch mới ở khung giờ trống → Thành công
INSERT INTO Appointments (
    appointment_id,
    patient_id,
    doctor_id,
    appointment_date,
    status
)
VALUES (
    200,
    2,
    101,
    '2026-07-20 14:00:00',
    'Pending'
);

--  Thành công.

-- Kịch bản 2
-- Lịch mới trùng giờ với ca Pending → Bị chặn

-- Hiện đã có:

appointment_id = 104
doctor_id = 101
appointment_date = '2026-06-10 08:30:00'
status = 'Pending'

-- Test:

INSERT INTO Appointments (
    appointment_id,
    patient_id,
    doctor_id,
    appointment_date,
    status
)
VALUES (
    201,
    3,
    101,
    '2026-06-10 08:30:00',
    'Pending'
);

--  Kết quả:

ERROR 1644 (45000):
-- Loi: Bac si da co lich hen vao khung gio nay
-- Kịch bản 3
-- Lịch mới trùng giờ với ca Cancelled → Thành công

-- Dữ liệu mẫu có:

appointment_id = 106
doctor_id = 101
appointment_date = '2026-05-02 10:00:00'
status = 'Cancelled'

Test:

INSERT INTO Appointments (
    appointment_id,
    patient_id,
    doctor_id,
    appointment_date,
    status
)
VALUES (
    202,
    1,
    101,
    '2026-05-02 10:00:00',
    'Pending'
);

--  Thành công vì lịch cũ đã bị huỷ.

-- Kịch bản 4
UPDATE trạng thái Pending → Completed → Thành công
UPDATE Appointments
SET status = 'Completed'
WHERE appointment_id = 104;

--  Thành công.

-- Không bị nhận diện nhầm là trùng với chính nó nhờ điều kiện:

appointment_id <> NEW.appointment_id