/*
================================================================================
DỰ ÁN: HỆ THỐNG QUẢN LÝ NHÂN SỰ & TÍNH LƯƠNG (HRM & PAYROLL SYSTEM)
FILE:  03_Functions_Procedures.sql
MÔ TẢ: Xây dựng tầng xử lý nghiệp vụ T-SQL trên schema dbo:
       1. Scalar Function:  dbo.fn_TinhThueTNCN (Biểu thuế lũy tiến 7 bậc VN)
       2. Stored Procedure: dbo.sp_TongHopCongThang
       3. Stored Procedure: dbo.sp_TinhLuongThang (dùng MERGE chốt bảng lương)
================================================================================
*/

USE HRM_Payroll_DB;
GO

/* ============================================================================
   1. SCALAR FUNCTION: dbo.fn_TinhThueTNCN
   Mục đích: Tính thuế Thu nhập cá nhân theo biểu thuế lũy tiến từng phần 7 bậc
             của Việt Nam dựa trên Thu nhập tính thuế (VNĐ/tháng).
   ============================================================================ */
IF OBJECT_ID(N'dbo.fn_TinhThueTNCN', N'FN') IS NOT NULL
    DROP FUNCTION dbo.fn_TinhThueTNCN;
GO

CREATE FUNCTION dbo.fn_TinhThueTNCN
(
    @ThuNhapTinhThue DECIMAL(18, 2)
)
RETURNS DECIMAL(18, 2)
AS
BEGIN
    DECLARE @Thue DECIMAL(18, 2) = 0;

    IF @ThuNhapTinhThue IS NULL OR @ThuNhapTinhThue <= 0
        RETURN 0;

    SET @Thue = CASE
        WHEN @ThuNhapTinhThue <= 5000000
            THEN @ThuNhapTinhThue * 0.05
        WHEN @ThuNhapTinhThue <= 10000000
            THEN @ThuNhapTinhThue * 0.10 - 250000
        WHEN @ThuNhapTinhThue <= 18000000
            THEN @ThuNhapTinhThue * 0.15 - 750000
        WHEN @ThuNhapTinhThue <= 32000000
            THEN @ThuNhapTinhThue * 0.20 - 1650000
        WHEN @ThuNhapTinhThue <= 52000000
            THEN @ThuNhapTinhThue * 0.25 - 3250000
        WHEN @ThuNhapTinhThue <= 80000000
            THEN @ThuNhapTinhThue * 0.30 - 5850000
        ELSE
            @ThuNhapTinhThue * 0.35 - 9850000
    END;

    RETURN ROUND(@Thue, 0);
END;
GO


/* ============================================================================
   2. STORED PROCEDURE: dbo.sp_TongHopCongThang
   Mục đích: Đọc dữ liệu từ dbo.ChamCongNgay trong khoảng thời gian của kỳ lương,
             tổng hợp ngày công thực tế, giờ tăng ca (ngày thường / cuối tuần)
             và tổng số phút đi muộn của từng nhân viên.
   ============================================================================ */
IF OBJECT_ID(N'dbo.sp_TongHopCongThang', N'P') IS NOT NULL
    DROP PROCEDURE dbo.sp_TongHopCongThang;
GO

CREATE PROCEDURE dbo.sp_TongHopCongThang
    @MaKyLuong VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @TuNgay DATE, @DenNgay DATE, @NgayCongChuan INT;

    SELECT
        @TuNgay        = kl.TuNgay,
        @DenNgay       = kl.DenNgay,
        @NgayCongChuan = kl.NgayCongChuan
    FROM dbo.KyLuong kl
    WHERE kl.MaKyLuong = @MaKyLuong;

    IF @TuNgay IS NULL
    BEGIN
        RAISERROR(N'Không tìm thấy Kỳ lương "%s".', 16, 1, @MaKyLuong);
        RETURN;
    END

    -- (DATEPART(WEEKDAY, Ngay) + @@DATEFIRST - 1) % 7 -> 0..4 là Thứ 2..Thứ 6; 5, 6 là Thứ 7, CN
    SELECT
        nv.MaNV,
        nv.HoTen,
        pb.TenPB,
        nv.TrangThai,
        @NgayCongChuan                                                  AS NgayCongChuan,
        COUNT(CASE
            WHEN (DATEPART(WEEKDAY, cc.NgayLamViec) + @@DATEFIRST - 1) % 7 < 5
             AND cc.TrangThaiNgay IN (N'DiLam', N'NghiPhep')
            THEN 1
        END)                                                            AS NgayCongThucTe,
        COUNT(CASE WHEN cc.TrangThaiNgay = N'NghiPhep' THEN 1 END)      AS SoNgayNghiPhep,
        COUNT(CASE WHEN cc.TrangThaiNgay = N'NghiKhongLuong' THEN 1 END)AS SoNgayNghiKhongLuong,
        ISNULL(SUM(CASE
            WHEN (DATEPART(WEEKDAY, cc.NgayLamViec) + @@DATEFIRST - 1) % 7 < 5
            THEN cc.SoGioTangCa ELSE 0
        END), 0)                                                        AS GioTangCaNgayThuong,
        ISNULL(SUM(CASE
            WHEN (DATEPART(WEEKDAY, cc.NgayLamViec) + @@DATEFIRST - 1) % 7 >= 5
            THEN cc.SoGioTangCa ELSE 0
        END), 0)                                                        AS GioTangCaCuoiTuan,
        ISNULL(SUM(cc.SoGioTangCa), 0)                                  AS TongGioTangCa,
        ISNULL(SUM(cc.SoPhutDiMuon), 0)                                 AS TongPhutDiMuon
    FROM dbo.NhanVien nv
    INNER JOIN dbo.PhongBan pb     ON nv.MaPB = pb.MaPB
    LEFT JOIN dbo.ChamCongNgay cc  ON nv.MaNV = cc.MaNV
                                  AND cc.NgayLamViec BETWEEN @TuNgay AND @DenNgay
    GROUP BY nv.MaNV, nv.HoTen, pb.TenPB, nv.TrangThai
    ORDER BY pb.TenPB, nv.MaNV;
