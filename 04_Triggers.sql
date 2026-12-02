/*
================================================================================
DỰ ÁN: HỆ THỐNG QUẢN LÝ NHÂN SỰ & TÍNH LƯƠNG (HRM & PAYROLL SYSTEM)
FILE:  04_Triggers.sql
MÔ TẢ: Xây dựng các Trigger kiểm soát toàn vẹn và bảo mật dữ liệu trên dbo:
       1. dbo.trg_AuditThayDoiLuong (AFTER UPDATE trên dbo.HopDongLaoDong):
          Tự động ghi log lịch sử tăng/giảm LuongCoBan vào dbo.LichSuThayDoiLuong.
       2. dbo.trg_ChanSuaBangLuongDaChot (INSTEAD OF UPDATE, DELETE trên dbo.BangLuongChiTiet):
          Chặn mọi hành động sửa/xóa nếu Kỳ lương đã khóa sổ (TrangThaiChot = 1).
================================================================================
*/

USE HRM_Payroll_DB;
GO

/* ============================================================================
   1. TRIGGER: dbo.trg_AuditThayDoiLuong
   Mục đích: Lưu vết (Audit Log) mỗi khi LuongCoBan trên Hợp đồng lao động
             bị thay đổi (hỗ trợ xử lý nhiều dòng cùng lúc).
   ============================================================================ */
IF OBJECT_ID(N'dbo.trg_AuditThayDoiLuong', N'TR') IS NOT NULL
    DROP TRIGGER dbo.trg_AuditThayDoiLuong;
GO

CREATE TRIGGER dbo.trg_AuditThayDoiLuong
ON dbo.HopDongLaoDong
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT UPDATE(LuongCoBan)
        RETURN;

    INSERT INTO dbo.LichSuThayDoiLuong
        (MaHD, LuongCu, LuongMoi, NgayThayDoi, NguoiThucHien)
    SELECT
        i.MaHD,
        d.LuongCoBan AS LuongCu,
        i.LuongCoBan AS LuongMoi,
        GETDATE()    AS NgayThayDoi,
        SYSTEM_USER  AS NguoiThucHien
    FROM inserted i
    INNER JOIN deleted d ON i.MaHD = d.MaHD
    WHERE i.LuongCoBan <> d.LuongCoBan;
END;
GO


/* ============================================================================
   2. TRIGGER: dbo.trg_ChanSuaBangLuongDaChot
   Mục đích: Chặn hoàn toàn việc UPDATE hoặc DELETE dữ liệu trên bảng
             dbo.BangLuongChiTiet nếu kỳ lương tương ứng đã khóa sổ
             (TrangThaiChot = 1). Nếu kỳ lương còn mở thì cho phép thao tác.
   ============================================================================ */
IF OBJECT_ID(N'dbo.trg_ChanSuaBangLuongDaChot', N'TR') IS NOT NULL
    DROP TRIGGER dbo.trg_ChanSuaBangLuongDaChot;
GO

CREATE TRIGGER dbo.trg_ChanSuaBangLuongDaChot
ON dbo.BangLuongChiTiet
INSTEAD OF UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM deleted d
        INNER JOIN dbo.KyLuong kl ON d.MaKyLuong = kl.MaKyLuong
        WHERE kl.TrangThaiChot = 1
    )
    OR EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN dbo.KyLuong kl ON i.MaKyLuong = kl.MaKyLuong
        WHERE kl.TrangThaiChot = 1
    )
    BEGIN
        RAISERROR(N'Kỳ lương đã khóa sổ, không thể chỉnh sửa!', 16, 1);
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        RETURN;
    END

    IF EXISTS (SELECT 1 FROM inserted)
    BEGIN
        UPDATE bl
        SET
            bl.MaKyLuong         = i.MaKyLuong,
            bl.MaNV              = i.MaNV,
            bl.NgayCongThucTe    = i.NgayCongThucTe,
            bl.LuongTheoNgayCong = i.LuongTheoNgayCong,
            bl.TienTangCa        = i.TienTangCa,
            bl.TongPhuCap        = i.TongPhuCap,
            bl.TienPhatDiMuon    = i.TienPhatDiMuon,
            bl.KhauTruBHXH       = i.KhauTruBHXH,
            bl.ThueTNCN          = i.ThueTNCN,
            bl.ThucLinh          = i.ThucLinh
        FROM dbo.BangLuongChiTiet bl
        INNER JOIN inserted i ON bl.MaBL = i.MaBL;
    END
    ELSE
    BEGIN
        DELETE bl
        FROM dbo.BangLuongChiTiet bl
        INNER JOIN deleted d ON bl.MaBL = d.MaBL;
    END
END;
GO
