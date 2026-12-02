/*
================================================================================
DỰ ÁN: HỆ THỐNG QUẢN LÝ NHÂN SỰ & TÍNH LƯƠNG (HRM & PAYROLL SYSTEM)
FILE:  01_Create_Tables.sql
MÔ TẢ: Khởi tạo Database HRM_Payroll_DB và 8 bảng cốt lõi trên schema dbo:
       - Nhóm Nhân sự & Chấm công: PhongBan, ChucVu, NhanVien, HopDongLaoDong, ChamCongNgay
       - Nhóm Tiền lương & Audit : KyLuong, BangLuongChiTiet, LichSuThayDoiLuong
================================================================================
*/

IF DB_ID(N'HRM_Payroll_DB') IS NULL
BEGIN
    CREATE DATABASE HRM_Payroll_DB;
END
GO

USE HRM_Payroll_DB;
GO

-- Xóa các bảng cũ theo thứ tự phụ thuộc nếu chạy lại script
IF OBJECT_ID(N'dbo.LichSuThayDoiLuong', N'U') IS NOT NULL DROP TABLE dbo.LichSuThayDoiLuong;
IF OBJECT_ID(N'dbo.BangLuongChiTiet', N'U')   IS NOT NULL DROP TABLE dbo.BangLuongChiTiet;
IF OBJECT_ID(N'dbo.KyLuong', N'U')            IS NOT NULL DROP TABLE dbo.KyLuong;
IF OBJECT_ID(N'dbo.ChamCongNgay', N'U')       IS NOT NULL DROP TABLE dbo.ChamCongNgay;
IF OBJECT_ID(N'dbo.HopDongLaoDong', N'U')     IS NOT NULL DROP TABLE dbo.HopDongLaoDong;
IF OBJECT_ID(N'dbo.PhongBan', N'U')           IS NOT NULL
BEGIN
    IF OBJECT_ID(N'dbo.FK_PhongBan_TruongPhong', N'F') IS NOT NULL
        ALTER TABLE dbo.PhongBan DROP CONSTRAINT FK_PhongBan_TruongPhong;
END
IF OBJECT_ID(N'dbo.NhanVien', N'U')           IS NOT NULL DROP TABLE dbo.NhanVien;
IF OBJECT_ID(N'dbo.ChucVu', N'U')             IS NOT NULL DROP TABLE dbo.ChucVu;
IF OBJECT_ID(N'dbo.PhongBan', N'U')           IS NOT NULL DROP TABLE dbo.PhongBan;
GO

/* ============================================================================
   NHÓM 1: HỒ SƠ NHÂN SỰ & CHẤM CÔNG
   ============================================================================ */

-- 1. Phòng ban (dbo.PhongBan)
CREATE TABLE dbo.PhongBan
(
    MaPB            INT            IDENTITY(1,1) NOT NULL,
    TenPB           NVARCHAR(100)  NOT NULL,
    TruongPhongID   INT            NULL, -- Sẽ gắn FK tới dbo.NhanVien sau khi tạo bảng NhanVien

    CONSTRAINT PK_PhongBan PRIMARY KEY CLUSTERED (MaPB),
    CONSTRAINT UQ_PhongBan_TenPB UNIQUE (TenPB)
);
GO

-- 2. Chức vụ (dbo.ChucVu)
CREATE TABLE dbo.ChucVu
(
    MaCV            INT            IDENTITY(1,1) NOT NULL,
    TenCV           NVARCHAR(100)  NOT NULL,
    PhuCapChucVu    DECIMAL(18, 2) NOT NULL CONSTRAINT DF_ChucVu_PhuCap DEFAULT (0),

    CONSTRAINT PK_ChucVu PRIMARY KEY CLUSTERED (MaCV),
    CONSTRAINT UQ_ChucVu_TenCV UNIQUE (TenCV),
    CONSTRAINT CK_ChucVu_PhuCap CHECK (PhuCapChucVu >= 0)
);
GO

-- 3. Nhân viên (dbo.NhanVien)
CREATE TABLE dbo.NhanVien
(
    MaNV            INT            IDENTITY(1,1) NOT NULL,
    HoTen           NVARCHAR(120)  NOT NULL,
    NgaySinh        DATE           NOT NULL,
    CCCD            VARCHAR(20)    NOT NULL,
    MaPB            INT            NOT NULL,
    MaCV            INT            NOT NULL,
    SoNguoiPhuThuoc INT            NOT NULL CONSTRAINT DF_NhanVien_NguoiPhuThuoc DEFAULT (0),
    TrangThai       NVARCHAR(20)   NOT NULL CONSTRAINT DF_NhanVien_TrangThai DEFAULT (N'DangLam'),

    CONSTRAINT PK_NhanVien PRIMARY KEY CLUSTERED (MaNV),
    CONSTRAINT UQ_NhanVien_CCCD UNIQUE (CCCD),
    CONSTRAINT FK_NhanVien_PhongBan FOREIGN KEY (MaPB) REFERENCES dbo.PhongBan(MaPB),
    CONSTRAINT FK_NhanVien_ChucVu   FOREIGN KEY (MaCV) REFERENCES dbo.ChucVu(MaCV),
    CONSTRAINT CK_NhanVien_NguoiPhuThuoc CHECK (SoNguoiPhuThuoc >= 0),
    CONSTRAINT CK_NhanVien_TrangThai CHECK (TrangThai IN (N'DangLam', N'NghiViec'))
);
GO

