/*
================================================================================
DỰ ÁN: HỆ THỐNG QUẢN LÝ NHÂN SỰ & TÍNH LƯƠNG (HRM & PAYROLL SYSTEM)
FILE:  05_Views_Reports.sql
MÔ TẢ: Bộ View & Truy vấn báo cáo quản trị dùng CTE và Window Functions (schema dbo):
       1. View Phiếu lương cá nhân (dbo.vw_PhieuLuongCaNhan)
       2. Báo cáo quỹ lương theo phòng ban + Tỷ trọng % (SUM() OVER())
       3. Top nhân viên chuyên cần & tăng ca nhiều nhất theo phòng ban (DENSE_RANK())
       4. Cảnh báo hợp đồng sắp hết hạn trong vòng 30 ngày tới
       5. Kịch bản chạy thử toàn bộ luồng tính lương, khóa sổ & audit
================================================================================
*/

USE HRM_Payroll_DB;
GO

/* ============================================================================
   1. VIEW PHIẾU LƯƠNG CÁ NHÂN (PAYSLIP VIEW)
   ============================================================================ */
IF OBJECT_ID(N'dbo.vw_PhieuLuongCaNhan', N'V') IS NOT NULL
    DROP VIEW dbo.vw_PhieuLuongCaNhan;
GO

CREATE VIEW dbo.vw_PhieuLuongCaNhan
AS
SELECT
    bl.MaBL,
    bl.MaKyLuong,
    kl.TuNgay,
    kl.DenNgay,
    kl.NgayCongChuan,
    nv.MaNV,
    nv.HoTen,
    pb.TenPB,
    cv.TenCV,
    nv.SoNguoiPhuThuoc,
    bl.NgayCongThucTe,
    bl.LuongTheoNgayCong,
    bl.TienTangCa,
    bl.TongPhuCap,
    (bl.LuongTheoNgayCong + bl.TienTangCa + bl.TongPhuCap)  AS TongThuNhapGross,
    bl.TienPhatDiMuon,
    bl.KhauTruBHXH,
    bl.ThueTNCN,
    (bl.TienPhatDiMuon + bl.KhauTruBHXH + bl.ThueTNCN)      AS TongKhauTru,
    bl.ThucLinh,
    CASE WHEN kl.TrangThaiChot = 1 THEN N'Đã khóa sổ' ELSE N'Đang mở' END AS TrangThaiKyLuong
FROM dbo.BangLuongChiTiet bl
INNER JOIN dbo.KyLuong kl  ON bl.MaKyLuong = kl.MaKyLuong
INNER JOIN dbo.NhanVien nv ON bl.MaNV = nv.MaNV
INNER JOIN dbo.PhongBan pb ON nv.MaPB = pb.MaPB
INNER JOIN dbo.ChucVu cv   ON nv.MaCV = cv.MaCV;
GO


/* ============================================================================
   2. BÁO CÁO QUỸ LƯƠNG THEO PHÒNG BAN (Dùng CTE & SUM() OVER())
   ============================================================================ */
DECLARE @MaKyLuong VARCHAR(10) = '2026-11';

