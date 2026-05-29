# IIS Web Server Setup — WEB-SRV

> Server: WEB-SRV (10.10.20.11)  
> OS: Windows Server 2022  
> Domain: hcm.local  
> Mô hình: **SSL Offloading** — Nginx (DMZ) terminate HTTPS, forward HTTP/80 → IIS (APP)

---

## Thông tin Server

| Thông số | Giá trị |
|---|---|
| Hostname | web-srv.hcm.local |
| IP | 10.10.20.11/24 |
| Gateway | 10.10.20.1 (pfSense APP) |
| DNS | 10.10.99.10 (DC1) |
| Domain | hcm.local (joined) |
| IIS Version | IIS 10 (Windows Server 2022) |

---

## Website Configuration

### Site: WWW (www.cozastore.hcm.local)

| Thông số | Giá trị |
|---|---|
| Site Name | WWW |
| Binding Type | HTTP |
| IP Address | All Unassigned |
| Port | **80** |
| Host Name | www.cozastore.hcm.local |
| Physical Path | C:\inetpub\wwwroot\cozastore |

> **Tại sao dùng HTTP/80 thay vì HTTPS?**  
> Mô hình SSL Offloading: Nginx tại DMZ đảm nhiệm toàn bộ mã hóa TLS với client.  
> Kết nối từ Nginx → IIS đi qua mạng nội bộ VLAN 20 được bảo vệ bởi pfSense firewall,  
> nên HTTP là đủ an toàn và giảm tải xử lý crypto cho IIS.

---

## SSL Offloading Flow

```
Client (Internet)
    │ HTTPS (TCP/443)
    ▼
pfSense WAN — NAT Port Forward → 10.10.10.10 (VIP)
    │
    ▼
Nginx HA Cluster (DMZ — 10.10.10.11/10.10.10.12)
    │ SSL Termination (giải mã TLS)
    │ HTTP (TCP/80) — Proxy Pass
    ▼
IIS Web Server (APP — 10.10.20.11)
    │ SQL (TCP/3306)
    ▼
MySQL Master (DATA — 10.10.30.10)
```

---

## PKI / Certificate

Certificate được cấp bởi Enterprise Root CA (`hcm-WEB-SRV-CA`) cho Nginx sử dụng:

| Certificate | Issued To | Issued By | Expiry |
|---|---|---|---|
| Server cert | www.cozastore.hcm.local | hcm-WEB-SRV-CA | 01/2028 |
| Server cert | web-srv.hcm.local | hcm-WEB-SRV-CA | 12/2026 |
| Root CA | hcm.local | hcm-WEB-SRV-CA | 12/2030 |

**Certificate path trên Nginx:**
```
/etc/ssl/certs/hcm_web.crt
/etc/ssl/private/hcm_web.key
```

---

## Các dịch vụ cài đặt trên WEB-SRV

| Role / Feature | Mô tả |
|---|---|
| IIS (Web Server) | Host website www.cozastore.hcm.local |
| AD CS (Enterprise Root CA) | Cấp phát chứng chỉ số nội bộ cho toàn domain |
| Domain Member | Gia nhập hcm.local — xác thực qua DC1 |

---

## Lưu ý triển khai

- IIS chỉ lắng nghe port **80** — không cấu hình HTTPS binding trên IIS
- Nginx tại DMZ chịu trách nhiệm toàn bộ TLS termination và security headers
- Security headers được thêm tại Nginx (HSTS, X-Frame-Options, X-Content-Type-Options)
- Firewall rule: chỉ Nginx (10.10.10.11/12) được phép kết nối vào IIS port 80