END;
GO


/* ============================================================================
   3. STORED PROCEDURE: dbo.sp_TinhLuongThang
   Mục đích: Chạy toàn bộ quy trình tính lương cho 1 kỳ lương:
             - Kiểm tra khóa sổ (TrangThaiChot = 1 -> Báo lỗi, không cho tính lại)
             - Chỉ lấy nhân viên DangLam và có Hợp đồng còn hiệu lực trong kỳ
             - Tính Lương ngày công, Tăng ca, Phụ cấp, Phạt đi muộn, BHXH, Thuế TNCN
             - Dùng MERGE ghi nhận vào dbo.BangLuongChiTiet
   ============================================================================ */
IF OBJECT_ID(N'dbo.sp_TinhLuongThang', N'P') IS NOT NULL
    DROP PROCEDURE dbo.sp_TinhLuongThang;
GO

CREATE PROCEDURE dbo.sp_TinhLuongThang
    @MaKyLuong VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @TuNgay        DATE;
    DECLARE @DenNgay       DATE;
    DECLARE @NgayCongChuan INT;
    DECLARE @TrangThaiChot BIT;

    SELECT
        @TuNgay        = kl.TuNgay,
        @DenNgay       = kl.DenNgay,
        @NgayCongChuan = kl.NgayCongChuan,
        @TrangThaiChot = kl.TrangThaiChot
    FROM dbo.KyLuong kl
    WHERE kl.MaKyLuong = @MaKyLuong;

    IF @TuNgay IS NULL
    BEGIN
        RAISERROR(N'Không tìm thấy Kỳ lương "%s".', 16, 1, @MaKyLuong);
        RETURN;
    END

    IF @TrangThaiChot = 1
    BEGIN
        RAISERROR(N'Kỳ lương "%s" đã khóa sổ (TrangThaiChot = 1), không thể tính lại!', 16, 1, @MaKyLuong);
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        ;WITH HopDongHieuLuc AS
        (
            SELECT
                hd.*,
                ROW_NUMBER() OVER (PARTITION BY hd.MaNV ORDER BY hd.NgayHieuLuc DESC) AS rn
            FROM dbo.HopDongLaoDong hd
            WHERE hd.NgayHieuLuc <= @DenNgay
              AND (hd.NgayHetHan IS NULL OR hd.NgayHetHan >= @TuNgay)
        ),
        TongHopCong AS
        (
            SELECT
                cc.MaNV,
                CAST(COUNT(CASE
                    WHEN (DATEPART(WEEKDAY, cc.NgayLamViec) + @@DATEFIRST - 1) % 7 < 5
                     AND cc.TrangThaiNgay IN (N'DiLam', N'NghiPhep')
                    THEN 1
                END) AS DECIMAL(5, 2)) AS NgayCongThucTe,
                ISNULL(SUM(CASE
                    WHEN (DATEPART(WEEKDAY, cc.NgayLamViec) + @@DATEFIRST - 1) % 7 < 5
                    THEN cc.SoGioTangCa ELSE 0
                END), 0) AS GioOT_Thuong,
                ISNULL(SUM(CASE
                    WHEN (DATEPART(WEEKDAY, cc.NgayLamViec) + @@DATEFIRST - 1) % 7 >= 5
                    THEN cc.SoGioTangCa ELSE 0
                END), 0) AS GioOT_CuoiTuan,
                ISNULL(SUM(cc.SoPhutDiMuon), 0) AS TongPhutDiMuon
            FROM dbo.ChamCongNgay cc
            WHERE cc.NgayLamViec BETWEEN @TuNgay AND @DenNgay
            GROUP BY cc.MaNV
        ),
        TinhToanChiTiet AS
        (
            SELECT
                @MaKyLuong                                                      AS MaKyLuong,
                nv.MaNV,
                ISNULL(thc.NgayCongThucTe, 0)                                   AS NgayCongThucTe,
                ROUND(
                    (hd.LuongCoBan * hd.TyLeHuongLuong / @NgayCongChuan)
                    * ISNULL(thc.NgayCongThucTe, 0),
                0)                                                              AS LuongTheoNgayCong,
                ROUND(
                    ((hd.LuongCoBan * hd.TyLeHuongLuong) / (@NgayCongChuan * 8.0))
                    * (ISNULL(thc.GioOT_Thuong, 0) * 1.5 + ISNULL(thc.GioOT_CuoiTuan, 0) * 2.0),
                0)                                                              AS TienTangCa,
                (cv.PhuCapChucVu + hd.PhuCapAnTrua + hd.PhuCapXangXe)           AS TongPhuCap,
                CAST(ISNULL(thc.TongPhutDiMuon, 0) * 2000 AS DECIMAL(18, 2))    AS TienPhatDiMuon,
                ROUND(hd.LuongDongBH * 0.105, 0)                                AS KhauTruBHXH,
                cv.PhuCapChucVu,
                hd.PhuCapAnTrua,
                hd.PhuCapXangXe,
                nv.SoNguoiPhuThuoc
            FROM dbo.NhanVien nv
            INNER JOIN dbo.ChucVu cv      ON nv.MaCV = cv.MaCV
            INNER JOIN HopDongHieuLuc hd  ON nv.MaNV = hd.MaNV AND hd.rn = 1
            LEFT JOIN TongHopCong thc    ON nv.MaNV = thc.MaNV
            WHERE nv.TrangThai = N'DangLam'
        ),
        KetQuaLuong AS
        (
            SELECT
                t.MaKyLuong,
                t.MaNV,
                t.NgayCongThucTe,
                t.LuongTheoNgayCong,
                t.TienTangCa,
                t.TongPhuCap,
                t.TienPhatDiMuon,
                t.KhauTruBHXH,
                dbo.fn_TinhThueTNCN(
                    (
                        t.LuongTheoNgayCong + t.TienTangCa + t.PhuCapChucVu + t.PhuCapXangXe
                        + CASE WHEN t.PhuCapAnTrua > 730000 THEN t.PhuCapAnTrua - 730000 ELSE 0 END
                    )
                    - t.KhauTruBHXH
                    - 11000000
                    - (t.SoNguoiPhuThuoc * 4400000)
                ) AS ThueTNCN
            FROM TinhToanChiTiet t
        )
        MERGE dbo.BangLuongChiTiet AS target
        USING (
            SELECT
                kq.MaKyLuong,
                kq.MaNV,
                kq.NgayCongThucTe,
                kq.LuongTheoNgayCong,
                kq.TienTangCa,
                kq.TongPhuCap,
                kq.TienPhatDiMuon,
                kq.KhauTruBHXH,
                kq.ThueTNCN,
                (kq.LuongTheoNgayCong + kq.TienTangCa + kq.TongPhuCap
                 - kq.TienPhatDiMuon - kq.KhauTruBHXH - kq.ThueTNCN) AS ThucLinh
            FROM KetQuaLuong kq
        ) AS src
        ON (target.MaKyLuong = src.MaKyLuong AND target.MaNV = src.MaNV)
        WHEN MATCHED THEN
            UPDATE SET
                target.NgayCongThucTe    = src.NgayCongThucTe,
                target.LuongTheoNgayCong = src.LuongTheoNgayCong,
                target.TienTangCa        = src.TienTangCa,
                target.TongPhuCap        = src.TongPhuCap,
                target.TienPhatDiMuon    = src.TienPhatDiMuon,
                target.KhauTruBHXH       = src.KhauTruBHXH,
                target.ThueTNCN          = src.ThueTNCN,
                target.ThucLinh          = src.ThucLinh
        WHEN NOT MATCHED THEN
            INSERT (MaKyLuong, MaNV, NgayCongThucTe, LuongTheoNgayCong, TienTangCa,
                    TongPhuCap, TienPhatDiMuon, KhauTruBHXH, ThueTNCN, ThucLinh)
            VALUES (src.MaKyLuong, src.MaNV, src.NgayCongThucTe, src.LuongTheoNgayCong, src.TienTangCa,
                    src.TongPhuCap, src.TienPhatDiMuon, src.KhauTruBHXH, src.ThueTNCN, src.ThucLinh);

        COMMIT TRANSACTION;

        PRINT N'Tính lương thành công cho Kỳ lương ' + @MaKyLuong + N'!';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();
        RAISERROR(@ErrMsg, 16, 1);
    END CATCH
END;
GO
