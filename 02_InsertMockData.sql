/*
================================================================================
DỰ ÁN: HỆ THỐNG QUẢN LÝ NHÂN SỰ & TÍNH LƯƠNG (HRM & PAYROLL SYSTEM)
FILE:  02_InsertMockData.sql
MÔ TẢ: Nạp dữ liệu mẫu thực tế cho 12 nhân viên thuộc 4 phòng ban trong 2 tháng
       liên tiếp (2026-10 và 2026-11), bao phủ các tình huống thực tế:
       - Nhân viên lương cao, nhiều người phụ thuộc (thuế TNCN bậc cao)
       - Nhân viên tăng ca cuối tuần (hệ số 2.0) và hay đi muộn
       - Nhân viên mới vào làm giữa tháng 11 (Hợp đồng thử việc hưởng 85% lương)
       - Nhân viên đã nghỉ việc (TrangThai = 'NghiViec')
       - Nhân viên có hợp đồng sắp hết hạn trong 30 ngày tới (từ 2026-12-02)
================================================================================
*/

USE HRM_Payroll_DB;
GO

SET NOCOUNT ON;
SET DATEFIRST 1; -- Quy ước Thứ 2 = 1 ... Thứ 7 = 6, Chủ nhật = 7
GO

/* ============================================================================
   1. PHÒNG BAN & CHỨC VỤ
   ============================================================================ */
INSERT INTO dbo.PhongBan (TenPB)
VALUES
    (N'Kỹ thuật'),
    (N'Kinh doanh'),
    (N'Kế toán'),
    (N'Nhân sự');
GO

INSERT INTO dbo.ChucVu (TenCV, PhuCapChucVu)
VALUES
    (N'Trưởng phòng',         3000000),
    (N'Trưởng nhóm / Senior', 1500000),
    (N'Chuyên viên',           500000),
    (N'Nhân viên',                  0),
    (N'Nhân viên thử việc',         0);
GO

/* ============================================================================
   2. NHÂN VIÊN (12 nhân viên với đầy đủ case test)
   ============================================================================ */
INSERT INTO dbo.NhanVien (HoTen, NgaySinh, CCCD, MaPB, MaCV, SoNguoiPhuThuoc, TrangThai)
VALUES
    (N'Nguyễn Hoàng Long', '1988-05-12', '079088001001', 1, 1, 2, N'DangLam'),  -- 1: Lương cao, 2 NPT
    (N'Trần Minh Anh',     '1990-08-20', '079090001002', 2, 1, 1, N'DangLam'),  -- 2: Trưởng phòng KD, 1 NPT
    (N'Lê Văn Hùng',       '1993-02-14', '079093001003', 1, 2, 0, N'DangLam'),  -- 3: OT cuối tuần + hay đi muộn
    (N'Phạm Thị Hương',    '1989-11-03', '079089001004', 3, 1, 1, N'DangLam'),  -- 4: Hợp đồng sắp hết hạn
    (N'Vũ Quốc Bảo',       '1995-07-22', '079095001005', 1, 3, 0, N'DangLam'),  -- 5: Tăng ca đều
    (N'Đặng Thu Thảo',     '1991-04-18', '079091001006', 4, 1, 1, N'DangLam'),  -- 6: Chuyên cần 100%
    (N'Hoàng Gia Huy',     '1996-09-09', '079096001007', 2, 4, 0, N'DangLam'),  -- 7: Đi muộn, nghỉ không lương, HĐ sắp hết hạn
    (N'Ngô Lan Phương',    '1994-12-25', '079094001008', 3, 3, 1, N'DangLam'),  -- 8: Có nghỉ phép, HĐ sắp hết hạn
    (N'Bùi Đức Mạnh',      '1992-03-30', '079092001009', 1, 3, 0, N'DangLam'),  -- 9: Đủ công + OT
    (N'Đỗ Ngọc Ánh',       '1997-06-15', '079097001010', 4, 4, 0, N'DangLam'),  -- 10: Đủ công
    (N'Lý Thành Đạt',      '1999-10-05', '079099001011', 2, 5, 0, N'DangLam'),  -- 11: Mới vào giữa tháng 11 (Thử việc 85%)
    (N'Tạ Minh Triết',     '1994-01-19', '079094001012', 1, 4, 0, N'NghiViec'); -- 12: Đã nghỉ việc (Test loại trừ)