WITH HopDongMoiNhat AS
(
    SELECT
        hd.MaNV,
        hd.LuongDongBH,
        ROW_NUMBER() OVER (PARTITION BY hd.MaNV ORDER BY hd.NgayHieuLuc DESC) AS rn
    FROM dbo.HopDongLaoDong hd
),
QuyLuongPhongBan AS
(
    SELECT
        pb.MaPB,
        pb.TenPB,
        COUNT(bl.MaNV)                                      AS SoNhanSuTinhLuong,
        SUM(bl.LuongTheoNgayCong + bl.TienTangCa + bl.TongPhuCap)
                                                            AS TongThuNhapGross,
        -- Doanh nghiệp đóng 21.5% (17.5% BHXH + 3% BHYT + 1% BHTN)
        SUM(ROUND(ISNULL(hd.LuongDongBH, 0) * 0.215, 0))    AS BHXH_DoanhNghiepDong,
        SUM(bl.KhauTruBHXH)                                 AS BHXH_NguoiLaoDongDong,
        SUM(bl.ThueTNCN)                                    AS TongThueTNCN,
        SUM(bl.ThucLinh)                                    AS TongThucLinh
    FROM dbo.BangLuongChiTiet bl
    INNER JOIN dbo.NhanVien nv   ON bl.MaNV = nv.MaNV
    INNER JOIN dbo.PhongBan pb   ON nv.MaPB = pb.MaPB
    LEFT JOIN HopDongMoiNhat hd  ON nv.MaNV = hd.MaNV AND hd.rn = 1
    WHERE bl.MaKyLuong = @MaKyLuong
    GROUP BY pb.MaPB, pb.TenPB
)
SELECT
    ql.TenPB,
    ql.SoNhanSuTinhLuong,
    ql.TongThuNhapGross,
    ql.BHXH_DoanhNghiepDong,
    (ql.TongThuNhapGross + ql.BHXH_DoanhNghiepDong)         AS TongChiPhiNhanSuCongTy,
    ql.BHXH_NguoiLaoDongDong,
    ql.TongThueTNCN,
    ql.TongThucLinh,
    CAST(
        (ql.TongThuNhapGross + ql.BHXH_DoanhNghiepDong) * 100.0
        / NULLIF(SUM(ql.TongThuNhapGross + ql.BHXH_DoanhNghiepDong) OVER (), 0)
    AS DECIMAL(5, 2))                                       AS TyTrongQuyLuong_Pct
FROM QuyLuongPhongBan ql
ORDER BY TongChiPhiNhanSuCongTy DESC;
GO


/* ============================================================================
   3. TOP NHÂN VIÊN CHUYÊN CẦN & TĂNG CA NHIỀU NHẤT THEO TỪNG PHÒNG BAN
   Kỹ thuật: CTE + Window Function DENSE_RANK() OVER (PARTITION BY TenPB ...)
   ============================================================================ */
DECLARE @KyBC VARCHAR(10) = '2026-11';

WITH ThongKeChamCong AS
(
    SELECT
        pb.TenPB,
        nv.MaNV,
        nv.HoTen,
        COUNT(CASE
            WHEN (DATEPART(WEEKDAY, cc.NgayLamViec) + @@DATEFIRST - 1) % 7 < 5
             AND cc.TrangThaiNgay = N'DiLam'
            THEN 1
        END)                                                AS SoNgayDiLamThucTe,
        ISNULL(SUM(cc.SoGioTangCa), 0)                      AS TongGioTangCa,
        ISNULL(SUM(cc.SoPhutDiMuon), 0)                     AS TongPhutDiMuon
    FROM dbo.NhanVien nv
    INNER JOIN dbo.PhongBan pb    ON nv.MaPB = pb.MaPB
    INNER JOIN dbo.KyLuong kl     ON kl.MaKyLuong = @KyBC
    LEFT JOIN dbo.ChamCongNgay cc ON nv.MaNV = cc.MaNV
                                 AND cc.NgayLamViec BETWEEN kl.TuNgay AND kl.DenNgay
    WHERE nv.TrangThai = N'DangLam'
    GROUP BY pb.TenPB, nv.MaNV, nv.HoTen
),
XepHang AS
(
    SELECT
        tk.*,
        DENSE_RANK() OVER (
            PARTITION BY tk.TenPB
            ORDER BY tk.SoNgayDiLamThucTe DESC, tk.TongPhutDiMuon ASC
        ) AS HangChuyenCan,
        DENSE_RANK() OVER (
            PARTITION BY tk.TenPB
            ORDER BY tk.TongGioTangCa DESC
        ) AS HangTangCa
    FROM ThongKeChamCong tk
)
SELECT
    xh.TenPB,
    xh.MaNV,
    xh.HoTen,
    xh.SoNgayDiLamThucTe,
    xh.TongPhutDiMuon,
    xh.TongGioTangCa,
    xh.HangChuyenCan,
    xh.HangTangCa