-- Gắn khóa ngoại TruongPhongID cho dbo.PhongBan
ALTER TABLE dbo.PhongBan
ADD CONSTRAINT FK_PhongBan_TruongPhong
    FOREIGN KEY (TruongPhongID) REFERENCES dbo.NhanVien(MaNV);
GO

-- 4. Hợp đồng lao động (dbo.HopDongLaoDong)
CREATE TABLE dbo.HopDongLaoDong
(
    MaHD            INT            IDENTITY(1,1) NOT NULL,
    MaNV            INT            NOT NULL,
    LoaiHopDong     NVARCHAR(50)   NOT NULL,
    TyLeHuongLuong  DECIMAL(4, 2)  NOT NULL CONSTRAINT DF_HD_TyLe DEFAULT (1.00), -- 0.85 cho Thử việc, 1.00 cho Chính thức
    LuongCoBan      DECIMAL(18, 2) NOT NULL,
    LuongDongBH     DECIMAL(18, 2) NOT NULL,
    PhuCapAnTrua    DECIMAL(18, 2) NOT NULL CONSTRAINT DF_HD_AnTrua DEFAULT (730000),
    PhuCapXangXe    DECIMAL(18, 2) NOT NULL CONSTRAINT DF_HD_XangXe DEFAULT (500000),
    NgayHieuLuc     DATE           NOT NULL,
    NgayHetHan      DATE           NULL, -- NULL nếu là hợp đồng không xác định thời hạn

    CONSTRAINT PK_HopDongLaoDong PRIMARY KEY CLUSTERED (MaHD),
    CONSTRAINT FK_HopDong_NhanVien FOREIGN KEY (MaNV) REFERENCES dbo.NhanVien(MaNV),
    CONSTRAINT CK_HD_Loai CHECK (LoaiHopDong IN (N'ThuViec', N'ChinhThuc', N'XacDinhThoiHan', N'KhongXacDinhThoiHan')),
    CONSTRAINT CK_HD_TyLe CHECK (TyLeHuongLuong > 0 AND TyLeHuongLuong <= 1.00),
    CONSTRAINT CK_HD_LuongCoBan CHECK (LuongCoBan >= 0),
    CONSTRAINT CK_HD_LuongDongBH CHECK (LuongDongBH >= 0),
    CONSTRAINT CK_HD_PhuCapAnTrua CHECK (PhuCapAnTrua >= 0),
    CONSTRAINT CK_HD_PhuCapXangXe CHECK (PhuCapXangXe >= 0),
    CONSTRAINT CK_HD_Ngay CHECK (NgayHetHan IS NULL OR NgayHetHan >= NgayHieuLuc)
);
GO

-- 5. Chấm công ngày (dbo.ChamCongNgay)
CREATE TABLE dbo.ChamCongNgay
(
    MaCC            INT            IDENTITY(1,1) NOT NULL,
    MaNV            INT            NOT NULL,
    NgayLamViec     DATE           NOT NULL,
    GioVao          TIME(0)        NULL,
    GioRa           TIME(0)        NULL,
    SoGioTangCa     DECIMAL(4, 2)  NOT NULL CONSTRAINT DF_CC_TangCa DEFAULT (0),
    SoPhutDiMuon    INT            NOT NULL CONSTRAINT DF_CC_DiMuon DEFAULT (0),
    TrangThaiNgay   NVARCHAR(30)   NOT NULL CONSTRAINT DF_CC_TrangThai DEFAULT (N'DiLam'),

    CONSTRAINT PK_ChamCongNgay PRIMARY KEY CLUSTERED (MaCC),
    CONSTRAINT FK_ChamCong_NhanVien FOREIGN KEY (MaNV) REFERENCES dbo.NhanVien(MaNV),
    CONSTRAINT UQ_ChamCong_NV_Ngay UNIQUE (MaNV, NgayLamViec),
    CONSTRAINT CK_CC_TangCa CHECK (SoGioTangCa >= 0),
    CONSTRAINT CK_CC_DiMuon CHECK (SoPhutDiMuon >= 0),
    CONSTRAINT CK_CC_TrangThai CHECK (TrangThaiNgay IN (N'DiLam', N'NghiPhep', N'NghiKhongLuong'))
);
GO