GO

-- Cập nhật Trưởng phòng cho 4 phòng ban
UPDATE dbo.PhongBan SET TruongPhongID = 1 WHERE MaPB = 1;
UPDATE dbo.PhongBan SET TruongPhongID = 2 WHERE MaPB = 2;
UPDATE dbo.PhongBan SET TruongPhongID = 4 WHERE MaPB = 3;
UPDATE dbo.PhongBan SET TruongPhongID = 6 WHERE MaPB = 4;
GO

/* ============================================================================
   3. HỢP ĐỒNG LAO ĐỘNG
   ============================================================================ */
INSERT INTO dbo.HopDongLaoDong
    (MaNV, LoaiHopDong, TyLeHuongLuong, LuongCoBan, LuongDongBH, PhuCapAnTrua, PhuCapXangXe, NgayHieuLuc, NgayHetHan)
VALUES
    ( 1, N'KhongXacDinhThoiHan', 1.00, 45000000, 36000000, 730000, 1000000, '2023-01-01', NULL),
    ( 2, N'KhongXacDinhThoiHan', 1.00, 35000000, 30000000, 730000, 1000000, '2023-06-01', NULL),
    ( 3, N'XacDinhThoiHan',      1.00, 28000000, 24000000, 730000,  500000, '2025-03-01', '2027-02-28'),
    ( 4, N'XacDinhThoiHan',      1.00, 30000000, 26000000, 730000,  700000, '2024-12-20', '2026-12-20'), -- Sắp hết hạn!
    ( 5, N'ChinhThuc',           1.00, 18000000, 16000000, 730000,  500000, '2025-05-01', '2027-04-30'),
    ( 6, N'KhongXacDinhThoiHan', 1.00, 26000000, 22000000, 730000,  700000, '2024-01-15', NULL),
    ( 7, N'XacDinhThoiHan',      1.00, 16000000, 14000000, 730000,  500000, '2025-12-15', '2026-12-15'), -- Sắp hết hạn!
    ( 8, N'XacDinhThoiHan',      1.00, 15000000, 13000000, 730000,  500000, '2025-12-28', '2026-12-28'), -- Sắp hết hạn!
    ( 9, N'ChinhThuc',           1.00, 20000000, 18000000, 730000,  500000, '2025-08-01', '2027-07-31'),
    (10, N'ChinhThuc',           1.00, 14000000, 12000000, 730000,  500000, '2026-02-01', '2028-01-31'),
    (11, N'ThuViec',             0.85, 14000000,        0, 730000,  500000, '2026-11-16', '2027-01-15'), -- Thử việc 85%, chưa đóng BH
    (12, N'ChinhThuc',           1.00, 17000000, 15000000, 730000,  500000, '2025-01-01', '2026-10-31'); -- Đã nghỉ việc
GO

/* ============================================================================
   4. KỲ LƯƠNG (2 tháng liên tiếp: 2026-10 và 2026-11)
   ============================================================================ */
INSERT INTO dbo.KyLuong (MaKyLuong, TuNgay, DenNgay, NgayCongChuan, TrangThaiChot)
VALUES
    ('2026-10', '2026-10-01', '2026-10-31', 22, 0),
    ('2026-11', '2026-11-01', '2026-11-30', 21, 0);
GO

/* ============================================================================
   5. CHẤM CÔNG NGÀY (dbo.ChamCongNgay) CHO THÁNG 10 & THÁNG 11/2026
   ============================================================================ */
;WITH LichNgay AS
(
    SELECT CAST('2026-10-01' AS DATE) AS Ngay
    UNION ALL
    SELECT DATEADD(DAY, 1, Ngay)
    FROM LichNgay
    WHERE Ngay < '2026-11-30'
)
INSERT INTO dbo.ChamCongNgay (MaNV, NgayLamViec, GioVao, GioRa, SoGioTangCa, SoPhutDiMuon, TrangThaiNgay)
SELECT
    nv.MaNV,
    l.Ngay,
    '08:00:00',
    '17:30:00',
    0,
    0,
    N'DiLam'