FROM XepHang xh
WHERE xh.HangChuyenCan = 1 OR (xh.HangTangCa = 1 AND xh.TongGioTangCa > 0)
ORDER BY xh.TenPB, xh.HangChuyenCan, xh.HangTangCa;
GO


/* ============================================================================
   4. CẢNH BÁO HỢP ĐỒNG SẮP HẾT HẠN TRONG VÒNG 30 NGÀY TỚI
   ============================================================================ */
SELECT
    nv.MaNV,
    nv.HoTen,
    pb.TenPB,
    cv.TenCV,
    hd.MaHD,
    hd.LoaiHopDong,
    hd.NgayHieuLuc,
    hd.NgayHetHan,
    DATEDIFF(DAY, CAST(GETDATE() AS DATE), hd.NgayHetHan)   AS SoNgayConLai,
    CASE
        WHEN DATEDIFF(DAY, CAST(GETDATE() AS DATE), hd.NgayHetHan) < 0
            THEN N'Đã quá hạn - Cần xử lý gấp'
        WHEN DATEDIFF(DAY, CAST(GETDATE() AS DATE), hd.NgayHetHan) <= 15
            THEN N'Khẩn cấp (<= 15 ngày)'
        ELSE N'Sắp hết hạn (<= 30 ngày)'
    END                                                     AS MucDoCanhBao
FROM dbo.HopDongLaoDong hd
INNER JOIN dbo.NhanVien nv ON hd.MaNV = nv.MaNV
INNER JOIN dbo.PhongBan pb ON nv.MaPB = pb.MaPB
INNER JOIN dbo.ChucVu cv   ON nv.MaCV = cv.MaCV
WHERE nv.TrangThai = N'DangLam'
  AND hd.NgayHetHan IS NOT NULL
  AND DATEDIFF(DAY, CAST(GETDATE() AS DATE), hd.NgayHetHan) <= 30
ORDER BY hd.NgayHetHan ASC;
GO


/* ============================================================================
   5. KỊCH BẢN CHẠY THỬ TOÀN BỘ LUỒNG NGHIỆP VỤ (DEMO)
   ============================================================================ */
/*
-- Bước A: Xem tổng hợp công tháng 10 và 11
EXEC dbo.sp_TongHopCongThang @MaKyLuong = '2026-10';
EXEC dbo.sp_TongHopCongThang @MaKyLuong = '2026-11';

-- Bước B: Chạy thủ tục tính lương cho tháng 10 và 11
EXEC dbo.sp_TinhLuongThang @MaKyLuong = '2026-10';
EXEC dbo.sp_TinhLuongThang @MaKyLuong = '2026-11';

-- Bước C: Xem Phiếu lương cá nhân tháng 11
SELECT * FROM dbo.vw_PhieuLuongCaNhan WHERE MaKyLuong = '2026-11' ORDER BY ThucLinh DESC;

-- Bước D: Test Trigger Audit khi tăng lương cho NV5
UPDATE dbo.HopDongLaoDong SET LuongCoBan = 20000000 WHERE MaNV = 5;
SELECT * FROM dbo.LichSuThayDoiLuong;

-- Bước E: Khóa sổ kỳ lương 2026-10 và test Trigger chặn sửa/xóa
UPDATE dbo.KyLuong SET TrangThaiChot = 1 WHERE MaKyLuong = '2026-10';

-- Thử sửa bảng lương đã khóa sổ -> Sẽ bắn lỗi: "Kỳ lương đã khóa sổ, không thể chỉnh sửa!"
UPDATE dbo.BangLuongChiTiet SET ThucLinh = 99999999 WHERE MaKyLuong = '2026-10' AND MaNV = 1;
*/
GO
