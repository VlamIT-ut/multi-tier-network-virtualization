# Active Directory Structure — hcm.local

> Domain Controller: DC1 (10.10.99.10)  
> Forest Root Domain: **hcm.local**  
> OS: Windows Server 2022 Standard  
> Automation: `create_user.ps1`

---

## Domain Info

| Thông số | Giá trị |
|---|---|
| Forest/Domain | hcm.local |
| PDC Hostname | dc1.hcm.local |
| IP | 10.10.99.10/24 |
| Gateway | 10.10.99.1 (pfSense MGMT) |
| DNS | 10.10.99.10 (self) |
| Secondary DNS (NW-SRV) | 10.10.99.11 |

---

## OU Structure

```
hcm.local
├── Domain Controllers
│   └── dc1
├── Computers
│   └── (domain-joined machines)
├── HR
│   ├── Security Group: HR
│   └── Users: hr1, hr2, hr3, hr4, hr5
├── MKT
│   ├── Security Group: MKT
│   └── Users: mkt1, mkt2, mkt3, mkt4, mkt5
├── SALES
│   ├── Security Group: SALES
│   └── Users: sales1, sales2, sales3, sales4, sales5
└── TECH
    ├── Security Group: TECH
    └── Users: tech1, tech2, tech3, tech4, tech5
```

**Naming convention:** `<department><number>` — ví dụ: `tech1`, `mkt2`  
**Password policy:** Password never expires (môi trường lab)  
**Automation:** `.\create_user.ps1 -count 5` → tạo 5 user cho mỗi OU

---

## Group Policy Objects (GPO)

| GPO Name | Linked to | Mô tả |
|---|---|---|
| Default Domain Policy | hcm.local | Policy mặc định toàn domain |
| Desktop | hcm.local (Global) | Logon banner, environment variable, patch schedule, disable local admin |
| Tech | OU TECH | Auto-launch PowerShell on logon |
| NoTech | OU SALES, MKT, HR | Restrict CMD/Run/PowerShell/Registry, disable File History |
| Driver Maps | hcm.local | Ánh xạ ổ đĩa mạng tự động theo nhóm |

### Chi tiết từng GPO

#### GPO: Desktop (áp dụng toàn domain)
- **Logon Banner:** Title `Warning!!!` · Message: *"Welcome to Hcm! You are accessing a monitored system. Authorized access is prohibited. Turn back now."*
- **Environment Variable:** `Luan Van Tot Nghiep = 2025`
- **Security:** Disable Local Administrator account · Disable LM Hash storage
- **Patch Management:** Auto Windows Update lúc 13:00 thứ Bảy hàng tuần

#### GPO: Tech (OU TECH)
- **Startup:** Auto-launch `powershell.exe` khi user đăng nhập

#### GPO: NoTech (OU SALES, MKT, HR)
- **Disable:** Command Prompt (cmd.exe)
- **Disable:** Run dialog (Win+R)
- **Disable:** PowerShell execution
- **Disable:** Registry Editor (regedit.exe)
- **Disable:** File History (chống data leakage ra USB/external)

#### GPO: Driver Maps
- Ổ `Z:` → `\\hcm.local\CSDrive\CommonShare` (tất cả user)
- Ổ `X:` → `\\hcm.local\CSDrive\<Department>` (theo OU tương ứng)

---

## DFS Namespace

| Namespace | Path vật lý | Phân quyền |
|---|---|---|
| `\\hcm.local\CSDrive\CommonShare` | FILE-SRV · C:\UserShare | Read/Write — tất cả domain users |
| `\\hcm.local\CSDrive\HR` | FILE-SRV | HR group only |
| `\\hcm.local\CSDrive\MKT` | FILE-SRV | MKT group only |
| `\\hcm.local\CSDrive\SALES` | FILE-SRV | SALES group only |
| `\\hcm.local\CSDrive\TECH` | FILE-SRV | TECH group only |

---

## FSRM Policies (FILE-SRV — 10.10.20.10)

| Policy | Áp dụng cho | Giới hạn |
|---|---|---|
| Hard Quota 50MB | CommonShare, tất cả user folders | Deny write khi vượt 50MB |
| File Screen | CommonShare | Chặn `.exe` `.bat` `.cmd` `.msi` `.vbs` |

---

## PKI / Certificate Authority

| Thông số | Giá trị |
|---|---|
| CA Type | Enterprise Root CA |
| CA Name | hcm-WEB-SRV-CA |
| Issued by | WEB-SRV (10.10.20.11) |
| Certificates issued | `www.cozastore.hcm.local` · `web-srv.hcm.local` · `hcm.local` |
| Expiry | 12/2026 – 01/2028 |
