# Hệ thống Quản lý Nhân sự & Tính lương (HRM & Payroll System)

Dự án thiết kế và lập trình tầng Database cho **Hệ thống Quản lý Nhân sự & Tính lương** trên **Microsoft SQL Server (T-SQL)**, sử dụng schema mặc định `dbo`.

## Cấu trúc Files

| File | Nội dung |
|---|---|
| [`01_Create_Tables.sql`](file:///d:/Project%20SQL%20Server/HRM-Payroll-System/01_Create_Tables.sql) | Tạo `HRM_Payroll_DB` và 8 bảng cốt lõi trên `dbo` (`PhongBan`, `ChucVu`, `NhanVien`, `HopDongLaoDong`, `ChamCongNgay`, `KyLuong`, `BangLuongChiTiet`, `LichSuThayDoiLuong`). |
| [`02_InsertMockData.sql`](file:///d:/Project%20SQL%20Server/HRM-Payroll-System/02_InsertMockData.sql) | Dữ liệu mẫu 12 nhân viên thuộc 4 phòng ban trong 2 tháng (`2026-10`, `2026-11`) với các case: lương cao nhiều NPT, OT cuối tuần, thử việc 85% giữa tháng, nhân viên đã nghỉ việc, hợp đồng sắp hết hạn. |
| [`03_Functions_Procedures.sql`](file:///d:/Project%20SQL%20Server/HRM-Payroll-System/03_Functions_Procedures.sql) | Scalar Function `dbo.fn_TinhThueTNCN` (7 bậc lũy tiến VN), Stored Procedures `dbo.sp_TongHopCongThang` và `dbo.sp_TinhLuongThang` (dùng `MERGE`). |
| [`04_Triggers.sql`](file:///d:/Project%20SQL%20Server/HRM-Payroll-System/04_Triggers.sql) | Trigger `dbo.trg_AuditThayDoiLuong` (ghi audit log thay đổi lương) và `dbo.trg_ChanSuaBangLuongDaChot` (`INSTEAD OF UPDATE, DELETE` chặn sửa kỳ lương đã khóa sổ). |
| [`05_Views_Reports.sql`](file:///d:/Project%20SQL%20Server/HRM-Payroll-System/05_Views_Reports.sql) | View phiếu lương `dbo.vw_PhieuLuongCaNhan`, báo cáo quỹ lương phòng ban (`SUM() OVER()`), xếp hạng chuyên cần & OT (`DENSE_RANK()`), cảnh báo hợp đồng sắp hết hạn 30 ngày. |
| [`ERD_HRM_Payroll.png`](file:///d:/Project%20SQL%20Server/HRM-Payroll-System/ERD_HRM_Payroll.png) | Sơ đồ ERD của 8 bảng. |

## Thứ tự chạy Script trên SSMS

1. [`01_Create_Tables.sql`](file:///d:/Project%20SQL%20Server/HRM-Payroll-System/01_Create_Tables.sql)
2. [`02_InsertMockData.sql`](file:///d:/Project%20SQL%20Server/HRM-Payroll-System/02_InsertMockData.sql)
3. [`03_Functions_Procedures.sql`](file:///d:/Project%20SQL%20Server/HRM-Payroll-System/03_Functions_Procedures.sql)
4. [`04_Triggers.sql`](file:///d:/Project%20SQL%20Server/HRM-Payroll-System/04_Triggers.sql)
5. Chạy phần Demo và các báo cáo trong [`05_Views_Reports.sql`](file:///d:/Project%20SQL%20Server/HRM-Payroll-System/05_Views_Reports.sql)

## Sơ đồ ERD

![ERD HRM Payroll System](file:///d:/Project%20SQL%20Server/HRM-Payroll-System/ERD_HRM_Payroll.png)