/* ============================================================================
   NHÓM 2: KỲ LƯƠNG, BẢNG LƯƠNG & AUDIT LƯƠNG
   ============================================================================ */

-- 6. Kỳ lương (dbo.KyLuong)
CREATE TABLE dbo.KyLuong
(
    MaKyLuong       VARCHAR(10)    NOT NULL, -- Định dạng 'YYYY-MM', VD: '2026-10', '2026-11'
    TuNgay          DATE           NOT NULL,
    DenNgay         DATE           NOT NULL,
    NgayCongChuan   INT            NOT NULL,
    TrangThaiChot   BIT            NOT NULL CONSTRAINT DF_KyLuong_Chot DEFAULT (0), -- 0: Mở, 1: Đã khóa sổ

    CONSTRAINT PK_KyLuong PRIMARY KEY CLUSTERED (MaKyLuong),
    CONSTRAINT CK_KyLuong_Ngay CHECK (DenNgay >= TuNgay),
    CONSTRAINT CK_KyLuong_CongChuan CHECK (NgayCongChuan > 0)
);
GO

-- 7. Bảng lương chi tiết (dbo.BangLuongChiTiet)
CREATE TABLE dbo.BangLuongChiTiet
(
    MaBL                INT            IDENTITY(1,1) NOT NULL,
    MaKyLuong           VARCHAR(10)    NOT NULL,
    MaNV                INT            NOT NULL,
    NgayCongThucTe      DECIMAL(5, 2)  NOT NULL,
    LuongTheoNgayCong   DECIMAL(18, 2) NOT NULL,
    TienTangCa          DECIMAL(18, 2) NOT NULL CONSTRAINT DF_BL_TangCa DEFAULT (0),
    TongPhuCap          DECIMAL(18, 2) NOT NULL CONSTRAINT DF_BL_PhuCap DEFAULT (0),
    TienPhatDiMuon      DECIMAL(18, 2) NOT NULL CONSTRAINT DF_BL_Phat DEFAULT (0),
    KhauTruBHXH         DECIMAL(18, 2) NOT NULL CONSTRAINT DF_BL_BHXH DEFAULT (0),
    ThueTNCN            DECIMAL(18, 2) NOT NULL CONSTRAINT DF_BL_Thue DEFAULT (0),
    ThucLinh            DECIMAL(18, 2) NOT NULL,

    CONSTRAINT PK_BangLuongChiTiet PRIMARY KEY CLUSTERED (MaBL),
    CONSTRAINT FK_BL_KyLuong FOREIGN KEY (MaKyLuong) REFERENCES dbo.KyLuong(MaKyLuong),
    CONSTRAINT FK_BL_NhanVien FOREIGN KEY (MaNV) REFERENCES dbo.NhanVien(MaNV),
    CONSTRAINT UQ_BL_Ky_NV UNIQUE (MaKyLuong, MaNV),
    CONSTRAINT CK_BL_Cong CHECK (NgayCongThucTe >= 0),
    CONSTRAINT CK_BL_Tien CHECK (
        LuongTheoNgayCong >= 0 AND TienTangCa >= 0 AND TongPhuCap >= 0
        AND TienPhatDiMuon >= 0 AND KhauTruBHXH >= 0 AND ThueTNCN >= 0
    )
);
GO

-- 8. Lịch sử thay đổi lương (dbo.LichSuThayDoiLuong) - Audit Log
CREATE TABLE dbo.LichSuThayDoiLuong
(
    ID              INT            IDENTITY(1,1) NOT NULL,
    MaHD            INT            NOT NULL,
    LuongCu         DECIMAL(18, 2) NOT NULL,
    LuongMoi        DECIMAL(18, 2) NOT NULL,
    NgayThayDoi     DATETIME       NOT NULL CONSTRAINT DF_Audit_Ngay DEFAULT (GETDATE()),
    NguoiThucHien   NVARCHAR(128)  NOT NULL CONSTRAINT DF_Audit_User DEFAULT (SYSTEM_USER),

    CONSTRAINT PK_LichSuThayDoiLuong PRIMARY KEY CLUSTERED (ID),
    CONSTRAINT FK_Audit_HopDong FOREIGN KEY (MaHD) REFERENCES dbo.HopDongLaoDong(MaHD)
);
GO

-- Index tối ưu tra cứu chấm công & bảng lương
CREATE NONCLUSTERED INDEX IX_ChamCong_Ngay_NV ON dbo.ChamCongNgay(NgayLamViec, MaNV);
CREATE NONCLUSTERED INDEX IX_HopDong_MaNV      ON dbo.HopDongLaoDong(MaNV, NgayHieuLuc, NgayHetHan);
CREATE NONCLUSTERED INDEX IX_BL_KyLuong        ON dbo.BangLuongChiTiet(MaKyLuong);
GO

PRINT N'Khởi tạo thành công HRM_Payroll_DB với 8 bảng cốt lõi trên schema dbo!';
GO