FROM LichNgay l
CROSS JOIN dbo.NhanVien nv
WHERE (DATEPART(WEEKDAY, l.Ngay) + @@DATEFIRST - 1) % 7 < 5 -- Thứ 2 đến Thứ 6 (không phụ thuộc @@DATEFIRST)
  AND (
        (nv.MaNV BETWEEN 1 AND 10)
        OR (nv.MaNV = 11 AND l.Ngay >= '2026-11-16') -- NV11 thử việc từ 16/11
        OR (nv.MaNV = 12 AND l.Ngay <= '2026-10-31') -- NV12 chỉ làm hết tháng 10 rồi nghỉ
      )
OPTION (MAXRECURSION 100);
GO

-- Tình huống 1: NV3 (Lê Văn Hùng) hay đi muộn & tăng ca ngày thường + cuối tuần
UPDATE dbo.ChamCongNgay
SET GioVao = '08:25:00', SoPhutDiMuon = 25, GioRa = '19:30:00', SoGioTangCa = 2.0
WHERE MaNV = 3 AND DAY(NgayLamViec) IN (5, 12, 19, 26);

INSERT INTO dbo.ChamCongNgay (MaNV, NgayLamViec, GioVao, GioRa, SoGioTangCa, SoPhutDiMuon, TrangThaiNgay)
VALUES
    (3, '2026-10-10', '08:00:00', '16:00:00', 8.0, 0, N'DiLam'), -- Thứ 7 (OT x2.0)
    (3, '2026-10-24', '08:00:00', '12:00:00', 4.0, 0, N'DiLam'), -- Thứ 7 (OT x2.0)
    (3, '2026-11-07', '08:00:00', '16:00:00', 8.0, 0, N'DiLam'), -- Thứ 7 (OT x2.0)
    (3, '2026-11-22', '08:00:00', '14:00:00', 6.0, 0, N'DiLam'); -- Chủ nhật (OT x2.0)
GO

-- Tình huống 2: NV5 (Vũ Quốc Bảo) & NV9 (Bùi Đức Mạnh) tăng ca đều
UPDATE dbo.ChamCongNgay
SET GioRa = '19:00:00', SoGioTangCa = 1.5
WHERE MaNV IN (5, 9) AND DAY(NgayLamViec) IN (6, 14, 21);

INSERT INTO dbo.ChamCongNgay (MaNV, NgayLamViec, GioVao, GioRa, SoGioTangCa, SoPhutDiMuon, TrangThaiNgay)
VALUES
    (5, '2026-11-14', '08:00:00', '16:00:00', 8.0, 0, N'DiLam'), -- Thứ 7
    (9, '2026-11-14', '08:00:00', '14:00:00', 6.0, 0, N'DiLam'); -- Thứ 7
GO

-- Tình huống 3: NV7 (Hoàng Gia Huy) hay đi muộn & nghỉ không lương 2 ngày trong tháng 11
UPDATE dbo.ChamCongNgay
SET GioVao = '08:30:00', SoPhutDiMuon = 30
WHERE MaNV = 7 AND DAY(NgayLamViec) IN (3, 10, 17, 24);

UPDATE dbo.ChamCongNgay
SET GioVao = NULL, GioRa = NULL, SoPhutDiMuon = 0, TrangThaiNgay = N'NghiKhongLuong'
WHERE MaNV = 7 AND NgayLamViec IN ('2026-11-11', '2026-11-12');
GO

-- Tình huống 4: NV8 (Ngô Lan Phương) nghỉ phép có lương 1 ngày
UPDATE dbo.ChamCongNgay
SET GioVao = NULL, GioRa = NULL, TrangThaiNgay = N'NghiPhep'
WHERE MaNV = 8 AND NgayLamViec = '2026-11-18';
GO

PRINT N'Nạp dữ liệu mẫu HRM & Chấm công 2 tháng (2026-10, 2026-11) thành công!';
GO
